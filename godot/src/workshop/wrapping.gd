class_name Wrapping
extends Node3D
## Floppy paper: pull a sheet over the toy on the table, tape it, stamp it. Design: design/gdd/wrap-and-ship.md

const PAPER_LAYER := 8
const BOX_LAYER := 16
const CRUMPLE := 0.02              ## paper sits this far off the toy's box

static var _tape_mesh: BoxMesh
static var _tape_mat: StandardMaterial3D

var toy: Part = null               ## the covered toy
var held_pos := Vector3.ZERO
var wind_up: WindUp = null         ## finishes a pending crank before sealing the toy
var _paper: SoftBody3D = null
var _box: StaticBody3D = null      ## paper collides with this plain box; the toy's exact shape pokes through
var _bounds := AABB()              ## the toy's box, in the toy's space
var _held := -1
var _tape := {}                    ## paper point -> place in the toy's space
var _bits: Array[MeshInstance3D] = []
var _t: Dictionary
var _n := 0
var _data: GameData
var _events: Events
var _design := 0                   ## which of GiftPaper's papers this sheet is
var _rng := RandomNumberGenerator.new()
var _floor_y := 0.0


func setup(data: GameData, ev: Events, table_top: float) -> void:
	_data = data
	_events = ev
	_t = data.tuning.wrap
	_n = int(_t.points)
	_floor_y = table_top
	_rng.randomize()


## Drop a fresh sheet over the toy nearest the middle of the table.
func pull_sheet() -> void:
	if toy == null:
		toy = _toy_on_table()
		if toy == null:
			_events.say("MSG_NO_TOY")
			_events.tell(&"refused", global_position)
			return
		_cover(toy)
	_drop_sheet()
	_events.tell(&"paper", toy.global_position)


func _toy_on_table() -> Part:
	var best: Part = null
	var best_d := INF
	var half := Room.TABLE_SIZE / 2.0 + Vector2.ONE * float(_t.table_edge)
	for p: Part in get_tree().get_nodes_in_group(&"parts"):
		var r := p.root()
		if r.is_present() or r.toy == "" or r.global_position.y < _floor_y:
			continue
		var off := Vector2(r.global_position.x - global_position.x, r.global_position.z - global_position.z)
		var d := off.length()
		if d < best_d and absf(off.x) < half.x and absf(off.y) < half.y:
			best_d = d
			best = r
	return best


func _cover(p: Part) -> void:
	_bounds = p.bounds().grow(CRUMPLE)
	var to_middle := Vector3(global_position.x - p.global_position.x, 0, global_position.z - p.global_position.z)
	for body: Part in [p] + p.wheels:
		body.global_position += to_middle
	p.covered = true
	for body: Part in [p] + p.wheels:
		body.freeze = true
		body.collision_layer = 0   # looking at it now finds the paper instead
	_box = StaticBody3D.new()
	_box.collision_layer = BOX_LAYER
	_box.collision_mask = 0
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = _bounds.size
	cs.shape = b
	cs.position = _bounds.get_center()
	_box.add_child(cs)
	add_child(_box)
	_box.global_transform = p.global_transform


func _drop_sheet() -> void:
	_clear_sheet()
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(_t.sheet_x, _t.sheet_z)
	mesh.subdivide_width = _n - 2
	mesh.subdivide_depth = _n - 2
	_paper = SoftBody3D.new()
	_paper.mesh = mesh
	_design = _rng.randi_range(0, GiftPaper.count() - 1)
	_paper.material_override = GiftPaper.material(_design)
	_events.say("PAPER_NAME_%d" % _design, 1.3)
	_paper.collision_layer = PAPER_LAYER
	_paper.collision_mask = Part.WORLD | BOX_LAYER
	_paper.total_mass = _t.mass
	_paper.linear_stiffness = _t.stiffness
	_paper.damping_coefficient = _t.damping
	_paper.simulation_precision = int(_t.precision)
	var world := toy.global_transform * _bounds
	_paper.position = to_local(world.get_center() + Vector3.UP * (world.size.y / 2.0 + 0.25))
	add_child(_paper)


func _clear_sheet() -> void:
	_held = -1
	_tape.clear()
	for b in _bits:
		b.queue_free()
	_bits.clear()
	if _paper != null:
		_paper.queue_free()
		_paper = null


