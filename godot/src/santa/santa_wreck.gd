class_name SantaWreck
extends Node3D
## The building when Santa comes through it. The front wall and the corner of the ceiling are swapped, at the start, for frozen
## chunks that look exactly like them; when he hits, the ones in his way are let go and everything on that wall (posters, windows,
## string lights, the portrait) comes off with them. Pieces sleep, shrink and vanish after a while, and there are never more than
## `cap` loose at once. `restore()` puts the real room back. Design: design/gdd/big-santa.md

const DEBRIS := 128                ## collision layer of loose pieces: they hit the world, toys and each other, never the player
const WALL_Z := 4.6                ## inner face of the front wall
const WALL_AT := Vector3(0.0, 1.7, 4.7)
const CEILING_AT := Vector3(0.0, 3.42, 0.0)
const HOLE := Vector3(2.2, 1.7, 0.0)       ## middle of the hole in x and y (z unused)
const PAPER := """shader_type spatial;
instance uniform vec3 origin;
varying vec3 p;
void vertex() { p = origin + VERTEX; }
void fragment() { float u = p.x + p.z; vec3 c; if (p.y < 1.1) { c = mix(vec3(0.72, 0.13, 0.16), vec3(0.93, 0.89, 0.8), step(0.5, fract((u + p.y * 0.6) * 1.6))); } else { vec2 q = fract(vec2(u, p.y) * 1.7 + vec2(0.0, floor(mod(u * 1.7, 2.0)) * 0.5)) - 0.5; float a = atan(q.y, q.x); float flake = step(length(q), 0.17 * (0.45 + 0.55 * abs(cos(a * 3.0)))); c = mix(vec3(0.36, 0.55, 0.52), vec3(0.47, 0.66, 0.62), flake); } ALBEDO = c; ROUGHNESS = 0.9; }"""

const PLASTER := """shader_type spatial;
uniform vec3 axis = vec3(0.0, 0.0, 1.0);
uniform float brick = 1.0;
varying vec3 lp;
varying vec3 ln;
void vertex() { lp = VERTEX; ln = NORMAL; }
float h(vec3 p) { return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453); }
void fragment() {
	float d = dot(ln, axis);
	vec3 c;
	if (d < -0.5 || (d > 0.5 && brick < 0.5)) {     // the room side, plaster; ceiling tiles have their little holes
		c = vec3(0.8, 0.76, 0.67) * (0.86 + 0.2 * h(floor(lp * 11.0)));
		if (brick < 0.5) c *= 0.78 + 0.22 * step(0.3, length(fract(lp.xz * 8.0) - 0.5)) - 0.12 * h(vec3(floor(lp.xz * 2.0), 0.0));
	} else if (d > 0.5 && brick > 0.5) {           // the outside, brick: it was never going to be wood
		vec3 q = vec3(lp.x, lp.y, lp.z) * 1.0;
		vec2 uv = vec2(q.x + q.z, q.y + q.z) * 4.0;
		uv.y *= 2.2;
		float row = floor(uv.y);
		uv.x += row * 0.5;
		vec2 f = fract(uv);
		float mortar = step(0.1, f.x) * step(0.16, f.y);
		c = mix(vec3(0.75, 0.72, 0.66), vec3(0.62, 0.27, 0.2) * (0.8 + 0.4 * h(vec3(floor(uv), 3.0))), mortar);
	} else {                        // the break: fresh brick and dust
		c = vec3(0.56, 0.4, 0.34) * (0.8 + 0.3 * h(floor(lp * 18.0)));
	}
	ALBEDO = c;
	ROUGHNESS = 0.95;
}"""

var broken := false
var cap := 120                     ## loose pieces at most
var life := 9.0                    ## seconds before a piece starts to shrink away
var reduced := false
var loose: Array[RigidBody3D] = []

var _room: Room
var _rng := RandomNumberGenerator.new()
var _hidden: Array[Dictionary] = []        ## {node, layer} originals put away
var _decor: Array[Array] = []               ## [node, parent, local transform] taken off the wall
var _wall: Array[RigidBody3D] = []
var _tiles: Array[RigidBody3D] = []
var _born := {}
var _carriers: Array[RigidBody3D] = []
var _sweep := 0.0
var _clock := 0.0                  ## game time, so a paused or fast-forwarded game ages pieces the same way

static var _paper_mat: ShaderMaterial
static var _plaster_wall_mat: ShaderMaterial
static var _plaster_ceil_mat: ShaderMaterial
static var _chunk_pm: PhysicsMaterial
static var _prop_pm: PhysicsMaterial
static var _prop_pm_bouncy: PhysicsMaterial


