class_name Kevin
extends CharacterBody3D
## Your coworker. Steals what you are building, walks it to the Grinder, giggles. Can be hit with things.
## Design: design/gdd/kevin.md

enum Mood { LOITER, SNEAK, FLEE, BONKED }

const DROP := Vector3(3.3, 0, -2.85)      ## where he stands to feed the belt
const HANGOUT := [Vector3(-3.6, 0, 3.2), Vector3(0.6, 0, 3.4), Vector3(5.3, 0, 1.6), Vector3(-5.6, 0, 0.6), Vector3(0.5, 0, 0.6)]

var mood := Mood.LOITER
var loot: Part:
	get:
		return loot if is_instance_valid(loot) and not loot.is_queued_for_deletion() else null
var working := false

var _t: Dictionary
var _events: Events
var _magic: ElfMagic
var _factory: PartFactory
var _rng: RandomNumberGenerator
var _day := 0
var _next := 0.0                   ## seconds to the next theft
var _left := 0.0                   ## seconds to the next change of mind
var _goal := Vector3.ZERO
var _stuck := 0.0
var _time := 0.0
var _body: Node3D
var _arms: Array[Node3D] = []
var _legs: Array[Node3D] = []
var _hat: Node3D


func setup(factory: PartFactory, ev: Events, magic: ElfMagic, rng: RandomNumberGenerator) -> void:
	_t = factory.data.tuning.kevin
	_factory = factory
	_events = ev
	_magic = magic
	_rng = rng
	collision_layer = 0
	collision_mask = Part.WORLD
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.24
	cap.height = 1.1
	cs.shape = cap
	cs.position.y = 0.55
	add_child(cs)
	var skin := Area3D.new()       # feels what you throw at him
	skin.collision_layer = 0
	skin.collision_mask = Part.LAYER
	var ss := CollisionShape3D.new()
	var ball := CapsuleShape3D.new()
	ball.radius = 0.42
	ball.height = 1.4
	ss.shape = ball
	skin.add_child(ss)
	skin.position.y = 0.7
	skin.body_entered.connect(_on_touched)
	add_child(skin)
	_build()


## The face on every Employee of the Month frame. `flat` squashes it onto the wall.
static func face(to: Node3D, at: Vector3, size: float, flat := 1.0) -> Node3D:
	var f := Node3D.new()
	f.position = at
	f.scale = Vector3(size, size, size * flat)
	to.add_child(f)
	var ball := SphereMesh.new()
	Toon.blob(f, ball, Vector3(1.0, 0.86, 0.9), Vector3.ZERO, Color("f6c9a0"))
	for s: float in [-1.0, 1.0]:
		var ear := Toon.blob(f, ball, Vector3(0.5, 0.2, 0.16), Vector3(s * 0.58, 0.02, 0), Color("f6c9a0"))
		ear.rotation.z = s * 0.35
		Toon.blob(f, ball, Vector3(0.36, 0.4, 0.2), Vector3(s * 0.19, 0.1, 0.36), Color.WHITE)
		Toon.blob(f, ball, Vector3(0.13, 0.14, 0.1), Vector3(s * 0.19 + 0.06 * s, 0.1 + 0.07 * s, 0.46), Color("141414"))   # they point where they like
	Toon.blob(f, ball, Vector3(0.22, 0.2, 0.26), Vector3(0, -0.06, 0.46), Color("ef9a86"))
	Toon.blob(f, ball, Vector3(0.5, 0.14, 0.12), Vector3(0, -0.24, 0.36), Color("7a2230"))
	for s: float in [-0.07, 0.07]:
		Toon.blob(f, BoxMesh.new(), Vector3(0.11, 0.12, 0.05), Vector3(s, -0.22, 0.43), Color("fdf6dc"))
	return f


func _build() -> void:
	_body = Node3D.new()
	add_child(_body)
	var ball := SphereMesh.new()
	var tube := CylinderMesh.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	Toon.blob(_body, ball, Vector3(0.46, 0.5, 0.4), Vector3(0, 0.48, 0), Color("3fae49"))
	Toon.blob(_body, tube, Vector3(0.5, 0.04, 0.44), Vector3(0, 0.4, 0), Color("3a2415"))
	Toon.blob(_body, BoxMesh.new(), Vector3(0.1, 0.09, 0.04), Vector3(0, 0.4, 0.22), Color("f2c21a"))
	face(_body, Vector3(0, 0.88, 0), 0.5)
	_hat = Node3D.new()
	_hat.position = Vector3(0, 1.07, 0)
	_body.add_child(_hat)
	Toon.blob(_hat, tube, Vector3(0.46, 0.04, 0.44), Vector3(0, 0, 0), Color("fafafa"))
	Toon.blob(_hat, cone, Vector3(0.4, 0.24, 0.38), Vector3(0, 0.24, 0), Color("d0202a"))
	Toon.blob(_hat, ball, Vector3(0.13, 0.13, 0.13), Vector3(0, 0.5, 0), Color("fafafa"))
	for s: float in [-1.0, 1.0]:
		var arm := Node3D.new()
		arm.position = Vector3(s * 0.2, 0.6, 0)
		_body.add_child(arm)
		Toon.blob(arm, tube, Vector3(0.1, 0.17, 0.1), Vector3(0, -0.17, 0), Color("3fae49"))
		Toon.blob(arm, ball, Vector3(0.15, 0.15, 0.15), Vector3(0, -0.37, 0), Color("f2c21a"))
		_arms.append(arm)
		var leg := Node3D.new()
		leg.position = Vector3(s * 0.11, 0.3, 0)
		_body.add_child(leg)
		Toon.blob(leg, tube, Vector3(0.11, 0.12, 0.11), Vector3(0, -0.12, 0), Color("d0202a"))
		Toon.blob(leg, ball, Vector3(0.16, 0.12, 0.28), Vector3(0, -0.24, 0.05), Color("3a2415"))
		_legs.append(leg)


