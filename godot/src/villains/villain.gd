class_name Villain
extends CharacterBody3D
## A visitor from folklore. Walks like Kevin, feels thrown things like Kevin, talks in bubbles. Subclasses decide what they want.
## Design: design/gdd/villains.md

signal gone(v: Villain)

const MODELS := "res://assets/models/villains/%s.glb"

var id := ""                       ## "krampus", "humbug", "cat" or "mari"
var title := ""                    ## shown in front of subtitles
var tint := Color.WHITE
var age := 0.0                     ## seconds since the visit began
var leaving := false
var beaten_by_player := false
var main: Main
var ui: VillainUi
var door: VillainDoor
var rig := {}                      ## model pivots by name: head, jaw, arm_l ...
var voice: Array[String] = []      ## barks, played with each line
var head_height := 2.4             ## where the bubble sits
var _t: Dictionary                 ## tuning.villains.<id>
var _all: Dictionary               ## tuning.villains
var _rest := {}                    ## rig name -> resting transform
var _model: Node3D
var _time := 0.0
var _goal := Vector3.ZERO
var _stuck := 0.0
var _leg := 0                      ## 0 walking in, 1 at the door, 2 gone in
var _done := false
var _talk := 0.0
var _begun := false
var _seen_hits := {}
var perch_y := -1.0                ## at 0 or more: held at this height, no gravity (the cat on the bench)
var exit_pace := 1.6
var plug: Plug                     ## the string lights' socket
var _leave_in := 0.0
var _ghost := true                 ## walks through walls: in and out of the closet


func setup(m: Main, vid: String, hud: VillainUi, d: VillainDoor) -> void:
	main = m
	id = vid
	ui = hud
	door = d
	_all = m.data.tuning.villains
	_t = _all[vid]
	collision_layer = 0
	collision_mask = 0
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = float(_t.radius)
	cap.height = float(_t.height)
	cs.shape = cap
	cs.position.y = float(_t.height) / 2.0
	add_child(cs)
	var skin := Area3D.new()       # feels what you throw
	skin.collision_layer = 0
	skin.collision_mask = Part.LAYER
	var ss := CollisionShape3D.new()
	var ball := CapsuleShape3D.new()
	ball.radius = float(_t.radius) + 0.2
	ball.height = float(_t.height) + 0.3
	ss.shape = ball
	skin.add_child(ss)
	skin.position.y = float(_t.height) / 2.0
	skin.body_entered.connect(_touched)
	add_child(skin)
	_model = load_model(_t.model)
	_model.scale = Vector3.ONE * float(_t.scale)
	add_child(_model)
	for n in _model.find_children("*", "Node3D", true, false):
		if not n is MeshInstance3D:
			rig[n.name] = n
			_rest[n.name] = n.transform
	add_to_group(&"villains")
	visible = false
	_build()


static var _scenes := {}


## The model with every material swapped for a toon one, glowing where the name says _glow.
static func load_model(file: String) -> Node3D:
	var path := MODELS % file
	var scene := _scenes.get(path) as PackedScene
	if scene == null:
		scene = load(path) as PackedScene
		_scenes[path] = scene
	var n: Node3D = scene.instantiate()
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var mesh := (mi as MeshInstance3D).mesh
		for s in mesh.get_surface_count():
			var src := mesh.surface_get_material(s) as StandardMaterial3D
			(mi as MeshInstance3D).set_surface_override_material(s, Toon.mat(src.albedo_color, 2.0 if String(src.resource_name).ends_with("_glow") else 0.0))
	return n


## Nodes the subclass wants besides the model.
func _build() -> void:
	pass


## The visit starts: step out of the closet. Subclasses add their own entrance and call super.
func begin() -> void:
	_begun = true
	visible = true
	_ghost = true
	collision_mask = 0
	global_position = door.IN
	rotation.y = PI / 2.0
	_leg = 0
	age = 0.0
	ui.banner(title, tr("VIL_JOB_" + id.to_upper()), tint)
	ui.tag(id, title, "", tint)
	tell(&"arrive")


func tell(what: StringName, info := {}) -> void:
	main.events.tell(StringName("%s_%s" % [id, what]), global_position, info)


# ---------------------------------------------------------------- speaking

## A random line of a pool in villains.csv: bubble, subtitle and a bark.
func say(pool: String) -> void:
	say_text(main._line(pool))


func say_text(text: String) -> void:
	ui.say(self, text)
	_talk = 0.5 + text.length() * 0.04
	if not voice.is_empty():
		main.sound.play(voice[main.rng.randi_range(0, voice.size() - 1)], global_position)


func bubble_point() -> Vector3:
	return global_position + Vector3(0, head_height, 0)


# ---------------------------------------------------------------- walking

func _physics_process(delta: float) -> void:
	if _done or not _begun:
		return
	_time += delta
	age += delta
	_talk = maxf(0.0, _talk - delta)
	if perch_y >= 0.0:
		velocity.y = 0.0
		position.y = perch_y
	elif _ghost:
		velocity.y = 0.0
		position.y = 0.05
		if not (leaving and _leg == 1) and global_position.x > door.OUT.x - 0.05:
			_ghost = false
			collision_mask = Part.WORLD
	else:
		velocity.y = 0.0 if is_on_floor() else velocity.y + get_gravity().y * delta
	if leaving:
		_exit(delta)
	else:
		_step(delta)
		if _leave_in > 0.0:
			_leave_in -= delta
			if _leave_in <= 0.0:
				leave()
		if age > float(_all.visit_time):
			leave()
	move_and_slide()
	_animate(delta)


