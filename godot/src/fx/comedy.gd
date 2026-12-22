class_name Comedy
extends Node3D
## Every action gets a silly visible reaction. Listens to Events and changes nothing in the game. Design: comedy-effects.md

static var _box_mesh: BoxMesh
static var _particle_mat: StandardMaterial3D
static var _ramps := {}

var elf: Elf
var gretchen: Gretchen
var room: Room
var _t: Dictionary
var _data: GameData
var _pool: Array[CPUParticles3D] = []
var _pool_idx := 0


func setup(data: GameData, ev: Events, e: Elf, g: Gretchen, r: Room) -> void:
	_data = data
	_t = data.tuning.fx
	elf = e
	gretchen = g
	room = r
	if _box_mesh == null:
		_box_mesh = BoxMesh.new()
		_box_mesh.size = Vector3(0.05, 0.05, 0.012)
		_particle_mat = StandardMaterial3D.new()
		_particle_mat.vertex_color_use_as_albedo = true
		_particle_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_box_mesh.material = _particle_mat
	var cap := maxi(1, int(_t.max_effects))
	for i in cap:
		var c := CPUParticles3D.new()
		c.mesh = _box_mesh
		c.one_shot = true
		c.explosiveness = 1.0
		c.lifetime = 1.4
		c.direction = Vector3.UP
		c.spread = 75.0
		c.angular_velocity_min = -500.0
		c.angular_velocity_max = 500.0
		c.gravity = Vector3(0, -5.0, 0)
		c.scale_amount_min = 0.6
		c.scale_amount_max = 1.5
		c.emitting = false
		add_child(c)
		_pool.append(c)
	ev.happened.connect(_on_event)


func _on_event(what: StringName, where: Vector3, info: Dictionary) -> void:
	var p: Part = info.get("part")
	match what:
		&"lifted":
			squash(p, -0.6)
		&"let_go", &"threw", &"delivered":
			squash(p, 0.5)
		&"clicked":
			squash(p, 1.0)
			burst(where, 10, [Color.WHITE, Color("ffe14d")], 1.2)
		&"glued":
			squash(p, 1.3)
			burst(where, 14, [Color("f5f5dc"), Color("d9e8a0")], 1.0)
		&"landed":
			if info.speed > 2.0 and is_instance_valid(p):
				squash(p, clampf(info.speed / 6.0, 0.3, 1.2))
		&"wound":
			wobble(p)
		&"alive":
			_open_eyes(p)
		&"asleep":
			_close_eyes(p)
		&"fizzled":
			squash(p, 1.4)
			burst(where, 8, [Color("8a8f5a")], 0.6)
		&"popped":
			squash(p, -1.6)
			burst(where + Vector3.UP * 0.5, 30, _party(), 3.0)
			elf.shake()
		&"hopped":
			squash(p, 0.9)
		&"taped", &"paper":
			burst(where, 6, [Color.WHITE, Color("d0202a")], 0.8)
		&"stamped":
			squash(p, 1.4)
			elf.shake()
		&"accepted":
			burst(where, 110 if info.get("book", false) else 50, _party(), 5.0)
			gretchen.cool()
		&"rejected":
			burst(where, 26, [Color("77736b"), Color("9a958a")], 1.0)
			elf.throw_arms_up()
			gretchen.glare()
			elf.shake()
		&"bonked":
			burst(where + Vector3.UP, 18, [Color("ffe14d"), Color.WHITE], 2.5)
		&"kevin_slipped", &"bananaslip":
			burst(where + Vector3.UP * 0.3, 14, [Color("ffe135"), Color.WHITE], 2.0)
			if what == &"bananaslip":
				elf.shake()
		&"stolen", &"heist":
			burst(where + Vector3.UP, 8, [Color("3fae49"), Color("f2c21a")], 1.4)
		&"bitten":
			elf.throw_arms_up()
			elf.shake()
			burst(where + Vector3.UP * 0.4, 16, [Color.WHITE], 1.8)
		&"danced":
			squash(p, 1.1)
			burst(where + Vector3.UP * 0.6, 3, _party(), 1.6)
		&"honked":
			squash(p, 0.7)
		&"launched":
			squash(p, -1.2)
			burst(where, 24, [Color("ff8a1a"), Color("ffd91a"), Color.WHITE], 2.5)
			elf.shake()
		&"smoke":
			burst(where, 4, [Color("d8d8de"), Color("ff8a1a")], 0.8)
		&"pressed":
			burst(where + Vector3.UP * 0.2, 60, [Color("ff1f2e"), Color("ff8a1a"), Color("ffd91a")], 4.0)
			elf.shake()
		&"ground":
			burst(where + Vector3.UP * 0.6, 16, [Color("55585c"), Color("8a8d91")], 1.6)
			room.chew()
		&"memo":
			elf.shake()


