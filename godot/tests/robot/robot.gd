class_name PaceRobot
extends Node
## A player made of code. It plays a whole shift through the same doors a person has: walk, look, lift, snap, wind, carry, pull paper, tape,
## stamp, throw, close windows, hit Kevin, beat visitors with their counters. Skill sets how long it takes to notice things, how well it aims
## and how often it dithers. Design: design/gdd/pacing.md. Reuse: add it under Main, call setup(main, level, seed), await play().

const SKILLS := {
	"newcomer": {"react": 1.1, "aim": 0.09, "turn": 2.8, "think": 0.9, "hesitate": 0.18, "tap": 0.38, "patience": 24.0, "memos": 0.4,
		"visitors": 0.45, "far": 0.0, "walk": 0.85, "fumble": 0.10, "kevin": 0.3, "wait": 1.6},
	"average": {"react": 0.55, "aim": 0.05, "turn": 5.0, "think": 0.4, "hesitate": 0.06, "tap": 0.22, "patience": 12.0, "memos": 0.85,
		"visitors": 0.8, "far": 0.2, "walk": 1.0, "fumble": 0.03, "kevin": 0.6, "wait": 1.0},
	"good": {"react": 0.25, "aim": 0.02, "turn": 9.0, "think": 0.1, "hesitate": 0.0, "tap": 0.13, "patience": 7.0, "memos": 1.0,
		"visitors": 1.0, "far": 0.8, "walk": 1.0, "fumble": 0.0, "kevin": 0.9, "wait": 0.6},
}
const STATION_Z := -0.12           ## where the elf stands at the bench: the edge is at -0.45 and the body is 0.3 wide
const TABLE_STAND := Vector2(3.0, 0.3)
const CHUTE_NEAR := Vector2(4.7, 0.15)
const GRIND_X := 3.9               ## a belt part further along than this is as good as eaten
const NEWS := [&"clicked", &"accepted", &"rejected", &"stamped", &"taped", &"paper", &"bonked", &"snatched", &"heist", &"stolen", &"kevin_slipped",
	&"bananaslip", &"memo", &"consequence", &"sneaking", &"bitten", &"gift_attack", &"gift_calmed", &"angry_shipped", &"humbug_arrive", &"krampus_arrive",
	&"cat_arrive", &"mari_arrive", &"krampus_beaten", &"humbug_beaten", &"cat_beaten", &"mari_beaten", &"lunch", &"blackout", &"gravity", &"turbo",
	&"last_call", &"pace_filler", &"pace_moment", &"gift_mutter", &"gift_pile", &"alive", &"glued", &"wound"]

var main: Main
var level := "average"
var s: Dictionary
var rng := RandomNumberGenerator.new()
var task := ""                     ## what it is doing now
var marks: Array[Array] = []       ## [seconds into the shift, news]
var gaps: Array[float] = []
var stuck: Array[Dictionary] = []  ## {at, task, what, pos}: where a primitive gave up
var lost := 0.0                    ## seconds it could not work: windows, falls, sacks, trips away
var lost_by := {}                  ## why, in seconds
var peak := 0                      ## most disturbances at once
var over_two := 0.0                ## seconds with three or more
var ended := ""                    ## why it stopped, when it did
var shipped_at: Array[float] = []
var verdicts: Array[String] = []
var popups_closed := 0
var popup_time := 0.0
var visitors_met := 0
var visitors_beaten := 0
var _t0 := 0
var _in_reflex := false
var _popup_since := -1.0
var _last_progress := 0.0
var _hesitated := 0.0
var _aim_off := Vector3.ZERO
var _noted := {}                   ## primitive -> last time a stuck was logged, so one snag is one line
var _engaged := {}                 ## visitor id -> true when this robot decided to fight it
var _villains: Villains
var alive_override := false         ## for probes that run outside a shift
var _memo_plan := {}
var reasons: Array[String] = []     ## what each present was judged on, as the robot could have worked out before throwing
var trace: Array[Array] = []        ## [seconds, task] whenever the task changes


func setup(m: Main, lvl: String, seed_value: int) -> void:
	main = m
	level = lvl
	s = SKILLS[lvl]
	rng.seed = seed_value
	main.events.happened.connect(_on_news)
	for f in main.features:
		if f is Villains:
			_villains = f


# ---------------------------------------------------------------- clock and news

func now() -> float:
	return main.shift.elapsed


func alive() -> bool:
	return is_instance_valid(main) and main.shift.state != Shift.State.REVIEW and ended == ""


func _on_news(what: StringName, _where: Vector3, info: Dictionary) -> void:
	if main.shift.state != Shift.State.WORKING or not what in NEWS:
		return
	if marks.is_empty() and what != &"memo":
		marks.append([0.0, &"start"])
	if what in [&"clicked", &"taped", &"stamped", &"accepted", &"rejected"]:
		_last_progress = now()
	if what == &"accepted" or what == &"rejected":
		verdicts.append(String(what))
		if what == &"accepted":
			shipped_at.append(now())
	marks.append([now(), what])


