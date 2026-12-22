class_name Guns
extends Node
## Somebody put guns on the belt. Shooting works, and HR notices: every few shots a warning, the snoring upstairs gets
## louder, then stops. Shoot too much, or shoot HR, and HE comes (the Big Santa). Design: design/gdd/guns.md

const TRACER_POOL := 16

static var _tracer_mesh: CylinderMesh

var main: Main
var shots := 0                     ## counts towards waking him; slowly forgiven
var warned := 0                    ## how many warnings HR has given this shift
var _t: Dictionary
var _wait := 0.0
var _forgive := 0.0
var _snore := 0.0
var _tracer_pool: Array[MeshInstance3D] = []
var _tracer_idx := 0
var _burst: Part = null            ## the gun that is still firing its burst
var _burst_left := 0
var _burst_wait := 0.0


func setup(m: Main) -> void:
	main = m
	_t = main.data.tuning.guns
	main.events.happened.connect(_on_news)
	main.magic.shoot = shoot
	main.chatter[&"shot"] = ["CHAT_GUN", 2, 900]
	main.chatter[&"shot_hr"] = ["CHAT_GUN", 3, 6000]
	main.sound.register({&"shot_hr": "rejected"}, {&"shot_hr": ["boom", "v_no"]}, ["gun_bang_0", "gun_bang_1", "gun_bang_2", "gun_click", "gun_shell", "ricochet", "big_snore", "upstairs_rumble"])


func start(_day: int) -> void:
	shots = 0
	warned = 0
	_burst_left = 0
	_snore = 8.0


func stop() -> void:
	shots = 0
	warned = 0


## A gun is picked up the way guns are held: barrel forward and a touch inwards, low and to the right, so you see its side.
func _on_news(what: StringName, _where: Vector3, info: Dictionary) -> void:
	if what == &"lifted" and is_gun(info.get("part") as Part):
		var at: Array = _t.hold
		main.magic._rel = Basis(Vector3.UP, PI / 2.0 + deg_to_rad(float(_t.hold_inwards)))
		main.magic.carry = Vector3(at[0], at[1], 0.0)
		main.magic._dist = float(at[2])


## Is this a thing you can shoot with?
func is_gun(p: Part) -> bool:
	return p != null and bool(main.data.parts[p.id].get("gun", false))


## ElfMagic calls this when you click while holding a gun. True when it went bang.
func shoot(p: Part) -> bool:
	if not is_gun(p) or _wait > 0.0:
		return is_gun(p)
	_wait = float(_t.cooldown)
	var from := main.elf.camera.global_position
	var hit_hr := _round(p, 0.0, float(_t.kick_degrees))
	if p.id == "ak47" and not hit_hr:
		_burst = p
		_burst_left = int(_t.ak47_burst) - 1
		_burst_wait = float(_t.ak47_gap)
	if main.shift.state == Shift.State.WORKING and not main.shift.mine:
		shots += 1
		_forgive = float(_t.cool_down_every)
		main.events.tell(&"shot", from, {"part": p})
		if hit_hr:
			_shot_hr()
		else:
			_escalate()
	return true


## The rest of a burst. HR counts the burst once, but any round in it can still hit her.
func _burst_tick(delta: float) -> void:
	if _burst_left <= 0:
		return
	if not is_instance_valid(_burst) or main.magic.held != _burst or main.away:
		_burst_left = 0
		return
	_burst_wait -= delta
	if _burst_wait > 0.0:
		return
	_burst_wait = float(_t.ak47_gap)
	_burst_left -= 1
	if _round(_burst, float(_t.ak47_cone), float(_t.kick_degrees) * 0.4):
		_burst_left = 0
		_shot_hr()


## One bullet with its bang, flash and kick. True when it went through Gretchen's screen.
func _round(p: Part, cone: float, kick: float) -> bool:
	var cam := main.elf.camera
	var from := cam.global_position
	var dir := -cam.global_basis.z
	if cone > 0.0:
		dir = dir.rotated(cam.global_basis.x, deg_to_rad(randf_range(-1, 1) * cone)).rotated(Vector3.UP, deg_to_rad(randf_range(-1, 1) * cone))
	var hit_hr := _bullet(from, dir, p)
	main.sound.play("gun_bang_%d" % randi_range(0, 2), from)
	main.sound.play("gun_shell", from + Vector3.DOWN * 0.8)
	p.apply_central_impulse(cam.global_basis.z * 2.0 * p.mass)
	main.comedy.burst(p.global_position + -cam.global_basis.z * 0.3, 10, [Color("fff3a0"), Color("ff9a1a")], 2.5)
	if not main.data.tuning.fx.reduced_motion:
		main.elf.look(Vector2(randf_range(-0.01, 0.01), -deg_to_rad(kick)))
		main.elf.shake()
	return hit_hr


