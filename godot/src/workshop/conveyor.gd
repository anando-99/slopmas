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
var day := 0                       ## toys unlock through the week
var mine := false                  ## coal only
var turbo := false
var guns_ok := true                ## guns come down the belt on every workshop shift (never in the Coal Mine)
var pool: Array[String] = []       ## when not empty, only these toys come (a daily twist)

var _factory: PartFactory
var _events: Events
var _t: Dictionary
var _rng: RandomNumberGenerator
var _belt: StaticBody3D
var _next := 0.0
var _last: Array[String] = []
var _extra := ""                   ## part a memo asked for
var _until_gun := 0                ## parts left until the next gun
var _first_two: Array[String] = ["train", "jack"]
var _stripes: ShaderMaterial
var _scroll := 0.0
var _guns: Array[String] = []
var _junk: Array[String] = []


func setup(factory: PartFactory, ev: Events, rng: RandomNumberGenerator) -> void:
	_factory = factory
	_events = ev
	_rng = rng
	_t = factory.data.tuning.conveyor
	_guns.clear()
	_junk.clear()
	for id: String in _factory.data.parts:
		var pd: Dictionary = _factory.data.parts[id]
		if pd.get("gun", false):
			_guns.append(id)
		elif pd.get("junk", false):
			_junk.append(id)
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
	var wake := Area3D.new()
	wake.collision_layer = 0
	wake.collision_mask = Part.LAYER
	var ws := CollisionShape3D.new()
	var wb := BoxShape3D.new()
	wb.size = Vector3(LENGTH + 0.5, 1.1, WIDTH + 0.3)
	ws.shape = wb
	wake.add_child(ws)
	wake.position = Vector3(0, TOP + 0.45, 0)
	wake.body_entered.connect(func(body: Node3D) -> void:
		if body is Part:
			(body as Part).set_on_belt(true))
	wake.body_exited.connect(func(body: Node3D) -> void:
		if body is Part:
			(body as Part).set_on_belt(false))
	add_child(wake)


## `on_day` decides which toys are in the mix. A toy's first day starts with that toy.
func start(on_day := 0, coal_mine := false) -> void:
	day = on_day
	mine = coal_mine
	turbo = false
	guns_ok = true
	running = true
	progress = 0.0
	bag.clear()
	_last.clear()
	_extra = ""
	_until_gun = 0
	_first_two = ["jack", "train"]      # fewest parts first
	for id: String in _factory.data.toys:
		if day > 0 and int(_factory.data.toys[id].day) == day:
			_first_two = [id]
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
	return lerpf(_t.speed_start, _t.speed_end, progress) * (float(_t.turbo) if turbo else 1.0)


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
	var at_cap := loose_parts() >= int(_t.cap)
	if at_cap and bag.back() != _extra:
		_next = 0.25
		return
	_next = _t.mine_interval if mine else lerpf(_t.interval_start, _t.interval_end, progress)
	var id: String = bag.pop_back() if at_cap else next_part()
	var p := _factory.make(id, to_global(Vector3(-LENGTH / 2.0 + 0.35, TOP + 0.8, 0)))
	p.rotation = Vector3(0, _rng.randf_range(-0.6, 0.6), 0)
	p.linear_velocity = global_basis.x * speed()
	_events.tell(&"delivered", p.global_position, {"part": p})


func next_part() -> String:
	if not mine and guns_ok:
		var guns := _gun_ids()
		if not guns.is_empty():
			if _until_gun <= 0:
				_until_gun = _roll_gun_gap()
			_until_gun -= 1
			if _until_gun <= 0:
				return guns[_rng.randi_range(0, guns.size() - 1)]
	if bag.is_empty():
		bag = fill_bag()
	return bag.pop_back()


func _gun_ids() -> Array[String]:
	return _guns


func _roll_gun_gap() -> int:
	var t: Dictionary = _factory.data.tuning.get("guns", {})
	var lo := int(t.get("every_min", 10))
	var hi := maxi(lo, int(t.get("every_max", 15)))
	return _rng.randi_range(lo, hi)


func loose_parts() -> int:
	var n := 0
	for p: Part in get_tree().get_nodes_in_group(&"parts"):
		if p.is_loose_part():
			n += 1
	return n


## Everything one toy needs plus a piece of junk, shuffled, base first so there is something to build on.
func fill_bag() -> Array[String]:
	if mine:
		return ["coal", "coal", "coal", "duck" if _rng.randf() < 0.3 else "coal"]
	var toy := _pick_toy()
	var out: Array[String] = []
	var need := _factory.data.recipe(toy)
	for part: String in need:
		for i in int(need[part]):
			out.append(part)
	if not _junk.is_empty():
		out.append(_junk[_rng.randi_range(0, _junk.size() - 1)])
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
	if not pool.is_empty():
		toy = pool[_rng.randi_range(0, pool.size() - 1)]
	elif not _first_two.is_empty():
		toy = _first_two.pop_front()
	else:
		var ids: Array = _factory.data.toys.keys().filter(func(id: String) -> bool: return int(_factory.data.toys[id].day) <= day)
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