## Keep level with a thing that rides the belt, so it stays in reach.
func _shuffle_along(p: Part) -> void:
	var e := main.elf
	if not on_belt(p):
		return
	var dx := clampf((p.global_position.x - e.global_position.x) * 3.0, -1.0, 1.0)
	var local := e.global_basis.inverse() * Vector3(dx, 0, 0)
	e.robot = Vector2(local.x, local.z) * float(s.walk)


## A press the game can see, so the Attention Retention Channel and the trip to the moon know somebody is there.
func _click() -> void:
	var ev := InputEventKey.new()
	ev.keycode = KEY_F13
	ev.pressed = true
	Input.parse_input_event(ev)


func note_stuck(what: String) -> void:
	var key := "%s/%s" % [task, what]
	if _noted.get(key, -99.0) > now() - 8.0:
		return
	_noted[key] = now()
	stuck.append({"at": now(), "task": task, "what": what, "pos": main.elf.global_position})


## Longest stretch with no news, over the marks.
func longest_gap() -> float:
	var best := 0.0
	var last := 0.0
	for m: Array in marks:
		best = maxf(best, float(m[0]) - last)
		last = float(m[0])
	return maxf(best, main.shift.elapsed - last)


# ---------------------------------------------------------------- every frame

## One physics frame. Everything the robot waits for goes through here, so windows and falls interrupt whatever it is doing.
func tick(n := 1) -> void:
	for i in n:
		await get_tree().physics_frame
		_measure()
		if main.idle > 30.0:          # a person waiting fidgets; standing still for a minute is a moon trip
			_click()
		if not _in_reflex and alive():
			await _reflexes()


func wait(secs: float) -> void:
	await tick(maxi(1, int(secs * 60.0)))


func _measure() -> void:
	if main.shift.state != Shift.State.WORKING:
		return
	var load := PaceLoad.count(main)
	peak = maxi(peak, load)
	if load >= 3:
		over_two += 1.0 / 60.0
	if main.hud.popup.visible or main.elf.is_down() or main.elf.frozen or main.away:
		lost += 1.0 / 60.0
		var why := "window " + String(main.hud.popup.event.get("id", "")) if main.hud.popup.visible else ("away" if main.away else ("frozen" if main.elf.frozen else "down"))
		lost_by[why] = float(lost_by.get(why, 0.0)) + 1.0 / 60.0
	if main.hud.popup.visible:
		popup_time += 1.0 / 60.0


## Things a person does without deciding: close the window in the way, lie there after a slip, wait while carried off.
func _reflexes() -> void:
	var e := main.elf
	if main.hud.popup.visible:
		_in_reflex = true
		await _close_window()
		_in_reflex = false
	if e.is_down() or e.frozen or main.away:
		_in_reflex = true
		e.robot = Vector2.ZERO
		var t := 0
		while alive() and (e.is_down() or e.frozen or main.away) and t < 60 * 90:
			await get_tree().physics_frame
			_measure()
			t += 1
		_in_reflex = false


func _close_window() -> void:
	var pop := main.hud.popup
	main.elf.robot = Vector2.ZERO
	var id := String(pop.event.get("id", ""))
	await _raw(s.react * rng.randf_range(0.7, 1.4))
	var presses := 0
	while pop.visible and alive() and presses < 160:
		_click(); pop.press()
		presses += 1
		await _raw(s.tap * rng.randf_range(0.8, 1.25))
	if not pop.visible:
		popups_closed += 1
	elif presses >= 160:
		note_stuck("window %s would not close" % id)


func _raw(secs: float) -> void:
	for i in maxi(1, int(secs * 60.0)):
		await get_tree().physics_frame
		_measure()


# ---------------------------------------------------------------- looking and walking

func _angles(at: Vector3) -> Vector2:
	var d := at - main.elf.camera.global_position
	return Vector2(atan2(-d.x, -d.z), atan2(d.y, Vector2(d.x, d.z).length()))


## One frame of turning towards a point or a pair of angles (yaw, pitch). Returns how far off it still is, in radians.
func turn(want: Vector2, fast := 1.0) -> float:
	var e := main.elf
	var head := e.camera.get_parent() as Node3D
	var by := Vector2(wrapf(want.x - e.rotation.y, -PI, PI), want.y - head.rotation.x)
	var err := by.length()
	var step := by * minf(1.0, 14.0 / 60.0)
	var cap := float(s.turn) * fast / 60.0
	if step.length() > cap:
		step = step.normalized() * cap
	e.look(Vector2(-step.x, -step.y))
	return err


func look_at_point(at: Vector3, tol := 0.04, max_s := 3.0) -> void:
	var t := 0
	while alive() and t < int(max_s * 60.0) and turn(_angles(at)) > tol:
		await tick()
		t += 1