# ---------------------------------------------------------------- pulling and taping

func holding() -> bool:
	return _held >= 0


func tape_count() -> int:
	return _tape.size()


func point(i: int) -> Vector3:
	return _paper.get_point_transform(i)


## The bit of paper closest to the middle of the view, or -1.
func nearest_point(from: Vector3, forward: Vector3, cone_degrees: float, reach: float) -> int:
	if _paper == null:
		return -1
	var far := reach + 2.5
	if from.distance_squared_to(global_position) > far * far:
		return -1
	var best := -1
	var best_score := INF
	var cone := deg_to_rad(cone_degrees)
	var cos_cone := cos(cone)
	var cos_cone_sq := cos_cone * cos_cone
	var reach_sq := reach * reach
	var fwd := forward.normalized()
	for i in _n * _n:
		var to := point(i) - from
		var d_sq := to.length_squared()
		if d_sq >= reach_sq or d_sq <= 0.000001:
			continue
		var dot := fwd.dot(to)
		if cos_cone > 0.0 and (dot <= 0.0 or dot * dot < d_sq * cos_cone_sq):
			continue
		var d := sqrt(d_sq)
		var a := acos(clampf(dot / d, -1.0, 1.0))
		if a < cone and a * 4.0 + d * 0.5 < best_score:
			best_score = a * 4.0 + d * 0.5
			best = i
	return best


func grab(i: int) -> void:
	_tape.erase(i)
	_held = i
	held_pos = point(i)
	_paper.set_point_pinned(i, true)
	_events.tell(&"paper", held_pos)


func let_go() -> void:
	if _held >= 0:
		_paper.set_point_pinned(_held, false)
	_held = -1


func pull_to(want: Vector3, delta: float) -> void:
	var flat := to_local(want)
	if absf(flat.x) < 1.2 and absf(flat.z) < 1.0:
		want.y = maxf(want.y, _floor_y + 0.02)
	held_pos = held_pos.move_toward(want, _t.drag_speed * delta)
	_move(_held, held_pos)


## Tape the held bit to the toy.
func tape() -> bool:
	if _held < 0:
		return false
	var at := toy.global_transform.affine_inverse() * held_pos
	if at.distance_to(at.clamp(_bounds.position, _bounds.end)) > _t.tape_reach:
		_events.say("MSG_TOO_FAR")
		_events.tell(&"refused", held_pos)
		return false
	_tape[_held] = at
	_held = -1
	_bits.append(_tape_bit(held_pos))
	_events.tell(&"taped", held_pos)
	_events.say("MSG_TAPED", 0.6)
	return true


func _tape_bit(at: Vector3) -> MeshInstance3D:
	if _tape_mesh == null:
		_tape_mesh = BoxMesh.new()
		_tape_mesh.size = Vector3(0.16, 0.07, 0.012)
		_tape_mat = StandardMaterial3D.new()
		_tape_mat.albedo_color = Color(1.0, 0.95, 0.65, 0.85)
		_tape_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var b := MeshInstance3D.new()
	b.mesh = _tape_mesh
	b.material_override = _tape_mat
	add_child(b)
	b.global_position = at
	var out := at - (toy.global_transform * _bounds).get_center()
	out.y = 0.0
	if out.length() > 0.01:
		b.look_at(at + out, Vector3.UP)
		b.global_position += out.normalized() * 0.02
	b.rotate_object_local(Vector3.BACK, _tape.size() * 1.3)
	return b


func _move(i: int, at: Vector3) -> void:
	PhysicsServer3D.soft_body_move_point(_paper.get_physics_rid(), i, at)


func _physics_process(_delta: float) -> void:
	if _tape.is_empty():
		return
	if not is_instance_valid(toy) or _paper == null:
		reset()
		return
	var xf := toy.global_transform
	for i: int in _tape:
		_move(i, xf * (_tape[i] as Vector3))


# ---------------------------------------------------------------- stamping

## How much of the toy's box has paper near it, 0 to 100. Top and four sides, 15 samples each.
func wrapped_percent() -> float:
	var pts := PackedVector3Array()
	var inv := toy.global_transform.affine_inverse()
	for i in _n * _n:
		pts.append(inv * point(i))
	return coverage(pts, _bounds, _t.cover_radius)


