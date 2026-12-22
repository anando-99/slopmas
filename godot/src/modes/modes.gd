class_name Modes
extends Node
## Reasons to come back. Overtime (endless, one press to go again), the shift of the day (same for everyone, from the date alone),
## and for the normal week from week 2: a theme, a contract clause per day, and customers' special orders.
## A feature: setup(main), start(day), stop(). Overtime and the daily shift never touch the career save. Design: design/gdd/modes.md

enum Run { NONE, OVERTIME, DAILY }

var main: Main
var run := Run.NONE
var save := ModesSave.new()
var twists := Twists.new()
var orders := Orders.new()
var themes := Themes.new()
var ui := ModesUi.new()
var day := {}                      ## the daily shift in play (Daily.make)
var result := {}                   ## what the last Overtime or daily shift came to

var _t: Dictionary
var _counts := {}                  ## what happened in this run, by news name
var _seq := ""                     ## one letter per present: B perfect, C fine, R rejected
var _aura0 := 0
var _samples: Array[int] = []      ## score every few seconds: the ghost of the next run
var _absurds := 0
var _next_absurd := 0.0
var _next_memo := 0.0
var _next_sample := 0.0
var _bonus := 0.0                  ## seconds just added, shown on the card for a moment
var _bonus_left := 0.0
var _clause := ""
var _gen := 0                      ## goes up when a run ends, so a late timer knows it is stale
var _goal_done := false
var _left_at := 0.0
var _clock := 0.0


func setup(m: Main) -> void:
	main = m
	main.modes = self
	_t = m.data.tuning.modes
	twists.setup(m)
	ui.setup(m)
	orders.setup(m, ui)
	themes.setup(m)
	var known: Array = _t.epitaphs.map(func(e: Dictionary) -> String: return e.id)
	for i in int(_t.epitaph_fall):
		known.append("EP_FALL_%d" % (i + 1))
	save.load_from(_path(), known)
	main.hud.card_hook = _card
	main.menu.mode_chosen.connect(_chosen)
	main.events.happened.connect(_on_news)
	main.shift.state_changed.connect(_on_state)
	main.shift.counted.connect(_counted)


func _exit_tree() -> void:
	twists.clear()


func _path() -> String:
	return ModesSave.path_for(main.save_path)


## True while Overtime or the daily shift is on: the career is left alone.
func solo() -> bool:
	return run != Run.NONE


## What the pause slip says the goal is.
func goal(normal: String) -> String:
	match run:
		Run.OVERTIME:
			return main.tr("OT_PAUSE_GOAL")
		Run.DAILY:
			return goal_text(day, true)
	return normal


func unlocked(id: String) -> bool:
	return save.shifts >= int(_t.unlock[id]) or main.career.day > 0 or main.career.week > 0


# ---------------------------------------------------------------- the title desk

## What the title's picker shows.
func title_facts() -> Dictionary:
	var today := Daily.make(Daily.today(), _t)
	var rec: Dictionary = save.daily.get(today.date, {})
	return {
		"overtime": {"locked": not unlocked("overtime"), "new": not save.has_seen("overtime"), "best": int(save.best[0].score) if not save.best.is_empty() else -1},
		"daily": {"locked": not unlocked("daily"), "new": not save.has_seen("daily"), "title": _title(today), "done": not rec.is_empty(), "met": not rec.is_empty() and rec.met},
	}


func _chosen(id: String, arg: String) -> void:
	match id:
		"overtime":
			begin_overtime()
		"daily":
			open_daily(arg)
		"daily_go":
			begin_daily(arg)


# ---------------------------------------------------------------- a run

func _open_run(kind: Run) -> void:
	_gen += 1
	run = kind
	main.get_tree().paused = false
	twists.clear()
	orders.stop()
	main.menu.close()
	main.playing = true
	main.hud.visible = true
	main.sound.hush()
	main._tidy()
	main._place_elf()
	main.elf.camera.get_parent().rotation.x = 0.0
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	main.aura.total = 0
	main.aura.combo = 0
	main.aura.left = 0.0
	main._guide = Main.GUIDE.size()
	if main.shift.state == Shift.State.REVIEW:
		main.shift.next_day()
	main.shift.plan(4, 0, false)
	main.shift.locked = true
	_counts.clear()
	_seq = ""
	_samples.clear()
	_absurds = 0
	_bonus_left = 0.0
	_goal_done = false
	main.room.mood(&"normal")
	main.hud.goal("")


