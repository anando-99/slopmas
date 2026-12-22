class_name Moments
extends Node
## Short bursts of reward that make the hands feel good: snaps that ring higher in a chain, a flourish for a perfect toy, a slow-motion call
## for a long throw into the chute, a double, a near miss noticed, a proper moment for the last present of the quota. Never longer than a
## couple of seconds. A feature: setup(main), start(day), stop(). Design: design/gdd/pacing.md

signal happened(what: String)

var chain := 0                     ## snaps in a row
var counts := {}                   ## what happened this shift, for the report and the tests

var _main: Main
var _t: Dictionary
var _on := false
var _last_snap := -99.0
var _threw: Dictionary = {}        ## present -> {from: Vector3, at: seconds}
var _shipped_at: Array[float] = []
var _last_near := -99.0
var _celebrated := -1              ## the quota that has had its moment
var _slow_until := 0.0


func setup(main: Main) -> void:
	_main = main
	_t = main.data.tuning.pace.moments
	main.events.happened.connect(_on_news)
	main.chatter[&"far_shot"] = ["CHAT_HYPE", 3, 2500]
	main.chatter[&"far_shot_xl"] = ["CHAT_HYPE", 4, 4000]
	main.chatter[&"double"] = ["CHAT_HYPE", 3, 1500]
	main.chatter[&"triple"] = ["CHAT_HYPE", 4, 3000]


func start(_day: int) -> void:
	_reset()
	_on = bool(_main.data.tuning.pace.on) and not _main.shift.mine


func stop() -> void:
	_on = false
	_reset()
	Engine.time_scale = 1.0


func _reset() -> void:
	chain = 0
	counts.clear()
	_threw.clear()
	_shipped_at.clear()
	_last_snap = -99.0
	_last_near = -99.0
	_celebrated = -1
	_slow_until = 0.0


func _exit_tree() -> void:
	Engine.time_scale = 1.0


func _now() -> float:
	return _main.shift.elapsed


func _count(what: String) -> void:
	counts[what] = int(counts.get(what, 0)) + 1
	_main.events.tell(&"pace_moment", _main.elf.global_position, {"what": what})
	happened.emit(what)


func _on_news(what: StringName, where: Vector3, info: Dictionary) -> void:
	if not _on or _main.shift.state != Shift.State.WORKING:
		return
	match what:
		&"clicked":
			_snap(where, info.get("part") as Part)
		&"threw":
			var p := info.get("part") as Part
			if p != null and p.is_present():
				_threw[p] = {"from": _main.elf.global_position, "at": _now()}
		&"accepted":
			_shipped(where, info)
		&"landed":
			_landed(info.get("part") as Part)


# ---------------------------------------------------------------- snaps

## Each snap within a few seconds of the last rings a note higher.
func _snap(where: Vector3, toy: Part) -> void:
	var t := _now()
	chain = chain + 1 if t - _last_snap <= float(_t.chain_window) else 1
	_last_snap = t
	var notes: Array = _t.chain_notes
	var i := mini(chain - 1, mini(int(_t.chain_max), notes.size()) - 1)
	_main.sound.play("bell", where, float(notes[i]), -6.0)
	_main.comedy.burst(where, 5 + 2 * i, [Color("ffe14d"), Color.WHITE], 1.1 + 0.15 * i)
	if toy != null and is_instance_valid(toy) and toy.facts().missing.is_empty():
		_main.sound.play("bell", where, float(notes[mini(i + 2, notes.size() - 1)]), -4.0)       # the last piece closes the chord
		_count("toy_done")


# ---------------------------------------------------------------- the chute

