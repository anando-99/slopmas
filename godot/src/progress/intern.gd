class_name Intern
extends Node3D
## A wind-up intern. Now and then it works out which part the toy in front of you is missing, walks to the belt, comes back with one
## and puts it down by your feet. Design: design/gdd/progression.md

enum Mood { NAP, WALK }

const HOME := Vector3(-5.5, 0.0, -0.1)
const LANE := -5.5
const BELT_AT := Vector3(-4.6, 0.0, -3.15)
const SPEED := 1.9

signal fetched(part_id: String)

var max_trips := 0
var every := 60.0
var trips := 0
var mood := Mood.NAP
var carrying: Part
var _main: Main
var _wait := 0.0
var _goal: Array[Vector3] = []
var _want := ""
var _drop := Vector3.ZERO
var _time := 0.0
var _trip_time := 0.0
var _body: Node3D
var _key: Node3D
var _legs: Array[Node3D] = []
var _zzz: Label3D
var _say: Label3D
var _say_left := 0.0
var _built := false
var _back := false                      ## on the way home


func setup(main: Main) -> void:
	_main = main
	position = HOME
	visible = false


func _build() -> void:
	_built = true
	_body = Node3D.new()
	add_child(_body)
	var ball := SphereMesh.new()
	var tube := CylinderMesh.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	Toon.blob(_body, ball, Vector3(0.34, 0.36, 0.3), Vector3(0, 0.4, 0), Color("2f8378"))
	Toon.blob(_body, tube, Vector3(0.36, 0.05, 0.32), Vector3(0, 0.34, 0), Color("fff6d8"))
	Toon.blob(_body, ball, Vector3(0.3, 0.3, 0.28), Vector3(0, 0.76, 0), Color("f2bd9c"))
	Toon.blob(_body, cone, Vector3(0.28, 0.2, 0.26), Vector3(0, 0.97, 0), Color("d0202a"))
	for s: float in [-1.0, 1.0]:
		Toon.blob(_body, ball, Vector3(0.07, 0.07, 0.05), Vector3(s * 0.07, 0.78, 0.13), Color.WHITE)
		Toon.blob(_body, ball, Vector3(0.035, 0.035, 0.03), Vector3(s * 0.07, 0.78, 0.16), Color("111111"))
		var leg := Node3D.new()
		leg.position = Vector3(s * 0.08, 0.24, 0)
		_body.add_child(leg)
		Toon.blob(leg, tube, Vector3(0.08, 0.1, 0.08), Vector3(0, -0.1, 0), Color("2f8378"))
		Toon.blob(leg, ball, Vector3(0.11, 0.07, 0.17), Vector3(0, -0.2, 0.03), Color("3a2415"))
		_legs.append(leg)
	Toon.blob(_body, tube, Vector3(0.06, 0.2, 0.06), Vector3(0.0, 0.46, 0.0), Color("ff4fd8"))      # lanyard with a badge
	_key = Node3D.new()
	_key.position = Vector3(0, 0.46, -0.18)
	_body.add_child(_key)
	Toon.blob(_key, tube, Vector3(0.03, 0.06, 0.03), Vector3.ZERO, Color("ffd21a"))
	Toon.blob(_key, BoxMesh.new(), Vector3(0.22, 0.05, 0.03), Vector3(0, 0, -0.05), Color("ffd21a"))
	_zzz = Props.label(self, tr("PG_PK_INTERN_NAP"), Vector3(0.1, 1.3, 0), 60, Color("fff6d8"))
	_zzz.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_say = Props.label(self, "", Vector3(0, 1.45, 0), 56, Color("fff6d8"))
	_say.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_say.outline_size = 10
	_say.width = 700
	_say.visible = false


func begin_shift(trips_max: int, secs: float) -> void:
	max_trips = trips_max
	every = secs
	trips = 0
	_release()
	mood = Mood.NAP
	_back = false
	_goal.clear()
	position = HOME
	visible = max_trips > 0
	_wait = minf(every, 30.0)
	if visible and not _built:
		_build()


func stop() -> void:
	_release()
	_goal.clear()
	mood = Mood.NAP
	visible = false


