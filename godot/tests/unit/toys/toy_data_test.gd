extends GdUnitTestSuite
## design/gdd/toy-data.md, plus: no text or sound may be missing

var data := GameData.load_all()


func test_shipped_data_has_no_unknown_parts() -> void:
	assert_array(data.problems()).is_empty()


func test_unknown_socket_part_is_reported() -> void:
	var d := GameData.new()
	d.parts = {"a": {}}
	d.toys = {"t": {"base": "a", "sockets": [{"part": "ghost"}]}}
	assert_int(d.problems().size()).is_equal(1)


func test_train_recipe_counts_four_wheels() -> void:
	assert_int(data.recipe("train").wheel).is_equal(4)


func test_every_part_and_memo_has_text() -> void:
	for id: String in data.parts:
		assert_str(tr("PART_" + id)).is_not_equal("PART_" + id)
	for m: Dictionary in data.memos:
		for k: String in ["TITLE", "TEXT", "SHORT"]:
			var key := "MEMO_%s_%s" % [m.id, k]
			assert_str(tr(key)).is_not_equal(key)


func test_every_reason_and_grade_has_a_line() -> void:
	for pool: String in ["REASON_PERFECT", "REASON_MISSING", "REASON_GLUED", "REASON_CROOKED", "REASON_NAKED", "REASON_PAPER", "REASON_MEMO",
			"REASON_NOT_TOY", "G_GRADE_S", "G_GRADE_A", "G_GRADE_B", "G_GRADE_C", "G_GRADE_F", "G_WORST_rejected", "G_WORST_glue",
			"G_WORST_wasted", "G_WORST_dropped", "G_WEATHER", "G_NOTHING", "G_OK", "G_BAD", "G_AGAIN", "G_WORST_stolen", "G_WORST_falls",
			"REASON_COAL", "REASON_NOT_COAL", "STAMP_BOOK", "STAMP_COMPLIANT", "STAMP_REJECTED", "G_RAISE", "G_KEVIN", "G_MINE", "G_MINE_OK", "G_MINE_BAD",
			"G_BUTTON_IDLE", "TAGLINE", "PAUSE_LINE", "CHAT_IDLE", "CHAT_GOOD"] + Main.CHATTER.values().map(func(c: Array) -> String: return c[0]):
		assert_str(tr(pool + "_1")).is_not_equal(pool + "_1")


func test_every_sound_file_exists() -> void:
	for n in Sound.names():
		assert_bool(ResourceLoader.exists(Sound.DIR + n + ".wav")).override_failure_message(n + ".wav is missing").is_true()


func test_every_chaos_event_is_announced_and_every_popup_has_words() -> void:
	for e: Dictionary in data.tuning.chaos.events + [data.tuning.chaos.wellness]:
		assert_str(tr("CHAOS_" + e.id)).is_not_equal("CHAOS_" + e.id)
		assert_str(tr("G_CHAOS_%s_1" % e.id)).is_not_equal("G_CHAOS_%s_1" % e.id)
		if e.has("presses"):
			assert_str(tr("POP_%s_TEXT" % e.id)).is_not_equal("POP_%s_TEXT" % e.id)
			assert_bool(Interruption.COLORS.has(e.id)).is_true()


func test_every_day_rank_and_guide_step_has_text() -> void:
	for key: String in ["DAY_0", "DAY_4", "G_DAY_0", "G_DAY_4", "AURA_RANK_0", "AURA_RANK_7"] + Main.GUIDE.map(func(g: Array) -> String: return g[1]):
		assert_str(tr(key)).is_not_equal(key)
