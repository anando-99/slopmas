class_name Conveyor
extends Node3D
## Brings parts, speeds up, feeds the rest to the Grinder. Design: design/gdd/conveyor.md

signal ground(n: int)

const LENGTH := 10.0
const WIDTH := 0.8
const TOP := 0.8

var running := false
var progress := 0.0                ## 0 to 1, set from the shift
var bag: Array[String] = []

var _factory: PartFactory
var _events: Events
var _t: Dictionary
var _rng: RandomNumberGenerator
var _belt: StaticBody3D
var _next := 0.0
var _last: Array[String] = []
var _extra := ""                   ## part a memo asked for
var _first_two: Array[String] = ["train", "jack"]
var _stripes: ShaderMaterial
var _scroll := 0.0


func setup(factory: PartFactory, ev: Events, rng: RandomNumberGenerator) -> void:
	_factory = factory
	_events = ev
	_rng = rng
	_t = factory.data.tuning.conveyor
	_belt = StaticBody3D.new()
	_belt.collision_layer = Part.WORLD
	_belt.physics_material_override = PhysicsMaterial.new()
	_belt.physics_material_override.friction = 1.0
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(LENGTH, TOP, WIDTH)
	cs.shape = b
	cs.position.y = TOP / 2.0
	_belt.add_child(cs)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = b.size
	mi.mesh = bm
	mi.position = cs.position
	var sh := Shader.new()
	sh.code = "shader_type spatial; uniform float scroll = 0.0; varying vec3 p; void vertex() { p = VERTEX; } void fragment() { float s = step(0.5, fract((p.x - scroll) * 2.0)); ALBEDO = p.y > 0.39 ? mix(vec3(0.16), vec3(0.24), s) : vec3(0.55, 0.53, 0.48); ROUGHNESS = 0.9; }"
	_stripes = ShaderMaterial.new()
	_stripes.shader = sh
	mi.material_override = _stripes
	_belt.add_child(mi)
	add_child(_belt)
	var mouth := Area3D.new()
	mouth.collision_layer = 0
	mouth.collision_mask = Part.LAYER
	var ms := CollisionShape3D.new()
	var mb := BoxShape3D.new()
	mb.size = Vector3(0.5, 1.2, WIDTH)
	ms.shape = mb
	mouth.add_child(ms)
	mouth.position = Vector3(LENGTH / 2.0 + 0.3, TOP + 0.2, 0)
	mouth.body_entered.connect(_eat)
	add_child(mouth)


func start() -> void:
	running = true
	progress = 0.0
	bag.clear()
	_last.clear()
	_extra = ""
	_first_two = ["train", "jack"]
	_next = 0.5


func stop() -> void:
	running = false
	_belt.constant_linear_velocity = Vector3.ZERO


## A memo wants this part: one now, and one in every later bag.
func request(part_id: String) -> void:
	_extra = part_id
	_next = 0.0
	bag.push_back(part_id)         # the back is taken first


func speed() -> float:
	return lerpf(_t.speed_start, _t.speed_end, progress)


func _physics_process(delta: float) -> void:
	if not running:
		return
	_belt.constant_linear_velocity = global_basis.x * speed()
	_scroll += speed() * delta
	_stripes.set_shader_parameter(&"scroll", _scroll)
	_next -= delta
	if _next > 0.0:
		return
	if bag.is_empty():
		bag = fill_bag()
	if loose_parts() >= int(_t.cap) and bag.back() != _extra:
		return
	_next = lerpf(_t.interval_start, _t.interval_end, progress)
	var p := _factory.make(bag.pop_back(), to_global(Vector3(-LENGTH / 2.0 + 0.35, TOP + 0.8, 0)))
	p.rotation = Vector3(0, _rng.randf_range(-0.6, 0.6), 0)
	p.linear_velocity = global_basis.x * speed()
	_events.tell(&"delivered", p.global_position, {"part": p})


func loose_parts() -> int:
	var n := 0
	for p: Part in get_tree().get_nodes_in_group(&"parts"):
		if p.is_loose_part():
			n += 1
	return n


## Everything one toy needs plus a piece of junk, shuffled, base first so there is something to build on.
func fill_bag() -> Array[String]:
	var toy := _pick_toy()
	var out: Array[String] = []
	var need := _factory.data.recipe(toy)
	for part: String in need:
		for i in int(need[part]):
			out.append(part)
	out.append("duck" if _rng.randf() < 0.5 else "fish")
	if _extra != "":
		out.append(_extra)
	for i in range(out.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var tmp := out[i]
		out[i] = out[j]
		out[j] = tmp
	var base: String = _factory.data.toys[toy].base
	out.erase(base)
	out.push_back(base)
	return out


func _pick_toy() -> String:
	var toy: String
	if not _first_two.is_empty():
		toy = _first_two.pop_front()
	else:
		var ids: Array = _factory.data.toys.keys()
		toy = ids[_rng.randi_range(0, ids.size() - 1)]
		if _last.size() >= 2 and _last[-1] == toy and _last[-2] == toy:
			ids.erase(toy)
			toy = ids[_rng.randi_range(0, ids.size() - 1)]
	_last.append(toy)
	return toy


func _eat(body: Node3D) -> void:
	if body is Part:
		var p := (body as Part).root()
		if p.is_queued_for_deletion():
			return
		var n := 0
		for k: String in p.kinds:
			n += int(p.kinds[k])
		_events.tell(&"ground", p.global_position, {"parts": n})
		ground.emit(n)
		p.discard()