## Swap the wall and the corner of the ceiling for frozen chunks. They look the same and toys still bounce off them.
func prepare(room: Room, seed_ := 7) -> void:
	_room = room
	_rng.seed = seed_
	_put_away(room)
	_build_wall()
	_build_ceiling()


func _put_away(room: Room) -> void:
	for c in room.get_children():
		var hide := false
		if c is StaticBody3D:
			hide = (c.position.distance_to(WALL_AT) < 0.01) or (c.position.distance_to(CEILING_AT) < 0.01)
		elif c is MeshInstance3D and (c as MeshInstance3D).mesh is BoxMesh:
			var s := ((c as MeshInstance3D).mesh as BoxMesh).size
			hide = (absf(c.position.z - 4.595) < 0.01 and s.is_equal_approx(Vector3(13, 3.4, 0.02))) or (absf(c.position.z - 4.58) < 0.01 and absf(c.position.y - 1.1) < 0.01 and s.x > 12.0)
		if hide:
			var rec := {"node": c, "layer": (c as CollisionObject3D).collision_layer if c is CollisionObject3D else 0}
			_hidden.append(rec)
			(c as Node3D).visible = false
			if c is CollisionObject3D:
				(c as CollisionObject3D).collision_layer = 0


func _cuts(from: float, to: float, step: float) -> Array[float]:
	var out: Array[float] = [from]
	var x := from
	while x < to - step * 0.6:
		x += step * _rng.randf_range(0.8, 1.25)
		out.append(minf(x, to))
	if out[-1] < to:
		out.append(to)
	return out


func _build_wall() -> void:
	var xs := _cuts(-6.5, 6.5, 1.0)
	var ys := _cuts(0.0, 3.4, 0.85)
	for i in xs.size() - 1:
		for j in ys.size() - 1:
			var size := Vector3(xs[i + 1] - xs[i], ys[j + 1] - ys[j], 0.2)
			var at := Vector3((xs[i] + xs[i + 1]) / 2.0, (ys[j] + ys[j + 1]) / 2.0, WALL_AT.z)
			_wall.append(_chunk(size, at, Color("cfc6ae"), true))


