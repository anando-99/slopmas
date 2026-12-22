class_name MoonStage
extends Node3D
## The Moon, small and real: low gravity, craters, Moon Branch with its take-a-number machine, other presents who used to work
## here, three stamps to find, and a catapult that the one goose on duty keeps moving. Walk it as the elf.

signal stamp_got(n: int)
signal departing                    ## the player is in the bucket
signal said(line_key: String)       ## for the trip: something Gretchen should know

const CRATERS := [[-22.0, -6.0, 9.0, 3.6], [-30.0, 24.0, 7.0, 2.4], [28.0, 22.0, 6.0, 1.8], [-10.0, 30.0, 5.0, 1.5], [30.0, -26.0, 7.0, 2.0], [-32.0, -22.0, 5.0, 1.4]]
const FLATS := [[0.0, -10.0, 6.0], [16.0, -12.0, 6.0], [24.0, 4.0, 6.0], [12.0, 20.0, 6.0], [-8.0, 8.0, 8.0], [0.0, -22.0, 9.0]]
const PADS := [Vector2(24, 4), Vector2(12, 20), Vector2(-8, 8), Vector2(2, -6)]    ## where the catapult stands, in turn
const FIRST := [["BRENDA", "A"], ["DEREK", "B"], ["KAREN", "C"], ["TODD", "D"], ["ANGELA", "E"], ["LUIS", "F"]]

var env: Environment
var stamps := 0
var ticket := 0
var boarded := false
var spawn := Vector3.ZERO           ## in this node's space
var _main: Main
var _t: Dictionary
var _sun: DirectionalLight3D
var _fill: DirectionalLight3D
var _office: Node3D
var _machine: Node3D
var _display: Label3D
var _catapult: Node3D
var _arm: Node3D
var _seat_at: Node3D
var _goose: Node3D
var _goose_head: Node3D
var _goose_wings: Array[Node3D] = []
var _cloth: Node3D
var _colliders: Array[StaticBody3D] = []
var _folk: Array[Dictionary] = []
var _stamps: Array[Dictionary] = []
var _pad := 0
var _moves_left := 3
var _goose_warn := -1.0
var _goose_busy := 0.0
var _goose_rest := false
var _wait := -1.0                   ## seconds until the machine serves you
var _serving := 67
var _flicker := 0.0
var _time := 0.0
var _bubble: Label3D
var _bubble_left := 0.0
var _talk_gap := 2.0
var _voices: Array[AudioStreamPlayer3D] = []
var _babble: Array[Dictionary] = []
var _hint_gap := 0.0
var _flag: Node3D
var _gretchen: Gretchen
var _last_hop := 0.0
var _shoved_at := -9.0
var _ticket: Node3D
var _ticket_pos := Vector3.ZERO


static func ground_y(x: float, z: float) -> float:
	var h := 0.25 * sin(x * 0.27) * cos(z * 0.21) + 0.12 * sin(x * 0.7 + z * 0.5) + 0.1 * cos(z * 0.9 - x * 0.3)
	for c: Array in CRATERS:
		var q := Vector2(x - c[0], z - c[1]).length() / float(c[2])
		if q < 1.0:
			h -= float(c[3]) * pow(1.0 - q * q, 1.2)
		elif q < 1.35:
			h += 0.35 * float(c[3]) * 0.4 * sin((q - 1.0) / 0.35 * PI)
	for f: Array in FLATS:
		var q := Vector2(x - f[0], z - f[1]).length() / float(f[2])
		if q < 1.0:
			h *= q * q
	var r := Vector2(x, z).length()
	if r > 34.0:
		h += pow((r - 34.0) / 11.0, 2.0) * 3.2
	return h


func at(x: float, z: float, lift := 0.0) -> Vector3:
	return Vector3(x, ground_y(x, z) + lift, z)


