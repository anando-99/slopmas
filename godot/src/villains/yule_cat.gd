class_name YuleCat
extends Villain
## Icelandic folklore: an enormous smug cat squeezes in, sits on whatever you need most and pushes your things off one at a time,
## looking you in the eye. Thrown things only annoy it. A fish makes it leave. Design: design/gdd/villains.md

enum S { ENTER, WALK, HOP, SIT, CHASE, HAPPY }

var state := S.ENTER
var annoyed := 0
var pushed := 0
var seat_kind := ""                ## bench, table or chute
var _seat := Vector3.ZERO
var _push := 0.0
var _swat := 0.0
var _victim: Part
var _fish: Part
var _fish_seen := Vector3.ZERO
var _block: StaticBody3D
var _block_shape: CollisionShape3D
var _sit := 0.0                    ## 0 standing, 1 loafing
var _hop: Tween
var _begged := 0.0
var _purr := 0.0


func _build() -> void:
	title = tr("VIL_NAME_CAT")
	tint = Color("ffb060")
	voice = ["vil_c_0", "vil_c_1", "vil_c_2", "vil_c_3"]
	head_height = float(_t.scale) * 2.7
	_block = StaticBody3D.new()    # a body of its own: a character would bump into its own child
	_block.collision_layer = Part.WORLD
	_block_shape = CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = GameData.vec(_t.block)
	_block_shape.shape = box
	_block_shape.position.y = box.size.y / 2.0
	_block_shape.disabled = true
	_block.add_child(_block_shape)


func begin() -> void:
	super.begin()
	main.add_child(_block)
	state = S.ENTER
	door.open(0.9, 1.4)
	main.sound.play("vil_c_creak", door.OUT)
	say("VIL_C_ARRIVE")
	_seat = _pick_seat()
	_spawn_fish()


## Whatever you need most: the table when you are wrapping, the chute when something is ready to ship, else the bench.
func _pick_seat() -> Vector3:
	var presents := 0
	for p: Part in get_tree().get_nodes_in_group(&"parts"):
		if p.is_present() and p.hinged_to == null:
			presents += 1
	var holding := main.magic.held != null and (main.magic.held.is_present() or main.magic.held.toy != "")
	if main.wrapping.toy != null or (main.rng.randf() < 0.3 and presents == 0):
		seat_kind = "table"
		return Vector3(Room.TABLE.x, Room.TABLE.y, Room.TABLE.z)
	if presents > 0 or holding:
		seat_kind = "chute"
		return Vector3(float(_t.chute_x), 0.0, Room.CHUTE.z)
	seat_kind = "bench"
	return Vector3(clampf(player().x, -3.6, 2.2), Room.BENCH.y, Room.BENCH.z)


func _spawn_fish() -> void:
	var at := Vector3(clampf(player().x, -3.4, 1.8) - 1.0, 1.0, Room.BENCH.z + 0.2)
	if seat_kind == "bench" and absf(at.x - _seat.x) < 1.6:
		at.x = _seat.x - 2.3 if _seat.x > -1.0 else _seat.x + 2.3
	_fish = main.factory.make("fish", at)
	main.comedy.burst(at, 12, [Color("6699b3"), Color.WHITE], 1.4)


func _step(delta: float) -> void:
	_push -= delta
	_swat = maxf(0.0, _swat - delta)
	_purr = maxf(0.0, _purr - delta)
	var fish := _find_fish()
	if fish != null:
		_fish_seen = fish.global_position
	elif _fish != null and not is_instance_valid(_fish):
		_fish = null
	match state:
		S.ENTER:
			var out := door.OUT + Vector3(1.0, 0, 0)
			walk(out, float(_t.speed) * 0.5)
			if flat_to(out) < 0.5:
				state = S.WALK
		S.WALK:
			var spot := _seat_approach()
			if not walk(spot, float(_t.speed)) or _stuck > 2.5:
				_hop_up()
		S.HOP:
			velocity = Vector3.ZERO
		S.SIT:
			velocity = Vector3.ZERO
			turn_to(player(), 0.06)
			_block.global_transform = Transform3D(Basis(Vector3.UP, rotation.y), global_position)
			if fish != null and (_fish_held(fish) or fish.linear_velocity.length() > 1.0):    # one you carry or throw
				_unsit(S.CHASE)
			elif _push <= 0.0:
				_start_push()
			if _swat > 0.0 and _victim != null and _swat < 0.3:
				_shove(_victim)
				_victim = null
		S.CHASE:
			_chase(fish, delta)
		S.HAPPY:
			velocity.x = 0.0
			velocity.z = 0.0
	_fish_gone_check(fish)