func go(x: float, z: float, face := Vector3.INF, tol := 0.22, max_s := 9.0) -> bool:
	var e := main.elf
	var t := 0
	var still := 0
	var last := e.global_position
	while alive():
		var d := Vector2(x - e.global_position.x, z - e.global_position.z)
		if d.length() < tol:
			e.robot = Vector2.ZERO
			return true
		turn(_angles(face if face != Vector3.INF else Vector3(x, e.camera.global_position.y, z)))
		var local := e.global_basis.inverse() * Vector3(d.x, 0, d.y)
		var v := Vector2(local.x, local.z).normalized() * float(s.walk)
		if still > 25:                         # something is in the way: sidestep
			v = v.rotated(0.9 if (t / 40) % 2 == 0 else -0.9)
		e.robot = -v if e.flipped else v
		await tick()
		t += 1
		still = still + 1 if e.global_position.distance_to(last) < 0.004 else 0
		last = e.global_position
		if t > int(max_s * 60.0):
			note_stuck("could not walk to %.1f,%.1f" % [x, z])
			break
	e.robot = Vector2.ZERO
	return false


## Walk to somewhere a hand can reach this: behind the bench edge for what lies on bench or belt, else a step away from it.
func approach(at: Vector3, tol := 0.35) -> bool:
	var e := main.elf.global_position
	var to: Vector2
	if at.z < -0.3 and at.y > 0.7:
		to = Vector2(clampf(at.x, -4.6, 3.4), maxf(STATION_Z, at.z + 1.0) if at.z > -2.6 else STATION_Z)
	else:
		var away := Vector2(e.x - at.x, e.z - at.z)
		away = away.normalized() * 1.1 if away.length() > 0.1 else Vector2(0, 1.1)
		to = Vector2(clampf(at.x + away.x, -5.4, 5.4), clampf(at.z + away.y, STATION_Z, 4.1))
	return await go(to.x, to.y, at, tol, 7.0)


func think(scale := 1.0) -> void:
	await wait(float(s.think) * scale * rng.randf_range(0.5, 1.5))
	if rng.randf() < float(s.hesitate):
		await wait(rng.randf_range(1.0, 3.0))


## The error a hand makes: new each time it aims at something.
func _fresh_aim() -> void:
	_aim_off = Vector3(rng.randfn(0.0, 1.0), rng.randfn(0.0, 1.0), rng.randfn(0.0, 1.0)) * float(s.aim)


func _hold_at(at: Vector3) -> float:
	var target := at + _aim_off
	main.magic._dist = clampf(main.elf.camera.global_position.distance_to(target), 0.7, float(main.data.tuning.magic.far))
	return turn(_angles(target))


# ---------------------------------------------------------------- the world as a person sees it

func parts() -> Array[Part]:
	var out: Array[Part] = []
	for p: Part in get_tree().get_nodes_in_group(&"parts"):
		if is_instance_valid(p) and not p.is_queued_for_deletion() and p.hinged_to == null:
			out.append(p)
	return out


func on_belt(p: Part) -> bool:
	return p.global_position.z < -2.6 and p.global_position.y > 0.7


func held() -> Part:
	return main.magic.held


func chute_open() -> bool:
	return main.room._shutter.collision_layer == 0


func bench_toy() -> Part:
	var best: Part = null
	for p in parts():
		if p.toy != "" and not p.is_present() and not p.covered and not on_belt(p) and p != held() and p.global_position.y > 0.7 \
				and p.global_position.z > -2.3 and p.global_position.z < 0.2 and p.global_position.x < 3.8:
			best = p
	return best


func table_toy() -> Part:
	var half := Room.TABLE_SIZE / 2.0
	for p in parts():
		var off := Vector2(p.global_position.x - Room.TABLE.x, p.global_position.z - Room.TABLE.z)
		if p.toy != "" and not p.is_present() and p != held() and absf(off.x) < half.x and absf(off.y) < half.y and p.global_position.y > Room.TABLE.y:
			return p
	return null


func belt_base() -> Part:
	var best: Part = null
	for p in parts():
		if p.toy != "" and not p.is_present() and on_belt(p) and p.global_position.x < GRIND_X - 0.3 and main.kevin.loot != p:
			if best == null or p.global_position.x > best.global_position.x:
				best = p
	return best


func loose_present() -> Part:
	var best: Part = null
	for p in parts():
		if p.is_present() and not p.covered and p.global_position.x < 6.0 and p.global_position.y > 0.0:
			if best == null or p == held():
				best = p
	return best


func wanted_part(toy: Part) -> Part:
	var need: Dictionary = toy.facts().missing
	var best: Part = null
	var best_score := INF
	for p in parts():
		if not p.is_loose_part() or not need.has(p.id) or not _wanted(toy, p.id) or p.covered or main.kevin.loot == p or p == held():
			continue
		if p.global_position.y < -0.5 or p.global_position.x > GRIND_X or p.global_position.x < -5.6 or (p.global_position.z < -2.6 and p.global_position.y < 0.7):
			continue
		var score := -p.global_position.x if on_belt(p) else 0.0     # the ones nearest the Grinder go first
		if score < best_score:
			best_score = score
			best = p
	return best