func begin_overtime() -> void:
	if not unlocked("overtime"):
		return
	save.see("overtime")
	save.save(_path())
	if main.menu.screen == "title":
		main.menu.stamp_over(main.tr("OT_TITLE"))
	_open_run(Run.OVERTIME)
	var o: Dictionary = _t.overtime
	main.shift.add_time(float(o.start) - main.shift.time_left())
	main.shift.quota = 2
	main.shift.clock_in()


func begin_daily(date: String) -> void:
	if not unlocked("daily") or not _playable(date):
		return
	save.see("daily")
	save.save(_path())
	day = Daily.make(date, _t)
	_open_run(Run.DAILY)
	main.rng.seed = int(day.seed)
	main.shift.add_time(float(day.seconds) - main.shift.time_left())
	main.shift.quota = int(day.goal.n) if day.goal.type in ["ship", "clean"] else 2
	main.shift.clock_in()


## A feature's start: the working day has begun.
func start(_day: int) -> void:
	_clock = 0.0
	match run:
		Run.NONE:
			_start_normal()
		Run.OVERTIME:
			_start_overtime()
		Run.DAILY:
			_start_daily()


func stop() -> void:
	twists.clear()
	orders.stop()
	ui.hide_all()


## Back to the title: everything of the modes undone.
func leave() -> void:
	_gen += 1
	run = Run.NONE
	day = {}
	_clause = ""
	twists.clear()
	orders.stop()
	orders.filled.clear()
	ui.hide_all()
	themes.clear()
	main.shift.locked = false
	main.rng.randomize()


func _on_news(what: StringName, _where: Vector3, _info: Dictionary) -> void:
	if run != Run.NONE and main.shift.state == Shift.State.WORKING:
		_counts[what] = int(_counts.get(what, 0)) + 1


func _on_state(state: Shift.State) -> void:
	if state == Shift.State.REVIEW and run == Run.NONE and main.playing and not main.shift.mine:
		save.shifts += 1
		save.save(_path())


func _counted() -> void:
	if run == Run.OVERTIME or (run == Run.DAILY and day.goal.type in ["perfect", "aura"]):
		main.shift.quota = int(main.shift.stats.accepted) + 2


# ---------------------------------------------------------------- the normal week

## Called with the briefing: the week's theme, its intro on Monday, today's clause.
func brief(lines: Array[String]) -> void:
	if run != Run.NONE:
		return
	var week := main.career.week
	var theme := themes.of_week(week)
	themes.apply(week)
	_clause = ""
	ui.hide_all()
	if theme.is_empty():
		return
	var name := themes.name_of(theme.id)
	if main.career.day == 0 and not main.career.mine:
		lines.insert(0, main.tr("TH_%s_INTRO" % String(theme.id).to_upper()).format({"week": week + 1}))
		main.hud.say(name, 3.5)
	if main.career.mine:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = week * 31 + main.career.day + 7
	var mild := twists.mild()
	_clause = mild[rng.randi_range(0, mild.size() - 1)]
	lines.append(main._line("CL_INTRO").format({"title": twists.title(_clause), "text": twists.text(_clause)}))
	_show_clause()


func _show_clause() -> void:
	if _clause != "":
		ui.tag(main.tr("CL_TAG").format({"title": twists.title(_clause)}), twists.text(_clause))


func _start_normal() -> void:
	if main.shift.mine:
		return
	if _clause != "":
		twists.on(_clause)
		_show_clause()
	orders.start(main.career.day, main.career.week)


## The music of the week's theme, if there is one.
func track(base: String) -> String:
	match run:
		Run.OVERTIME:
			return _t.overtime.track
		Run.DAILY:
			return _t.daily.track
	return base if main.shift.mine or themes.current.is_empty() else String(themes.current.track)


## Main's verdict goes through here: a filled order counts whatever Inspection says, Overtime pays in time, runs keep their squares.
func judged(facts: Dictionary, verdict: Dictionary) -> Dictionary:
	var out := orders.judge(facts, verdict)
	if run == Run.NONE:
		return out
	var rejected: bool = out.verdict == Inspection.REJECTED
	_seq += "R" if rejected else ("B" if out.verdict == Inspection.BOOK else "C")
	if run == Run.OVERTIME and not rejected:
		_bonus = float(_t.overtime.book if out.verdict == Inspection.BOOK else _t.overtime.ok)
		_bonus_left = 2.0
		main.shift.add_time(_bonus)
	return out


