extends GdUnitTestSuite
## The wheel, the gacha, achievements, HR's small insults and the new initiatives. Every effect ends; stop() puts everything back.
## Design: design/gdd/punishments.md, chaos.md

const SAVE := "user://test_punish_career.json"
var main: Main
var punish: Punish
var news: Array[StringName] = []


func before_test() -> void:
	main = auto_free(load("res://main.tscn").instantiate())
	main.save_path = SAVE
	add_child(main)
	Conductor.active = null         # these test the systems on their own; the conductor has its own suite
	main.rng.seed = 11
	main.conveyor.position.y = -30.0
	punish = main.features.filter(func(f: Node) -> bool: return f is Punish)[0]
	punish.achievements.path = "user://test_punish_achievements.json"
	punish.achievements.load_file()
	main.events.happened.connect(func(what: StringName, _a: Vector3, _b: Dictionary) -> void: news.append(what))
	news.clear()
	await ticks(2)


func after_test() -> void:
	punish.stop()
	for p: Part in get_tree().get_nodes_in_group(&"parts"):
		p.discard()
	for f: String in [SAVE, punish.achievements.path, main.save_path.get_basename() + ".achievements.json"]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	await ticks(2)


func ticks(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


## Run one second at a time until nothing is left, at most `max_s` seconds.
func settle(max_s := 80) -> void:
	for i in max_s:
		punish.effects.tick(1.0)
		punish.nuisance.tick(1.0)
		if punish.effects.quiet():
			return


func assert_body_normal() -> void:
	var e := main.elf
	assert_float(e.size).is_equal(1.0)
	assert_float(e.pace).is_equal_approx(1.0, 0.0001)
	assert_float(e.pull).is_equal_approx(1.0, 0.0001)
	assert_bool(e.flipped).is_false()
	assert_bool(e.icy).is_false()
	assert_bool(e.frozen).is_false()
	assert_bool(punish.ui.is_cone()).is_false()
	assert_bool(punish.ui.crashed()).is_false()


# ---------------------------------------------------------------- the wheel

func test_every_slot_of_the_wheel_ends_and_gives_the_body_back() -> void:
	main.career.day = 4
	for s: Dictionary in punish.wheel.slots:
		if s.id == "moon":
			continue               # a whole trip of its own: see moon_test and everything_at_once_test
		punish.inflict(s.id)
		await ticks(1)
		settle()
		assert_bool(punish.effects.quiet()).override_failure_message("%s did not end" % s.id).is_true()
		assert_body_normal()
		for p: Part in get_tree().get_nodes_in_group(&"parts"):
			p.discard()
	assert_bool(is_instance_valid(punish.effects._floor)).is_false()


func test_tiny_elf_is_small_slow_and_squeaky_then_normal() -> void:
	punish.inflict("tiny")
	assert_float(main.elf.size).is_equal_approx(0.35, 0.001)
	assert_float(main.elf.pace).is_less(0.7)
	main.elf.velocity = Vector3(2, 0, 0)
	for i in 6:
		punish.effects.tick(0.3)
	assert_bool(news.has(&"tiny_step")).is_true()
	settle()
	assert_body_normal()


func test_ice_butter_and_clown_do_their_thing() -> void:
	punish.inflict("ice")
	assert_bool(main.elf.icy).is_true()
	assert_bool(is_instance_valid(punish.effects._floor)).is_true()
	punish.effects.start("butter")
	var duck := main.factory.make("duck", main.elf.camera.global_position - main.elf.camera.global_basis.z)
	main.magic.lift(duck)
	for i in 6:
		punish.effects.tick(1.0)
	assert_object(main.magic.held).is_null()
	punish.effects.start("clown")
	main.events.tell(&"step", main.elf.global_position)
	assert_bool(news.has(&"clown_honk")).is_true()
	settle()
	assert_body_normal()


func test_wheel_spins_nearly_lands_on_a_neighbour_then_creeps_one_further() -> void:
	punish.spin("nothing")
	var wheel := punish.wheel
	var k := wheel.index_of("nothing")
	var near := -1
	var landed: Array[String] = []
	wheel.landed.connect(func(id: String) -> void: landed.append(id))
	for i in 400:
		wheel.tick(0.05)
		if wheel.state == ConsequenceWheel.S.PAUSE:
			near = wheel.slot_at(wheel._theta)
		if wheel.state == ConsequenceWheel.S.HOLD:
			break
	assert_int(near).is_equal((k + 1) % wheel.slots.size())
	assert_array(landed).is_equal(["nothing"])
	assert_int(wheel.slot_at(wheel._theta)).is_equal(k)
	assert_bool(news.has(&"wheel_tick")).is_true()
	for i in 200:
		wheel.tick(0.05)
	assert_bool(wheel.busy()).is_false()
	assert_bool(wheel.visible).is_false()


func test_the_wheel_applies_what_it_landed_on() -> void:
	main.rng.seed = 5
	punish.spin("lefty")
	for i in 400:
		punish.wheel.tick(0.05)
		if punish.wheel.state == ConsequenceWheel.S.HOLD:
			break
	assert_bool(punish.effects.is_on("lefty")).is_true()
	assert_bool(main.elf.flipped).is_true()


func test_the_moon_respins_when_nobody_built_it_and_goes_when_somebody_did() -> void:
	main.features = main.features.filter(func(f: Node) -> bool: return not f is MoonTrip)
	punish.spin("moon")
	for i in 400:
		punish.wheel.tick(0.05)
		if punish.wheel.state == ConsequenceWheel.S.HOLD:
			break
	assert_str(punish.wheel.target).is_not_equal("moon")
	punish.wheel.finish()
	var trip: Node = auto_free(Node.new())
	trip.set_script(load("res://tests/integration/punish/fake_moon.gd"))
	punish.moon_stub = trip
	punish.inflict("moon")
	assert_str(trip.went).is_equal("wheel")


func test_pick_is_weighted_and_can_skip_one() -> void:
	for i in 60:
		assert_str(punish.pick("moon")).is_not_equal("moon")
	main.career.day = 0
	for i in 200:
		assert_str(punish.pick()).override_failure_message("no moon on Monday").is_not_equal("moon")
	main.career.day = 2


func test_two_rejections_in_a_row_summon_the_wheel_but_only_while_working() -> void:
	main.begin(true)
	main.room.punch_clock.used.emit()
	punish._since_spin = 999.0
	main.events.tell(&"rejected")
	main.events.tell(&"rejected")
	assert_bool(punish.wheel.busy()).is_true()
	punish.wheel.finish()
	punish.stop()
	main.to_title()
	punish._since_spin = 999.0
	main.events.tell(&"rejected")
	main.events.tell(&"rejected")
	assert_bool(punish.wheel.busy()).is_false()


# ---------------------------------------------------------------- the gacha

func test_gacha_refuses_when_you_are_broke_and_takes_aura_when_not() -> void:
	main.progress.ledger.wallet = 10
	assert_bool(punish.gacha.pull()).is_false()
	assert_int(main.progress.ledger.wallet).is_equal(10)
	main.progress.ledger.wallet = 1000
	main.aura.total = 5000
	assert_bool(punish.gacha.pull()).is_true()
	assert_int(main.progress.ledger.wallet).is_equal(1000 - punish.gacha.cost())      # the wallet pays...
	assert_int(main.aura.total).is_equal(5000)                                     # ...the rank stays
	assert_bool(punish.gacha.pull()).is_false()


func test_gacha_drops_a_capsule_drumrolls_pops_and_pays_out() -> void:
	main.progress.ledger.wallet = 5000
	punish.gacha.pull()
	for i in 200:
		punish.gacha.tick(0.1)
		await ticks(1)
		if punish.gacha.state == GiftCha.S.SHOW:
			break
	assert_int(punish.gacha.state).is_equal(GiftCha.S.SHOW)
	assert_array(news).contains([&"gacha_coin", &"gacha_drop", &"drumroll", &"gacha_pop", &"gacha"])
	for i in 80:
		punish.gacha.tick(0.1)
	assert_bool(punish.gacha.is_busy()).is_false()


func test_pity_counts_failures_mocks_and_finally_pays() -> void:
	main.progress.ledger.wallet = 99999
	for i in 12:
		punish.gacha.prize = {}
		punish.gacha.pull()
		for t in 100:
			punish.gacha.tick(0.1)
			if not punish.gacha.is_busy():
				break
		await ticks(1)
	assert_int(int(punish.achievements.stats.pulls)).is_equal(12)
	main.rng.seed = 1
	punish.achievements.stats.pity = int(main.data.tuning.punish.gacha.pity_at)
	for i in 30:
		assert_str(String(punish.gacha._roll().kind)).is_equal("boon")


func test_every_gacha_prize_ends() -> void:
	main.career.day = 3
	for item: Dictionary in main.data.tuning.punish.gacha.items:
		punish.gacha._apply(item)
		await ticks(1)
		if punish.wheel.busy():
			punish.wheel.finish()
		settle()
		assert_bool(punish.effects.quiet()).override_failure_message(String(item.id)).is_true()
		assert_body_normal()
		for p: Part in get_tree().get_nodes_in_group(&"parts"):
			p.discard()


func test_golden_mitten_doubles_what_you_earn_and_stops() -> void:
	punish.effects.start("mitten")
	main.aura.total += 100
	punish.effects.tick(0.1)
	assert_int(main.aura.total).is_equal(200)
	settle()
	main.aura.total += 100
	punish.effects.tick(0.1)
	assert_int(main.aura.total).is_equal(300)


func test_time_boon_adds_twenty_seconds() -> void:
	main.shift.clock_in()
	main.shift.elapsed = 100.0
	punish.effects.start("time")
	assert_float(main.shift.elapsed).is_equal(80.0)


func test_kevin_repellent_sends_him_off_and_he_comes_back() -> void:
	main.shift.clock_in()
	punish.effects.start("repellent")
	assert_bool(main.kevin.working).is_false()
	settle()
	assert_bool(main.kevin.working).is_true()


# ---------------------------------------------------------------- achievements

func test_achievements_are_earned_from_the_news_once_with_a_toast_and_saved() -> void:
	main.events.tell(&"punched")
	assert_bool(punish.achievements.done.has("breathing")).is_true()
	main.events.tell(&"punched")
	assert_int(punish.achievements.count_done()).is_equal(1)
	punish.ui.tick(0.1)
	assert_bool(punish.ui.toast_visible()).is_true()
	for i in 4:
		main.events.tell(&"ground", Vector3.ZERO, {"parts": 30})
	assert_bool(punish.achievements.done.has("grinder")).is_true()
	var again := Achievements.new(punish.achievements.list)
	again.path = punish.achievements.path
	again.load_file()
	assert_bool(again.done.has("breathing")).is_true()
	assert_bool(again.done.has("grinder")).is_true()


func test_a_broken_or_hostile_achievements_file_is_ignored() -> void:
	var a := Achievements.new(punish.achievements.list)
	a.path = "user://test_punish_bad.json"
	for text in ["not json", "[1,2]", '{"done": "x", "progress": 5, "stats": []}', '{"done": {"breathing": "yesterday", "nonsense": 5, "book": 1}, "progress": {"book": -4, "participation": 3}, "stats": {"pity": -1, "pulls": 9}}']:
		var f := FileAccess.open(a.path, FileAccess.WRITE)
		f.store_string(text)
		f.close()
		a.load_file()
		assert_bool(a.done.has("breathing")).is_false()
		assert_bool(a.done.has("nonsense")).is_false()
		assert_int(int(a.progress.get("book", 0))).is_equal(0)
		assert_int(int(a.stats.pity)).is_equal(0)
	assert_bool(a.done.has("book")).is_true()
	assert_int(int(a.progress.participation)).is_equal(3)
	assert_int(int(a.stats.pulls)).is_equal(9)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(a.path))