func _build_ceiling() -> void:
	var xs := _cuts(-2.2, 6.5, 1.1)
	var zs := _cuts(0.6, 4.6, 1.0)
	for i in xs.size() - 1:
		for j in zs.size() - 1:
			var size := Vector3(xs[i + 1] - xs[i], 0.14, zs[j + 1] - zs[j])
			_tiles.append(_chunk(size, Vector3((xs[i] + xs[i + 1]) / 2.0, CEILING_AT.y + 0.045, (zs[j] + zs[j + 1]) / 2.0), Color("b9b5a6"), false))
	# the rest of the ceiling stays one piece, in two boxes round the corner
	for r: Array in [[Vector3(4.3, 0.05, 9.2), Vector3(-4.35, CEILING_AT.y, 0.0)], [Vector3(8.7, 0.05, 5.2), Vector3(2.15, CEILING_AT.y, -2.0)]]:
		var b := _room.box(r[0], r[1], Color("b9b5a6"))
		b.set_meta(&"extra", true)
		((b.get_child(1) as MeshInstance3D)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_hidden.append({"node": b, "layer": -1})


## One frozen chunk of wall or ceiling.
func _chunk(size: Vector3, at: Vector3, color: Color, wall: bool) -> RigidBody3D:
	var b := RigidBody3D.new()
	b.freeze = true
	b.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
	b.collision_layer = Part.WORLD
	b.collision_mask = 0
	b.mass = maxf(5.0, size.x * size.y * size.z * 220.0)
	if _chunk_pm == null:
		_chunk_pm = PhysicsMaterial.new()
		_chunk_pm.friction = 0.8
		_chunk_pm.bounce = 0.08
	b.physics_material_override = _chunk_pm
	b.position = at
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	b.add_child(cs)
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	m.mesh = bm
	m.material_override = _get_plaster_mat(wall)
	b.add_child(m)
	if wall:
		var slab := MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = Vector3(size.x, size.y, 0.02)
		slab.mesh = sm
		slab.position = Vector3(0, 0, WALL_Z - 0.005 - at.z)
		slab.material_override = _get_paper_mat()
		slab.set_instance_shader_parameter(&"origin", at + slab.position)
		b.add_child(slab)
		if absf(at.y - 1.1) < size.y / 2.0:        # the white rail along the dado
			var rail := MeshInstance3D.new()
			var rm := BoxMesh.new()
			rm.size = Vector3(size.x, 0.1, 0.05)
			rail.mesh = rm
			rail.position = Vector3(0, 1.1 - at.y, 4.58 - at.z)
			rail.material_override = Toon.mat(Color("f5f0e0"))
			b.add_child(rail)
	add_child(b)
	return b


static func _get_plaster_mat(wall: bool) -> ShaderMaterial:
	if wall:
		if _plaster_wall_mat == null:
			_plaster_wall_mat = Toon.shader(PLASTER)
			_plaster_wall_mat.set_shader_parameter(&"axis", Vector3(0, 0, 1))
			_plaster_wall_mat.set_shader_parameter(&"brick", 1.0)
		return _plaster_wall_mat
	if _plaster_ceil_mat == null:
		_plaster_ceil_mat = Toon.shader(PLASTER)
		_plaster_ceil_mat.set_shader_parameter(&"axis", Vector3(0, 1, 0))
		_plaster_ceil_mat.set_shader_parameter(&"brick", 0.0)
	return _plaster_ceil_mat


static func _get_paper_mat() -> ShaderMaterial:
	if _paper_mat == null:
		_paper_mat = Toon.shader(PAPER)
	return _paper_mat


# ---------------------------------------------------------------- the hit

## Santa goes through. `blast`: how many wall chunks may come loose. Returns how many did.
func smash(blast := 44) -> int:
	if broken:
		return 0
	broken = true
	var ring: Array[Dictionary] = []
	for c in _wall:
		var d := Vector2((c.position.x - HOLE.x) / 3.1, (c.position.y - HOLE.y) / 2.4).length()
		if d <= 1.0 or (d <= 1.35 and _rng.randf() < 0.55):
			ring.append({"c": c, "d": d})
	ring.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.d < b.d)
	var n := 0
	for r in ring:
		if n >= blast or loose.size() >= cap:
			break
		_release(r.c, 0.0, _kick(r.c.position, 1.0))
		n += 1
	_ceiling_falls(Vector3(HOLE.x, 0, 3.8), 3.4, 0.0)
	_decor_off()
	return n


func _kick(from: Vector3, power: float) -> Vector3:
	var out := (from - Vector3(HOLE.x, HOLE.y, WALL_AT.z)) * Vector3(0.5, 0.35, 0.0)
	return (out + Vector3(0, 0.6, -1.0)).normalized() * _rng.randf_range(3.0, 9.0) * power


## Drop the ceiling tiles within `radius` of a point on the floor plan (x, z).
func _ceiling_falls(at: Vector3, radius: float, delay: float) -> int:
	var n := 0
	for i in range(_tiles.size() - 1, -1, -1):
		if loose.size() >= cap:
			break
		var t := _tiles[i]
		if Vector2(t.position.x - at.x, t.position.z - at.z).length() <= radius:
			_tiles.remove_at(i)
			_release(t, delay + _rng.randf() * 0.4, Vector3(_rng.randf_range(-1, 1), -1.0, _rng.randf_range(-1, 1)))
			n += 1
	return n


## A head goes through the ceiling.
func knock_ceiling(at: Vector3) -> void:
	if broken:
		_ceiling_falls(at, 1.25, 0.0)


func _release(b: RigidBody3D, delay: float, push: Vector3) -> void:
	_wall.erase(b)
	b.add_to_group(&"santa_debris")
	loose.append(b)
	_born[b] = _clock
	var go := func() -> void:
		if not is_instance_valid(b):
			return
		b.freeze = false
		b.collision_layer = DEBRIS
		b.collision_mask = Part.WORLD | Part.LAYER | DEBRIS
		b.continuous_cd = true
		b.linear_damp = 0.08
		b.angular_damp = 0.25
		b.linear_velocity = push
		b.angular_velocity = Vector3(_rng.randf_range(-6, 6), _rng.randf_range(-6, 6), _rng.randf_range(-6, 6))
	if delay <= 0.0:
		go.call()
	else:
		get_tree().create_timer(delay).timeout.connect(go)


# ---------------------------------------------------------------- what hung on the wall

