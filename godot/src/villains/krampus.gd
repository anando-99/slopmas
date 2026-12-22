class_name Krampus
extends Villain
## Austrian folklore, now a middle manager with a KPI for naughty people. Hunts you slowly, stomping, and bags you.
## Counters: three thrown hits, or a lump of coal. Design: design/gdd/villains.md

enum S { ENTER, HUNT, STAGGER, GRAB, CARRY, COAL, DONE }

var state := S.ENTER
var hits := 0
var _stomp := 0.0
var _pickup := 0.0                 ## seconds until he has the sack again; no catching meanwhile
var _stagger := 0.0
var _grab := 0.0
var _carry_to := Vector3.ZERO
var _carry_left := 0.0
var _carried := false
var _froze := false
var _muffled := false
var _bagged := false
var _coal: Array[Part] = []
var _sack_home: Transform3D
var _sack_out := false
var _cheer := 0.0


func _build() -> void:
	title = tr("VIL_NAME_KRAMPUS")
	tint = Color("e0703a")
	voice = ["vil_k_0", "vil_k_1", "vil_k_2", "vil_k_3"]
	head_height = float(_t.scale) * 3.4
	_sack_home = _rest["sack"]


func begin() -> void:
	super.begin()
	door.bang()
	main.comedy.burst(door.OUT + Vector3(0, 1.2, 0), 40, [Color("2a1a3a"), Color("5a3a7a"), Color("8a8a96")], 2.5)
	main.elf.shake()
	state = S.ENTER
	say("VIL_K_ARRIVE")
	_drop_coal()


func _drop_coal() -> void:
	for i in int(_t.coal):
		var at := Vector3(clampf(player().x, -3.4, 2.0) + (float(i) - 0.5) * 0.55, 1.1, Room.BENCH.z + 0.25)
		var c := main.factory.make("coal", at)
		_coal.append(c)
		main.comedy.burst(at, 8, [Color("ffd91a"), Color.WHITE], 1.2)


func _step(delta: float) -> void:
	_stomp -= delta
	_pickup = maxf(0.0, _pickup - delta)
	match state:
		S.ENTER:
			_walk_stomping(door.OUT + Vector3(1.4, 0, 0.2), float(_t.speed) * 1.4)
			if flat_to(door.OUT + Vector3(1.4, 0, 0.2)) < 0.4:
				state = S.HUNT
		S.HUNT:
			if _pickup > 0.0:
				velocity.x = 0.0
				velocity.z = 0.0
				if _pickup <= delta:
					_take_sack()
			else:
				_walk_stomping(player(), float(_t.speed) * (1.0 + float(_t.angry_speed) * hits))
				if flat_to(player()) < float(_t.catch) and not main.elf.frozen and not main.away:
					_catch()
		S.STAGGER:
			velocity.x *= 0.9
			velocity.z *= 0.9
			_stagger -= delta
			if _stagger <= 0.0:
				state = S.HUNT
		S.GRAB:
			velocity.x = 0.0
			velocity.z = 0.0
			turn_to(player())
			_grab -= delta
			if _grab <= 0.0:
				_bag()
		S.CARRY:
			_carry(delta)
		S.COAL:
			velocity.x = 0.0
			velocity.z = 0.0
			_cheer += delta
		S.DONE:
			velocity.x = 0.0
			velocity.z = 0.0


## Walk, and shake the room with every foot he puts down.
func _walk_stomping(to: Vector3, speed: float) -> void:
	if not walk(to, speed):
		return
	if _stomp <= 0.0:
		_stomp = float(_t.stomp_gap) / (speed / float(_t.speed))
		_stomp_down()


func _stomp_down() -> void:
	main.sound.play("vil_k_stomp", global_position)
	main.elf.shake()
	if age > 0.5 and int(age / float(_t.stomp_gap)) % 2 == 0:
		main.sound.play("vil_k_bells", global_position + Vector3(0, 1.5, 0))
	for p: Part in get_tree().get_nodes_in_group(&"parts"):     # the bench rattles
		if p.hinged_to == null and not p.covered and p.global_position.distance_to(global_position) < float(_t.rattle):
			p.apply_central_impulse(Vector3(0, 0.9 * p.mass, 0))