func test_there_are_about_thirty_badges_with_unique_ids_and_words() -> void:
	var ids := {}
	for d: Dictionary in punish.achievements.list:
		assert_bool(ids.has(d.id)).is_false()
		ids[d.id] = true
		for suf in ["", "_DESC", "_HINT"]:
			assert_str(tr("PU_ACH_" + String(d.id) + suf)).is_not_equal("PU_ACH_" + String(d.id) + suf)
	assert_int(ids.size()).is_between(28, 50)


func test_the_menu_has_an_achievements_page() -> void:
	main.menu.title(false)
	await ticks(2)
	var buttons := main.menu._page.find_children("*", "Button", true, false)
	assert_bool(buttons.any(func(b: Node) -> bool: return (b as Button).text == tr("MENU_ACHIEVEMENTS"))).is_true()
	main.menu.show_achievements()
	await ticks(2)
	assert_str(main.menu.screen).is_equal("achievements")
	main.menu.go_back()
	assert_str(main.menu.screen).is_equal("title")


# ---------------------------------------------------------------- insults

func test_a_roll_must_be_slapped_twice_when_it_is_empty() -> void:
	punish.insults.set_roll_empty(true)
	main.room.roll.used.emit()
	assert_bool(punish.insults.roll_empty).is_true()
	main.room.roll.used.emit()
	assert_bool(punish.insults.roll_empty).is_false()
	assert_int(news.count(&"roll_slap")).is_equal(2)
	assert_str(main.room.roll.prompt).is_equal("PROMPT_ROLL")