func build(main: Main) -> void:
	_main = main
	_t = main.data.tuning.moon
	var ground := MoonKit.model("moon_ground")
	add_child(ground)
	MoonKit.solid(ground)
	_collect_colliders(ground)
	# a fence nobody can see, so the Moon has an edge
	var wall := StaticBody3D.new()
	wall.collision_layer = Part.WORLD
	for i in 28:
		var cs := CollisionShape3D.new()
		var s := BoxShape3D.new()
		s.size = Vector3(6.2, 40.0, 1.0)
		cs.shape = s
		var a := TAU * i / 28.0
		cs.position = Vector3(cos(a) * 40.0, 10.0, sin(a) * 40.0)
		cs.rotation.y = -a + PI / 2.0
		wall.add_child(cs)
	add_child(wall)
	_colliders.append(wall)
	_office = MoonKit.model("office")
	_office.position = Vector3(0, -0.28, -22)
	add_child(_office)
	MoonKit.solid(_office, "building")
	_collect_colliders(_office)
	for n: String in ["glow_screen", "screen_frame"]:
		MoonKit.part(_office, n).visible = false
	_gretchen = Gretchen.new()
	_gretchen.position = Vector3(2.4, 1.85, -24.75)
	_gretchen.scale = Vector3.ONE * 1.05
	add_child(_gretchen)
	var sign := MoonKit.text3d(_office, tr("MOON_SIGN_BRANCH"), Vector3(0, 3.1, 3.1), 120, Color.WHITE, 0.0085)
	sign.width = 1100
	var desk := MoonKit.model("desk")
	desk.position = at(0, -20.9)
	add_child(desk)
	MoonKit.solid(desk, "desk")
	_collect_colliders(desk)
	MoonKit.text3d(desk, tr("MOON_NAMEPLATE"), Vector3(-0.1, 0.93, 0.4), 40, Ui.INK, 0.0028).outline_size = 0
	_machine = MoonKit.model("ticket_machine")
	_machine.position = at(-3.0, -13.2)
	add_child(_machine)
	_ticket = MoonKit.part(_machine, "ticket")
	if _ticket != null:
		_ticket_pos = _ticket.position
	MoonKit.part(_machine, "glow_screen").visible = true
	_display = MoonKit.text3d(_machine, "67", Vector3(0, 1.35, 0.27), 160, Color("2a0000"), 0.0017, true)
	_display.outline_size = 0
	MoonKit.text3d(_machine, tr("MOON_TAKE_NUMBER"), Vector3(0, 1.12, 0.27), 60, Color.WHITE, 0.0019).outline_size = 0
	MoonKit.text3d(_machine, tr("MOON_NOW_SERVING"), Vector3(0, 1.5, 0.27), 36, Color.WHITE, 0.0013).outline_size = 0
	_flag = MoonKit.model("flag")
	_flag.position = at(16, -12)
	add_child(_flag)
	_cloth = MoonKit.part(_flag, "cloth")
	MoonKit.text3d(_cloth, tr("MOON_FLAG"), Vector3(0.9, 3.45, 0.05), 40, Color.WHITE, 0.0035)
	_catapult = MoonKit.model("catapult")
	add_child(_catapult)
	_arm = MoonKit.part(_catapult, "arm")
	_seat_at = MoonKit.part(_catapult, "seat_at")
	_arm.rotation.x = deg_to_rad(float(_t.arm_rest))
	MoonKit.text3d(_catapult, tr("MOON_SIGN_CATAPULT"), Vector3(0, 0.95, 2.95), 54, Ui.INK, 0.0042).outline_size = 0
	_place_catapult(0)
	_goose = MoonKit.model("goose")
	_goose.scale = Vector3.ONE * 1.25
	add_child(_goose)
	_goose.position = _catapult_spot(0) + Vector3(2.6, 0, 1.5)
	_goose_head = MoonKit.part(_goose, "head")
	_goose_wings = [MoonKit.part(_goose, "wing_l"), MoonKit.part(_goose, "wing_r")]
	# presents who used to have jobs
	var spots := [Vector3(-3.4, 0.0, -23.5), Vector3(-2.0, 0.0, -23.5), Vector3(-5.6, 0.0, -19.4), Vector3(13.0, 0.0, -9.5), at(-22, -6, 0.0), Vector3(21.0, 0.0, 9.0)]
	var paper := [Color("3d8bff"), Color("f2c21a"), Color("ff7ad1"), Color("9a5be0"), Color("2a8b57"), Color("ff8a3d")]
	for i in spots.size():
		var g := MoonKit.model("giftie", {"paper": paper[i]})
		var p: Vector3 = spots[i]
		p.y = maxf(p.y, ground_y(p.x, p.z))
		if i < 2:
			p.y = 0.45
		g.position = p
		g.rotation.y = 0.0 if i < 3 else randf() * TAU
		add_child(g)
		var tag := MoonKit.text3d(g, tr("MOON_NPC_%s_NAME" % FIRST[i][1]), Vector3(0, 1.55, 0), 34, Color("fff6d8"), 0.0028)
		tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_folk.append({"node": g, "id": FIRST[i][1], "at": p, "phase": i * 1.7, "gap": 0.0, "sit": i < 2})
	var clerk := MoonKit.model("giftie", {"paper": Color("2a8b57")})
	clerk.position = Vector3(0, 0.0, -23.3)
	add_child(clerk)
	var ct := MoonKit.text3d(clerk, tr("MOON_NPC_CLERK_NAME"), Vector3(0, 1.55, 0), 34, Color("fff6d8"), 0.0028)
	ct.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_folk.append({"node": clerk, "id": "CLERK", "at": clerk.position, "phase": 0.0, "gap": 0.0, "sit": true})
	# the stamps: one is handed out by the machine, two are out there
	_add_stamp(Vector3(16, ground_y(16, -12) + 4.95, -12), "flag")
	_add_stamp(at(-22, -6, 0.6), "crater")
	# the Earth, hanging in the sky, worried
	var earth := MoonKit.model("earth")
	earth.position = Vector3(-260, 260, -330)
	earth.scale = Vector3.ONE * 70.0
	earth.rotation_degrees = Vector3(-70, 200, 0)
	add_child(earth)
	_sun = DirectionalLight3D.new()
	_sun.light_energy = 1.0
	_sun.light_color = Color("fff4e6")
	_sun.rotation_degrees = Vector3(-34, 20, 0)
	_sun.shadow_enabled = true
	_sun.directional_shadow_max_distance = 70.0
	add_child(_sun)
	_fill = DirectionalLight3D.new()
	_fill.light_energy = 0.35
	_fill.light_color = Color("7b8cff")
	_fill.rotation_degrees = Vector3(40, 40, 0)
	add_child(_fill)
	_make_env()
	for i in 5:
		var v := AudioStreamPlayer3D.new()
		v.unit_size = 5.0
		v.bus = &"Toys"
		add_child(v)
		_voices.append(v)
	_bubble = MoonKit.text3d(self, "", Vector3.ZERO, 46, Color.WHITE, 0.0045)
	_bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_bubble.no_depth_test = true
	_bubble.width = 520
	_bubble.visible = false
	spawn = at(0, 10, 0.05)


