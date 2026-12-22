extends GdUnitTestSuite
## Overtime, the shift of the day, twists, themes and orders. Design: design/gdd/modes.md

const SAVE := "user://test_modes.json"
var main: Main
var modes: Modes
var news: Array[Dictionary] = []


func before_test() -> void:
	main = auto_free(load("res://main.tscn").instantiate())
	main.save_path = SAVE
	add_child(main)
	modes = main.modes
	news.clear()
	main.events.happened.connect(func(what: StringName, _a: Vector3, info: Dictionary) -> void: news.append({"what": what, "info": info}))
	await ticks(5)


func after_test() -> void:
	for p: Part in get_tree().get_nodes_in_group(&"parts"):
		p.discard()
	for f: String in [SAVE, SAVE.get_basename() + ".achievements.json", SAVE.get_basename() + ".modes.json", SAVE.get_basename() + ".records.json", SAVE.get_basename() + ".settings.cfg"]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	await ticks(2)


func ticks(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func unlock() -> void:
	modes.save.shifts = 1


func told(what: StringName) -> Array[Dictionary]:
	return news.filter(func(n: Dictionary) -> bool: return n.what == what)


func t() -> Dictionary:
	return main.data.tuning.modes


# ---------------------------------------------------------------- the daily shift is the same for everyone

func test_a_date_always_makes_the_same_shift() -> void:
	var a := Daily.make("2027-03-05", t())
	var b := Daily.make("2027-03-05", t())
	assert_dict(a).is_equal(b)
	assert_int(Daily.index("2026-12-22") - Daily.index("2026-12-21")).is_equal(1)
	assert_str(Daily.date_of(Daily.index("2027-03-05"))).is_equal("2027-03-05")


func test_the_first_week_has_one_twist_and_later_weeks_two() -> void:
	for i in 7:
		assert_int(Daily.make(Daily.date_of(Daily.index(t().daily.epoch) + i), t()).twists.size()).is_equal(1)
	var kinds := {}
	for i in range(7, 80):
		var d := Daily.make(Daily.date_of(Daily.index(t().daily.epoch) + i), t())
		assert_int(d.twists.size()).is_equal(2)
		assert_bool(main.modes.twists.defs[d.twists[0]].group != main.modes.twists.defs[d.twists[1]].group).is_true()
		kinds[d.twists[0]] = true
	assert_int(kinds.size()).is_greater(8)      # the days are not all alike


func test_dates_are_checked() -> void:
	assert_bool(Daily.valid("2026-12-21")).is_true()
	for bad: String in ["", "x", "2026-13-01", "2026-12-00", "26-12-21", "2026/12/21", "2026-12-2a"]:
		assert_bool(Daily.valid(bad)).is_false()


func test_goals_are_in_range_and_met_correctly() -> void:
	for i in 60:
		var d := Daily.make(Daily.date_of(Daily.index(t().daily.epoch) + i), t())
		assert_int(d.goal.n).is_greater(1)
	assert_bool(Daily.met({"type": "clean", "n": 3}, {"shipped": 3, "perfect": 0, "rejected": 1, "aura": 0})).is_false()
	assert_bool(Daily.met({"type": "clean", "n": 3}, {"shipped": 3, "perfect": 0, "rejected": 0, "aura": 0})).is_true()
	assert_bool(Daily.met({"type": "aura", "n": 4000}, {"shipped": 0, "perfect": 0, "rejected": 0, "aura": 4000})).is_true()


func test_the_share_text_has_squares_and_nothing_personal() -> void:
	var d := Daily.make("2027-01-05", t())
	var text := Daily.share(d, Daily.squares("BBCRC"), true, 61, "SLOPMAS Shift #{n}", "Goal met", "Goal missed", "1:01 left")
	assert_str(text).contains("🟩🟩🟨🟥🟨")
	assert_str(text).contains("SLOPMAS Shift #")
	for twist: String in d.twists:
		assert_str(text.to_lower()).not_contains(main.modes.twists.title(twist).to_lower())


# ---------------------------------------------------------------- twists

func test_there_are_plenty_of_twists_and_all_have_words() -> void:
	assert_int(modes.twists.defs.size()).is_greater_equal(20)
	for id: String in modes.twists.defs:
		for part: String in ["TITLE", "TEXT", "SAY"]:
			var key := "TW_%s_%s" % [id.to_upper(), part]
			assert_str(tr(key)).is_not_equal(key)
	assert_int(modes.twists.mild().size()).is_greater_equal(8)


func test_every_twist_is_fully_undone() -> void:
	unlock()
	main.begin(true)
	main.career.shipped = 1
	main.career.day = 2
	main.start_day()
	main.room.punch_clock.used.emit()
	await ticks(5)
	var before := JSON.stringify(main.data.tuning)
	var g: float = PhysicsServer3D.area_get_param(main.room.get_world_3d().space, PhysicsServer3D.AREA_PARAM_GRAVITY)
	var fov := main.elf.fov
	var invert := main.elf.invert_y
	for id: String in modes.twists.defs:
		assert_bool(modes.twists.on(id)).is_true()
		await ticks(35)
		modes.twists.off(id)
		await ticks(3)
		assert_str(JSON.stringify(main.data.tuning)).is_equal(before)
		assert_float(PhysicsServer3D.area_get_param(main.room.get_world_3d().space, PhysicsServer3D.AREA_PARAM_GRAVITY)).is_equal(g)
		assert_float(main.elf.fov).is_equal(fov)
		assert_bool(main.elf.invert_y).is_equal(invert)
		assert_bool(main.conveyor.turbo).is_false()
		assert_int(main.conveyor.pool.size()).is_equal(0)
		assert_bool(main.shift.memo.is_empty() or main.shift.memo_age < 900.0).is_true()
	assert_int(modes.twists.active.size()).is_equal(0)


func test_twin_kevin_is_there_and_gone() -> void:
	unlock()
	main.begin(true)
	main.career.shipped = 1
	main.start_day()
	main.room.punch_clock.used.emit()
	await ticks(5)
	var n := main.get_children().filter(func(c: Node) -> bool: return c is Kevin).size()
	modes.twists.on("twin")
	assert_int(main.get_children().filter(func(c: Node) -> bool: return c is Kevin).size()).is_equal(n + 1)
	modes.twists.off("twin")
	await ticks(3)
	assert_int(main.get_children().filter(func(c: Node) -> bool: return c is Kevin).size()).is_equal(n)


func test_goose_monday_brings_only_geese_and_wrapped_parts_open_when_lifted() -> void:
	unlock()
	main.begin(true)
	main.career.shipped = 1
	main.start_day()
	main.room.punch_clock.used.emit()
	await ticks(5)
	modes.twists.on("goose")
	main.conveyor.bag.clear()
	for i in 5:
		for id: String in main.conveyor.fill_bag():
			assert_bool(id in ["goose_body", "goose_neck", "wing"] or main.data.parts[id].get("junk", false)).is_true()
	modes.twists.off("goose")
	modes.twists.on("wrapped")
	var p := main.factory.make("duck", Vector3(-2, 1.2, 1))
	main.events.tell(&"delivered", p.global_position, {"part": p})
	assert_bool(p.has_meta(&"parcel")).is_true()
	main.events.tell(&"lifted", p.global_position, {"part": p})
	await ticks(2)
	assert_bool(p.has_meta(&"parcel")).is_false()


func test_a_silent_shift_charges_for_noise() -> void:
	unlock()
	main.begin(true)
	main.career.shipped = 1
	main.start_day()
	main.room.punch_clock.used.emit()
	await ticks(5)
	modes.twists.on("silent")
	var aura := main.aura.total
	main.events.tell(&"honked", Vector3.ZERO, {})
	assert_int(main.aura.total).is_equal(aura - int(t().noise.cost))
	main.events.tell(&"honked", Vector3.ZERO, {})      # at once again: not charged twice
	assert_int(main.aura.total).is_equal(aura - int(t().noise.cost))
	modes.twists.off("silent")
	await ticks(1)
	main.events.tell(&"honked", Vector3.ZERO, {})
	assert_int(main.aura.total).is_equal(aura - int(t().noise.cost))


# ---------------------------------------------------------------- Overtime

func test_overtime_is_locked_until_a_shift_is_finished() -> void:
	main.to_title()
	assert_bool(modes.title_facts().overtime.locked).is_true()
	modes.begin_overtime()
	assert_bool(modes.solo()).is_false()
	main.shift.plan(0)
	main.shift.clock_in()
	main.shift.elapsed = 9999.0
	main.shift.tick(0.1)
	assert_int(modes.save.shifts).is_equal(0)      # nobody is playing (title): nothing counted
	main.playing = true
	main.shift.abandon()
	main.shift.plan(0)
	main.shift.clock_in()
	main.shift.elapsed = 9999.0
	main.shift.tick(0.1)
	assert_int(modes.save.shifts).is_equal(1)
	assert_bool(modes.unlocked("overtime")).is_true()


func test_overtime_runs_and_leaves_the_career_alone() -> void:
	unlock()
	main.career.day = 1
	main.career.save(SAVE)
	var career_file := FileAccess.get_file_as_string(SAVE)
	main.to_title()
	var shipped := main.career.shipped
	modes.begin_overtime()
	await ticks(30)
	assert_bool(modes.solo()).is_true()
	assert_int(main.shift.state).is_equal(Shift.State.WORKING)
	assert_float(main.shift.time_left()).is_between(80.0, 90.0)
	assert_bool(main.shift.locked).is_true()
	assert_int(get_tree().get_nodes_in_group(&"parts").size()).is_greater(3)      # the half-built train and its wheels
	# a perfect present buys time, a rejected one does not
	var left := main.shift.time_left()
	modes.judged({}, {"verdict": Inspection.BOOK, "score": 100, "reason": "PERFECT"})
	assert_float(main.shift.time_left() - left).is_equal_approx(float(t().overtime.book), 0.2)
	left = main.shift.time_left()
	modes.judged({}, {"verdict": Inspection.REJECTED, "score": 0, "reason": "MISSING"})
	assert_float(main.shift.time_left()).is_equal_approx(left, 0.2)
	# the clock runs out
	main.aura.total += int(t().overtime.medals[0][1]) + 300
	main.shift.elapsed = 9999.0
	await ticks(5)
	assert_str(main.menu.screen).is_equal("") # the card waits a moment
	await get_tree().create_timer(2.2).timeout
	assert_str(main.menu.screen).is_equal("overtime_over")
	assert_int(modes.result.score).is_equal(int(t().overtime.medals[0][1]) + 300)
	assert_int(modes.result.medal).is_equal(0)
	assert_int(modes.save.best.size()).is_equal(1)
	assert_int(told(&"overtime_over").size()).is_equal(1)
	assert_int(told(&"overtime_over")[0].info.aura).is_equal(int(t().overtime.medals[0][1]) + 300)
	assert_str(FileAccess.get_file_as_string(SAVE)).is_equal(career_file)
	assert_int(main.career.shipped).is_equal(shipped)
	assert_int(modes.twists.active.size()).is_equal(0)
	# AGAIN is one press
	main.menu._stage.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == tr("OT_RES_AGAIN"))[0].pressed.emit()
	await ticks(20)
	assert_str(main.menu.screen).is_equal("")
	assert_int(main.shift.state).is_equal(Shift.State.WORKING)
	assert_float(main.shift.time_left()).is_between(80.0, 90.0)
	main.to_title()
	assert_bool(modes.solo()).is_false()
	assert_bool(main.shift.locked).is_false()