func test_a_roll_that_is_not_empty_still_pulls_paper() -> void:
	main.room.roll.used.emit()
	assert_bool(news.has(&"refused")).is_true()       # no toy on the table: the normal answer
	assert_bool(punish.insults.roll_empty).is_false()


func test_an_accepted_present_comes_back_once_per_shift_for_the_wrong_font() -> void:
	main.begin(true)
	main.room.punch_clock.used.emit()
	punish.insults.start(0)
	main.shift.stats.accepted = 3
	main.rng.seed = 2
	main.data.tuning.punish.insults.wrong_font_chance = 1.0
	var gift := main.factory.make("cab", Room.CHUTE + Vector3(0.4, 0, 0))
	gift.sealed_facts = {"part": "cab", "toy": "", "missing": {}, "glued": 0, "worst_tilt": 0.0, "wheels": 0, "ducks": 0, "chimneys": 0, "fish": 0, "pipes": 0, "bananas": 0, "sloppiness": 0.0, "tapes": 4, "wrapped": 90.0}
	main.events.tell(&"accepted")                       # what Main.ship says just before this runs
	punish.insults._on_arrived(gift)
	punish.insults.tick(5.0)
	assert_bool(punish.insults.returned).is_true()
	assert_bool(news.has(&"wrong_font")).is_true()
	assert_int(main.shift.stats.accepted).is_equal(2)
	var before := news.count(&"wrong_font")
	main.events.tell(&"accepted")
	punish.insults._on_arrived(main.factory.make("cab", Room.CHUTE))
	punish.insults.tick(5.0)
	assert_int(news.count(&"wrong_font")).is_equal(before)