## The part the nearest unfinished toy is missing and nobody has put near it. "" when nothing is needed.
func wanted() -> String:
	var best := ""
	var near := INF
	var elf := _main.elf.global_position
	for p: Part in get_tree().get_nodes_in_group(&"parts"):
		if p.is_queued_for_deletion() or p.hinged_to != null or p.toy == "" or p.is_present() or p.covered:
			continue
		var miss: Dictionary = p.facts().missing
		if miss.is_empty() or p.global_position.distance_to(elf) > 7.0:
			continue
		for id: String in miss:
			if p.global_position.distance_to(elf) < near and not _spare_near(id, p.global_position):
				near = p.global_position.distance_to(elf)
				best = id
	return best


func _spare_near(id: String, at: Vector3) -> bool:
	for p: Part in get_tree().get_nodes_in_group(&"parts"):
		if p.id == id and p.is_loose_part() and p.hinged_to == null and p.global_position.distance_to(at) < 2.2:
			return true
	return false


func _start_trip(id: String) -> void:
	_want = id
	mood = Mood.WALK
	_back = false
	_trip_time = 0.0
	_drop = _drop_spot()
	_goal = [Vector3(LANE, 0, position.z), Vector3(LANE, 0, -3.0), BELT_AT, Vector3(LANE, 0, -3.0), Vector3(LANE, 0, 0.7), _drop]


## By your feet, wherever you are now.
func _drop_spot() -> Vector3:
	var e := _main.elf
	var at := e.global_position - e.global_basis.x * 0.7 - e.global_basis.z * 0.8
	return Vector3(clampf(at.x, -4.8, 5.5), 0.0, clampf(at.z, -0.1, 4.0))


func _hold() -> Vector3:
	return global_position + Vector3(0, 0.75, 0) + global_basis.z * 0.3


func _release() -> void:
	if carrying != null and is_instance_valid(carrying):
		carrying.linear_velocity = Vector3.ZERO
	carrying = null


func _physics_process(delta: float) -> void:
	if not visible or not _main.playing or _main.shift.state != Shift.State.WORKING or _main.shift.mine:
		return
	_time += delta
	_say_left = maxf(0.0, _say_left - delta)
	_say.visible = _say_left > 0.0
	_zzz.visible = mood == Mood.NAP
	if mood == Mood.NAP:
		_wait -= delta
		if _wait <= 0.0 and trips < max_trips:
			var id := wanted()
			if id != "":
				_start_trip(id)
			else:
				_wait = 5.0
		_animate(0.0)
		return
	_trip_time += delta
	if _trip_time > 40.0 and not _back:
		_walk_home()
	if _goal.is_empty():
		mood = Mood.NAP
		_back = false
		_wait = every
		return
	if _goal.size() == 1 and not _back:
		_goal[0] = _drop_spot()
	var to := _goal[0]
	var flat := Vector3(to.x - position.x, 0, to.z - position.z)
	if flat.length() < 0.15:
		var reached: Vector3 = _goal.pop_front()
		if reached == BELT_AT and carrying == null and not _back:        # at the belt: there is the part
			carrying = _main.factory.make(_want, _hold())
			_main.sound.ui("squeak")
		elif _goal.is_empty() and not _back:
			_deliver()
		return
	position += flat.normalized() * SPEED * delta
	rotation.y = lerp_angle(rotation.y, atan2(flat.x, flat.z), 0.2)
	if carrying != null and is_instance_valid(carrying):
		carrying.linear_velocity = ((_hold() - carrying.global_position) * 12.0).limit_length(9.0)
		carrying.angular_velocity *= 0.8
	_animate(SPEED)


func _deliver() -> void:
	trips += 1
	var id := _want
	_release()
	_main.events.tell(&"intern_fetched", global_position, {"part_id": id})
	_main.events.message.emit(tr("PG_PK_INTERN_BRING").format({"part": tr("PART_" + id)}), 2.0)
	_main.sound.ui("cash")
	_say.text = _main._line("PG_PK_INTERN_SAYS").format({"part": tr("PART_" + id)})
	_say_left = 3.2
	fetched.emit(id)
	_walk_home()


func _walk_home() -> void:
	_release()
	_back = true
	_goal = [Vector3(LANE, 0, 0.7), HOME]


func _animate(speed: float) -> void:
	var step := sin(_time * 12.0) if speed > 0.1 else 0.0
	_body.position.y = absf(step) * 0.05
	for i in 2:
		_legs[i].rotation.x = step * (-1.0 if i == 0 else 1.0) * 0.8
	_key.rotation.y = _time * (6.0 if speed > 0.1 else 1.5)
