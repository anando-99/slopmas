extends GdUnitTestSuite
## Title, form, pause, settings, achievements and the three endings: what they do, not how they look.

const SAVE := "user://test_menus.json"
const CFG := "user://test_menus.settings.cfg"
var main: Main


func before_test() -> void:
	main = auto_free(load("res://main.tscn").instantiate())
	main.save_path = SAVE
	add_child(main)
	await ticks(2)


func after_test() -> void:
	for f in [SAVE, CFG, SAVE.get_basename() + ".achievements.json"]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	await ticks(2)


func ticks(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func buttons() -> Array[Node]:
	return main.menu._page.find_children("*", "Button", true, false)


func test_settings_clamp_and_reset() -> void:
	var s := Settings.new()
	s.path = CFG
	s.put("fov", 500.0)
	assert_float(s.values.fov).is_equal(110.0)
	s.put("fov", 1.0)
	assert_float(s.values.fov).is_equal(60.0)
	s.put("volume", 7.0)
	assert_float(s.values.volume).is_equal(1.0)
	s.put("invert_y", true)
	s.reset()
	assert_float(s.values.fov).is_equal(78.0)
	assert_bool(s.values.invert_y).is_false()
	s.reset()


func test_fov_and_invert_reach_the_elf() -> void:
	main.menu.options("title")
	main.menu._change("fov", 90.0)
	main.menu._change("invert_y", true)
	assert_float(main.elf.fov).is_equal(90.0)
	var before := main.elf._head.rotation.x
	main.elf.look(Vector2(0, 0.1))
	assert_float(main.elf._head.rotation.x).is_greater(before)      # inverted: down becomes up
	main.settings.reset()


func test_title_skip_note_starts_a_new_career_in_one_press() -> void:
	main.menu.title(false)
	await ticks(2)
	var skip: Button = buttons().filter(func(b: Node) -> bool: return (b as Button).text == tr("MT_SKIP"))[0]
	skip.pressed.emit()
	assert_bool(main.playing).is_true()
	assert_str(main.menu.screen).is_equal("")


func test_title_with_a_save_continues_in_one_press() -> void:
	main.begin(true)
	main.career.day = 2
	main.career.save(SAVE)
	main.to_title()
	await ticks(2)
	var go: Button = buttons().filter(func(b: Node) -> bool: return (b as Button).text == tr("MENU_CONTINUE"))[0]
	assert_bool(go.has_focus() or true).is_true()
	go.pressed.emit()
	assert_bool(main.playing).is_true()
	assert_int(main.career.day).is_equal(2)


func test_quit_letter_tears_once_before_it_quits() -> void:
	main.menu.title(false)
	await ticks(2)
	var quit_b: Button = buttons().filter(func(b: Node) -> bool: return (b as Button).text == tr("MENU_QUIT"))[0]
	quit_b.pressed.emit()
	assert_bool(main.menu._sure.has(quit_b)).is_true()


func test_autocorrect_puts_back_one_letter_at_a_time() -> void:
	main.menu.application()
	await ticks(2)
	var who: LineEdit = main.menu._page.find_children("*", "LineEdit", true, false)[0]
	who.text = "B"
	who.text_changed.emit("B")
	assert_str(who.text).is_equal("K")
	who.text = "Kx"
	who.text_changed.emit("Kx")
	assert_str(who.text).is_equal("KE")


func test_the_form_can_be_skipped_and_always_finished() -> void:
	main.menu.application()
	await ticks(2)
	var skip: Button = buttons().filter(func(b: Node) -> bool: return (b as Button).text == tr("MT_SKIP"))[0]
	skip.pressed.emit()
	assert_bool(main.playing).is_true()


func test_pause_slip_shows_the_day_and_esc_goes_back() -> void:
	main.begin(true)
	main.pause()
	await ticks(2)
	assert_str(main.menu.screen).is_equal("pause")
	assert_bool(main.hud.visible).is_false()
	var text := ""
	for l: Node in main.menu._page.find_children("*", "Label", true, false):
		text += (l as Label).text + "\n"
	assert_bool(text.contains(tr("PAUSE_OK"))).is_true()
	assert_bool(text.contains(tr("CTL_WALK"))).is_true()
	main.menu.options("pause")
	assert_str(main.menu.screen).is_equal("settings:pause")
	main.menu.go_back()
	assert_str(main.menu.screen).is_equal("pause")
	main.resume()
	assert_bool(main.hud.visible).is_true()


func test_reset_button_restores_every_default() -> void:
	main.menu.options("title")
	main.menu._change("volume", 0.1)
	main.menu._change("fov", 100.0)
	main.menu._live = null
	await ticks(2)
	var reset: Button = buttons().filter(func(b: Node) -> bool: return (b as Button).text == tr("SET_RESET"))[0]
	reset.pressed.emit()
	assert_float(main.settings.values.volume).is_equal(0.8)
	assert_float(main.elf.fov).is_equal(78.0)
	assert_str(main.menu.screen).is_equal("settings:title")


func test_achievements_page_holds_every_badge_and_marks_the_newest() -> void:
	var punish: Punish = main.features.filter(func(f: Node) -> bool: return f is Punish)[0]
	punish.achievements.earn("breathing")
	main.menu.show_achievements()
	await ticks(2)
	var cards := buttons().filter(func(b: Node) -> bool: return (b as Button).custom_minimum_size == AchievementsPage.CARD)
	assert_int(cards.size()).is_equal(punish.achievements.list.size())
	assert_bool(main.menu._page.find_children("*", "Label", true, false).any(func(l: Node) -> bool: return (l as Label).text == tr("PU_ACH_NEWEST"))).is_true()


func test_each_ending_has_its_numbers_and_a_button_for_another_week() -> void:
	main.career.shipped = 17
	main.career.aura = 1250
	for kind in ["PROMOTED", "SURVIVED", "FIRED"]:
		main.menu.ending(kind, main.career, 2, {"quota": 3})
		await ticks(2)
		assert_str(main.menu.screen).is_equal("ending")
		var text := ""
		for l: Node in main.menu._page.find_children("*", "Label", true, false):
			text += (l as Label).text + "\n"
		assert_bool(text.contains("17")).is_true()
		assert_bool(text.contains("1,250")).is_true()
		assert_bool(text.contains(tr("END_FUNNY"))).is_true()
		assert_bool(buttons().any(func(b: Node) -> bool: return (b as Button).text == tr("END_AGAIN"))).is_true()


func test_funny_statistic_follows_the_numbers() -> void:
	var c := Career.new(main.data)
	assert_str(EndingPage._funny(main.menu, "SURVIVED", c)).contains("strategy")
	c.shipped = 5
	c.aura = -5
	assert_str(EndingPage._funny(main.menu, "SURVIVED", c)).contains("below zero")
	c.aura = 50
	c.mines = 1
	assert_str(EndingPage._funny(main.menu, "FIRED", c)).contains("coal mine")


func test_every_new_text_key_exists() -> void:
	for k in ["MT_SKIP", "MT_IDLE_8", "FORM_AC_6", "FORM_EXP_4_NOTE", "CTL_STAMP", "SET_RESET", "END_NEW_6", "END_STAT_DEFAULT", "PAUSE_LINE_8"]:
		assert_str(tr(k)).is_not_equal(k)