func test_a_throw_in_anger_costs_aura_but_an_aimed_one_does_not() -> void:
	main.begin(true)
	main.room.punch_clock.used.emit()
	punish.insults.start(0)
	punish.insults._upset = 5.0
	var duck := main.factory.make("duck", Vector3(1.0, 1.2, 1.0))
	duck.linear_velocity = Vector3(0, 5, 3)
	var before := main.aura.total
	main.events.tell(&"threw", duck.global_position, {"part": duck})
	assert_int(punish.insults.jar).is_equal(1)
	assert_int(main.aura.total).is_less(before)
	punish.insults.tick(5.0)
	punish.insults._upset = 5.0
	var at_kevin := (main.kevin.global_position + Vector3.UP - duck.global_position).normalized()
	duck.linear_velocity = at_kevin * 5.0
	main.events.tell(&"threw", duck.global_position, {"part": duck})
	assert_int(punish.insults.jar).is_equal(1)


func test_sticky_notes_appear_and_are_gone_after_the_shift() -> void:
	main.begin(true)
	main.room.punch_clock.used.emit()
	punish.insults.start(0)
	punish.insults.tick(80.0)
	assert_int(punish.insults.notes.size()).is_greater(2)
	punish.insults.tick(20.0)
	assert_int(punish.insults.notes.size()).is_less_equal(int(main.data.tuning.punish.insults.max_notes))
	var first: Node3D = punish.insults.notes[0]
	punish.stop()
	assert_int(punish.insults.notes.size()).is_equal(0)
	await ticks(2)
	assert_bool(is_instance_valid(first)).is_false()