func socket_for(toy: Variant, id: String) -> Marker3D:      # toys vanish (grinder, Kevin): Variant, then check
	if not is_instance_valid(toy):
		return null
	var best: Marker3D = null
	var best_d := INF
	for sk: Node in get_tree().get_nodes_in_group(&"free_sockets"):
		if sk.get_parent() == toy and sk.get_meta(&"part") == id:
			var d := (sk as Marker3D).global_position.distance_to(main.elf.global_position)
			if d < best_d:
				best_d = d
				best = sk as Marker3D
	return best


# ---------------------------------------------------------------- hands

## The part may have been freed while we walked to it: that is a failed lift, not a crash.
func lift(p: Variant, max_s := 3.5) -> bool:
	if not is_instance_valid(p):
		return false
	return await _lift(p, max_s)


func _lift(p: Part, max_s: float) -> bool:
	_fresh_aim()
	var t := 0
	var seen := 0
	while alive() and t < int(max_s * 60.0):
		if not is_instance_valid(p) or p.is_queued_for_deletion():
			return false
		var aim_at := p.global_position + p.linear_velocity * 0.12 + _aim_off * 0.4
		var err := turn(_angles(aim_at))
		_shuffle_along(p)
		if t % 30 == 0 and OS.get_environment("PACE_DEBUG") != "":
			var q := PhysicsRayQueryParameters3D.create(main.elf.camera.global_position, main.elf.camera.global_position - main.elf.camera.global_basis.z * 4.2, Part.LAYER | Machine.LAYER)
			print("lift ", p.id, " t=", now(), " err=", err, " tgt=", main.magic.target, " hit=", main.elf.get_world_3d().direct_space_state.intersect_ray(q).get("collider"), " pos ", p.global_position, " elf ", main.elf.global_position, " pitch ", (main.elf.camera.get_parent() as Node3D).rotation.x)
		var tgt := main.magic.target
		if tgt != null and tgt == p.root() and err < 0.12:
			seen += 1
			if seen > int(float(s.react) * 60.0 * 0.4):
				_click(); main.magic.use()
				if held() == p:
					main.elf.robot = Vector2.ZERO
					return true
		else:
			seen = 0
		await tick()
		t += 1
	main.elf.robot = Vector2.ZERO
	note_stuck("could not lift %s (looking at %s, off by %.2f, %.1f m away)" % [p.id if is_instance_valid(p) else "?", main.magic.target, turn(_angles(p.global_position)) if is_instance_valid(p) else -1.0, main.elf.camera.global_position.distance_to(p.global_position) if is_instance_valid(p) else -1.0])
	return false


## Hold a thing at a place until `done` says so.
func carry_to(at: Vector3, tol := 0.12, max_s := 4.0) -> bool:
	_fresh_aim()
	var t := 0
	while alive() and t < int(max_s * 60.0):
		var err := _hold_at(at)
		var h := held()
		if h == null:
			return false
		if err < 0.06 and h.global_position.distance_to(at) < tol:
			return true
		await tick()
		t += 1
	return false


func drop() -> void:
	main.magic.let_go()


## Put the held part on its socket; true when it clicked on.
func snap(toy: Variant, p: Variant) -> bool:
	if not is_instance_valid(toy):
		return false
	if not is_instance_valid(p) or p.is_queued_for_deletion():
		return true                            # it clicked on while I was still walking
	_fresh_aim()
	var t := 0
	var sk := socket_for(toy, p.id) if is_instance_valid(p) else null
	while alive() and t < 60 * 5 and is_instance_valid(p) and held() == p:
		if not is_instance_valid(sk) or not sk.is_in_group(&"free_sockets"):
			sk = socket_for(toy, p.id) if is_instance_valid(p) else null
			if sk == null:
				break
		_hold_at(sk.global_position)
		if t % 20 == 0 and OS.get_environment("PACE_DEBUG") != "":
			print("snap ", p.id, " t=", t, " part ", p.global_position, " sock ", sk.global_position, " want_dist ", main.magic._dist, " lin ", p.linear_velocity, " strain ", main.magic._strain)
		await tick()
		t += 1
	var ok: bool = not is_instance_valid(p) or p.hinged_to != null or p.is_queued_for_deletion()
	if not ok and is_instance_valid(p) and held() == p:
		note_stuck("%s would not click on" % p.id)
	return ok


## Press use on a machine once it is the lit thing.
func use_machine(m: Machine, max_s := 3.0) -> bool:
	if held() != null:
		drop()                                 # nothing can be pointed at with full hands
	var t := 0
	var seen := 0
	while alive() and t < int(max_s * 60.0):
		var err := turn(_angles(m.global_position))
		if main.magic.target == m and err < 0.1:
			seen += 1
			if seen > int(float(s.react) * 60.0 * 0.3):
				_click(); main.magic.use()
				return true
		await tick()
		t += 1
	note_stuck("could not use a machine at %s (looking at %s, at %s, held %s, elf %s)" % [m.global_position, main.magic.target, main.magic.target.global_position if main.magic.target != null else "-", held(), main.elf.global_position])
	return false