# ---------------------------------------------------------------- the sack

func _body() -> BodyMods:
	for f in main.features:
		if f is Punish:
			return (f as Punish).body
	return null


func _catch() -> void:
	state = S.GRAB
	_grab = 0.7
	var b := _body()
	if b != null:
		b.set_source(&"krampus", {"frozen": true})
		b.apply(main.elf)
	else:
		main.elf.frozen = true
	_froze = true
	main.magic.let_go()
	main.wrapping.let_go()
	say("VIL_K_CATCH")


func _bag() -> void:
	state = S.CARRY
	_bagged = true
	_carried = true
	_muffled = true
	ui.sack(true, tr("VIL_K_INSIDE"))
	main.sound.muffle(true)
	main.sound.ui("vil_k_sack")
	var from := player()
	var spots: Array[Vector3] = [Vector3(-5.0, 0, 3.4), Vector3(5.0, 0, 3.4), Vector3(4.9, 0, -2.4), Vector3(-5.0, 0, -2.6)]
	spots.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_to(from) > b.distance_to(from))
	_carry_to = spots[0]
	_carry_left = float(_t.sack_time)
	say("VIL_K_CARRY")


func _carry(delta: float) -> void:
	_carry_left -= delta
	var speed := maxf(global_position.distance_to(_carry_to) / maxf(_carry_left, 0.3), 1.0)
	_walk_stomping(_carry_to, minf(speed, 6.0))
	main.elf.global_position = global_position + Vector3(0, 0.0, 0)
	main.elf.velocity = Vector3.ZERO
	if _carry_left <= 0.0 or flat_to(_carry_to) < 0.35:
		_dump()


func _dump() -> void:
	state = S.DONE
	_carried = false
	_unbag()
	var out := global_basis.z
	main.elf.global_position = global_position + out * 0.9 + Vector3(0, 0.1, 0)
	main.elf.shove(out * 6.5 + Vector3(0, 1.5, 0))
	main.elf.throw_arms_up()
	main.sound.play("vil_k_dump", global_position)
	main.hud.flash(Color("ff4020"), 0.25)
	_penalty()
	tell(&"won")
	say("VIL_K_WON")
	_leave_in = 3.0


func _unbag() -> void:
	if _muffled:
		main.sound.muffle(false)
		_muffled = false
	ui.sack(false)
	if _froze:
		_froze = false
		var b := _body()
		if b != null:
			b.clear_source(&"krampus")
			b.apply(main.elf)
		else:
			main.elf.frozen = false


## Some presents off the count, or time off the clock.
func _penalty() -> void:
	var lost := mini(int(_t.presents_lost), int(main.shift.stats.accepted))
	if lost > 0:
		main.shift.stats.accepted -= lost
		main.hud.say(tr("VIL_K_LOST_PRESENTS").format({"n": lost}), 3.0)
	else:
		var secs := minf(float(_t.clock_lost), maxf(main.shift.time_left() - 5.0, 0.0))
		main.shift.elapsed += secs
		main.hud.say(tr("VIL_K_LOST_TIME").format({"n": int(secs)}), 3.0)


func _drop_sack() -> void:
	if _sack_out:
		return
	var sack: Node3D = rig["sack"]
	_sack_out = true
	sack.reparent(get_parent(), true)
	var to := sack.global_position - Vector3(0, 0.7 * float(_t.scale), 0)
	var tw := sack.create_tween().set_parallel()
	tw.tween_property(sack, "global_position", Vector3(to.x, maxf(to.y, 0.02), to.z) - global_basis.z * 0.3, 0.3).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	tw.tween_property(sack, "rotation:x", -1.3, 0.3)
	main.sound.play("vil_k_flop", global_position)


func _take_sack() -> void:
	if not _sack_out:
		return
	var sack: Node3D = rig["sack"]
	sack.reparent(rig["body"], false)
	sack.transform = _sack_home
	_sack_out = false
	main.sound.play("vil_k_bells", global_position)