func _make_env() -> void:
	var sky := Sky.new()
	var m := Toon.shader("""shader_type sky;
float hash(vec3 p) { return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453); }
void sky() {
	vec3 d = normalize(EYEDIR);
	vec3 c = vec3(0.0, 0.0, 0.012);
	float stars = 0.0;
	for (int k = 0; k < 2; k++) {
		float scale = k == 0 ? 140.0 : 60.0;
		vec3 g = d * scale;
		vec3 id = floor(g);
		float r = hash(id + float(k) * 7.0);
		vec3 off = vec3(hash(id + 1.0), hash(id + 2.0), hash(id + 3.0));
		float on = step(k == 0 ? 0.96 : 0.985, r);
		stars += on * smoothstep(k == 0 ? 0.12 : 0.22, 0.0, length(fract(g) - off)) * (0.6 + 0.4 * sin(TIME * (0.3 + r) + r * 50.0));
	}
	COLOR = c + vec3(stars);
}""")
	sky.sky_material = m as Material
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("5560a8")
	env.ambient_light_energy = 0.3
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 1.6
	env.glow_enabled = true
	env.glow_intensity = 0.6
	env.glow_hdr_threshold = 1.0
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.15


func _add_stamp(pos: Vector3, id: String) -> void:
	var node := Node3D.new()
	node.position = pos
	add_child(node)
	var m := MoonKit.model("stamp")
	m.scale = Vector3.ONE * 1.5
	node.add_child(m)
	var beam := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.25
	c.bottom_radius = 0.45
	c.height = 14.0
	c.radial_segments = 10
	beam.mesh = c
	beam.material_override = Toon.shader("""shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never;
void fragment() { ALBEDO = vec3(1.0, 0.25, 0.2); ALPHA = (1.0 - UV.y) * 0.35; }""")
	beam.position.y = 7.0
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(beam)
	var l := OmniLight3D.new()
	l.light_color = Color("ff5040")
	l.omni_range = 5.0
	l.light_energy = 1.2
	node.add_child(l)
	_stamps.append({"node": node, "id": id, "got": false, "y": pos.y})


