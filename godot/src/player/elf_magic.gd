class_name ElfMagic
extends Node3D
## Look at a thing, it lights up, click and it floats. The only way to touch anything.
## Design: design/gdd/elf-magic-handling.md

## Both read as null once the thing is gone: presents ship and parts get eaten while you look at them.
var held: Part:
	get:
		return held if is_instance_valid(held) else null
	set(v):
		held = v
		if v == null:
			_pass_through(null, null)
			_ghost(null)
var target: Node3D:                ## lit right now: a Part or a Machine
	get:
		return target if is_instance_valid(target) else null
var paper_point := -1              ## or a bit of paper
var camera: Camera3D
var shoot: Callable                ## set by Guns: holding a gun, a click fires it
var assembly: Assembly
var wrapping: Wrapping
var wind_up: WindUp
var shift: Shift                   ## set by Main so Review swallows no workshop input

var _data: GameData
var _events: Events
var _t: Dictionary
var _rel := Basis()                ## held object's angle relative to the view
var _dist := 1.2
var _strain := 0.0                 ## seconds the held thing has been too far behind
var _home: Part = null             ## the toy the held part is passing through, see _pass_through
var _passing: Part = null
var _ghosting: Part = null         ## the held part that passes through the bench while it is being pulled into its place, see _ghost
var _outline: ShaderMaterial
var _dot: MeshInstance3D
var _ray := PhysicsRayQueryParameters3D.new()
var carry := Vector3.ZERO          ## held this far off the middle of the view (guns sit low and to the right)


func setup(data: GameData, ev: Events, cam: Camera3D, asm: Assembly, wrap: Wrapping, wu: WindUp) -> void:
	_data = data
	_events = ev
	_t = data.tuning.magic
	camera = cam
	assembly = asm
	wrapping = wrap
	wind_up = wu
	_ray.collision_mask = Part.LAYER | Machine.LAYER
	# the mesh again, pushed out from its centre and inside out, plus a soft glow on top
	var sh := Shader.new()
	sh.code = "shader_type spatial; render_mode unshaded, cull_front; void vertex() { VERTEX += normalize(VERTEX) * 0.03; } void fragment() { ALBEDO = vec3(1.0, 0.85, 0.2); }"
	_outline = ShaderMaterial.new()
	_outline.shader = sh
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color(1.0, 0.9, 0.4, 0.1)
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_outline.next_pass = glow
	_dot = MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 0.035
	ball.height = 0.07
	_dot.mesh = ball
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1.0, 0.85, 0.2)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.no_depth_test = true
	_dot.material_override = m
	_dot.visible = false
	add_child(_dot)


func _unhandled_input(event: InputEvent) -> void:
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	var elf := camera.get_parent().get_parent() as Elf
	if (elf != null and (elf.is_down() or elf.frozen)) or (shift != null and shift.state == Shift.State.REVIEW):
		return
	if event is InputEventMouseMotion and held != null and Input.is_action_pressed(&"turn"):
		_rel = Basis(Vector3.UP, event.relative.x * 0.006) * Basis(Vector3.RIGHT, event.relative.y * 0.006) * _rel
	elif event.is_action_pressed(&"use"):
		use()
	elif event.is_action_pressed(&"throw"):
		throw_held()
	elif event.is_action_pressed(&"farther"):
		_dist = minf(_dist + 0.1, _t.far)
	elif event.is_action_pressed(&"nearer"):
		_dist = maxf(_dist - 0.1, _t.near)
	elif event.is_action_pressed(&"glue"):
		glue()
	elif event.is_action_pressed(&"wind"):
		wind()
	elif event.is_action_pressed(&"stamp"):
		wrapping.stamp()


# ---------------------------------------------------------------- actions

func use() -> void:
	if held != null:
		if shoot.is_valid() and shoot.call(held):
			return
		let_go()
	elif wrapping.holding():
		wrapping.let_go()
	elif paper_point >= 0:
		_dist = clampf(camera.global_position.distance_to(wrapping.point(paper_point)), _t.near, _t.reach)
		wrapping.grab(paper_point)
	elif target is Machine:
		(target as Machine).used.emit()
	elif target is Part:
		lift(target as Part)