# ---------------------------------------------------------------- the shift

func punch_in() -> void:
	var clock := main.room.punch_clock
	await wait(0.4 + float(s.react))
	await go(-4.6, 0.6, clock.global_position)
	await use_machine(clock, 5.0)
	var t := 0
	while main.shift.state == Shift.State.BRIEFING and t < 60 * 20:
		await get_tree().physics_frame
		t += 1


func play() -> void:
	_t0 = Engine.get_physics_frames()
	await punch_in()
	var guard := 0
	while alive():
		var before := Engine.get_physics_frames()
		await _step()
		if trace.is_empty() or trace[-1][1] != task:
			trace.append([snappedf(now(), 0.1), task])
		guard = guard + 1 if Engine.get_physics_frames() - before < 3 else 0
		if guard > 200:
			ended = "stuck without waiting in " + task
			break
		if now() - _last_progress > 90.0 and now() > 90.0:
			note_stuck("nothing happened for 90 seconds")
			_last_progress = now()
			main.magic.let_go()
			main.wrapping.let_go()
	if ended == "":
		ended = "shift over"
	main.elf.robot = Vector2.ZERO


## Decide what is worth doing right now and do one piece of it.
func _step() -> void:
	task = "look"

	if await _visitors():
		return
	if await _kevin():
		return
	var h := held()
	if h != null and not main.wrapping.holding():
		task = "use held"
		await _use_held(h)
		return
	var present := loose_present()
	var toy := bench_toy()
	if present != null:
		task = "ship"
		await _ship(present)
	elif main.wrapping.toy != null or main.wrapping.holding() or table_toy() != null:
		task = "wrap"
		await _wrap_step()
	elif toy != null and missing_count(toy) == 0 and _needs_glue(toy):
		task = "glue extra"
		await _glue_on(toy)
	elif toy != null and missing_count(toy) == 0:
		task = "carry toy"
		await _carry_to_table(toy)
	elif toy != null and wanted_part(toy) != null:
		task = "fetch part"
		await _fetch(wanted_part(toy))
	elif toy != null and _waited_long(toy):
		task = "carry unfinished toy"
		_decided[toy.get_instance_id()] = true
		await _carry_to_table(toy)
	elif toy == null and belt_base() != null:
		task = "fetch base"
		await _fetch(belt_base())
	else:
		task = "wait"
		await _idle()


## Something is in the hands: finish what it was lifted for.
func _use_held(h: Part) -> void:
	var toy := bench_toy()
	if main.data.parts[h.id].get("gun", false):      # a click would fire it; a person reads the prompt and throws it away
		main.magic.throw_held()
		await tick(10)
		return
	if h.is_present():
		await _ship(h)
	elif h.toy != "" and (missing_count(h) == 0 or _decided.has(h.get_instance_id())):
		await _bring_to_table(h)
	elif h.toy != "" and toy == null:
		await _put_on_bench(h)
	elif h.toy != "":
		await _bring_to_table(h)
	elif toy != null and toy.facts().missing.has(h.id):
		var sk := socket_for(toy, h.id)
		var at := sk.global_position if sk != null else toy.global_position
		await go(clampf(at.x, -4.6, 3.4), maxf(STATION_Z, at.z + 1.0), at, 0.4, 5.0)    # a socket nearer than arm's length cannot be reached
		if await snap(toy, h):
			return
		if held() == h:
			drop()
	else:
		await _put_away(h)


var _toy_since := {}
var _decided := {}                 ## toy -> true when it is going to the table as it is


func _waited_long(toy: Part) -> bool:
	var id := toy.get_instance_id()
	if not _toy_since.has(id):
		_toy_since[id] = now()
	var m := missing_count(toy)
	var waited := now() - float(_toy_since[id])
	if m <= 1:
		return waited > float(s.patience) * 0.5
	if m == 2:
		return waited > float(s.patience) * 1.5
	return waited > float(s.patience) * 3.5 or main.shift.time_left() < 40.0


func _idle() -> void:
	_click()                           # a person waiting fidgets; standing still for a minute is a moon trip
	var at := Vector3(-0.9, 0.9, -3.9)
	await go(-1.4, STATION_Z, at, 0.3, 2.0)
	await look_at_point(at, 0.1, 1.0)
	await wait(0.25 * float(s.wait))


func _put_away(h: Part) -> void:
	await go(main.elf.global_position.x, STATION_Z, Vector3(main.elf.global_position.x, 0.9, -1.0), 0.4, 3.0)
	await carry_to(Vector3(main.elf.global_position.x, 1.0, -1.0), 0.3, 1.5)
	drop()
	await wait(0.3)


# ---------------------------------------------------------------- building