func _decor_off() -> void:
	var groups := {}
	for c in _room.get_children():
		if c is StaticBody3D or c is Machine or c is Light3D or c is WorldEnvironment or not c is Node3D:
			continue
		var p := (c as Node3D).position
		if p.z < 4.3 or p.z > 4.66 or p.x < -1.4 or p.x > 5.9 or p.y < 0.6 or p.y > 3.3 or not (c as Node3D).visible:
			continue
		var cell := -1 if _is_bulb(c) else int(floor((p.x + 1.4) / 1.7))
		if cell == -1:
			_bulb_off(c as Node3D)
			continue
		if not groups.has(cell):
			groups[cell] = []
		groups[cell].append(c)
	for cell: int in groups:
		_pull_off(groups[cell])


func _is_bulb(c: Node) -> bool:
	return c is MeshInstance3D and (c as MeshInstance3D).mesh is SphereMesh and (c as MeshInstance3D).scale.x < 0.12


func _bulb_off(c: Node3D) -> void:
	if loose.size() >= cap or c.position.y < 2.5:
		return
	_pull_off([c], 0.12)


## Everything in `nodes` becomes one loose piece.
func _pull_off(nodes: Array, force_size := 0.0) -> void:
	if loose.size() >= cap or nodes.is_empty():
		return
	var box := AABB()
	var first := true
	for n: Node3D in nodes:
		var bb := _bounds(n)
		box = bb if first else box.merge(bb)
		first = false
	var b := RigidBody3D.new()
	var shape := BoxShape3D.new()
	shape.size = box.size.max(Vector3.ONE * (force_size if force_size > 0.0 else 0.08))
	var cs := CollisionShape3D.new()
	cs.shape = shape
	b.add_child(cs)
	b.mass = maxf(0.5, shape.size.x * shape.size.y * shape.size.z * 60.0)
	b.position = box.get_center()
	b.collision_layer = DEBRIS
	b.collision_mask = Part.WORLD | Part.LAYER | DEBRIS
	b.continuous_cd = true
	add_child(b)
	for n: Node3D in nodes:
		_decor.append([n, n.get_parent(), n.transform])
		n.reparent(b, true)
	b.add_to_group(&"santa_debris")
	b.set_meta(&"decor", true)         # the room still owns what is on it: it is hidden at the end, never freed
	_carriers.append(b)
	loose.append(b)
	_born[b] = _clock
	b.linear_velocity = _kick(b.position, 0.8)
	b.angular_velocity = Vector3(_rng.randf_range(-5, 5), _rng.randf_range(-5, 5), _rng.randf_range(-5, 5))


static func _bounds(n: Node3D) -> AABB:
	var out := AABB(n.global_position, Vector3.ZERO)
	var items: Array[Node] = [n]
	items.append_array(n.find_children("*", "GeometryInstance3D", true, false))
	for it in items:
		if it is GeometryInstance3D:
			var g := it as GeometryInstance3D
			out = out.merge(g.global_transform * g.get_aabb())
	return out


# ---------------------------------------------------------------- toys, presents and parts

