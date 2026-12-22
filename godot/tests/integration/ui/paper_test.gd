extends GdUnitTestSuite
## The paperwork: popups, memos, the performance review show, personal bests and the teasers.
## Design: chaos.md, hr-memos.md, performance-review.md

const SAVE := "user://test_paper.json"
const RECORDS := "user://test_paper.records.json"
var main: Main


func before_test() -> void:
	main = auto_free(load("res://main.tscn").instantiate())
	main.save_path = SAVE
	add_child(main)
	main.rng.seed = 5
	await ticks(2)


func after_test() -> void:
	for f in [SAVE, RECORDS]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	await ticks(2)


func ticks(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func event(id: String) -> Dictionary:
	return main.data.tuning.chaos.wellness if id == "wellness" else main.chaos.by_id(id)


func test_every_popup_has_three_versions_of_its_words() -> void:
	for id: String in Interruption.LOOK:
		for v in [1, 2, 3]:
			for field: String in ["TITLE", "TEXT"]:
				var old := "POP_%s_%s" % [id, field]
				var key := old if v == 1 and tr(old) != old else "PP_%s_%d_%s" % [id, v, field]
				assert_bool(tr(key) != key).override_failure_message("missing " + key).is_true()


func test_every_popup_opens_with_its_own_picture_and_ends_by_itself() -> void:
	var pop: Interruption = main.hud.popup
	for id: String in Interruption.LOOK:
		pop.open(event(id))
		assert_bool(pop.visible).is_true()
		assert_str(pop._art.kind).is_equal(id)
		assert_bool(pop._title.text.begins_with("PP_")).is_false()
		for i in 400:
			pop._process(0.1)
			if not pop.visible:
				break
		assert_bool(pop.visible).override_failure_message(id + " never ended").is_false()
		assert_str(pop.how).is_equal("timeout")


func test_popups_stay_under_half_the_screen() -> void:
	for id: String in Interruption.LOOK:
		assert_int(int(Interruption.LOOK[id].w)).is_less_equal(960)


func test_receipt_scrolls_with_the_presses() -> void:
	var pop: Interruption = main.hud.popup
	pop.open(event("tos"))
	pop.press()
	pop.press()
	for i in 20:
		pop._process(0.05)
	assert_float(pop._art.scroll).is_greater(PopupArt.SCROLL_STEP)
	pop.clear()


func test_records_ignore_garbage_and_floor_small_things() -> void:
	var f := FileAccess.open(RECORDS, FileAccess.WRITE)
	f.store_string('{"best": {"falls": 9, "nonsense": 5, "glue": "many", "banana": -4, "moon": 1e30}}')
	f.close()
	var r := Records.new()
	assert_bool(r.load_from(RECORDS)).is_true()
	assert_int(r.best.falls).is_equal(9)
	assert_bool(r.best.has("nonsense")).is_false()
	assert_bool(r.best.has("glue")).is_false()
	assert_int(r.best.banana).is_equal(0)
	assert_int(r.best.moon).is_equal(1000000000)
	var f2 := FileAccess.open(RECORDS, FileAccess.WRITE)
	f2.store_string("[1, 2")
	f2.close()
	assert_bool(r.load_from(RECORDS)).is_false()
	assert_bool(r.best.is_empty()).is_true()
	assert_array(r.update({"falls": 1, "banana": 3, "glue": 2})).is_equal(["banana"])    # 1 fall and 2 glue are not worth a ribbon
	assert_array(r.update({"banana": 3})).is_empty()
	assert_array(r.update({"banana": 4})).is_equal(["banana"])


func test_teaser_comes_from_what_really_unlocks_tomorrow() -> void:
	var rng := RandomNumberGenerator.new()
	var career: Career = main.career
	career.day = 1
	career.writeups = 0
	var next := ReviewForm.tomorrow(career, 3, 3, 5, 3)
	assert_int(next.day).is_equal(2)
	var lines: Array[String] = []
	for i in 30:
		lines.append(ReviewForm.teaser(main.data, next, rng))
	assert_bool(lines.any(func(s: String) -> bool: return s.contains("rocket") or s.contains("monkey"))).is_true()
	assert_bool(lines.all(func(s: String) -> bool: return s.begins_with("TOMORROW"))).is_true()
	career.day = 3
	career.writeups = 2
	assert_str(ReviewForm.tomorrow(career, 0, 4, 5, 3).kind).is_equal("mine")
	assert_str(ReviewForm.teaser(main.data, {"kind": "mine"}, rng)).contains("Coal")
	career.writeups = 0
	career.day = 4
	assert_str(ReviewForm.tomorrow(career, 9, 4, 5, 3).kind).is_equal("end")
	career.mine = true
	assert_str(ReviewForm.tomorrow(career, 9, 4, 5, 3).kind).is_equal("back")


func test_there_is_enough_to_read() -> void:
	var counts := {"NOTE_": 40, "PHOTO_": 20, "TEASE_TOY_": 7, "TEASE_EVT_": 8}
	var csv := FileAccess.get_file_as_string("res://assets/text/ui_paper.csv")
	for prefix: String in counts:
		var n := 0
		for line in csv.split("\n"):
			n += int(line.begins_with(prefix))
		assert_int(n).override_failure_message(prefix).is_greater_equal(int(counts[prefix]))


func test_review_is_a_show_that_one_press_skips() -> void:
	main.career.day = 1
	main.hud.review_context({"career": main.career, "aura": 5000, "before": 1000, "save": SAVE})
	var stats := {"accepted": 1, "book": 0, "rejected": 5, "glue": 6, "wasted": 40, "dropped": 1, "stolen": 3, "falls": 4}
	var lines: Array[String] = ["Grade C.", "Five rejected."]
	main.hud.review(stats, 3, "C", lines, "PERFORMANCE REVIEW", "QUOTA MISSED.")
	assert_bool(main.hud.typing).is_true()
	assert_bool(main.hud._form.visible).is_true()
	for i in 30:
		main.hud._form._process(0.1)
	assert_bool(main.hud.typing).is_true()            # 3 s in: still going
	main.hud.finish_typing()
	assert_bool(main.hud.typing).is_false()
	assert_bool(main.hud._form.records_new.has("rejected")).is_true()
	assert_bool(FileAccess.file_exists(RECORDS)).is_true()
	main.hud.close_review()
	await ticks(60)
	assert_bool(main.hud._form.visible).is_false()


func test_review_ends_by_itself_in_about_ten_seconds_and_can_be_instant_in_reduced_motion() -> void:
	var stats := {"accepted": 3, "book": 3, "rejected": 0, "glue": 0, "wasted": 0, "dropped": 0, "stolen": 0, "falls": 0}
	var lines: Array[String] = ["Grade S."]
	main.hud.review(stats, 3, "S", lines, "PERFORMANCE REVIEW", "")
	var t := 0.0
	while main.hud.typing and t < 20.0:
		main.hud._form._process(0.1)
		t += 0.1
	assert_float(t).is_between(6.0, 14.0)
	main.hud.close_review()
	main.data.tuning.fx.reduced_motion = true
	main.hud.review(stats, 3, "S", lines, "PERFORMANCE REVIEW", "")
	assert_bool(main.hud.typing).is_true()
	assert_float(main.hud._form._sheet.modulate.a).is_equal(1.0)
	main.hud.finish_typing()
	main.data.tuning.fx.reduced_motion = false


func test_worst_moment_is_kept_and_captioned() -> void:
	var form: ReviewForm = main.hud._form
	form.on_event(&"punched", Vector3.ZERO, {})
	form.on_event(&"rejected", Vector3.ZERO, {})
	form.on_event(&"bitten", Vector3.ZERO, {})
	form.on_event(&"rejected", Vector3.ZERO, {})
	assert_str(form.best_kind).is_equal("bite")
	form.on_event(&"punched", Vector3.ZERO, {})
	assert_str(form.best_kind).is_equal("")


func test_memo_slip_lands_and_flies_to_the_pin() -> void:
	var slip: MemoSlip = main.hud._memo
	slip.target = func() -> Rect2: return Rect2(1500, 300, 260, 60)
	main.hud.memo("wheel_budget", 0.3)
	assert_bool(slip.is_open()).is_true()
	var docked := [false]
	slip.docked.connect(func() -> void: docked[0] = true)
	await get_tree().create_timer(2.6).timeout
	assert_bool(docked[0]).is_true()
	assert_bool(slip.is_open()).is_false()