func _catapult_spot(i: int) -> Vector3:
	var p: Vector2 = PADS[i]
	return at(p.x, p.y, 0.0)


func _place_catapult(i: int) -> void:
	_pad = i
	_catapult.position = _catapult_spot(i)
	_catapult.rotation.y = atan2(-0.6, -0.8)


func _collect_colliders(root: Node) -> void:
	for b in root.find_children("*", "StaticBody3D", true, false):
		_colliders.append(b as StaticBody3D)


func set_colliders_active(on: bool) -> void:
	var layer := Part.WORLD if on else 0
	for b in _colliders:
		if is_instance_valid(b):
			b.collision_layer = layer


func seat_position() -> Vector3:
	return _seat_at.global_position if _seat_at != null else _catapult.global_position


# ---------------------------------------------------------------- the visit

## Everything back to the start, for a fresh visit.
func reset() -> void:
	stamps = 0
	ticket = 0
	boarded = false
	_wait = -1.0
	_serving = int(_t.now_serving)
	_moves_left = int(_t.catapult_moves)
	_goose_rest = false
	_goose_warn = -1.0
	_goose_busy = 0.0
	_place_catapult(0)
	_arm.rotation.x = deg_to_rad(float(_t.arm_rest))
	_goose.position = _catapult_spot(0) + Vector3(2.6, 0, 1.5)
	for s in _stamps:
		s.got = false
		s.node.visible = true
	_display.text = str(_serving)
	_bubble.visible = false
	_bubble_left = 0.0
	_talk_gap = 2.0
	_time = 0.0
	_shoved_at = -9.0
	_babble.clear()
	for v in _voices:
		v.stop()
	if _ticket != null:
		_ticket.position = _ticket_pos
		_ticket.scale = Vector3.ONE


func visible_hint() -> String:
	if stamps >= int(_t.stamps):
		return tr("MOON_GOAL_CATAPULT")
	return tr("MOON_GOAL_STAMPS")


## Per-frame play. `elf` is the player on this stage.
func tick(delta: float, elf: Elf) -> void:
	_time += delta
	var me := elf.global_position
	_folk_tick(delta, me)
	_babble_tick(delta)
	_stamps_tick(me, elf)
	_machine_tick(delta, me)
	_goose_tick(delta, me, elf)
	if _cloth != null:
		_cloth.rotation.y = sin(_time * 1.3) * 0.12
	_bubble_left -= delta
	_bubble.visible = _bubble_left > 0.0
	_talk_gap -= delta
	if elf.global_position.y < global_position.y - 14.0:
		elf.global_position = to_global(spawn)
		elf.velocity = Vector3.ZERO
	if _talk_gap <= 0.0 and _bubble_left <= 0.0:
		_chatter(me)
	if not boarded and stamps >= int(_t.stamps):
		var seat := seat_position()
		if Vector2(me.x - seat.x, me.z - seat.z).length() < float(_t.board_radius) and me.y - seat.y < 2.2 and not _goose_rest_blocks():
			boarded = true
			departing.emit()


func _goose_rest_blocks() -> bool:
	return _goose_warn >= 0.0 or _goose_busy > 0.0      # not while it is sliding away either


func _folk_tick(delta: float, me: Vector3) -> void:
	for f in _folk:
		var n: Node3D = f.node
		var hop := 0.0
		if not f.sit:
			var u := fposmod(_time * 0.35 + float(f.phase), 1.0) / 0.6
			hop = 4.0 * u * (1.0 - u) * 0.7 if u < 1.0 else 0.0
		n.position.y = float(f.at.y) + hop
		if f.id != "CLERK" or ticket == 0:
			n.rotation.y = lerp_angle(n.rotation.y, atan2(me.x - n.global_position.x, me.z - n.global_position.z), 1.0 - exp(-4.0 * delta))
		MoonKit.look_eyes(n, me + Vector3(0, 1.2, 0), 0.035)