func test_overtime_adds_an_absurdity_every_minute_and_undoes_them() -> void:
	unlock()
	modes.begin_overtime()
	await ticks(10)
	var t0 := main.shift.elapsed
	main.shift.elapsed = float(t().overtime.every) + 0.1
	main.shift.add_time(100.0)
	await ticks(5)
	assert_int(modes.twists.active.size()).is_equal(1)
	main.shift.elapsed = 2.0 * float(t().overtime.every) + 0.1
	main.shift.add_time(100.0)
	await ticks(5)
	assert_int(modes.twists.active.size()).is_equal(2)
	assert_float(t0).is_less(5.0)
	main.to_title()
	assert_int(modes.twists.active.size()).is_equal(0)
	assert_float(PhysicsServer3D.area_get_param(main.room.get_world_3d().space, PhysicsServer3D.AREA_PARAM_GRAVITY)).is_greater(9.0)


func test_the_ghost_says_how_far_ahead_the_old_you_is() -> void:
	unlock()
	modes.save.curve = [0, 1000, 2000, 3000, 4000]
	modes.begin_overtime()
	await ticks(5)
	main.shift.elapsed = 10.0       # the old you had 2000 by now
	main.aura.total = modes._aura0 + 3000      # 3000 was reached at 15 s: five seconds ahead of the clock? no: old you needed 15 s, we are at 10
	var g := modes._ghost()
	assert_str(g[0]).contains("5 s ahead")
	main.aura.total = modes._aura0 + 1000
	g = modes._ghost()
	assert_str(g[0]).contains("5 s behind")
	main.aura.total = modes._aura0 + 9000
	assert_str(modes._ghost()[0]).is_equal(tr("OT_GHOST_BEYOND"))
	modes.save.curve = []
	assert_str(modes._ghost()[0]).is_equal(tr("OT_GHOST_NONE"))