func test_days_without_crying_counts_clean_days_and_resets_on_tears() -> void:
	main.begin(true)
	main.room.punch_clock.used.emit()
	punish.insults.start(0)
	main.shift.stats.accepted = 99
	main.shift.elapsed = 99999.0
	await ticks(2)
	assert_int(main.shift.state).is_equal(Shift.State.REVIEW)
	assert_int(int(punish.achievements.stats.days_dry)).is_equal(1)
	main.advance_review()
	main.advance_review()
	main.room.punch_clock.used.emit()
	main.chaos.trigger(main.data.tuning.chaos.wellness)
	main.shift.stats.accepted = 99
	main.shift.elapsed = 99999.0
	await ticks(2)
	assert_int(int(punish.achievements.stats.days_dry)).is_equal(0)


# ---------------------------------------------------------------- HR initiatives

func _run_event(id: String, seconds_cap := 60) -> void:
	main.shift.clock_in()
	main.chaos.trigger(main.chaos.by_id(id))
	for i in seconds_cap * 4:
		main.chaos._physics_process(0.25)
		punish.nuisance.tick(0.25)
		if main.hud.popup.visible:
			main.hud.popup._process(0.25)
		if not main.chaos.is_on(id) and main.chaos._coming.is_empty() and not main.hud.popup.visible:
			break


func test_every_new_initiative_is_announced_runs_and_is_undone() -> void:
	main.career.day = 4
	var announced: Array[String] = []
	main.chaos.announced.connect(func(id: String) -> void: announced.append(id))
	for id: String in ["bsod", "fire_drill", "mannequin", "fake_end", "low_ceiling", "reply_all", "tos", "survey"]:
		_run_event(id)
		await ticks(2)
		assert_bool(announced.has(id)).override_failure_message(id + " was not announced").is_true()
		assert_bool(main.chaos.is_on(id)).override_failure_message(id + " did not end").is_false()
		assert_bool(main.hud.popup.visible).override_failure_message(id + " left a window").is_false()
		assert_bool(punish.nuisance.is_on(id)).is_false()
		assert_body_normal()
		assert_bool(is_instance_valid(punish.nuisance._ceiling)).is_false()
		assert_bool(is_instance_valid(punish.nuisance._spot)).is_false()
		assert_float(main.sound._muffle.cutoff_hz).is_greater(20000.0)
		main.hud.popup.clear()


func test_the_blue_screen_lasts_four_seconds_and_freezes_the_elf() -> void:
	main.shift.clock_in()
	main.chaos._begin(main.chaos.by_id("bsod"))
	assert_bool(punish.ui.crashed()).is_true()
	assert_bool(main.elf.frozen).is_true()
	assert_float(main.chaos._active["bsod"]).is_equal(4.0)
	assert_bool(tr("PU_BSOD_BODY").contains("0x")).is_false()
	main.chaos.stop()
	assert_bool(punish.ui.crashed()).is_false()
	assert_bool(main.elf.frozen).is_false()


func test_fire_drill_is_done_after_three_seconds_on_the_dot_and_kevin_takes_your_place_once() -> void:
	main.shift.clock_in()
	main.chaos._begin(main.chaos.by_id("fire_drill"))
	var spot := punish.nuisance._spot_at
	main.elf.global_position = spot
	var before := main.aura.total
	for i in 8:
		punish.nuisance.tick(0.25)
	assert_bool(punish.nuisance._kevin_held).is_true()
	assert_bool(news.has(&"kevin_cuts_in")).is_true()
	for i in 40:
		punish.nuisance.tick(0.25)
	assert_bool(punish.nuisance._kevin_held).is_false()
	main.elf.global_position = spot
	for i in 20:
		punish.nuisance.tick(0.25)
	assert_bool(news.has(&"drill_done")).is_true()
	assert_int(main.aura.total).is_greater(before)
	main.chaos._physics_process(0.1)
	assert_bool(main.chaos.is_on("fire_drill")).is_false()
	assert_bool(main.kevin.is_physics_processing()).is_true()