func start(day: int) -> void:
	working = true
	_day = day
	_next = _t.first
	_loiter()


func stop() -> void:
	working = false
	loot = null
	_loiter()


## Right now. For the red button.
func hurry() -> void:
	_next = 0.0


## Stand where the player can see him and do the only dance he knows, for a while. No stealing meanwhile.
func dance(secs: float) -> void:
	if mood != Mood.LOITER:
		return
	var best := HANGOUT[0]
	for at: Vector3 in HANGOUT:
		if absf(at.distance_to(_boss()) - 3.5) < absf(best.distance_to(_boss()) - 3.5):
			best = at
	_goal = best
	_left = secs
	_next = maxf(_next, secs + 3.0)


func _loiter() -> void:
	mood = Mood.LOITER
	loot = null
	_left = _rng.randf_range(4.0, 8.0)
	var spots := HANGOUT.filter(func(at: Vector3) -> bool: return at.distance_to(_boss()) > 2.0)
	_goal = spots[_rng.randi_range(0, spots.size() - 1)]


func _boss() -> Vector3:
	return Vector3(_magic.camera.global_position.x, 0, _magic.camera.global_position.z)


func _physics_process(delta: float) -> void:
	_time += delta
	velocity.y = 0.0 if is_on_floor() else velocity.y + get_gravity().y * delta
	var speed := 0.0
	match mood:
		Mood.LOITER:
			_left -= delta
			_next -= delta * float(working)
			if _walk(_goal, 1.2):
				speed = 1.2
			var gap := global_position - _boss()
			if Vector2(gap.x, gap.z).length() < 1.1:       # he is annoying, not a wall
				velocity += Vector3(gap.x, 0, gap.z).normalized() * 2.0
			if working and _next <= 0.0:
				_pick_loot()
			elif _left <= 0.0:
				if working and _bananas() < int(_t.max_bananas) and _rng.randf() < 0.4:
					_factory.make("banana", global_position + Vector3(0, 0.3, 0))
					_events.tell(&"littered", global_position)
				_loiter()
		Mood.SNEAK:
			if loot == null or loot.covered or _magic.held == loot or loot.global_position.y > 2.2:
				_give_up()
			elif _flat(loot.global_position) < float(_t.reach):
				mood = Mood.FLEE
				_stuck = 0.0
				_events.tell(&"stolen", global_position, {"part": loot})
			else:
				speed = _t.sneak_speed
				_walk(loot.global_position, speed)
		Mood.FLEE:
			speed = _t.flee_speed
			if loot == null or loot.covered:
				_give_up()
			elif _magic.held == loot:
				_events.tell(&"snatched", global_position)
				_give_up()
			elif not _walk(DROP, speed) or _flat(DROP) < 0.35:
				_deliver()
			else:
				_carry()
		Mood.BONKED:
			velocity.x *= 0.9
			velocity.z *= 0.9
			_left -= delta
			if _left <= 0.0:
				_next = _pause()
				_loiter()
	if mood != Mood.BONKED:
		_watch_step()
		if speed > 0.0 and Vector2(get_real_velocity().x, get_real_velocity().z).length() < 0.25:
			_stuck += delta
			if _stuck > 2.0:
				_give_up()
		else:
			_stuck = 0.0
	move_and_slide()
	_animate(delta)


func _pause() -> float:
	return maxf(14.0, float(_t.every) - float(_t.every_less) * _day)


func _give_up() -> void:
	_stuck = 0.0
	_next = _pause() * 0.5
	_loiter()


func _flat(at: Vector3) -> float:
	return Vector2(at.x - global_position.x, at.z - global_position.z).length()