func test_the_best_table_keeps_the_best_and_the_ghost_of_the_best() -> void:
	var s := ModesSave.new()
	for score in [100, 900, 500, 700, 300, 800, 200]:
		s.add_run({"score": score, "secs": 60, "toys": 1, "perfect": 0, "epitaph": "EP_GOOSE", "medal": -1}, [0, score], 5)
	assert_array(s.best.map(func(b: Dictionary) -> int: return b.score)).is_equal([900, 800, 700, 500, 300])
	assert_array(s.curve).is_equal([0, 900])


func test_a_broken_modes_file_is_survived() -> void:
	for junk: String in ["", "[]", "nope", "{\"best\": 5, \"daily\": []}", "{\"shifts\": \"x\", \"best\": [1, {\"score\": \"a\", \"epitaph\": 7}], \"curve\": [5, \"q\", -3], \"daily\": {\"zzz\": {}, \"2026-12-21\": {\"met\": 1}}, \"seen\": [3, \"overtime\"]}"]:
		var f := FileAccess.open(SAVE.get_basename() + ".modes.json", FileAccess.WRITE)
		f.store_string(junk)
		f.close()
		var s := ModesSave.new()
		s.load_from(SAVE.get_basename() + ".modes.json", ["EP_GOOSE"])
		assert_int(s.shifts).is_greater_equal(0)
		for b: Dictionary in s.best:
			assert_int(b.score).is_greater_equal(0)
			assert_str(b.epitaph).is_equal("")
		assert_array(s.curve).is_equal(s.curve.duplicate())
		for k: String in s.daily:
			assert_bool(Daily.valid(k)).is_true()