func lift(p: Part) -> void:
	held = p
	carry = Vector3.ZERO
	_rel = camera.global_basis.inverse() * p.global_basis
	_dist = clampf(camera.global_position.distance_to(p.global_position), 0.8, _t.far)
	_events.tell(&"lifted", p.global_position, {"part": p})


func let_go() -> void:
	if held != null:
		_events.tell(&"let_go", held.global_position, {"part": held})
	held = null


func throw_held() -> void:
	if held == null:
		return
	held.linear_velocity += -camera.global_basis.z * float(_t.throw_speed)
	_events.tell(&"threw", held.global_position, {"part": held})
	held = null


func glue() -> void:
	if wrapping.holding():
		wrapping.tape()
	elif held != null:
		var body := assembly.glue(held)
		if body != null and body != held:
			held = null


func wind() -> void:
	var p := held if held != null else target as Part
	if p == null and wrapping.toy != null and paper_point >= 0:
		p = wrapping.toy
	if p != null:
		wind_up.wind(p)


## strings.csv keys for what works right now.
func prompts() -> Array[String]:
	if wrapping.holding():
		return ["PROMPT_PAPER_HELD"]
	if held != null:
		if _data.parts[held.id].get("gun", false):
			return ["PROMPT_SHOOT"]
		var out: Array[String] = ["PROMPT_HELD"]
		if not held.is_present():
			out.append("PROMPT_GLUE")
		if held.toy != "" and not held.is_present():
			out.append("PROMPT_WIND")
		return out
	if paper_point >= 0:
		var out: Array[String] = ["PROMPT_PAPER", "PROMPT_WIND"]
		if wrapping.tape_count() > 0:
			out.append("PROMPT_STAMP")
		return out
	if target is Machine:
		return [(target as Machine).prompt]
	if target is Part:
		var p := target as Part
		if p.toy != "" and not p.is_present() and p.kinds.size() > 1:
			return ["PROMPT_LIFT", "PROMPT_WIND"]
		return ["PROMPT_LIFT"]
	return []


# ---------------------------------------------------------------- looking

func _physics_process(delta: float) -> void:
	_look()
	if held != null:
		_float(delta)
	if wrapping.holding():
		wrapping.pull_to(camera.global_position - camera.global_basis.z * _dist, delta)


func _look() -> void:
	var now: Node3D = null
	paper_point = -1
	if held == null and not wrapping.holding():
		now = _direct_hit()
		if now == null:
			paper_point = wrapping.nearest_point(camera.global_position, -camera.global_basis.z, float(_t.aim_cone) * 2.0, _t.reach)      # paper is big; be generous
			if paper_point < 0:
				now = _near_miss()
	if now != target:
		_light(target, false)
		target = now
		_light(target, true)
	_dot.visible = paper_point >= 0 or wrapping.holding()
	if _dot.visible:
		_dot.global_position = wrapping.point(paper_point) if paper_point >= 0 else wrapping.held_pos


func _direct_hit() -> Node3D:
	var from := camera.global_position
	_ray.from = from
	_ray.to = from - camera.global_basis.z * float(_t.reach)
	var hit := get_world_3d().direct_space_state.intersect_ray(_ray)
	if hit.is_empty():
		return null
	return (hit.collider as Part).root() if hit.collider is Part else hit.collider


func _near_miss() -> Node3D:
	var best: Node3D = null
	var best_angle := deg_to_rad(_t.aim_cone)
	for group: StringName in [&"parts", &"machines"]:
		for n: Node3D in get_tree().get_nodes_in_group(group):
			var to := n.global_position - camera.global_position
			var a := (-camera.global_basis.z).angle_to(to)
			if to.length() < _t.reach and a < best_angle and not (n is Part and (n as Part).root().covered):
				best_angle = a
				best = (n as Part).root() if n is Part else n
	return best


func _light(n: Variant, on: bool) -> void:
	if not is_instance_valid(n):
		return
	var looks: Array[Node] = []
	if n is Part:
		for body: Part in [n] + (n as Part).wheels:
			for v in body.visuals:
				looks.append_array(v.get_children())
	else:
		looks = (n as Node).get_children()
	for m in looks:
		if m is MeshInstance3D:
			m.material_overlay = _outline if on else null


# ---------------------------------------------------------------- floating