## What this visitor does each physics frame while it stays.
func _step(_delta: float) -> void:
	pass


func _animate(_delta: float) -> void:
	pass


## Head for a place, round the end of the bench when it is in the way. False once there.
func walk(to: Vector3, speed: float) -> bool:
	var z := global_position.z
	var mid := Room.BENCH.z
	if (z < mid) != (to.z < mid) and absf(to.z - mid) > 0.8 and global_position.x > -5.0:
		if global_position.x < 4.0:
			to = Vector3(4.9, 0, -2.4 if z < mid else 0.3)
		else:
			to = Vector3(4.9, 0, -2.5 if z > mid else 0.3)
	var dir := Vector3(to.x - global_position.x, 0, to.z - global_position.z)
	if dir.length() < 0.25:
		velocity.x = 0.0
		velocity.z = 0.0
		return false
	dir = dir.normalized()
	velocity.x = dir.x * speed
	velocity.z = dir.z * speed
	turn_to(global_position + dir, 0.12)
	if speed > 0.0 and Vector2(get_real_velocity().x, get_real_velocity().z).length() < speed * 0.2:
		_stuck += get_physics_process_delta_time()
	else:
		_stuck = 0.0
	return true


func turn_to(at: Vector3, rate := 0.15) -> void:
	var d := at - global_position
	rotation.y = lerp_angle(rotation.y, atan2(d.x, d.z), rate)


func flat_to(at: Vector3) -> float:
	return Vector2(at.x - global_position.x, at.z - global_position.z).length()


func player() -> Vector3:
	return main.elf.global_position if not main.away else Room.START


## Time to go: out through the closet. Safe to call twice.
func leave() -> void:
	if leaving or _done:
		return
	leaving = true
	_leg = 0
	_goal = door.OUT
	_on_leave()


func _on_leave() -> void:
	pass


func _exit(_delta: float) -> void:
	match _leg:
		0:
			if not walk(door.OUT, float(_t.speed) * exit_pace) or _stuck > 3.0:
				_leg = 1
				_ghost = true
				collision_mask = 0
				door.open(1.2, 0.4)
		1:
			if not walk(door.IN, float(_t.speed) * 1.2) or global_position.x < door.IN.x + 0.2:
				finish()


## The visit is over, one way or another. Idempotent.
func finish() -> void:
	if _done:
		return
	_done = true
	_undo()
	ui.tag_remove(id)
	if _begun:
		tell(&"left")
	door.shut()
	gone.emit(self)
	queue_free()


## Put back everything this visitor changed.
func _undo() -> void:
	pass


# ---------------------------------------------------------------- being hit

func _touched(b: Node3D) -> void:
	if _done or leaving or not b is Part:
		return
	var p := (b as Part).root()
	if p.is_queued_for_deletion() or p == main.magic.held:
		return
	var key := p.get_instance_id()
	if float(_seen_hits.get(key, -9.0)) > _time - 0.6:
		return
	_seen_hits[key] = _time
	var v := p.fast if p.fast.length() > p.linear_velocity.length() else p.linear_velocity
	_struck(p, v)


## A part touched this visitor at velocity `v`.
func _struck(_p: Part, _v: Vector3) -> void:
	pass


func thrown(v: Vector3) -> bool:
	return v.length() >= float(_t.hit_speed)


## They lose: big moment, then they go.
func beaten(stay := 0.0) -> void:
	if leaving or _done or beaten_by_player:
		return
	beaten_by_player = true
	tell(&"beaten")
	main.sound.ui("airhorn")
	main.sound.ui("yay")
	main.hud.flash(Ui.GOLD)
	main.comedy.burst(global_position + Vector3(0, 2.4, 0), 90, Comedy._party(), 5.0)
	main.events.say("VIL_BEATEN_" + id.to_upper(), 3.0)
	main._say(main._line("VIL_G_BEATEN_" + id.to_upper()))
	if stay > 0.0:
		_leave_in = stay
	else:
		leave()


# ---------------------------------------------------------------- animation helpers

## Pose a rig pivot: rest rotation plus `by`, eased.
func pose(part: String, by: Vector3, rate := 14.0, delta := 0.016) -> void:
	var n: Node3D = rig.get(part)
	if n == null:
		return
	var r: Transform3D = _rest[part]
	var want := r.basis.get_euler() + by
	n.rotation = n.rotation.lerp(want, 1.0 - exp(-rate * delta))


func rest_of(part: String) -> Transform3D:
	return _rest[part]


func put(part: String, offset: Vector3, rate := 14.0, delta := 0.016) -> void:
	var n: Node3D = rig.get(part)
	if n != null:
		n.position = n.position.lerp((_rest[part] as Transform3D).origin + offset, 1.0 - exp(-rate * delta))


## Turn a pivot (a head) to look at the player, within a limit.
func look_at_player(part: String, limit := 0.9, delta := 0.016) -> void:
	var n: Node3D = rig.get(part)
	if n == null:
		return
	var d := player() - global_position
	var diff := wrapf(atan2(d.x, d.z) - rotation.y, -PI, PI)
	var want := clampf(diff, -limit, limit)
	n.rotation.y = lerp_angle(n.rotation.y, want, 1.0 - exp(-8.0 * delta))


func jaw_flap(open: float, delta: float) -> void:
	pose("jaw", Vector3(open * (0.4 + 0.5 * absf(sin(_time * 18.0))) if _talk > 0.0 else open * 0.1, 0, 0), 20.0, delta)