func _fetch(p: Part) -> void:
	await approach(p.global_position + (Vector3(0.7, 0, 0) if on_belt(p) else Vector3.ZERO))
	if not alive() or not is_instance_valid(p):
		return
	if not await lift(p):
		return
	if rng.randf() < float(s.fumble):
		await wait(0.8)
		drop()
		return
	await think(0.5)


func _put_on_bench(base: Part) -> void:
	var spot := Vector3(clampf(main.elf.global_position.x, -3.8, 1.8), 0.97, -0.95)
	await go(spot.x, STATION_Z, spot, 0.3, 4.0)
	await carry_to(spot, 0.3, 3.0)
	if held() == base:
		drop()
		await wait(0.5)


func _carry_to_table(toy: Part) -> void:
	await go(clampf(toy.global_position.x, -4.6, 3.4), STATION_Z, toy.global_position, 0.4, 5.0)
	if not alive() or not is_instance_valid(toy) or not await lift(toy):
		return
	await think(0.4)


func _bring_to_table(toy: Part) -> void:
	var at := Room.TABLE + Vector3(0, 0.4, 0)
	await go(TABLE_STAND.x, TABLE_STAND.y, at, 0.3, 6.0)
	if await carry_to(at, 0.3, 4.0) or held() == toy:
		drop()
		await wait(1.0)


# ---------------------------------------------------------------- wrapping

func _wrap_step() -> void:
	var w := main.wrapping
	await go(TABLE_STAND.x, TABLE_STAND.y, Room.TABLE + Vector3(0, 0.4, 0), 0.3, 6.0)
	if not alive():
		return
	if w.holding():
		await _tape()
		return
	if w.toy == null:
		await use_machine(main.room.roll)
		await wait(2.6)
		return
	if w.tape_count() > 0:
		var plan := _plan()
		if plan.get("wind", false) and not _wound.has(w.toy.get_instance_id()):
			_wound[w.toy.get_instance_id()] = true
			await _wind_under()
			return
		if w.tape_count() < int(plan.get("tapes", 1)):
			await _grab_paper()
			return
		await think(0.3)
		await _stamp()
		return
	if w._paper == null:
		await use_machine(main.room.roll)
		await wait(2.6)                        # the sheet falls and settles
		return
	await _grab_paper()


func _grab_paper() -> void:
	var w := main.wrapping
	_fresh_aim()
	var edge := 0
	var best := -INF
	for i in w._n * w._n:                      # the corner nearest to me, like reaching for the near edge
		var pt := w.point(i)
		var score := -pt.z - 0.3 * absf(pt.x - w.toy.global_position.x)
		if score > best:
			best = score
			edge = i
	var t := 0
	while alive() and t < 60 * 4:
		var er := turn(_angles(w.point(edge) + _aim_off * 0.3))
		if t % 40 == 0 and OS.get_environment("PACE_DEBUG") != "":
			print("grab t=", now(), " err=", er, " pp=", main.magic.paper_point, " tgt=", main.magic.target, " pt=", w.point(edge), " elf=", main.elf.global_position, " dist=", main.elf.camera.global_position.distance_to(w.point(edge)), " toy=", w.toy.global_position)
		if main.magic.paper_point >= 0 and t > 20:
			_click(); main.magic.use()
			if w.holding():
				return
		await tick()
		t += 1
	note_stuck("could not get hold of the paper")


var _wound := {}


## Crank the toy through the paper. It holds its breath under there until the stamp.
func _wind_under() -> void:
	var w := main.wrapping
	var top := (w.toy.global_transform * w._bounds).get_center()
	var t := 0
	while alive() and t < 60 * 3:
		turn(_angles(top))
		if main.magic.paper_point >= 0 and t > 15:
			_click(); main.magic.wind()
			await wait(0.8)
			return
		await tick()
		t += 1
	note_stuck("could not wind the toy under the paper")


func _tape() -> void:
	var w := main.wrapping
	var toy := w.toy
	_fresh_aim()
	var top: Vector3 = toy.global_transform * (w._bounds.get_center() + Vector3(0, w._bounds.size.y * 0.3, 0))
	var t := 0
	while alive() and w.holding() and t < 60 * 5:
		_hold_at(top + Vector3(0, 0.03, 0))
		if t % 30 == 0 and OS.get_environment("PACE_DEBUG") != "":
			print("tape t=", t, " held_pos=", w.held_pos, " top=", top, " cam=", main.elf.camera.global_position, " dist=", main.magic._dist, " bounds=", w._bounds, " toypos=", toy.global_position)
		if t > 25 and w.held_pos.distance_to(top) < 0.2:
			_click(); main.magic.glue()
			if w.tape_count() > 0:
				return
		await tick()
		t += 1
	if OS.get_environment("PACE_DEBUG") != "":
		print("tape end t=", t, " holding=", w.holding(), " tapes=", w.tape_count(), " alive=", alive())
	if w.holding():
		note_stuck("could not tape the paper")
		w.let_go()