# ---------------------------------------------------------------- hits and coal

func _struck(p: Part, v: Vector3) -> void:
	if state in [S.GRAB, S.CARRY, S.COAL, S.DONE]:
		return
	if p.id == "coal":
		_love_coal(p)
		return
	if state == S.STAGGER or not thrown(v):
		return
	hits += 1
	tell(&"hit", {"hits": hits})
	main.comedy.burst(global_position + Vector3(0, 2.0, 0), 20, [Color("ffe14d"), Color.WHITE], 2.5)
	main.sound.play("vil_k_flinch", global_position)
	velocity += Vector3(v.x, 0, v.z).limit_length(3.0)
	_drop_sack()
	if hits >= int(_t.hits):
		say("VIL_K_DEFEAT")
		beaten()
		return
	state = S.STAGGER
	_stagger = 0.9
	_pickup = float(_t.pickup)
	ui.tag(id, title, tr("VIL_K_OFFENDED").format({"n": hits, "of": int(_t.hits)}), tint)
	say("VIL_K_HIT%d" % hits)


func _love_coal(p: Part) -> void:
	state = S.COAL
	_cheer = 0.0
	p.discard()
	_coal.erase(p)
	_take_sack()
	main.sound.play("vil_k_happy", global_position)
	say("VIL_K_COAL")
	main.comedy.burst(global_position + Vector3(0, 2.4, 0), 40, [Color("ffd91a"), Color("ff7ad1"), Color.WHITE], 3.0)
	beaten(float(_t.coal_dance))


func _on_leave() -> void:
	if not beaten_by_player and not _bagged:
		say("VIL_K_GIVEUP")


func _undo() -> void:
	_unbag()
	for c in _coal:
		if is_instance_valid(c) and c != main.magic.held:
			c.discard()
	_coal.clear()
	if _sack_out and is_instance_valid(rig["sack"]):
		(rig["sack"] as Node3D).queue_free()


# ---------------------------------------------------------------- body

func _animate(delta: float) -> void:
	var pace := Vector2(velocity.x, velocity.z).length()
	var step := sin(_time * (3.4 + pace * 1.2))
	var walking := pace > 0.2
	var lean := 0.0
	var arms := Vector3.ZERO
	match state:
		S.HUNT, S.ENTER:
			lean = 0.2 if not _pickup > 0.0 else 0.8
			arms = Vector3(0.2, 0, 0)
		S.GRAB:
			lean = 0.35
			arms = Vector3(-1.5, 0, 0)
		S.CARRY:
			lean = 0.1
			arms = Vector3(-0.3, 0, 0)
		S.STAGGER:
			lean = -0.35
			arms = Vector3(-0.4, 0, 1.2)
		S.COAL:
			lean = -0.1
			arms = Vector3(-2.6 + sin(_cheer * 8.0) * 0.3, 0, 0)
	pose("body", Vector3(lean, 0, step * 0.05 if walking else 0.0), 10.0, delta)
	put("body", Vector3(0, absf(step) * 0.07 if walking else 0.0, 0), 20.0, delta)
	for i in 2:
		var s := 1.0 if i == 0 else -1.0
		var tag := "l" if i == 0 else "r"
		pose("leg_" + tag, Vector3(step * s * 0.55 if walking else 0.0, 0, 0), 16.0, delta)
		pose("arm_" + tag, Vector3(arms.x - step * s * 0.3 * float(walking), 0, arms.z * s), 12.0, delta)
	look_at_player("head", 0.8, delta)
	pose("tongue", Vector3(sin(_time * 5.0) * 0.18, 0, sin(_time * 3.1) * 0.3), 8.0, delta)
	jaw_flap(0.35, delta)
	if rig.has("sack") and not _sack_out:
		var big := 1.3 if _carried else 1.0
		rig["sack"].scale = rig["sack"].scale.lerp(Vector3.ONE * big, 1.0 - exp(-10.0 * delta))
		pose("sack", Vector3(0, 0, sin(_time * 14.0) * 0.12 if _carried else 0.0), 20.0, delta)