## Things you carry rise over the bench and the table by themselves instead of bumping into the side.
func _over_edges(want: Vector3) -> Vector3:
	var clear := float(_t.clear_toy) if held.toy != "" else float(_t.clear_part)
	var elf := camera.get_parent().get_parent() as Elf
	if held.toy != "" and elf != null and elf.velocity.length() > 1.0:      # carried at chest height, clear of every edge
		want.y = maxf(want.y, Room.BENCH.y + clear)
	for top: Array in [[Room.BENCH, Room.BENCH_SIZE], [Room.TABLE, Room.TABLE_SIZE]]:
		var mid: Vector3 = top[0]
		var half: Vector2 = (top[1] as Vector2) / 2.0 + Vector2.ONE * 0.45
		if absf(want.x - mid.x) < half.x and absf(want.z - mid.z) < half.y:
			want.y = maxf(want.y, mid.y + clear)
			var here := held.global_position
			var beside := absf(here.x - mid.x) > half.x - 0.45 or absf(here.z - mid.z) > half.y - 0.45
			if beside and here.y < mid.y + clear - 0.15:       # up first, then across
				want.x = here.x
				want.z = here.z
	return want


## A part on its way to a toy that needs it does not bump into the bench: sockets near the front edge or below the toy's belly would
## otherwise pin it against the side or the underside, and it would never get there. Put back when it lets go, clicks on or moves away.
func _ghost(p: Part) -> void:
	if is_instance_valid(_ghosting) and _ghosting != p:
		_ghosting.collision_mask |= Part.WORLD
	_ghosting = p
	if p != null:
		p.collision_mask &= ~Part.WORLD


## A part goes through the toy that still needs it. Otherwise it sweeps the toy off the bench, or a chimney keeps it out for ever.
func _pass_through(p: Part, home: Part) -> void:
	if is_instance_valid(_home) and _home != home and is_instance_valid(_passing):
		for b: Part in [_home] + _home.wheels:
			if is_instance_valid(b):
				_passing.remove_collision_exception_with(b)
	if home != null and home != _home:
		for b: Part in [home] + home.wheels:
			p.add_collision_exception_with(b)
	_home = home
	_passing = p


func _float(delta: float) -> void:
	if held.is_queued_for_deletion() or held.hinged_to != null:   # eaten, merged, or just clicked onto an axle
		_ghost(null)
		held = null
		return
	assembly.touch(held)
	var want := camera.global_position + camera.global_basis * (Vector3.FORWARD * _dist + carry)
	var near := assembly.nearby_sockets(held)
	var pulled := near["magnet"] as Marker3D
	# the pull only wins while you aim near the socket, so you can always walk off with the part
	var home := near["home"] as Part
	_ghost(held if home != null else null)
	if pulled != null and want.distance_to(pulled.global_position) < float(_data.tuning.assembly.assist_distance):
		want = pulled.global_position
	else:
		want = _over_edges(want)
	_pass_through(held, home)
	var offset := want - held.global_position
	# a quick turn of the head is not a reason to drop things; being stuck behind a table is
	_strain = _strain + delta if offset.length() > float(_t.drop_distance) else 0.0
	if _strain > float(_t.strain_time):
		_strain = 0.0
		_events.tell(&"slipped", held.global_position)
		_events.say("MSG_SLIPPED")
		held = null
		return
	var force := (offset * float(_t.stiffness) - held.linear_velocity * float(_t.damping)) * held.mass / 1.5 - held.get_gravity() * held.mass
	held.apply_central_force(force.limit_length(_t.max_force))
	if not Input.is_action_pressed(&"turn"):
		var wanted := assembly.assist_socket(held, near["assist"] as Marker3D, (camera.global_basis * _rel).orthonormalized(), delta)
		_rel = (camera.global_basis.inverse() * wanted).orthonormalized()
	# steer the spin directly: a torque spring blows up on light parts
	var dq := Quaternion((camera.global_basis * _rel).orthonormalized()) * Quaternion(held.global_basis.orthonormalized()).inverse()
	if dq.w < 0.0:
		dq = -dq
	var err := dq.get_axis() * dq.get_angle() if dq.get_angle() > 0.0001 else Vector3.ZERO
	held.angular_velocity = held.angular_velocity.lerp(err * float(_t.turn_rate), _t.turn_blend)