func _stamps_tick(me: Vector3, elf: Elf) -> void:
	for s in _stamps:
		if s.got:
			continue
		var n: Node3D = s.node
		n.position.y = float(s.y) + sin(_time * 2.2 + n.position.x) * 0.18
		n.rotation.y += 0.02
		if (n.global_position - (me + Vector3(0, 0.9, 0))).length() < float(_t.pickup):
			_take(s, elf)


func _take(s: Dictionary, elf: Elf) -> void:
	s.got = true
	var n: Node3D = s.node
	stamps += 1
	_main.comedy.burst(n.global_position, 30, [Color("ff3b4a"), Color("ffd91a"), Color.WHITE], 3.0)
	_main.sound.ui("cash")
	stamp_got.emit(stamps)
	said.emit("stamp_%d" % stamps)
	var tw := n.create_tween()
	tw.tween_property(n, "scale", Vector3.ONE * 0.01, 0.2)
	tw.tween_callback(n.hide)
	tw.tween_callback(func() -> void: n.scale = Vector3.ONE)


## The machine: stand at it, get 68, watch it say 67, get your stamp.
func _machine_tick(delta: float, me: Vector3) -> void:
	_flicker -= delta
	var near := Vector2(me.x - _machine.global_position.x, me.z - _machine.global_position.z).length() < float(_t.machine_radius)
	if ticket == 0 and near:
		ticket = int(_t.your_number)
		_wait = float(_t.ticket_wait)
		_main.sound.ui("click")
		said.emit("ticket")
		if _ticket != null:
			var tw := _ticket.create_tween()
			tw.tween_property(_ticket, "position:z", _ticket.position.z + 0.5, 0.25)
			tw.tween_property(_ticket, "scale", Vector3.ZERO, 0.3)
	if _wait >= 0.0:
		_wait -= delta
		_display.text = "67"
		var third := float(_t.ticket_wait) / 3.0
		if _wait < third and _wait > third - 0.5:
			_display.text = "68"                 # it almost says so
		if _wait <= 0.0:
			_wait = -1.0
			_serve()


func _serve() -> void:
	_display.text = "68"
	stamps += 1
	_main.comedy.burst(to_global(Vector3(0, 1.4, -20.9)), 30, [Color("ff3b4a"), Color("ffd91a"), Color.WHITE], 3.0)
	_main.sound.ui("stamp")
	stamp_got.emit(stamps)
	said.emit("served")


func _goose_tick(delta: float, me: Vector3, elf: Elf) -> void:
	var cat := _catapult.global_position
	_goose_busy = maxf(0.0, _goose_busy - delta)
	var goal := me
	var near_cat := Vector2(me.x - cat.x, me.z - cat.z).length()
	if _goose_busy <= 0.0:
		var home := cat + _catapult.basis * Vector3(2.4, 0, 1.8)
		_goose.global_position = _goose.global_position.lerp(Vector3(home.x, to_global(Vector3(0, ground_y(home.x - global_position.x, home.z - global_position.z), 0)).y, home.z), 1.0 - exp(-2.0 * delta))
		_goose.rotation.y = lerp_angle(_goose.rotation.y, atan2(goal.x - _goose.global_position.x, goal.z - _goose.global_position.z) + PI, 1.0 - exp(-5.0 * delta))
	# the wing flap and head bob of a goose with a clipboard attitude
	if _goose_head != null:
		_goose_head.rotation.x = sin(_time * 3.0) * 0.08 + (0.5 * sin(_time * 40.0) if _goose_warn >= 0.0 else 0.0)
	var flap := 0.15 + (0.9 if _goose_warn >= 0.0 else 0.0) + sin(_time * 4.0) * 0.05
	for i in _goose_wings.size():
		var wing := _goose_wings[i]
		if wing != null:
			wing.rotation.z = (1.0 if i == 1 else -1.0) * flap
	if _goose_rest or boarded:
		return
	if _goose_warn >= 0.0:
		_goose_warn -= delta
		if _goose_warn < 0.0:
			_goose_push()
		return
	if near_cat < float(_t.goose_alarm) and _goose_busy <= 0.0 and stamps >= int(_t.stamps):
		if _moves_left > 0:
			_goose_warn = float(_t.goose_warn)
			_main.sound.ui("honk")
			said.emit("goose_warn")
			_say_at(_goose, _main._line("MOON_GOOSE"), 1.6, 0.7)
		else:
			_goose_rest = true
			said.emit("goose_rest")
			_say_at(_goose, _main._line("MOON_GOOSE_TIRED"), 2.4, 0.7)
	elif near_cat < float(_t.goose_alarm) and stamps < int(_t.stamps) and _time - _shoved_at > 4.0:
		_shoved_at = _time
		_main.sound.ui("honk")
		_say_at(_goose, _main._line("MOON_GOOSE_NO"), 2.2, 0.7)