# ---------------------------------------------------------------- the shift of the day

func test_the_daily_shift_runs_ends_and_is_stamped() -> void:
	unlock()
	main.to_title()
	modes.begin_daily(Daily.today())
	await ticks(30)
	assert_bool(modes.solo()).is_true()
	assert_float(main.shift.time_left()).is_between(230.0, 240.0)
	assert_int(main.shift.quota).is_greater(1)
	for id: String in modes.day.twists:
		assert_bool(modes.twists.is_on(id)).is_true()
	# meet the goal the quick way
	modes.day.goal = {"type": "ship", "n": 2}
	for i in 2:
		modes.judged({}, {"verdict": Inspection.BOOK, "score": 100, "reason": "PERFECT"})
		main.shift.record(Inspection.BOOK)
	await ticks(30)
	await get_tree().create_timer(1.6).timeout
	await ticks(90)
	await get_tree().create_timer(2.2).timeout
	assert_str(main.menu.screen).is_equal("daily_over")
	assert_bool(modes.result.met).is_true()
	assert_int(told(&"daily_done").size()).is_equal(1)
	assert_bool(modes.save.daily.has(Daily.today())).is_true()
	assert_bool(modes.save.daily[Daily.today()].met).is_true()
	var text := modes.share_text()
	assert_str(text).contains("🟩🟩")
	assert_int(modes.twists.active.size()).is_equal(0)
	assert_str(FileAccess.get_file_as_string(SAVE)).is_equal("")      # no career file made
	main.to_title()