## A thank-you letter for each order filled today, pinned beside the review.
func after_review() -> void:
	if run != Run.NONE or (orders.filled.is_empty() and orders.missed == ""):
		return
	var form: Control = main.hud._form
	var sheet: Control = form._sheet
	var paper := Desk.sheet(Desk.PAPER if not orders.filled.is_empty() else Desk.STICKIES[0], {"margin": 12, "width": 270.0, "border": 3.0, "shadow": 7.0, "fold": 22.0, "ruled": 30.0 if not orders.filled.is_empty() else 0.0})
	var v := VBoxContainer.new()
	paper.add_child(v)
	if orders.filled.is_empty():
		var l := Ui.label(main._line("OR_MISSED"), 28, Ui.INK, Ui.BOLD)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 246.0
		v.add_child(l)
	else:
		v.add_child(_small(main.tr("OR_LETTER_HEAD")))
		for o: Dictionary in orders.filled.slice(0, 2):
			var u := String(o.id).to_upper()
			var body := Desk.typed(main.tr("OR_%s_THANKS" % u), 24, Desk.BIRO)
			body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			body.custom_minimum_size.x = 246.0
			v.add_child(body)
		v.add_child(_small(main.tr("OR_LETTER_PS")))
	form.add_child(paper)
	paper.reset_size()
	paper.rotation = -0.035
	var home := (form.get_viewport_rect().size - sheet.size) / 2.0      # the sheet itself is still sliding in
	var rest := Vector2(maxf(8.0, home.x - 292.0), home.y + 110.0)
	paper.position = rest
	if main.hud.lanes.still:
		return
	paper.modulate.a = 0.0
	paper.position = rest + Vector2(-300, 0)
	var tw := paper.create_tween().set_parallel()
	tw.tween_property(paper, "modulate:a", 1.0, 0.3).set_delay(2.4)
	tw.tween_property(paper, "position", rest, 0.4).set_delay(2.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _small(text: String) -> Label:
	var l := Desk.typed(text, 24, Color("7a7266"))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 246.0
	return l


# ---------------------------------------------------------------- Overtime

func _start_overtime() -> void:
	main.chaos.stop()                  # no plan of HR's: the absurdities are on a ladder, one a minute
	main.conveyor.day = int(_t.overtime.day)
	main.conveyor.pool.clear()
	_aura0 = main.aura.total
	_next_absurd = float(_t.overtime.every)
	_next_memo = float(_t.overtime.memo_every)
	_next_sample = 0.0
	_first_toy()
	main._say(main._line("OT_START_SAY"))
	_overtime_tag()


## A train that only wants its last two wheels, on the bench, with the wheels beside it: the first thing to do is obvious.
func _first_toy() -> void:
	var toy: String = _t.overtime.first_toy
	var at := Room.STAND + Vector3(0, 0.22, 0)
	var base := main.factory.make(main.data.toys[toy].base, at)
	await get_tree().physics_frame
	if not is_instance_valid(base):
		return
	var wheels := 0
	for s: Node in base.get_children():
		if s is Marker3D:
			if s.get_meta(&"part") == "wheel":
				wheels += 1
				if wheels > 2:
					continue
			var p := main.factory.make(s.get_meta(&"part"), (s as Marker3D).global_position)
			p.global_basis = (s as Marker3D).global_basis
			main.assembly.attach_quietly(base, p, s)
	for z: float in [-0.25, 0.25]:
		main.factory.make("wheel", Room.STAND + Vector3(1.2, 0.3, z))


func _physics_process(delta: float) -> void:
	if not main.playing or main.shift.state != Shift.State.WORKING:
		return
	twists.tick(delta)
	orders.tick(delta)
	_bonus_left = maxf(0.0, _bonus_left - delta)
	match run:
		Run.OVERTIME:
			_tick_overtime(delta)
		Run.DAILY:
			_tick_daily(delta)


func score() -> int:
	return maxi(0, main.aura.total - _aura0)


func _tick_overtime(delta: float) -> void:
	var o: Dictionary = _t.overtime
	var t := main.shift.elapsed
	main.conveyor.progress = clampf(t / float(o.ramp), 0.0, float(o.max_progress))
	if t >= _next_absurd:
		_next_absurd += float(o.every)
		_absurd()
	if t >= _next_memo:
		_next_memo += float(o.memo_every)
		main.shift.issue_memo()
	while t >= _next_sample:
		_samples.append(score())
		_next_sample += float(o.sample)
	_clock += delta
	if _clock >= 0.25:
		_clock = 0.0
		_overtime_tag()


func _absurd() -> void:
	var id := ""
	for l: String in _t.overtime.ladder:
		if not twists.is_on(l):
			id = l
			break
	_absurds += 1
	main.sound.ui("dun")
	main._say(main._line("OT_ABSURD_SAY"))
	main.hud.chat.react("CHAT_CHAOS", 2, 200)
	if id == "":
		main.shift.issue_memo()
		return
	twists.on(id)
	main.hud.say(main.tr("OT_ABSURD").format({"title": twists.title(id)}), 3.0)


func _overtime_tag() -> void:
	var last := ""
	for l: String in _t.overtime.ladder:
		if twists.is_on(l):
			last = l
	var head := main.tr("OT_ABSURD_NONE") if last == "" else main.tr("OT_ABSURD_TAG").format({"n": _absurds, "title": twists.title(last)})
	var ghost := _ghost()
	ui.tag(head, ghost[0], ghost[1])


## The best run so far at this moment of the clock: how far ahead or behind of it we are, as words.
func _ghost() -> Array:
	var best := save.curve
	if best.is_empty():
		return [main.tr("OT_GHOST_NONE"), Ui.INK]
	var sample := float(_t.overtime.sample)
	var s := score()
	var t := main.shift.elapsed
	if s <= 0:
		var at := clampf(t / sample, 0.0, best.size() - 1.0)
		var j := int(at)
		var old := lerpf(best[j], best[mini(j + 1, best.size() - 1)], at - j)
		return [main.tr("OT_GHOST_BEST").format({"n": Hud._commas(int(old))}), Ui.INK]
	if s > best[best.size() - 1]:
		return [main.tr("OT_GHOST_BEYOND"), Ui.GOOD]
	var k := 0
	while best[k] < s:
		k += 1
	var reach := float(k) * sample
	if k > 0 and best[k] > best[k - 1]:
		reach = (k - 1 + float(s - best[k - 1]) / float(best[k] - best[k - 1])) * sample
	var ahead := reach - t
	if absf(ahead) < 1.0:
		return [main.tr("OT_GHOST_EVEN"), Ui.INK]
	return [main.tr("OT_GHOST_AHEAD" if ahead > 0.0 else "OT_GHOST_BEHIND").format({"n": int(absf(ahead))}), Ui.GOOD if ahead > 0.0 else Ui.BAD]


func _finish_overtime() -> void:
	var o: Dictionary = _t.overtime
	var secs := int(main.shift.elapsed)
	var s: int = score()
	_samples.append(s)
	var medal := -1
	for i in o.medals.size():
		if s >= int(o.medals[i][1]):
			medal = i
	var next := 0
	if medal + 1 < o.medals.size():
		next = int(o.medals[medal + 1][1])
	var stats: Dictionary = main.shift.stats
	var epitaph := _epitaph(secs)
	var before := int(save.best[0].score) if not save.best.is_empty() else -1
	var place := save.add_run({"score": s, "secs": secs, "toys": int(stats.accepted), "perfect": int(stats.book), "epitaph": epitaph, "medal": medal}, _samples, int(o.table))
	save.save(_path())
	result = {"score": s, "secs": secs, "toys": int(stats.accepted), "perfect": int(stats.book), "absurd": _absurds, "epitaph": epitaph, "medal": medal, "place": place, "best_before": before, "next": next}
	main.events.tell(&"overtime_over", main.elf.global_position, {"aura": s})
	main.hud.say(main.tr("OT_TIMES_UP"), 2.0)
	main._say(main._line("OT_TIMES_SAY"))
	_later(float(o.end_wait), _show_overtime)


## The epitaph: one of the ones whose condition this run met, else one of the fallbacks.
func _epitaph(secs: int) -> String:
	var stats: Dictionary = main.shift.stats
	var c := {"bitten": _counts.get(&"bitten", 0), "stolen": stats.stolen, "falls": stats.falls, "wasted": stats.wasted, "rejected": stats.rejected, "glue": stats.glue,
		"dropped": stats.dropped, "pressed": _counts.get(&"pressed", 0), "honked": _counts.get(&"honked", 0), "cocoa": _counts.get(&"cocoa", 0), "fish": _counts.get(&"fish", 0),
		"sigma": _counts.get(&"sigma", 0), "clean": int(stats.book) if int(stats.rejected) == 0 else 0, "noship": int(int(stats.accepted) == 0), "short": int(secs <= 120), "long": int(secs >= 480)}
	var hits: Array[String] = []
	for e: Dictionary in _t.epitaphs:
		if int(c.get(e.stat, 0)) >= int(e.min):
			hits.append(e.id)
	if hits.is_empty():
		return "EP_FALL_%d" % (main.rng.randi_range(1, int(_t.epitaph_fall)))
	return hits[main.rng.randi_range(0, hits.size() - 1)]


func _show_overtime() -> void:
	main.hud.visible = false
	main.sound.music("end")
	main.sound.ui("airhorn" if int(result.medal) >= 1 else "dun")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var o: Dictionary = _t.overtime
	ModesPages.overtime_over(main.menu, main.menu.open_screen("overtime_over", 0.5), result, save.best, o.medals, begin_overtime, main.to_title)


# ---------------------------------------------------------------- the shift of the day

func _start_daily() -> void:
	main.conveyor.day = 4
	main.conveyor.pool.clear()
	main.chaos.start(2)                # planned from the seeded dice, not from this player's week
	main.kevin.start(2)
	for id: String in day.twists:
		twists.on(id)
	_goal_done = false
	main._say(main.tr("DY_START_SAY"))
	_daily_tag()


func _tick_daily(delta: float) -> void:
	_clock += delta
	if _clock < 0.25:
		return
	_clock = 0.0
	_daily_tag()
	if not _goal_done and Daily.met(day.goal, _stats()):
		_goal_done = true
		_left_at = main.shift.time_left()
		main.sound.ui("yay")
		main.hud.flash(Ui.GOLD)
		main._say(main.tr("DY_DONE_SAY"))
		_later(1.4, func() -> void: main.shift.add_time(-main.shift.time_left()))      # clock out early; the shift ends a second later


func _stats() -> Dictionary:
	var s: Dictionary = main.shift.stats
	return {"shipped": int(s.accepted), "perfect": int(s.book), "rejected": int(s.rejected), "aura": score()}


func goal_text(d: Dictionary, say := false) -> String:
	return main.tr(("DY_GOAL_SAY_" if say else "DY_GOAL_") + String(d.goal.type).to_upper()).format({"n": Hud._commas(int(d.goal.n))})


func _title(d: Dictionary) -> String:
	return " + ".join(d.twists.map(func(id: String) -> String: return twists.title(id)))


func _daily_tag() -> void:
	var p := Daily.progress(day.goal, _stats())
	var progress := main.tr("DY_PROGRESS_AURA" if day.goal.type == "aura" else "DY_PROGRESS").format({"a": Hud._commas(p[0]), "b": Hud._commas(p[1])})
	ui.tag(_title(day), "%s  %s" % [goal_text(day), progress])


func _finish_daily() -> void:
	var s := _stats()
	var left := int(_left_at) if _goal_done else 0
	var met := Daily.met(day.goal, s)
	s["left"] = left
	var was: Dictionary = save.daily.get(day.date, {})
	if was.is_empty() or not (was.met and not met):
		save.daily[day.date] = {"met": met, "shipped": s.shipped, "perfect": s.perfect, "rejected": s.rejected, "aura": s.aura, "left": left, "grid": _seq.substr(0, 12)}
	save.save(_path())
	result = {"day": day, "title": _title(day), "met": met, "stats": s, "seq": _seq.substr(0, 12), "goal_text": goal_text(day)}
	if met:
		main.events.tell(&"daily_done", main.elf.global_position, {"aura": s.aura, "date": day.date})
	main.hud.say(main.tr("DY_RES_STAMP_MET" if met else "DY_RES_STAMP_MISS"), 2.0)
	_later(float(_t.overtime.end_wait), _show_daily)


func _show_daily() -> void:
	main.hud.visible = false
	main.sound.music("end")
	main.sound.ui("airhorn" if result.met else "dun")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	ModesPages.daily_over(main.menu, main.menu.open_screen("daily_over", 0.5), result, _copy, begin_daily.bind(day.date), open_daily.bind(day.date), main.to_title)


## The text for the clipboard: emoji squares, no names, no twist, nothing personal.
func share_text() -> String:
	var s: Dictionary = result.stats
	var secs := int(s.left)
	return Daily.share(result.day, Daily.squares(result.seq), result.met, secs, main.tr("DY_SHARE_TITLE"), main.tr("DY_SHARE_MET"), main.tr("DY_SHARE_MISS"),
		main.tr("DY_SHARE_TIME").format({"m": secs / 60, "s": "%02d" % (secs % 60)}))


func _copy() -> void:
	DisplayServer.clipboard_set(share_text())


func _playable(date: String) -> bool:
	if not Daily.valid(date):
		return false
	var i := Daily.index(date)
	return i <= Daily.index(Daily.today()) and i >= Daily.index(_t.daily.epoch)


## The briefing for a day (today when `date` is empty) with the calendar of past ones.
func open_daily(date := "") -> void:
	if not unlocked("daily"):
		return
	var today := Daily.today()
	date = today if not _playable(date) else date
	save.see("daily")
	save.save(_path())
	var d := Daily.make(date, _t)
	var cal: Array[Dictionary] = []
	var t_idx := Daily.index(today)
	var start := t_idx - (Daily.weekday(today) + 6) % 7 - 28
	for i in 35:
		var idx := start + i
		var dt := Daily.date_of(idx)
		var rec: Dictionary = save.daily.get(dt, {})
		var state := "future" if idx > t_idx else ("locked" if idx < Daily.index(_t.daily.epoch) else ("open" if rec.is_empty() else ("met" if rec.met else "done")))
		cal.append({"date": dt, "state": state, "today": idx == t_idx})
	var info := {"day": d, "date": date, "title": _title(d), "goal_text": goal_text(d), "record": save.daily.get(date, {}), "cal": cal,
		"twists": d.twists.map(func(id: String) -> Dictionary: return {"title": twists.title(id), "text": twists.text(id)}),
		"date_text": "%s %d %s" % [main.tr("WD_%d" % Daily.weekday(date)).substr(0, 3), int(date.substr(8, 2)), main.tr("MO_%d" % int(date.substr(5, 2)))]}
	var menu := main.menu
	ModesPages.daily(menu, menu.open_screen("daily", 0.55), info, func() -> void: menu.mode_chosen.emit("daily_go", date), func(dt: String) -> void: open_daily(dt), menu.go_back)


# ---------------------------------------------------------------- the card

func _card() -> Dictionary:
	if run == Run.NONE or main.shift.state != Shift.State.WORKING:
		return {}
	var left := main.shift.time_left()
	if run == Run.OVERTIME:
		var name := main.tr("OT_CARD_DAY")
		return {"day": name + (" " + main.tr("OT_PLUS").format({"n": int(_bonus)}) if _bonus_left > 0.0 else ""), "clock": ModesUi.clock(left), "late": left <= 15.0,
			"bar": 1.0 - clampf(left / float(_t.overtime.start), 0.0, 1.0), "quota_head": main.tr("OT_COUNT"), "quota_num": str(int(main.shift.stats.accepted))}
	var p := Daily.progress(day.goal, _stats())
	return {"day": main.tr("DY_CARD_DAY"), "clock": ModesUi.clock(left), "late": left <= 30.0, "bar": 1.0 - clampf(left / float(day.seconds), 0.0, 1.0),
		"quota_head": main.tr("DY_QUOTA"), "quota_num": "%s / %s" % [Hud._commas(p[0]), Hud._commas(p[1])]}


## Called by Main when the shift ends: true when a mode shows its own card instead of the review.
func review() -> bool:
	match run:
		Run.OVERTIME:
			_finish_overtime()
		Run.DAILY:
			_finish_daily()
		_:
			return false
	return true


func _later(secs: float, what: Callable) -> void:
	var g := _gen
	var ws: WeakRef = weakref(self)
	main.get_tree().create_timer(secs, false).timeout.connect(func() -> void:
		var s := ws.get_ref() as Modes
		if s != null and g == s._gen and what.is_valid():
			what.call())