## Head for a place, round the end of the bench when it is in the way. False once he is there.
func _walk(to: Vector3, speed: float) -> bool:
	var z := global_position.z
	var mid := Room.BENCH.z
	if (z < mid) != (to.z < mid) and absf(to.z - mid) > 0.7:
		if global_position.x < 3.9:
			to = Vector3(4.6, 0, -2.6 if z < mid else 0.1)
		else:
			to = Vector3(4.6, 0, -2.7 if z > mid else 0.3)
	var dir := Vector3(to.x - global_position.x, 0, to.z - global_position.z)
	if dir.length() < 0.25:
		velocity.x = 0.0
		velocity.z = 0.0
		return false
	dir = dir.normalized()
	velocity.x = dir.x * speed
	velocity.z = dir.z * speed
	rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), 0.15)
	return true


## The more work went into it, the more he wants it. On Monday he only takes loose parts.
func _pick_loot() -> void:
	if not Conductor.ask(&"kevin", "steal"):
		_next = float(_t.get("retry", 4.0))
		return
	var best := -1.0
	for p: Part in get_tree().get_nodes_in_group(&"parts"):
		var r := p.root()
		if r == _magic.held or r.covered or r.global_position.z < -2.6 or r.global_position.y > 2.0 or r.global_position.x > 6.4:
			continue
		if (r.toy != "" and _day < 1) or (r.is_present() and _day < 2) or r.id == "banana":
			continue
		var score := r.kinds.size() * 2.0 + float(r.is_present()) * 5.0 + _rng.randf()
		if score > best:
			best = score
			loot = r
	if loot == null:
		_next = 8.0
		return
	mood = Mood.SNEAK
	_stuck = 0.0
	_events.tell(&"sneaking", global_position)


func _carry() -> void:
	var hold := global_position + Vector3(0, 1.75 - 0.1 * absf(sin(_time * 14.0)), 0)
	loot.linear_velocity = ((hold - loot.global_position) * 12.0).limit_length(9.0)
	loot.angular_velocity *= 0.8


## Onto the belt, just before the teeth: there are two seconds left to save it.
func _deliver() -> void:
	var belt := Room.BELT + Vector3(3.8, Conveyor.TOP + 0.45, 0)
	var away := belt - loot.global_position
	loot.linear_velocity = Vector3(away.x, 1.0, away.z) * 2.0
	_events.tell(&"heist", global_position)
	_next = _pause()
	_loiter()


func _bananas() -> int:
	return get_tree().get_nodes_in_group(&"slippery").size()


func _watch_step() -> void:
	if mood == Mood.LOITER:
		return                     # he knows where he put them
	for p: Part in get_tree().get_nodes_in_group(&"slippery"):
		if p != loot and p.global_position.y < 0.3 and _flat(p.global_position) < 0.4:
			p.linear_velocity = Vector3(velocity.x, 2.0, velocity.z)
			_events.tell(&"kevin_slipped", global_position)
			_fall()
			return


func _on_touched(b: Node3D) -> void:
	if not b is Part or mood == Mood.BONKED:
		return
	var p := (b as Part).root()
	var v := p.fast if p.fast.length() > p.linear_velocity.length() else p.linear_velocity
	if p == loot or p == _magic.held or v.length() < float(_t.bonk_speed):
		return
	velocity += Vector3(v.x, 0, v.z).limit_length(4.0)
	_events.tell(&"bonked", global_position)
	_fall()


func _fall() -> void:
	mood = Mood.BONKED
	loot = null
	_stuck = 0.0
	_left = _t.bonk_time


func _animate(delta: float) -> void:
	var pace := Vector2(velocity.x, velocity.z).length()
	var step := sin(_time * 14.0)
	var lie := 1.0 if mood == Mood.BONKED else 0.0
	_body.rotation.x = lerp_angle(_body.rotation.x, -PI / 2.0 * lie + (0.35 if mood == Mood.SNEAK else 0.0), 1.0 - exp(-12.0 * delta))
	_body.position.y = lerpf(_body.position.y, 0.28 * lie + (absf(step) * 0.09 if pace > 0.3 else 0.0), 0.5)
	_hat.rotation.z = sin(_time * 5.0) * 0.12
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		var swing := step * s * 0.8 if pace > 0.3 else 0.0
		_legs[i].rotation.x = swing if lie == 0.0 else sin(_time * 22.0 + i * PI) * 0.6
		var arm := Vector3(-swing, 0, s * 0.25)
		if mood == Mood.FLEE:
			arm = Vector3(PI, 0, s * -0.1)
		elif mood == Mood.SNEAK:   # tiptoe, paws up
			arm = Vector3(-1.5 + step * 0.15, 0, s * 0.1)
		elif lie > 0.0:
			arm = Vector3(sin(_time * 20.0 + i * 2.0), 0, s * 1.4)
		elif pace < 0.3:           # the only dance he knows
			arm = Vector3(-1.2 + sin(_time * 7.0) * 0.9 * s, 0, s * (0.5 + 0.3 * sin(_time * 7.0)))
		_arms[i].rotation = _arms[i].rotation.lerp(arm, 1.0 - exp(-16.0 * delta))
	_body.rotation.z = sin(_time * 7.0) * 0.16 if pace < 0.3 and lie == 0.0 else 0.0