static func coverage(pts: PackedVector3Array, box: AABB, radius: float) -> float:
	var near := PackedVector3Array()
	var expanded := box.grow(radius + 0.001)
	for p in pts:
		if expanded.has_point(p):
			near.append(p)
	var r_sq := radius * radius
	var c := box.get_center()
	var h := box.size / 2.0
	var hits := 0
	for face: Array in [
			[Vector3.UP * h.y, Vector3.RIGHT * h.x, Vector3.BACK * h.z], [Vector3.BACK * h.z, Vector3.RIGHT * h.x, Vector3.UP * h.y],
			[Vector3.FORWARD * h.z, Vector3.RIGHT * h.x, Vector3.UP * h.y], [Vector3.RIGHT * h.x, Vector3.BACK * h.z, Vector3.UP * h.y],
			[Vector3.LEFT * h.x, Vector3.BACK * h.z, Vector3.UP * h.y]]:
		for u: float in [-0.9, -0.45, 0.0, 0.45, 0.9]:
			for v: float in [-0.85, 0.0, 0.85]:
				var s: Vector3 = c + face[0] + face[1] * u + face[2] * v
				for p in near:
					if p.distance_squared_to(s) < r_sq:
						hits += 1
						break
	return hits / 75.0 * 100.0


## Seal paper and toy into one solid present. Returns it, or null when refused.
func stamp() -> Part:
	if toy == null or _paper == null:
		return null
	if _tape.is_empty():
		_events.say("MSG_NO_TAPE")
		_events.tell(&"refused", toy.global_position)
		return null
	let_go()
	var p := toy
	if p.crank_left > 0.0 and wind_up != null:
		p.crank_left = 0.0
		wind_up._start(p)
	var f := p.facts()
	f.tapes = _tape.size()
	f.wrapped = wrapped_percent()
	var skin := MeshInstance3D.new()
	skin.mesh = _bake(p)
	skin.material_override = GiftPaper.material(_design)
	var look := Node3D.new()
	look.add_child(skin)
	p.add_child(look)
	p.visuals.append(look)
	for b in _bits:
		b.reparent(look, true)
	_bits.clear()
	var tag := GiftPaper.tag_text(_rng)
	GiftPaper.dress(look, _bounds, _design, tag)
	p.set_meta(&"paper", _design)
	p.set_meta(&"tag", tag)
	_solidify(p)
	p.sealed_facts = f
	p.covered = false
	_clear_sheet()
	_box.queue_free()
	_box = null
	toy = null
	_events.tell(&"stamped", p.global_position, {"part": p})
	if p.is_running():
		_events.say("MSG_ALIVE")
	return p


## The sheet as it lies now, as a plain mesh in the toy's space.
func _bake(p: Part) -> ArrayMesh:
	var inv := p.global_transform.affine_inverse()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in _n * _n:
		st.set_uv(Vector2(i % _n, i / _n) / float(_n - 1))
		st.add_vertex(inv * point(i))
	for z in _n - 1:
		for x in _n - 1:
			var a := z * _n + x
			for k: int in [a, a + 1, a + _n, a + 1, a + _n + 1, a + _n]:
				st.add_index(k)
	st.generate_normals()
	return st.commit()


## One box, no axles: presents are simple to carry and throw.
func _solidify(p: Part) -> void:
	for w in p.wheels:
		w.joint.queue_free()
		for v in w.visuals:
			v.reparent(p, true)
			p.visuals.append(v)
		p.mass += w.mass
		w.remove_from_group(&"parts")
		w.queue_free()
	p.wheels.clear()
	for c in p.get_children():
		if c is CollisionShape3D:
			c.queue_free()
		elif c is Marker3D:        # unused socket outlines
			c.remove_from_group(&"free_sockets")
			c.queue_free()
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = _bounds.size
	cs.shape = b
	cs.position = _bounds.get_center()
	p.add_child(cs)
	p.collision_layer = Part.LAYER
	p.freeze = false


## Forget the sheet and whatever is under it.
func reset() -> void:
	_clear_sheet()
	if _box != null:
		_box.queue_free()
		_box = null
	toy = null
