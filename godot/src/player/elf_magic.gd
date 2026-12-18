class_name ElfMagic
extends Node3D
## Look at a thing, it lights up, click and it floats. The only way to touch anything.
## Design: design/gdd/elf-magic-handling.md

## Both read as null once the thing is gone: presents ship and parts get eaten while you look at them.
var held: Part:
	get:
		return held if is_instance_valid(held) else null
var target: Node3D:                ## lit right now: a Part or a Machine
	get:
		return target if is_instance_valid(target) else null
var paper_point := -1              ## or a bit of paper
var camera: Camera3D
var assembly: Assembly
var wrapping: Wrapping
var wind_up: WindUp

var _data: GameData
var _events: Events
var _t: Dictionary
var _rel := Basis()                ## held object's angle relative to the view
var _dist := 1.2
var _outline: ShaderMaterial
var _dot: MeshInstance3D


func setup(data: GameData, ev: Events, cam: Camera3D, asm: Assembly, wrap: Wrapping, wu: WindUp) -> void:
	_data = data
	_events = ev
	_t = data.tuning.magic
	camera = cam
	assembly = asm
	wrapping = wrap
	wind_up = wu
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
			paper_point = wrapping.nearest_point(camera.global_position, -camera.global_basis.z, _t.aim_cone, _t.reach)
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
	var q := PhysicsRayQueryParameters3D.create(from, from - camera.global_basis.z * float(_t.reach), Part.LAYER | Machine.LAYER)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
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

func _float(delta: float) -> void:
	if held.is_queued_for_deletion() or held.hinged_to != null:   # eaten, merged, or just clicked onto an axle
		held = null
		return
	assembly.touch(held)
	var offset := camera.global_position - camera.global_basis.z * _dist - held.global_position
	if offset.length() > _t.drop_distance:
		_events.tell(&"slipped", held.global_position)
		_events.say("MSG_SLIPPED")
		held = null
		return
	var force := (offset * float(_t.stiffness) - held.linear_velocity * float(_t.damping)) * held.mass / 1.5 - held.get_gravity() * held.mass
	held.apply_central_force(force.limit_length(_t.max_force))
	if not Input.is_action_pressed(&"turn"):
		var wanted := assembly.assist(held, (camera.global_basis * _rel).orthonormalized(), delta)
		_rel = (camera.global_basis.inverse() * wanted).orthonormalized()
	# steer the spin directly: a torque spring blows up on light parts
	var dq := Quaternion((camera.global_basis * _rel).orthonormalized()) * Quaternion(held.global_basis.orthonormalized()).inverse()
	if dq.w < 0.0:
		dq = -dq
	var err := dq.get_axis() * dq.get_angle() if dq.get_angle() > 0.0001 else Vector3.ZERO
	held.angular_velocity = held.angular_velocity.lerp(err * float(_t.turn_rate), _t.turn_blend)