func test_missing_the_fire_drill_costs_aura_and_frees_everything() -> void:
	main.shift.clock_in()
	main.chaos._begin(main.chaos.by_id("fire_drill"))
	main.elf.global_position = Vector3(5, 0, 3)
	main.chaos._active["fire_drill"] = 0.1
	main.chaos._physics_process(0.5)
	assert_bool(news.has(&"drill_missed")).is_true()
	assert_int(main.aura.total).is_less(0)


func test_mannequin_monday_punishes_moving_while_frozen_only() -> void:
	main.shift.clock_in()
	main.chaos._begin(main.chaos.by_id("mannequin"))
	main.elf.velocity = Vector3(3, 0, 0)
	for i in 4:
		punish.nuisance.tick(0.25)           # first freeze has not started yet
	assert_bool(news.has(&"mannequin_moved")).is_false()
	main.elf.velocity = Vector3.ZERO
	for i in 4:
		punish.nuisance.tick(0.25)
	assert_bool(punish.nuisance._freeze).is_true()
	main.elf.velocity = Vector3(3, 0, 0)
	for i in 8:
		punish.nuisance.tick(0.25)
	assert_int(news.count(&"mannequin_moved")).is_equal(1)
	assert_int(main.aura.total).is_less(0)


func test_low_ceiling_comes_down_to_just_above_the_head_then_goes_back() -> void:
	main.shift.clock_in()
	main.chaos._begin(main.chaos.by_id("low_ceiling"))
	for i in 20:
		punish.nuisance.tick(0.25)
	var head := float(main.data.tuning.elf.eye_height) * main.elf.size
	var ceiling: MeshInstance3D = punish.nuisance._ceiling
	assert_float(ceiling.position.y).is_between(head, head + 0.5)
	assert_bool(news.has(&"ceiling_bonk")).is_true()
	main.chaos.stop()
	await ticks(2)
	assert_bool(is_instance_valid(ceiling)).is_false()
	assert_body_normal()


func test_fake_shift_end_says_so_and_takes_it_back_and_the_music_returns() -> void:
	main.shift.clock_in()
	await ticks(2)
	var track := main.sound.track()
	main.chaos._begin(main.chaos.by_id("fake_end"))
	assert_str(main.sound.track()).is_equal("")
	for i in 20:
		punish.nuisance.tick(0.25)
	assert_bool(news.has(&"fake_end_over")).is_true()
	main.chaos.stop()
	assert_str(main.sound.track()).is_equal(track)


func test_reply_all_needs_the_unsubscribe_and_each_deletion_sends_two() -> void:
	main.hud.popup.open(main.chaos.by_id("reply_all"))
	var pop: Interruption = main.hud.popup
	assert_int(pop._mails.size()).is_equal(6)
	pop.press()
	assert_int(pop._mails.size()).is_equal(7)
	assert_bool(pop.visible).is_true()
	for i in 40:
		pop._mails.sort_custom(func(a: Control, b: Control) -> bool: return a.get_meta(&"unsub") and not b.get_meta(&"unsub"))
		pop.press()
		if not pop.visible:
			break
	assert_bool(pop.visible).is_false()
	assert_str(pop.how).is_equal("done")


func test_reply_all_gives_up_by_itself() -> void:
	main.hud.popup.open(main.chaos.by_id("reply_all"))
	for i in 130:
		main.hud.popup._process(0.25)
	assert_bool(main.hud.popup.visible).is_false()
	assert_str(main.hud.popup.how).is_equal("timeout")


func test_terms_of_service_scrolls_back_once_and_needs_a_mashing() -> void:
	var pop: Interruption = main.hud.popup
	pop.open(main.chaos.by_id("tos"))
	var presses := 0
	while pop.visible and presses < 200:
		pop.press()
		presses += 1
	assert_int(presses).is_greater(int(main.chaos.by_id("tos").presses))
	assert_str(pop.how).is_equal("done")