func _goose_push() -> void:
	_moves_left -= 1
	_goose_busy = float(_t.catapult_slide) + 0.4
	var next := mini(_pad + 1, PADS.size() - 1)
	var to := _catapult_spot(next)
	var from := _catapult.position
	_main.sound.ui("honk")
	var tw := create_tween()
	tw.tween_method(func(k: float) -> void:
		_catapult.position = from.lerp(to, k) + Vector3(0, sin(k * PI) * 1.2, 0), 0.0, 1.0, float(_t.catapult_slide)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(func() -> void:
		_place_catapult(next)
		_main.comedy.burst(_catapult.global_position + Vector3(0, 0.3, 0), 30, [Color("cfc9e0"), Color("8a85a0")], 2.0))
	var walk := create_tween()
	walk.tween_property(_goose, "position", to + Vector3(2.6, 0, 1.5), float(_t.catapult_slide)).set_trans(Tween.TRANS_QUAD)
	said.emit("goose_moved")
	_say_at(_goose, _main._line("MOON_GOOSE_MOVED"), 2.2, 0.7)


## Flings the catapult arm (a nice noise and a nicer swing). Await its tween.
func fire() -> Tween:
	var tw := create_tween()
	tw.tween_property(_arm, "rotation:x", deg_to_rad(-float(_t.arm_fire)), 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	return tw


# ---------------------------------------------------------------- talk

func _chatter(me: Vector3) -> void:
	var best: Dictionary = {}
	var d := float(_t.talk_range)
	for f in _folk:
		var dist := (f.node as Node3D).global_position.distance_to(me)
		if dist < d:
			d = dist
			best = f
	if best.is_empty():
		_talk_gap = 1.0
		return
	_talk_gap = randf_range(float(_t.talk_gap) * 0.8, float(_t.talk_gap) * 1.3)
	var pool := "MOON_NPC_%s" % best.id
	var line := ""
	if best.id == "CLERK" and ticket > 0 and _wait >= 0.0:
		line = _main._line("MOON_CLERK_CALL")
	else:
		line = _main._line(pool)
	_say_at(best.node, line, 3.2, 1.1 + 0.15 * float(String(best.id).hash() % 5) / 5.0)


## A speech bubble over `who` and its gibberish voice.
func _say_at(who: Node3D, text: String, seconds: float, pitch: float) -> void:
	_bubble.text = text
	_bubble.global_position = who.global_position + Vector3(0, 2.7 if who == _goose else 2.2, 0)
	_bubble_left = seconds
	_bubble.visible = true
	var n := clampi(text.length() / 3, 3, 24)
	for v in _voices:
		if not v.playing:
			_babble.append({"voice": v, "left": n, "next": 0.0, "pitch": pitch, "at": who})
			break


func _babble_tick(delta: float) -> void:
	for i in range(_babble.size() - 1, -1, -1):
		var b: Dictionary = _babble[i]
		b.next = float(b.next) - delta
		if float(b.next) <= 0.0:
			b.left = int(b.left) - 1
			var v := b.voice as AudioStreamPlayer3D
			var s := MoonKit.wav("gib_%d" % randi_range(0, 7))
			if s != null and is_instance_valid(b.at):
				v.stream = s
				v.pitch_scale = float(b.pitch) * randf_range(0.93, 1.08)
				v.global_position = (b.at as Node3D).global_position
				v.play()
			b.next = 0.11
			if int(b.left) <= 0:
				_babble.remove_at(i)