func test_the_daily_screen_has_a_calendar_of_past_days() -> void:
	unlock()
	main.to_title()
	modes.open_daily()
	await ticks(3)
	assert_str(main.menu.screen).is_equal("daily")
	var cells := main.menu._stage.find_children("*", "Button", true, false)
	assert_int(cells.size()).is_greater(36)       # clock in, back, 35 days, picks
	main.menu.go_back()
	assert_str(main.menu.screen).is_equal("title")


func test_missing_days_costs_nothing_and_old_days_are_playable() -> void:
	unlock()
	assert_bool(modes._playable(Daily.today())).is_true()
	assert_bool(modes._playable(Daily.date_of(Daily.index(Daily.today()) + 1))).is_false()
	assert_bool(modes._playable(Daily.date_of(Daily.index(t().daily.epoch)))).is_true()
	assert_bool(modes._playable(Daily.date_of(Daily.index(t().daily.epoch) - 1))).is_false()


# ---------------------------------------------------------------- the normal week

func test_there_are_at_least_six_themes_with_words_and_week_two_gets_one() -> void:
	assert_int(main.data.tuning.modes.themes.size()).is_greater_equal(6)
	for th: Dictionary in main.data.tuning.modes.themes:
		for part: String in ["NAME", "INTRO", "SIGN"]:
			var key := "TH_%s_%s" % [String(th.id).to_upper(), part]
			assert_str(tr(key)).is_not_equal(key)
		assert_bool(th.track in Sound.TRACKS).is_true()
	assert_bool(modes.themes.of_week(0).is_empty()).is_true()
	var names := {}
	for w in range(1, 7):
		names[modes.themes.of_week(w).id] = true
	assert_int(names.size()).is_equal(6)


func test_from_week_two_the_briefing_has_a_clause_and_a_theme_and_it_all_goes_away() -> void:
	unlock()
	main.begin(true)
	main.career.shipped = 1
	main.career.week = 1
	main.start_day()
	await ticks(3)
	assert_bool(modes.themes.current.is_empty()).is_false()
	assert_bool(is_instance_valid(modes.themes._decor)).is_true()
	assert_str(modes._clause).is_not_equal("")
	main.room.punch_clock.used.emit()
	await ticks(5)
	assert_bool(modes.twists.is_on(modes._clause)).is_true()
	assert_str(main.sound.track()).is_equal(str(modes.themes.current.track))
	main.to_title()
	await ticks(3)
	assert_int(modes.twists.active.size()).is_equal(0)
	assert_bool(modes.themes.current.is_empty()).is_true()
	await ticks(3)
	assert_bool(main.room.find_child("ThemeDecor", true, false) == null).is_true()


func test_week_one_is_as_it_was() -> void:
	unlock()
	main.begin(true)
	main.career.shipped = 1
	main.start_day()
	main.room.punch_clock.used.emit()
	await ticks(5)
	assert_bool(modes.themes.current.is_empty()).is_true()
	assert_str(modes._clause).is_equal("")
	assert_int(modes.twists.active.size()).is_equal(0)


# ---------------------------------------------------------------- orders

func test_there_are_at_least_25_orders_with_words_and_each_can_be_filled() -> void:
	var list: Array = t().orders.list
	assert_int(list.size()).is_greater_equal(25)
	for o: Dictionary in list:
		for part: String in ["FROM", "ASK", "THANKS"]:
			var key := "OR_%s_%s" % [String(o.id).to_upper(), part]
			assert_str(tr(key)).is_not_equal(key)
		# a made-up present that has exactly what the order wants
		var facts := {"toy": "", "missing": {}, "glued": 0, "worst_tilt": 0.0, "wheels": 4, "ducks": 0, "chimneys": 1, "running": 0, "upside_down": 0, "tapes": 3, "wrapped": 80.0}
		for c: Array in o.checks:
			if c[0].begins_with("missing_"):
				facts.missing[String(c[0]).trim_prefix("missing_")] = int(c[2])
			else:
				facts[c[0]] = c[2]
		assert_bool(Orders.fills(o, facts)).is_true()
		assert_bool(Orders.fills(o, {"toy": "nothing", "missing": {}, "glued": 0, "worst_tilt": 0.0, "wheels": 4, "running": 0, "upside_down": 0, "tapes": 3, "wrapped": 100.0})).is_false()