## Where it stops walking: the edge of the seat nearest to it.
func _seat_approach() -> Vector3:
	match seat_kind:
		"chute":
			return _seat
		_:
			return Vector3(_seat.x, 0, _seat.z + 1.5 if seat_kind == "bench" else _seat.z - 1.5)


func _hop_up() -> void:
	state = S.HOP
	_ghost = false
	collision_mask = 0
	if _hop != null and _hop.is_valid():
		_hop.kill()
	_hop = create_tween()
	var high := maxf(_seat.y + 0.7, 0.8) if seat_kind != "chute" else 0.5
	_hop.tween_property(self, "global_position", Vector3(_seat.x, high, _seat.z), 0.25).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_hop.tween_property(self, "global_position", Vector3(_seat.x, _seat.y, _seat.z), 0.2).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	_hop.tween_callback(_sit_down)


func _sit_down() -> void:
	if _done:
		return
	state = S.SIT
	perch_y = _seat.y
	main.sound.play("vil_c_thump", global_position)
	main.elf.shake()
	_fling_under()
	_block.global_transform = Transform3D(Basis(Vector3.UP, rotation.y), global_position)
	_block_shape.disabled = false
	_push = float(_t.first_push)
	say("VIL_C_SIT")
	ui.tag(id, title, tr("VIL_C_STATUS").format({"n": annoyed}), tint)


## It sits down on top of things. They go flying, gently.
func _fling_under() -> void:
	var box := GameData.vec(_t.block)
	for p: Part in get_tree().get_nodes_in_group(&"parts"):
		var local := global_transform.affine_inverse() * p.global_position
		if p.hinged_to == null and absf(local.x) < box.x / 2.0 + 0.2 and absf(local.z) < box.z / 2.0 + 0.2 and local.y > -0.3 and local.y < box.y:
			var away := Vector3(local.x, 0, local.z).normalized() if Vector2(local.x, local.z).length() > 0.05 else Vector3.FORWARD
			p.apply_central_impulse((global_basis * away * 1.6 + Vector3(0, 1.2, 0)) * p.mass)
	var gap := player() - global_position
	if Vector2(gap.x, gap.z).length() < box.z / 2.0 + 0.5:
		main.elf.shove(Vector3(gap.x, 0, gap.z).normalized() * 3.5)


func _unsit(next: S) -> void:
	_block_shape.disabled = true
	perch_y = -1.0
	_victim = null
	if _hop != null and _hop.is_valid():
		_hop.kill()
	var down := global_position + Vector3(0, 0, 0)
	down.y = 0.05
	var side := (player() - global_position)
	down += Vector3(side.x, 0, side.z).normalized() * (1.0 if seat_kind != "chute" else -0.5)
	down.x = clampf(down.x, -5.8, 5.6)
	collision_mask = 0
	var tw := create_tween()
	tw.tween_property(self, "global_position", Vector3(down.x, 0.05, down.z), 0.35).set_trans(Tween.TRANS_QUAD)
	tw.tween_callback(func() -> void:
		if not _done:
			collision_mask = Part.WORLD)
	state = S.HOP
	tw.tween_callback(func() -> void:
		if not _done and state == S.HOP:
			state = next)