func _shipped(where: Vector3, info: Dictionary) -> void:
	var t := _now()
	var sh := _main.shift
	var m := _main
	# a perfect toy: three quick bells and gold, no words
	if info.get("book", false):
		var wm: WeakRef = weakref(m)
		for k in 3:
			get_tree().create_timer(0.09 * k).timeout.connect(func() -> void:
				var main_ref := wm.get_ref() as Main
				if main_ref != null:
					main_ref.sound.play("bell", where, [1.5, 1.88, 2.25][k], -5.0))
		m.comedy.burst(where, 26, [Color("ffd21a"), Color("fff6d8")], 2.0)
		_count("perfect")
	# a long throw: slow motion, a call, a bonus
	var far := _far_throw(where)
	if far > 0:
		_far(far)
	# two or three in quick succession
	var spoke := far > 0
	_shipped_at.append(t)
	_shipped_at = _shipped_at.filter(func(s: float) -> bool: return t - s <= float(_t.double_window))
	if _shipped_at.size() >= 2:
		var triple := _shipped_at.size() >= 3
		m.events.say("PACE_M_TRIPLE" if triple else "PACE_M_DOUBLE", 1.6)
		m.events.tell(&"triple" if triple else &"double", where)
		m.sound.ui("airhorn" if triple else "yay")
		_count("triple" if triple else "double")
		spoke = true
		if triple:
			_shipped_at.clear()
	# the last present of the quota
	if sh.stats.accepted + 1 >= sh.quota and _celebrated != sh.quota:
		_celebrated = sh.quota
		if spoke:                              # the centre of the glass holds one message: let the call have it first
			var wm: WeakRef = weakref(m)
			var ws: WeakRef = weakref(self)
			get_tree().create_timer(1.6, true, false, true).timeout.connect(func() -> void:
				var main_ref := wm.get_ref() as Main
				var self_ref := ws.get_ref() as Moments
				if main_ref != null and self_ref != null and main_ref.shift.state == Shift.State.WORKING:
					self_ref._celebrate(where))
		else:
			_celebrate(where)


func _far_throw(where: Vector3) -> int:
	var best := 0
	for p: Variant in _threw.keys():
		var rec: Dictionary = _threw[p]
		if _now() - float(rec.at) > float(_t.far_window):
			_threw.erase(p)
		elif not is_instance_valid(p) or (p as Part).is_queued_for_deletion() or (p as Part).global_position.distance_to(where) < 2.0:
			var d := Vector2((rec.from as Vector3).x - where.x, (rec.from as Vector3).z - where.z).length()
			if d >= float(_t.far_xl):
				best = 2
			elif d >= float(_t.far_min):
				best = maxi(best, 1)
			_threw.erase(p)
	return best


func _far(tier: int) -> void:
	var m := _main
	var key := "PACE_M_FAR_%d" % (1 + m.rng.randi_range(0, 5)) if tier == 1 else "PACE_M_FARXL_%d" % (1 + m.rng.randi_range(0, 3))
	m.events.say(key, 1.8)
	m.events.tell(&"far_shot" if tier == 1 else &"far_shot_xl", m.room.chute_mouth)
	m.sound.ui("airhorn" if tier == 2 else "aura_up")
	m.comedy.burst(m.room.chute_mouth, 30 * tier, Comedy._party(), 2.5)
	_count("far_shot" if tier == 1 else "far_shot_xl")
	_slow()


## A beat of slow motion. Skipped for reduced motion; always given back.
func _slow() -> void:
	if bool(_main.data.tuning.fx.reduced_motion) or _now() < _slow_until:
		return
	_slow_until = _now() + float(_t.slow_secs) * 4.0
	Engine.time_scale = float(_t.slow)
	get_tree().create_timer(float(_t.slow_secs), true, false, true).timeout.connect(func() -> void: Engine.time_scale = 1.0)


## A thrown present came down beside the chute.
func _landed(p: Part) -> void:
	if p == null or not _threw.has(p):
		return
	var rec: Dictionary = _threw[p]
	var near := p.global_position.distance_to(_main.room.chute_mouth)
	if _now() - float(rec.at) > float(_t.near_window) or near > float(_t.near_radius) or near < 0.6 or _now() - _last_near < float(_t.near_gap):
		return
	if p.global_position.y > 0.6 and p.linear_velocity.length() > 2.0:
		return                     # still flying
	_last_near = _now()
	_threw.erase(p)
	_main.events.say("PACE_M_NEAR_%d" % (1 + _main.rng.randi_range(0, 3)), 1.6)
	_main.sound.ui("aww")
	_count("near_miss")


# ---------------------------------------------------------------- quota

func _celebrate(where: Vector3) -> void:
	var m := _main
	m.events.say("PACE_M_LAST_%d" % (1 + m.rng.randi_range(0, 2)), float(_t.last_secs))
	m.events.tell(&"quota_met", where)
	m.sound.ui("fanfare_%d" % clampi(m.career.day, 0, 4))
	m.hud.flash(Ui.GOLD, 0.25)
	var wm: WeakRef = weakref(m)
	for i in 3:
		get_tree().create_timer(0.25 * i).timeout.connect(func() -> void:
			var main_ref := wm.get_ref() as Main
			if main_ref != null and main_ref.shift.state == Shift.State.WORKING:
				main_ref.comedy.burst(main_ref.room.chute_mouth + Vector3(-0.8, 0.6 + 0.2 * i, 0.3 * (i - 1)), 40, Comedy._party(), 3.0))
	m._say(m._line("PACE_G_LAST"))
	_count("quota_met")