func _bullet(from: Vector3, dir: Vector3, gun: Part) -> bool:
	var to := from + dir * float(_t.range)
	var q := PhysicsRayQueryParameters3D.create(from, to, Part.WORLD | Part.LAYER)
	q.exclude = [gun.get_rid()] + gun.wheels.map(func(w: Part) -> RID: return w.get_rid())
	var hit := main.get_world_3d().direct_space_state.intersect_ray(q)
	var end: Vector3 = hit.position if not hit.is_empty() else to
	var hit_hr := main.shift.state == Shift.State.WORKING and not main.shift.mine and _hits_hr(from, end)
	var kevin := main.kevin
	if kevin != null and kevin.mood != Kevin.Mood.BONKED and Geometry3D.get_closest_point_to_segment(kevin.global_position + Vector3.UP * 0.7, from, end).distance_to(kevin.global_position + Vector3.UP * 0.7) < 0.45:
		kevin._fall()
		main.events.tell(&"bonked", kevin.global_position)
		main.events.tell(&"gun_kevin", kevin.global_position)
		main._say(main._line("G_GUN_KEVIN"))
	_tracer(from + dir * 0.6, end)
	if not hit.is_empty():
		var c: Object = hit.collider
		if c is Part:
			var body := c as Part
			body.apply_impulse(dir * float(_t.push) * minf(body.mass, 1.5), end - body.global_position)
		else:
			main.sound.play("ricochet", end, randf_range(0.8, 1.3), -6.0)
		main.comedy.burst(end, 6, [Color("d8d2c0"), Color("8a8578")], 1.6)
	return hit_hr


## Gretchen's screen has no body to hit, so the bullet's line is checked against the screen's rectangle.
func _hits_hr(from: Vector3, end: Vector3) -> bool:
	var g := main.gretchen
	var size: Array = _t.hr_screen
	var plane := Plane(g.global_basis.z.normalized(), g.global_position)
	var cross: Variant = plane.intersects_segment(from, end)
	if cross == null:
		return false
	var local: Vector3 = g.to_local(cross)
	return absf(local.x) < float(size[0]) / 2.0 and absf(local.y) < float(size[1]) / 2.0


func _shot_hr() -> void:
	main.events.tell(&"shot_hr", main.gretchen.global_position)
	main.events.say("GUN_MSG_HR", 3.0)
	main.gretchen.glare()
	main._say(main._line("G_GUN_HR"))
	_wake("shot_hr")


func _escalate() -> void:
	var steps: Array = _t.steps
	if shots >= int(_t.santa_at):
		_wake("shooting")
		return
	var level := 0
	for s: float in steps:
		level += int(shots >= int(s))
	if level > warned:
		warned = level
		main.events.say("GUN_MSG_%d" % level, 2.6)
		main._say(main._line("G_GUN_%d" % level))
		main.gretchen.glare()
		main.sound.ui("upstairs_rumble" if level >= 3 else "big_snore")
		main.hud.flash(Color("ff2030"), 0.15 * level)


## HR has given up. If nobody built HIM yet, he only rolls over upstairs.
func _wake(reason: String) -> void:
	for f in main.features:
		if f.has_method("go") and (f.get_script() as Script).get_global_name() == "BigSanta":
			f.set("shots", shots)
			if f.go(reason):
				return
	main.sound.ui("upstairs_rumble")


func _tracer(a: Vector3, b: Vector3) -> void:
	var dist := a.distance_to(b)
	if dist < 0.0001:
		return
	if _tracer_mesh == null:
		_tracer_mesh = CylinderMesh.new()
		_tracer_mesh.top_radius = 0.012
		_tracer_mesh.bottom_radius = 0.012
		_tracer_mesh.height = 1.0
	if _tracer_pool.is_empty():
		for i in TRACER_POOL:
			var inst := MeshInstance3D.new()
			inst.mesh = _tracer_mesh
			var tmat := StandardMaterial3D.new()
			tmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			tmat.albedo_color = Color(1.0, 0.92, 0.5, 0.8)
			tmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			inst.material_override = tmat
			inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			inst.visible = false
			main.add_child(inst)
			_tracer_pool.append(inst)
	var m := _tracer_pool[_tracer_idx]
	_tracer_idx = (_tracer_idx + 1) % _tracer_pool.size()
	if m.has_meta(&"tw"):
		var old_tw: Tween = m.get_meta(&"tw")
		if old_tw.is_valid():
			old_tw.kill()
	var mat := m.material_override as StandardMaterial3D
	mat.albedo_color = Color(1.0, 0.92, 0.5, 0.8)
	m.visible = true
	m.global_position = (a + b) / 2.0
	m.basis = Basis.IDENTITY
	var dir := (b - a) / dist
	if absf(dir.dot(Vector3.UP)) < 0.99:
		m.look_at(b, Vector3.UP)
		m.rotate_object_local(Vector3.RIGHT, PI / 2.0)
	m.scale = Vector3(1.0, dist, 1.0)
	var tw := m.create_tween()
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.12)
	tw.tween_callback(m.hide)
	m.set_meta(&"tw", tw)


func _physics_process(delta: float) -> void:
	_wait = maxf(0.0, _wait - delta)
	if main != null:
		_burst_tick(delta)
		main.elf.armed = is_instance_valid(main.magic.held) and is_gun(main.magic.held)
	if main == null or main.shift.state != Shift.State.WORKING:
		return
	_forgive -= delta
	if _forgive <= 0.0 and shots > 0:
		_forgive = float(_t.cool_down_every)
		shots -= 1
	_snore -= delta
	if _snore <= 0.0:                  # he is up there. You can always hear him if you listen
		_snore = randf_range(14.0, 24.0)
		if warned < 3:
			main.sound.play("big_snore", Vector3(0, 6, 0), 1.0, -14.0 + 4.0 * warned)