func _start_push() -> void:
	var best: Part = null
	var best_d := INF
	for p: Part in get_tree().get_nodes_in_group(&"parts"):
		var r := p.root()
		if r != p or p == main.magic.held or p.covered or p == _fish or p.id == "coal":
			continue
		var d := Vector2(p.global_position.x - global_position.x, p.global_position.z - global_position.z).length()
		var on_top := p.global_position.y > _seat.y - 0.15 and p.global_position.y < _seat.y + 1.4
		if seat_kind == "chute":
			on_top = p.global_position.y < 1.6
		if d < float(_t.reach) and on_top:
			var score := d + Vector3(p.global_position - player()).length() * 0.2
			if score < best_d:
				best_d = score
				best = p
	_push = _push_gap()
	if best == null:
		if main.rng.randf() < 0.4:
			say("VIL_C_IDLE")
		return
	_victim = best
	_swat = 0.6
	main.sound.play("vil_c_paw", global_position)
	if main.rng.randf() < 0.6:
		say("VIL_C_PUSH")


func _push_gap() -> float:
	return maxf(float(_t.push_min), float(_t.push_every) * pow(float(_t.annoy_speedup), annoyed))


func _shove(p: Part) -> void:
	if not is_instance_valid(p) or p.is_queued_for_deletion() or p.covered:
		return
	var away := Vector3(p.global_position.x - global_position.x, 0, p.global_position.z - global_position.z)
	if seat_kind == "bench":
		away = Vector3(0.2 * signf(away.x), 0, 1.0)     # towards you, off the edge
	elif away.length() < 0.1:
		away = Vector3(-1, 0, 0)
	p.apply_central_impulse((away.normalized() * float(_t.shove) + Vector3(0, 0.9, 0)) * p.mass)
	pushed += 1
	tell(&"push", {"part": p})
	main.sound.play("vil_c_push", p.global_position)
	if pushed == 2:
		tell(&"won")


# ---------------------------------------------------------------- fish

func _find_fish() -> Part:
	var best: Part = null
	var best_d := INF
	for p: Part in get_tree().get_nodes_in_group(&"parts"):
		if p.id == "fish" and p.hinged_to == null and not p.covered and not p.is_queued_for_deletion() and p.global_position.y < 2.6 and p.global_position.x < 6.0:
			var d := flat_to(p.global_position)
			if d < best_d:
				best_d = d
				best = p
	return best


func _fish_held(p: Part) -> bool:
	return p == main.magic.held


func _chase(fish: Part, delta: float) -> void:
	if fish == null:
		state = S.WALK
		return
	turn_to(fish.global_position)
	if _fish_held(fish):
		_begged += delta
		var to := player() - global_position
		if Vector2(to.x, to.z).length() > 1.4:
			walk(player(), float(_t.chase_speed))
		else:
			velocity.x = 0.0
			velocity.z = 0.0
			if _begged > 1.2:
				_begged = 0.0
				say("VIL_C_BEG")
		return
	if flat_to(fish.global_position) < float(_t.eat_reach) and fish.global_position.y < 1.5:
		_eat(fish)
	else:
		walk(fish.global_position, float(_t.chase_speed))


func _eat(fish: Part) -> void:
	state = S.HAPPY
	_purr = 3.0
	_fish = null
	fish.discard()
	main.sound.play("vil_c_chomp", global_position)
	main.sound.play("vil_c_purr", global_position)
	say("VIL_C_ATE")
	beaten(float(_t.purr_time))


## The fish went down the chute: it follows it home.
func _fish_gone_check(fish: Part) -> void:
	if fish == null and _fish_seen != Vector3.ZERO and state in [S.CHASE, S.SIT, S.WALK]:
		if _fish_seen.x > 5.2 and absf(_fish_seen.z - Room.CHUTE.z) < 1.2:
			_fish_seen = Vector3.ZERO
			if state == S.SIT:
				_unsit(S.HAPPY)
			state = S.HAPPY
			_purr = 3.0
			say("VIL_C_CHUTE")
			main.sound.play("vil_c_chute", global_position)
			beaten(1.0)
		else:
			_fish_seen = Vector3.ZERO
			if state == S.CHASE:
				state = S.WALK


# ---------------------------------------------------------------- hits