func test_an_order_that_is_filled_pays_even_when_inspection_says_no() -> void:
	unlock()
	main.begin(true)
	main.career.shipped = 1
	main.career.day = 2
	main.start_day()
	main.room.punch_clock.used.emit()
	await ticks(5)
	modes.orders.current = modes.orders.by_id("train_nowheels")
	modes.ui.order(modes.orders.current)
	var facts := {"toy": "train", "missing": {"wheel": 4}, "glued": 0, "worst_tilt": 0.0, "wheels": 0, "wrapped": 80.0}
	var before := main.aura.total
	var out := modes.judged(facts, {"verdict": Inspection.REJECTED, "score": 10, "reason": "MISSING"})
	assert_str(out.verdict).is_not_equal(Inspection.REJECTED)
	assert_str(out.reason).is_equal("ORDER")
	assert_int(told(&"order_done").size()).is_equal(1)
	assert_int(told(&"order_done")[0].info.aura).is_equal(int(main.data.tuning.aura.points.order_done))
	assert_bool(modes.orders.current.is_empty()).is_true()
	assert_int(modes.orders.filled.size()).is_equal(1)
	assert_int(main.aura.total).is_equal(before + int(main.data.tuning.aura.points.order_done))       # Main scores the news as it always does
	# the wrong present is just judged as usual
	modes.orders.current = modes.orders.by_id("train_nowheels")
	out = modes.judged({"toy": "train", "missing": {}, "wheels": 4}, {"verdict": Inspection.BOOK, "score": 100, "reason": "PERFECT"})
	assert_str(out.reason).is_equal("PERFECT")


func test_an_order_arrives_in_a_normal_shift_and_the_letter_comes_with_the_review() -> void:
	unlock()
	main.begin(true)
	main.career.shipped = 1
	main.career.day = 2
	main.start_day()
	main.rng.seed = 11
	main.room.punch_clock.used.emit()
	await ticks(5)
	modes.orders._plan = modes.orders.by_id("goose_wingless")
	modes.orders._when = 0.0
	await ticks(5)
	assert_bool(modes.orders.current.is_empty()).is_false()
	assert_bool(modes.ui._slip.visible).is_true()
	modes.judged({"toy": "goose", "missing": {"wing": 2}, "wheels": 0}, {"verdict": Inspection.REJECTED, "score": 20, "reason": "MISSING"})
	assert_bool(modes.ui._slip.visible).is_false()
	main.shift.elapsed = 9999.0
	await ticks(20)
	var form: Control = main.hud._form
	var letters := form.get_children().filter(func(c: Node) -> bool: return c is MarginContainer and c.get_child_count() > 0 and c.get_child(c.get_child_count() - 1) is VBoxContainer)
	assert_int(letters.size()).is_greater_equal(1)


# ---------------------------------------------------------------- the title

func test_the_title_has_a_picker_that_shows_what_unlocks_the_modes() -> void:
	main.to_title()
	await ticks(3)
	var buttons := main.menu._stage.find_children("*", "Button", true, false)
	var names := buttons.map(func(b: Button) -> String: return b.text)
	assert_array(names).contains(["OVERTIME", "SHIFT_OF_THE_DAY"])
	assert_bool(modes.title_facts().daily.locked).is_true()
	unlock()
	main.to_title()
	await ticks(3)
	assert_bool(modes.title_facts().overtime.locked).is_false()
	assert_bool(modes.title_facts().overtime.new).is_true()
	modes.begin_overtime()
	assert_bool(modes.title_facts().overtime.new).is_false()
	main.to_title()