func test_survey_takes_three_answers_of_ten() -> void:
	var pop: Interruption = main.hud.popup
	pop.open(main.chaos.by_id("survey"))
	pop.press()
	pop.press()
	assert_bool(pop.visible).is_true()
	pop.press()
	assert_bool(pop.visible).is_false()


func test_only_one_window_at_a_time_and_events_keep_their_distance() -> void:
	main.shift.clock_in()
	var plan: Array[Dictionary] = Chaos.schedule(main.data.tuning.chaos, 4, main.rng, main.shift.time_left())
	main.chaos._plan = plan.duplicate()
	var fired: Array[float] = []
	main.chaos.announced.connect(func(_id: String) -> void: fired.append(main.chaos._clock))
	var queued := 0
	for i in 20000:
		main.chaos._physics_process(0.05)
		main.chaos.progress(float(i) / 20000.0)
		if main.hud.popup.visible:
			main.hud.popup._process(0.05)
		queued = maxi(queued, main.hud.popup._queue.size())
		if fired.size() >= plan.size():
			break
	assert_int(fired.size()).is_equal(plan.size())
	for i in range(1, fired.size()):
		assert_float(fired[i] - fired[i - 1]).is_greater_equal(float(main.data.tuning.chaos.min_gap) - 0.1)
	assert_int(queued).is_equal(0)


# ---------------------------------------------------------------- stop() puts everything back

func test_stop_restores_the_player_the_hud_the_room_and_the_music() -> void:
	main.begin(true)
	main.room.punch_clock.used.emit()
	await ticks(3)
	var track := main.sound.track()
	for id: String in ["cone", "tiny", "ice", "lefty", "butter", "clown", "compliment", "boots", "mitten", "repellent"]:
		punish.effects.start(id)
	main.chaos._begin(main.chaos.by_id("low_ceiling"))
	main.chaos._begin(main.chaos.by_id("fire_drill"))
	main.chaos._begin(main.chaos.by_id("bsod"))
	main.chaos._begin(main.chaos.by_id("fake_end"))
	punish.spin("cone")
	punish.insults.set_roll_empty(true)
	punish.insults.stick(Vector3(0, 1, -4.5), Vector3.BACK, "hi")
	punish.ui.toast("a", "b")
	main.progress.ledger.wallet = 5000
	punish.gacha.pull()
	main.sound.muffle(true)
	punish.stop()
	main.chaos.stop()
	await ticks(3)
	assert_body_normal()
	assert_bool(punish.effects.quiet()).is_true()
	assert_bool(punish.wheel.busy()).is_false()
	assert_bool(punish.gacha.is_busy()).is_false()
	assert_int(punish.insults.notes.size()).is_equal(0)
	assert_bool(punish.insults.roll_empty).is_false()
	assert_bool(punish.ui.toast_visible()).is_false()
	assert_bool(punish.ui.big_visible()).is_false()
	assert_bool(is_instance_valid(punish.effects._floor)).is_false()
	assert_bool(is_instance_valid(punish.nuisance._ceiling)).is_false()
	assert_bool(is_instance_valid(punish.nuisance._spot)).is_false()
	assert_float(main.sound._muffle.cutoff_hz).is_greater(20000.0)
	assert_bool(main.kevin.is_physics_processing()).is_true()
	assert_str(main.sound.track()).is_equal(track)
	assert_str(main.room.roll.prompt).is_equal("PROMPT_ROLL")
	punish.stop()                                          # twice is fine


func test_stop_before_start_and_walking_out_mid_shift_are_safe() -> void:
	punish.stop()
	punish.stop()
	main.begin(true)
	main.room.punch_clock.used.emit()
	await ticks(2)
	punish.inflict("cone")
	punish.inflict("tiny")
	main.chaos._begin(main.chaos.by_id("low_ceiling"))
	main.to_title()
	await ticks(2)
	assert_body_normal()
	assert_bool(punish.effects.quiet()).is_true()
	assert_float(main.sound._muffle.cutoff_hz).is_greater(20000.0)