static func _party() -> Array:
	return [Color("ff3b4a"), Color("33cc66"), Color("ffd91a"), Color("3d8bff"), Color("ff7ad1")]


## Squash (positive) or stretch (negative) everything visible on a toy, then spring back.
func squash(p: Part, strength: float) -> void:
	if not is_instance_valid(p) or p.covered:
		return
	var a: float = clampf(_t.squash * strength, -0.5, 0.5)
	for v in p.visuals:
		if not is_instance_valid(v):
			continue
		if v.has_meta(&"tween") and v.get_meta(&"tween").is_valid():
			v.get_meta(&"tween").kill()
		# the rest size is always 1: effects never leave a toy a different size
		v.scale = Vector3(1.0 + a * 0.6, 1.0 - a, 1.0 + a * 0.6)
		var tw := v.create_tween()
		tw.tween_property(v, "scale", Vector3.ONE, float(_t.squash_time) * 1.6).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		v.set_meta(&"tween", tw)


func wobble(p: Part) -> void:
	if not is_instance_valid(p) or p.covered:
		return
	var ws: WeakRef = weakref(self)
	var wp: WeakRef = weakref(p)
	for i in 4:
		var strength := 0.5 if i % 2 == 0 else -0.5
		get_tree().create_timer(i * 0.12).timeout.connect(func() -> void:
			var self_ref := ws.get_ref() as Comedy
			var part_ref := wp.get_ref() as Part
			if self_ref != null and part_ref != null:
				self_ref.squash(part_ref, strength))


func _open_eyes(p: Part) -> void:
	_close_eyes(p)
	var e: Dictionary = _data.toys[p.toy].eyes
	var pair := Node3D.new()
	pair.name = "Eyes"
	p.add_child(pair)
	pair.position = GameData.vec(e.pos)
	pair.rotation.y = deg_to_rad(e.yaw)
	for side: float in [-0.5, 0.5]:
		var eye := GooglyEye.new()
		eye.position.x = side * float(e.gap)
		pair.add_child(eye)


func _close_eyes(p: Part) -> void:
	if is_instance_valid(p) and p.has_node(^"Eyes"):
		var eyes := p.get_node(^"Eyes")
		eyes.name = "OldEyes"
		eyes.queue_free()


static func _ramp(colors: Array) -> Gradient:
	var key := ""
	for col: Color in colors:
		key += "%x_" % col.to_rgba32()
	if _ramps.has(key):
		return _ramps[key] as Gradient
	var g := Gradient.new()
	g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	var offsets := PackedFloat32Array()
	var cols := PackedColorArray()
	var n := colors.size()
	offsets.resize(n)
	cols.resize(n)
	for i in n:
		offsets[i] = float(i) / float(n)
		cols[i] = colors[i] as Color
	g.offsets = offsets
	g.colors = cols
	_ramps[key] = g
	return g


## A one-shot burst of coloured bits.
func burst(where: Vector3, count: int, colors: Array, speed: float) -> void:
	if _pool.is_empty():
		return
	var c := _pool[_pool_idx]
	_pool_idx = (_pool_idx + 1) % _pool.size()
	c.emitting = false
	c.color_initial_ramp = _ramp(colors)
	c.amount = count
	c.initial_velocity_min = speed * 0.4
	c.initial_velocity_max = speed
	c.global_position = where
	c.restart()
	c.emitting = true