## Presents, mugs, folders and a shelf's worth of planks at the hole, flung into the room.
func props(count := 24) -> void:
	var colors: Array[Color] = [Color("d0202a"), Color("2e8b57"), Color("f2c21a"), Color("3d9bff"), Color("ff7ad1"), Color("f5f0e0")]
	for i in count:
		if loose.size() >= cap:
			return
		var kind := i % 5
		var b := RigidBody3D.new()
		var cs := CollisionShape3D.new()
		var m := MeshInstance3D.new()
		var size := Vector3.ONE * _rng.randf_range(0.25, 0.5)
		var col := colors[_rng.randi_range(0, colors.size() - 1)]
		match kind:
			0, 1:                  # presents
				var bm := BoxMesh.new()
				bm.size = size
				m.mesh = bm
				var rib := MeshInstance3D.new()
				var rm := BoxMesh.new()
				rm.size = Vector3(size.x * 1.04, size.y * 0.16, size.z * 1.04)
				rib.mesh = rm
				rib.material_override = Toon.mat(Color("fff6d8"))
				b.add_child(rib)
			2:                     # a mug, forever half full
				var cm := CylinderMesh.new()
				cm.top_radius = 0.07
				cm.bottom_radius = 0.07
				cm.height = 0.13
				m.mesh = cm
				size = Vector3(0.14, 0.13, 0.14)
				col = Color("f5f0e0")
			3:                     # a plank of the shelf
				var bm3 := BoxMesh.new()
				size = Vector3(1.1, 0.04, 0.22)
				bm3.size = size
				m.mesh = bm3
				col = Color("a8693a")
			_:                     # an ornament, because we are not monsters
				var sm := SphereMesh.new()
				sm.radius = 0.09
				sm.height = 0.18
				m.mesh = sm
				size = Vector3.ONE * 0.18
				col = Color("ff3b4a") if i % 2 == 0 else Color("ffd91a")
		m.material_override = Toon.mat(col)
		b.add_child(m)
		var box := BoxShape3D.new()
		box.size = size
		cs.shape = box
		b.add_child(cs)
		b.mass = maxf(0.2, size.x * size.y * size.z * 200.0)
		if kind == 4:
			if _prop_pm_bouncy == null:
				_prop_pm_bouncy = PhysicsMaterial.new()
				_prop_pm_bouncy.bounce = 0.55
				_prop_pm_bouncy.friction = 0.6
			b.physics_material_override = _prop_pm_bouncy
		else:
			if _prop_pm == null:
				_prop_pm = PhysicsMaterial.new()
				_prop_pm.bounce = 0.2
				_prop_pm.friction = 0.6
			b.physics_material_override = _prop_pm
		b.collision_layer = DEBRIS
		b.collision_mask = Part.WORLD | Part.LAYER | DEBRIS
		b.continuous_cd = true
		add_child(b)
		b.add_to_group(&"santa_debris")
		b.position = Vector3(HOLE.x + _rng.randf_range(-1.6, 1.6), HOLE.y + _rng.randf_range(-1.0, 1.2), WALL_Z + _rng.randf_range(-0.2, 0.5))
		b.linear_velocity = Vector3(_rng.randf_range(-3, 3), _rng.randf_range(1, 6), _rng.randf_range(-9, -3))
		b.angular_velocity = Vector3(_rng.randf_range(-9, 9), _rng.randf_range(-9, 9), _rng.randf_range(-9, 9))
		loose.append(b)
		_born[b] = _clock


## Every toy and part in the room gets thrown away from the wall.
func fling_toys(strength := 1.0) -> void:
	for p: Part in get_tree().get_nodes_in_group(&"parts"):
		if p.hinged_to != null or p.covered:
			continue
		var from := p.global_position - Vector3(HOLE.x, 1.0, WALL_Z + 1.5)
		var push := Vector3(from.x * 0.4, 2.5, -4.0).normalized() * _rng.randf_range(3.0, 7.0) * strength
		p.apply_central_impulse(push * p.mass)


# ---------------------------------------------------------------- the tidy up

func piece_count() -> int:
	return loose.size()


func _process(delta: float) -> void:
	_clock += delta
	_sweep -= delta
	if _sweep > 0.0 or not broken:
		return
	_sweep = 0.4
	var now := _clock
	for i in range(loose.size() - 1, -1, -1):
		var b := loose[i]
		if not is_instance_valid(b):
			loose.remove_at(i)
			continue
		var age := now - float(_born.get(b, now))
		if b.global_position.y < -8.0 or absf(b.global_position.x) > 40.0 or b.global_position.z > 60.0:
			_vanish(b, 0.01)
		elif age > life and (b.sleeping or age > life * 2.0):
			_vanish(b, 1.2)


func _vanish(b: RigidBody3D, secs: float) -> void:
	loose.erase(b)
	_born.erase(b)
	if b.has_meta(&"decor"):
		b.freeze = true
		b.collision_layer = 0
		b.visible = false
		return
	if secs <= 0.05 or reduced:
		b.queue_free()
		return
	var tw := b.create_tween()
	tw.tween_property(b, "scale", Vector3.ONE * 0.01, secs)
	tw.tween_callback(b.queue_free)


## The real room again: nothing broken, nothing missing, nothing left over.
func restore() -> void:
	for rec: Array in _decor:
		var n: Node3D = rec[0]
		if is_instance_valid(n) and is_instance_valid(rec[1]):
			n.reparent(rec[1], false)
			n.transform = rec[2]
	_decor.clear()
	for b in _carriers:
		if is_instance_valid(b):
			b.queue_free()
	_carriers.clear()
	for b in loose:
		if is_instance_valid(b):
			b.queue_free()
	loose.clear()
	for b in _wall + _tiles:
		if is_instance_valid(b):
			b.queue_free()
	_wall.clear()
	_tiles.clear()
	_born.clear()
	for rec in _hidden:
		var n := rec.node as Node3D
		if not is_instance_valid(n):
			continue
		if int(rec.layer) < 0:
			n.queue_free()
			continue
		n.visible = true
		if n is CollisionObject3D:
			(n as CollisionObject3D).collision_layer = int(rec.layer)
	_hidden.clear()
	broken = false