func _struck(p: Part, v: Vector3) -> void:
	if state in [S.HAPPY, S.HOP, S.ENTER]:
		return
	if p.id == "fish":
		if not _fish_held(p) and state in [S.SIT, S.CHASE, S.WALK]:
			_eat(p)
		return
	if not thrown(v):
		return
	annoyed += 1
	tell(&"hit", {"annoyed": annoyed})
	main.sound.play("vil_c_hiss", global_position)
	ui.tag(id, title, tr("VIL_C_STATUS").format({"n": annoyed}), tint)
	say("VIL_C_ANNOY")
	_push = minf(_push, 1.2)


func _on_leave() -> void:
	if state == S.SIT or state == S.HOP:
		_unsit(S.WALK)
	if not beaten_by_player:
		say("VIL_C_GIVEUP")


func _undo() -> void:
	if _block != null:
		_block_shape.disabled = true
		if _block.is_inside_tree():
			_block.queue_free()
		else:
			_block.free()
		_block = null
		_block_shape = null
	if is_instance_valid(_fish) and _fish != main.magic.held:
		_fish.discard()


# ---------------------------------------------------------------- body

func _animate(delta: float) -> void:
	var pace := Vector2(velocity.x, velocity.z).length()
	var step := sin(_time * (4.0 + pace * 2.0))
	var walking := pace > 0.2
	_sit = lerpf(_sit, 1.0 if state == S.SIT or (state == S.HAPPY and perch_y >= 0.0) else 0.0, 1.0 - exp(-8.0 * delta))
	if state == S.ENTER and door.is_open():
		var t := clampf(flat_to(door.IN) / 1.2, 0.0, 1.0)
		_model.scale = Vector3(lerpf(0.5, 1.0, t), lerpf(0.9, 1.0, t), lerpf(1.35, 1.0, t)) * float(_t.scale)
	else:
		_model.scale = _model.scale.lerp(Vector3.ONE * float(_t.scale), 1.0 - exp(-6.0 * delta))
	put("body", Vector3(0, -0.45 * _sit + (absf(step) * 0.04 if walking else 0.0), 0), 12.0, delta)
	for n in ["leg_bl", "leg_br", "paw_l", "paw_r"]:
		var node: Node3D = rig.get(n)
		if node != null:
			node.scale.y = lerpf(1.0, 0.3, _sit)
	pose("leg_bl", Vector3(step * 0.5 if walking else 0.0, 0, 0), 14.0, delta)
	pose("leg_br", Vector3(-step * 0.5 if walking else 0.0, 0, 0), 14.0, delta)
	var swing := 0.0
	if _swat > 0.0:
		swing = -1.5 * sin(clampf(_swat / 0.6, 0.0, 1.0) * PI)
	var left := _victim != null and (_victim.global_position - global_position).dot(global_basis.x) > 0.0
	pose("paw_l", Vector3(-step * 0.5 if walking else (swing if left else 0.0), 0, 0), 14.0, delta)
	pose("paw_r", Vector3(step * 0.5 if walking else (swing if not left else 0.0), 0, 0), 14.0, delta)
	look_at_player("head", 1.1, delta)
	pose("head", Vector3(sin(_time * 0.8) * 0.02, 0, 0), 6.0, delta)
	var calm := not (annoyed > 0 and _push < 1.5)
	var blink := 0.0
	var phase := fmod(_time, 4.0)
	if phase < 0.18 or (not calm and sin(_time * 14.0) > 0.7):
		blink = -0.17
	for s in ["l", "r"]:
		var lid: Node3D = rig.get("lid_" + s)
		if lid != null:
			lid.position.y = lerpf(lid.position.y, (_rest["lid_" + s] as Transform3D).origin.y + blink - (0.03 if state == S.HAPPY else 0.0), 1.0 - exp(-30.0 * delta))
	pose("tail", Vector3(0, 0, sin(_time * (1.6 if calm else 9.0)) * (0.3 if calm else 0.6)), 6.0, delta)
	pose("tail_tip", Vector3(0, 0, sin(_time * (1.6 if calm else 9.0) - 1.0) * 0.5), 6.0, delta)
	var open := 0.0
	if _talk > 0.0:
		open = 0.3 * absf(sin(_time * 12.0))
	if state == S.HAPPY and _purr > 2.4:
		open = 0.4 * absf(sin(_time * 16.0))
	pose("jaw", Vector3(open, 0, 0), 20.0, delta)
