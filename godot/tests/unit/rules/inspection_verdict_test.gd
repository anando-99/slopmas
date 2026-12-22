extends GdUnitTestSuite
## Worked examples from design/gdd/inspection.md and the memo table in design/gdd/hr-memos.md

var data := GameData.load_all()


func _facts(over := {}) -> Dictionary:
	var f := {"part": "chassis", "toy": "train", "missing": {}, "glued": 0, "worst_tilt": 0.0, "wheels": 4, "ducks": 0,
			"chimneys": 1, "sloppiness": 0.0, "running": 0, "upside_down": 0, "tapes": 2, "wrapped": 90.0}
	f.merge(over, true)
	return f


func _judge(facts: Dictionary, memo := {}) -> Dictionary:
	return Inspection.judge(facts, memo, data.tuning.inspection)


func test_perfect_present_is_by_the_book() -> void:
	var r := _judge(_facts())
	assert_int(r.score).is_equal(100)
	assert_that(r.verdict).is_equal(Inspection.BOOK)


func test_missing_wheel_crooked_and_thin_paper_is_compliant_at_68() -> void:
	var r := _judge(_facts({"missing": {"wheel": 1}, "worst_tilt": 12.0, "wrapped": 70.0}))
	assert_int(r.score).is_equal(68)
	assert_that(r.verdict).is_equal(Inspection.COMPLIANT)


func test_unwrapped_perfect_toy_is_compliant_and_naked() -> void:
	var r := _judge(_facts({"wrapped": 0.0}))
	assert_int(r.score).is_equal(60)
	assert_str(r.reason).is_equal("NAKED")


func test_wreck_is_rejected_at_zero() -> void:
	var r := _judge(_facts({"missing": {"wheel": 3}, "glued": 2, "worst_tilt": 45.0}))
	assert_int(r.score).is_equal(0)
	assert_that(r.verdict).is_equal(Inspection.REJECTED)


func test_loose_part_is_not_a_toy() -> void:
	assert_str(_judge(_facts({"toy": "", "part": "duck"})).reason).is_equal("NOT_TOY")


func test_every_memo_can_be_passed_with_an_accepted_present_and_can_be_broken() -> void:
	var good := {"wheel_budget": {"wheels": 3, "missing": {"wheel": 1}}, "signs_of_life": {"running": 1}, "tape_austerity": {"tapes": 1},
			"glue_surplus": {"glued": 1}, "smoke_free": {"chimneys": 0, "missing": {"chimney": 1}}, "inverted_delivery": {"upside_down": 1},
			"duck_initiative": {"ducks": 1, "glued": 1}, "approachable": {"worst_tilt": 10.0, "sloppiness": 10.0}, "six_seven": {"tapes": 6}, "omega_three": {"fish": 1, "glued": 1},
			"pipeline": {"pipes": 1, "glued": 1}, "banana_bonus": {"bananas": 1, "glued": 1}}
	for memo: Dictionary in data.memos:
		assert_that(_judge(_facts(good[memo.id]), memo).verdict).override_failure_message(memo.id + " can't be passed").is_not_equal(Inspection.REJECTED)
		assert_str(_judge(_facts(), memo).reason).override_failure_message(memo.id + " can't be broken").is_equal("MEMO")


func test_part_banned_by_memo_does_not_count_as_missing() -> void:
	var memo: Dictionary = data.memos.filter(func(m: Dictionary) -> bool: return m.id == "smoke_free")[0]
	assert_int(_judge(_facts({"chimneys": 0, "missing": {"chimney": 1}}), memo).score).is_equal(100)


func test_the_mine_accepts_coal_and_nothing_else() -> void:
	assert_that(Inspection.judge_coal({"part": "coal"}).verdict).is_equal(Inspection.BOOK)
	assert_that(Inspection.judge_coal({"part": "duck"}).verdict).is_equal(Inspection.REJECTED)