func _stamp() -> void:
	var w := main.wrapping
	var p := w.toy
	await look_at_point(p.global_position + Vector3(0, 0.1, 0), 0.1, 1.0)
	_click()
	w.stamp()
	await wait(0.6)


# ---------------------------------------------------------------- shipping

func _ship(present: Part) -> void:
	if held() != present:
		await approach(present.global_position, 0.5)
		if not alive() or not is_instance_valid(present) or not await lift(present):
			return
	var judged := Inspection.judge(present.facts(), main.shift.rule_in_force(), main.data.tuning.inspection)
	reasons.append("%ds %s %s %d (missing %s, memo %s)" % [int(now()), judged.verdict, judged.reason, judged.score, present.facts().missing, main.shift.memo.get("id", "-")])
	var far := rng.randf() < float(s.far)
	var from := Vector2(2.4, 0.2) if far else CHUTE_NEAR
	await go(from.x, from.y, main.room.chute_mouth, 0.3, 6.0)
	if not alive() or held() == null:
		return
	var t := 0
	while alive() and not chute_open() and t < 60 * 40:      # lunch: the chute is shut
		_hold_at(main.room.chute_mouth + Vector3(-1.0, 0.2, 0))
		await tick()
		t += 1
	await throw_at(main.room.chute_mouth + Vector3(0.3, 0.05, 0.0))


## Throw the held thing so it flies through a point, the way a person lobs it: look up, let it settle, let go.
func throw_at(target: Vector3) -> void:
	var cam := main.elf.camera
	var v := float(main.data.tuning.magic.throw_speed)
	_fresh_aim()
	var t := 0
	while alive() and held() != null and t < 60 * 4:
		main.magic._dist = 1.0
		var yaw := atan2(-(target.x - cam.global_position.x), -(target.z - cam.global_position.z))
		var pitch := 0.0
		for i in 3:                            # the thing leaves from a metre in front of the eyes, and where that is depends on the angle
			var origin := cam.global_position + Vector3(-sin(yaw) * cos(pitch), sin(pitch), -cos(yaw) * cos(pitch)) * 1.0
			var dx := Vector2(target.x - origin.x, target.z - origin.z).length()
			var dy := target.y - origin.y
			var g := 9.8
			var disc := v * v * v * v - g * (g * dx * dx + 2.0 * dy * v * v)
			pitch = atan2(dy, dx) if disc < 0.0 else atan2(v * v - sqrt(disc), g * dx)
		var err := turn(Vector2(yaw + _aim_off.x * 0.4, pitch + _aim_off.y * 0.4), 1.0)
		if err < 0.03 and t > 30:
			_click(); main.magic.throw_held()
			await wait(0.8)
			return
		await tick()
		t += 1
	if held() != null:
		note_stuck("could not throw")


# ---------------------------------------------------------------- the memo

## Read the memo on the wall once and decide, as a person would, whether to bother. {skip: {part: most allowed}, glue: part or "", wind, tapes}
func _plan() -> Dictionary:
	var memo: Dictionary = main.shift.memo
	if memo.is_empty():
		return {}
	if _memo_plan.get("id", "") != memo.id:
		_memo_plan = {"id": memo.id, "skip": {}, "glue": "", "wind": false, "tapes": 1}
		if rng.randf() < float(s.memos):
			match String(memo.id):
				"wheel_budget":
					_memo_plan.skip = {"wheel": 3}
				"smoke_free":
					_memo_plan.skip = {"chimney": 0}
				"signs_of_life":
					_memo_plan.wind = true
				"glue_surplus", "approachable":
					_memo_plan.glue = "duck"
				"duck_initiative":
					_memo_plan.glue = "duck"
				"omega_three":
					_memo_plan.glue = "fish"
				"pipeline":
					_memo_plan.glue = "pipe"
				"banana_bonus":
					_memo_plan.glue = "banana"
				"six_seven":
					_memo_plan.tapes = 6
	return _memo_plan


## What the toy still lacks, leaving out what the memo says to leave out.
func missing_count(toy: Variant) -> int:
	if not is_instance_valid(toy):
		return 0
	var n := 0
	var skip: Dictionary = _plan().get("skip", {})
	for k: String in toy.facts().missing:
		var gap: int = toy.facts().missing[k]
		if skip.has(k):
			gap = maxi(0, mini(gap, int(toy.kinds.get(k, 0)) + gap - int(skip[k])))
		n += gap
	return n


func _wanted(toy: Variant, id: String) -> bool:
	if not is_instance_valid(toy):
		return false
	var skip: Dictionary = _plan().get("skip", {})
	return not (skip.has(id) and int(toy.kinds.get(id, 0)) >= int(skip[id]))


func _needs_glue(toy: Part) -> bool:
	var want: String = _plan().get("glue", "")
	return want != "" and toy.glued == 0 and not (want != "duck" and int(toy.kinds.get(want, 0)) > 0)


