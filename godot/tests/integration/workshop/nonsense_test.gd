extends GdUnitTestSuite
## New toys, Kevin, bananas, popups and a whole week, with real physics.
## Design: wind-up.md, kevin.md, chaos.md, work-week.md

const SAVE := "user://test_career.json"
var main: Main
var news: Array[StringName] = []


func before_test() -> void:
	main = auto_free(load("res://main.tscn").instantiate())
	main.save_path = SAVE
	add_child(main)
	Conductor.active = null         # these test the systems on their own; the conductor has its own suite
	main.rng.seed = 3
	main.conveyor.position.y = -30.0
	main.events.happened.connect(func(what: StringName, _a: Vector3, _b: Dictionary) -> void: news.append(what))
	news.clear()
	await ticks(2)


func after_test() -> void:
	for p: Part in get_tree().get_nodes_in_group(&"parts"):
		p.discard()
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	await ticks(2)


func ticks(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func build(toy_id: String, at: Vector3, skip := []) -> Part:
	var base := main.factory.make(main.data.toys[toy_id].base, at)
	await ticks(1)
	var left := skip.duplicate()
	for s in base.get_children().filter(func(c: Node) -> bool: return c is Marker3D):
		var id: String = s.get_meta(&"part")
		if id in left:
			left.erase(id)
			continue
		var p := main.factory.make(id, s.global_position)
		p.global_basis = s.global_basis
		main.assembly.touch(p)
		main.assembly._try_socket(s)
	await ticks(30)
	return base


func test_every_toy_can_be_finished() -> void:
	for id: String in main.data.toys:
		var t := await build(id, Vector3(-1.0, 1.2, -1.1))
		assert_dict(t.facts().missing).override_failure_message(id + " is incomplete").is_empty()
		assert_float(t.global_position.y).override_failure_message(id + " fell off the bench").is_greater(0.8)
		t.discard()
		await ticks(2)


func test_bear_dances_on_the_spot_and_stops() -> void:
	var b := await build("bear", Vector3(-1.0, 1.2, -1.1))
	var from := b.global_position
	main.wind_up.wind(b)
	await ticks(200)
	assert_int(news.count(&"danced")).is_greater(4)
	await ticks(260)
	assert_bool(b.is_running()).is_false()
	assert_float(Vector2(b.global_position.x - from.x, b.global_position.z - from.z).length()).is_less(0.9)


func test_rocket_climbs_and_stays_in_the_building() -> void:
	var r := await build("rocket", Vector3(-1.0, 1.25, -1.1))
	main.wind_up.wind(r)
	var top := 0.0
	for i in 330:
		await ticks(1)
		top = maxf(top, r.global_position.y)
	assert_float(top).is_between(2.0, 3.5)
	assert_bool(r.is_running()).is_false()


func test_rocket_without_a_nose_fizzles() -> void:
	var r := await build("rocket", Vector3(-1.0, 1.25, -1.1), ["nose"])
	main.wind_up.wind(r)
	await ticks(60)
	assert_bool(news.has(&"fizzled")).is_true()


func test_goose_comes_for_you_and_makes_you_drop_things() -> void:
	main.elf.global_position = Vector3(0.5, 0.05, 2.5)
	var g := await build("goose", Vector3(-1.5, 0.3, 1.0))
	var duck := main.factory.make("duck", main.elf.camera.global_position - main.elf.camera.global_basis.z)
	main.magic.lift(duck)
	main.wind_up.wind(g)
	for i in 400:
		await ticks(1)
		if news.has(&"bitten"):
			break
	assert_bool(news.has(&"bitten")).is_true()
	assert_object(main.magic.held).is_null()


func test_kevin_steals_a_loose_part_and_feeds_the_belt() -> void:
	main.conveyor.position.y = 0.0
	main.shift.clock_in()
	main.conveyor.stop()
	main.elf.global_position = Vector3(5.5, 0.05, 3.5)
	var w := main.factory.make("cab", Vector3(0.5, 1.2, -1.1))
	main.kevin.hurry()
	for i in 1500:
		await ticks(1)
		if news.has(&"heist"):
			break
	assert_array(news).contains([&"sneaking", &"stolen", &"heist"])
	assert_int(main.shift.stats.stolen).is_equal(1)
	await ticks(90)
	assert_bool(not is_instance_valid(w) or w.global_position.z < -3.2).override_failure_message("the loot is not on the belt").is_true()


func test_a_thrown_thing_stops_kevin_and_saves_the_loot() -> void:
	main.shift.clock_in()
	main.kevin.hurry()
	var w := main.factory.make("cab", Vector3(0.5, 1.2, -1.1))
	for i in 1200:
		await ticks(1)
		if news.has(&"stolen"):
			break
	assert_object(main.kevin.loot).is_same(w)
	var brick := main.factory.make("pipe", main.kevin.global_position + Vector3(1.2, 0.8, 0))
	brick.linear_velocity = Vector3(-8, 0.5, 0)
	await ticks(40)
	assert_bool(news.has(&"bonked")).is_true()
	assert_object(main.kevin.loot).is_null()


func test_taking_the_loot_back_works() -> void:
	main.shift.clock_in()
	main.kevin.hurry()
	var w := main.factory.make("cab", Vector3(0.5, 1.2, -1.1))
	for i in 1200:
		await ticks(1)
		if news.has(&"stolen"):
			break
	main.magic.lift(w)
	await ticks(3)
	assert_bool(news.has(&"snatched")).is_true()


func test_walking_on_a_banana_puts_you_on_the_floor_for_a_moment() -> void:
	main.factory.make("banana", Vector3(1.0, 0.1, 0.4))
	await ticks(30)
	main.elf.global_position = Vector3(1.0, 0.05, 0.5)
	main.elf.velocity = Vector3(2, 0, 0)
	main.elf._find_banana()
	assert_bool(main.elf.is_down()).is_true()
	await ticks(int(60 * float(main.data.tuning.elf.slip_time)) + 5)
	assert_bool(main.elf.is_down()).is_false()


func test_ad_cannot_be_skipped_early_but_always_ends() -> void:
	main.hud.popup.open(main.chaos.by_id("ad"))
	for i in 20:
		main.hud.popup.press()
	assert_bool(main.hud.popup.visible).is_true()
	main.hud.popup._age = 6.5
	main.hud.popup.press()
	assert_bool(main.hud.popup.visible).is_false()
	assert_bool(main.hud.popup.press()).is_false()     # F works on presents again


func test_chaos_is_undone_when_the_shift_ends() -> void:
	main.shift.clock_in()
	for id: String in ["gravity", "lunch", "blackout", "turbo"]:
		main.chaos._begin(main.chaos.by_id(id))
	await ticks(3)
	assert_float(main.elf.get_gravity().length()).is_less(3.0)
	assert_int(main.room._shutter.collision_layer).is_equal(Part.WORLD)
	main.chaos.stop()
	await ticks(3)
	assert_float(main.elf.get_gravity().length()).is_greater(9.0)
	assert_int(main.room._shutter.collision_layer).is_equal(0)
	assert_bool(main.conveyor.turbo).is_false()


func test_a_failed_week_goes_through_the_mine_to_an_ending_and_is_saved() -> void:
	main.begin(true)
	var mines := 0
	for i in 6:
		main.room.punch_clock.used.emit()
		assert_int(main.shift.state).is_equal(Shift.State.WORKING)
		mines += int(main.shift.mine)
		await ticks(5)
		if main.shift.mine:
			main.ship(main.factory.make("coal", Vector3(0, 1, 2)))
			assert_int(main.shift.stats.accepted).is_equal(1)
		main.shift.elapsed = 9999.0
		await ticks(2)
		main.advance_review()
		main.advance_review()
		await ticks(2)
	assert_int(mines).is_equal(1)
	assert_str(main.menu.screen).is_equal("ending")
	var c := Career.new(main.data)
	assert_bool(c.load_from(SAVE)).is_true()
	assert_int(c.week).is_equal(1)
	assert_int(c.day).is_equal(0)
	main.begin(false)
	assert_int(main.shift.quota).is_equal(int(main.data.tuning.shift.quotas[0]) + 1)


func test_walking_out_mid_shift_stops_the_day_and_keeps_the_save() -> void:
	main.begin(true)
	main.career.aura = 500
	main.room.punch_clock.used.emit()
	main.aura.add("book")
	await ticks(5)
	main.pause()
	assert_bool(get_tree().paused).is_true()
	main.to_title()
	assert_bool(get_tree().paused).is_false()
	assert_int(main.shift.state).is_equal(Shift.State.BRIEFING)
	assert_bool(main.conveyor.running).is_false()
	main.begin(false)
	assert_int(main.aura.total).is_equal(0)            # only finished shifts count
	assert_int(main.career.day).is_equal(0)


func test_escape_pauses_and_escape_again_goes_back_to_work() -> void:
	main.begin(true)
	var esc := InputEventAction.new()
	esc.action = &"free_mouse"
	esc.pressed = true
	main._unhandled_input(esc)
	assert_str(main.menu.screen).is_equal("pause")
	main.menu._unhandled_input(esc)
	assert_str(main.menu.screen).is_equal("")
	assert_bool(get_tree().paused).is_false()


func test_the_form_needs_a_tick_and_knows_your_real_name() -> void:
	main.menu.application()
	await ticks(2)
	var find := func(kind: String) -> Array[Node]: return main.menu._page.find_children("*", kind, true, false)
	var who: LineEdit = find.call("LineEdit")[0]
	who.text = "Bartholomew"
	who.text_submitted.emit(who.text)
	assert_str(who.text).is_equal("KEVIN 2")
	var sign_it: Button = find.call("Button").filter(func(b: Node) -> bool: return b is Button and not b is CheckBox and not b is OptionButton)[0]
	sign_it.pressed.emit()
	assert_bool(main.playing).is_false()
	for i in 9:
		main.menu._dodge()                             # it runs, then gives up
	main.menu._agree.button_pressed = true
	sign_it.pressed.emit()
	assert_bool(main.playing).is_true()
	assert_str(main.menu.screen).is_equal("")


func test_the_red_button_does_what_it_says_it_would() -> void:
	main.shift.clock_in()
	var before := main.shift.quota
	for i in 5:
		main.press_button()
	assert_int(main.shift.quota).is_equal(before + 1)
	assert_int(main.aura.total).is_less(0)
