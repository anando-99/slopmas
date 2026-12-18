class_name Assembly
extends Node
## Snapping parts onto sockets, gluing them anywhere, and turning floating parts the right way round.
## Design: design/gdd/toy-assembly.md

var data: GameData
var events: Events
var clock := 0.0
var _t: Dictionary


func setup(d: GameData, ev: Events) -> void:
	data = d
	events = ev
	_t = d.tuning.assembly


func _physics_process(delta: float) -> void:
	clock += delta
	for s: Marker3D in get_tree().get_nodes_in_group(&"free_sockets"):
		_try_socket(s)


## Mark a part as being handled: only such parts snap, so the belt can't build toys by itself.
func touch(p: Part) -> void:
	p.touched_until = clock + float(_t.touch_time)


func _try_socket(s: Marker3D) -> void:
	var toy := s.get_parent() as Part
	if toy.covered or toy.is_present():
		return
	for p: Part in get_tree().get_nodes_in_group(&"parts"):
		if p.touched_until < clock or p.id != s.get_meta(&"part") or not p.is_loose_part():
			continue
		if p.global_position.distance_to(s.global_position) > _t.snap_distance:
			continue
		if _angle_off(p, s) <= deg_to_rad(_t.snap_angle):
			_attach(toy, p, s)
			return


## Angle between a part and the socket it would go on. Parts that look the same both ways round (wheels) fit both ways.
func _angle_off(p: Part, s: Marker3D) -> float:
	var a := p.global_basis.y.angle_to(s.global_basis.y)
	return minf(a, PI - a) if data.parts[p.id].get("both_ways", false) else a


func _attach(toy: Part, p: Part, s: Marker3D) -> void:
	var tilt := 0.0
	var axis := s.global_basis.y.normalized()
	if data.parts[p.id].get("tilts", false):
		tilt = rad_to_deg(_angle_off(p, s))
		var now := p.global_basis.y.normalized()
		axis = -now if now.dot(axis) < 0.0 else now
	var turned := Basis(Quaternion(s.global_basis.y.normalized(), axis)) * s.global_basis
	p.global_transform = Transform3D(turned.orthonormalized(), s.global_position)
	toy.worst_tilt = maxf(toy.worst_tilt, tilt)
	var where := s.global_position
	var spins: bool = s.get_meta(&"spins")
	s.remove_from_group(&"free_sockets")
	s.queue_free()
	if spins:
		_hinge(toy, p, axis)
	else:
		merge(toy, p)
	events.tell(&"clicked", where, {"part": toy, "tilt": tilt})
	events.say("MSG_CLICK", 0.6)


func _hinge(toy: Part, wheel: Part, axis: Vector3) -> void:
	wheel.linear_velocity = toy.linear_velocity
	wheel.angular_velocity = Vector3.ZERO
	wheel.angular_damp = data.tuning.wind.axle_drag
	var x := axis.cross(Vector3.UP)
	if x.length() < 0.1:
		x = axis.cross(Vector3.FORWARD)
	x = x.normalized()
	var j := HingeJoint3D.new()    # it turns around its own Z
	toy.get_parent().add_child(j)
	j.global_transform = Transform3D(Basis(x, axis.cross(x).normalized(), axis), wheel.global_position)
	j.node_a = j.get_path_to(toy)
	j.node_b = j.get_path_to(wheel)
	wheel.hinged_to = toy
	wheel.joint = j
	toy.wheels.append(wheel)
	toy.kinds[wheel.id] = int(toy.kinds.get(wheel.id, 0)) + 1


## Make `from` a rigid piece of `into`.
func merge(into: Part, from: Part) -> void:
	for c in from.get_children():
		if c is Node3D:
			c.reparent(into, true)
	for k: String in from.kinds:
		into.kinds[k] = int(into.kinds.get(k, 0)) + int(from.kinds[k])
	into.visuals.append_array(from.visuals)
	into.glued += from.glued
	into.worst_tilt = maxf(into.worst_tilt, from.worst_tilt)
	into.mass += from.mass
	if from.head != null:
		into.head = from.head
		into.head_glued = into.head_glued or from.head_glued
	if into.toy == "":
		into.toy = from.toy
	for w in from.wheels:          # its wheels now hang off the new body
		w.hinged_to = into
		w.joint.node_a = w.joint.get_path_to(into)
		into.wheels.append(w)
	from.wheels = []
	from.remove_from_group(&"parts")
	from.queue_free()


## Glue a held thing to the first part it touches. Returns the resulting body, or null when nothing is in reach.
func glue(held: Part) -> Part:
	for body: Part in [held] + held.wheels:
		for other in body.get_colliding_bodies():
			var target := (other as Part).root() if other is Part else null
			if target != null and target != held and not target.covered and not target.is_present() and not held.is_present():
				return glue_together(held, target)
	events.tell(&"glue_empty", held.global_position)
	events.say("MSG_GLUE_NOTHING")
	return null


func glue_together(held: Part, target: Part) -> Part:
	var into := target if target.toy != "" and held.toy == "" else held
	var from := held if into == target else target
	if data.parts[from.id].get("tilts", false) and from.is_loose_part():
		from.worst_tilt = _t.glued_tilt
	if from.head != null:
		from.head_glued = true
	var where := from.global_position
	merge(into, from)
	into.glued += 1
	events.tell(&"glued", where, {"part": into})
	events.say("MSG_GLUED")
	return into


## Turn a floating part's wanted orientation towards the nearest socket it fits. Returns the new orientation.
func assist(p: Part, wanted: Basis, delta: float) -> Basis:
	if not p.is_loose_part():
		return wanted
	var best: Marker3D = null
	var best_d: float = _t.assist_distance
	for s: Marker3D in get_tree().get_nodes_in_group(&"free_sockets"):
		var d := p.global_position.distance_to(s.global_position)
		if s.get_meta(&"part") == p.id and d < best_d:
			best = s
			best_d = d
	if best == null:
		return wanted
	var from := wanted.y.normalized()
	var to := best.global_basis.y.normalized()
	if from.dot(to) < 0.0 and data.parts[p.id].get("both_ways", false):
		to = -to
	var angle := from.angle_to(to)
	if angle < 0.001:
		return wanted
	var axis := from.cross(to)
	if axis.length() < 0.001:
		axis = wanted.x            # exactly upside down: any way round will do
	# nearly right counts as right, so looking around doesn't knock a straight part crooked again
	var step := angle if angle < deg_to_rad(_t.assist_lock) else minf(angle, deg_to_rad(_t.assist_rate) * delta)
	return Basis(axis.normalized(), step) * wanted