func _glue_on(toy: Part) -> void:
	var want: String = _plan().glue
	if held() == null:
		var cand: Part = null
		for p in parts():
			if p.is_loose_part() and p.id == want and not p.covered and p.global_position.y > 0.0 and p.global_position.x < GRIND_X and not (p.global_position.z < -2.6 and p.global_position.y < 0.7):
				cand = p
				break
		if cand == null:
			toy.glued += 1                     # nothing to glue: give up on this one (counted as stuck)
			note_stuck("no %s to glue on" % want)
			return
		await go(clampf(cand.global_position.x, -4.6, 3.4), STATION_Z, cand.global_position, 0.35, 6.0)
		if not await lift(cand):
			return
	var h := held()
	await go(clampf(toy.global_position.x, -4.6, 3.4), maxf(STATION_Z, toy.global_position.z + 1.0), toy.global_position, 0.4, 5.0)
	var t := 0
	_fresh_aim()
	while alive() and held() == h and is_instance_valid(toy) and t < 60 * 4:
		_hold_at(toy.global_position + Vector3(0, 0.1, 0))
		if t > 40 and t % 20 == 0:
			_click(); main.magic.glue()
			if held() != h:
				break
		await tick()
		t += 1
	if held() != null:
		drop()


# ---------------------------------------------------------------- visitors and Kevin

func _visitors() -> bool:
	if _villains == null or _villains.live.is_empty():
		return false
	for id: String in _villains.live.keys():
		var v: Villain = _villains.live[id]
		if not is_instance_valid(v) or not v._begun:
			continue
		var key := "%s%d" % [id, v.get_instance_id()]
		if not _engaged.has(key):
			_engaged[key] = rng.randf() < float(s.visitors)
			visitors_met += 1
			if _engaged[key]:
				await wait(float(s.react))
		if not _engaged[key]:
			continue
		task = "visitor " + id
		match id:
			"mari":
				if await _rhyme(v):
					return true
			"krampus":
				if await _coal(v):
					return true
			"humbug":
				if await _music(v):
					return true
			"cat":
				if await _fish(v):
					return true
	return false


func _rhyme(v: Villain) -> bool:
	if not v.asking:
		return false
	await wait(float(s.react) + 1.0)
	if not v.asking:
		return true
	var pick := rng.randi_range(0, 2)
	if rng.randf() < 0.4 + 0.6 * float(s.visitors):
		pick = v._scores.find(2)
	v.answer(pick)
	return true


func _coal(v: Villain) -> bool:
	if v.state != Krampus.S.HUNT and v.state != Krampus.S.ENTER:
		return false
	if held() != null and held().id != "coal":
		drop()
	var coal: Part = held()
	if coal == null:
		for p in parts():
			if p.id == "coal" and p.global_position.y > 0.5:
				coal = p
		if coal == null:
			return false
		await go(clampf(coal.global_position.x, -4.6, 3.4), maxf(STATION_Z, coal.global_position.z + 1.0), coal.global_position, 0.4, 4.0)
		if not await lift(coal, 2.0):
			return true
	if not is_instance_valid(v) or v.global_position.distance_to(main.elf.global_position) > 6.0:
		await tick(10)
		return true
	await throw_at(v.global_position + Vector3(0, 1.0, 0))
	return true


func _music(v: Villain) -> bool:
	if v.leaving:
		return false
	await go(-1.4, 3.0, main.room.cocoa.global_position, 0.4, 8.0)
	await use_machine(main.room.cocoa, 3.0)
	await wait(1.0)
	return true


func _fish(v: Villain) -> bool:
	var fish: Part = held() if held() != null and held().id == "fish" else null
	if fish == null:
		for p in parts():
			if p.id == "fish" and p.global_position.y > 0.3 and p.hinged_to == null:
				fish = p
		if fish == null:
			return false
		if held() != null:
			drop()
		await go(clampf(fish.global_position.x, -4.6, 3.4), maxf(STATION_Z, fish.global_position.z + 1.0), fish.global_position, 0.4, 4.0)
		if not await lift(fish, 2.0):
			return true
	await throw_at(Vector3(1.0, 0.3, 3.2))
	return true


## Kevin reaching for something: snatch it first, or throw a thing at him.
func _kevin() -> bool:
	var k := main.kevin
	if k.mood != Kevin.Mood.SNEAK or k.loot == null:
		return false
	var key := "k%d_%d" % [k.get_instance_id(), k.loot.get_instance_id()]
	if not _engaged.has(key):
		_engaged[key] = rng.randf() < float(s.kevin)
		await wait(float(s.react))
	var loot := k.loot
	if not _engaged[key] or k.mood != Kevin.Mood.SNEAK or loot == null:
		return false
	task = "kevin"
	if held() == null:
		if loot.global_position.distance_to(main.elf.global_position) > 7.0:
			return false
		await approach(loot.global_position, 0.5)
		if is_instance_valid(loot) and await lift(loot, 1.5):
			return true
	elif is_instance_valid(k) and held().id != "chassis":
		await throw_at(k.global_position + Vector3(0, 0.6, 0))
		return true
	return false
