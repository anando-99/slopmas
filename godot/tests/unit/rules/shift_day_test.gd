extends GdUnitTestSuite
## design/gdd/shift-and-quota.md, design/gdd/hr-memos.md, design/gdd/performance-review.md

var data := GameData.load_all()


func _shift() -> Shift:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var s := Shift.new(data, rng)
	s.plan(2)                      # a full-length day with a quota of 4
	s.clock_in()
	return s


func _run(s: Shift, seconds: float) -> void:
	for i in int(seconds * 10.0):
		s.tick(0.1)


func test_clock_shows_nine_at_start_and_five_at_end() -> void:
	var s := _shift()
	assert_str(s.clock_text()).is_equal("9:00")
	_run(s, 421.0)
	assert_str(s.clock_text()).is_equal("17:00")
	assert_int(s.state).is_equal(Shift.State.REVIEW)


func test_memo_is_not_enforced_until_grace_is_over() -> void:
	var s := _shift()
	_run(s, 147.2)
	assert_bool(s.memo.is_empty()).is_false()
	_run(s, 5.0)
	assert_bool(s.rule_in_force().is_empty()).is_true()
	_run(s, 8.0)
	assert_bool(s.rule_in_force().is_empty()).is_false()


func test_eight_shifts_show_every_memo_once() -> void:
	var s := _shift()
	var seen := {}
	for i in data.memos.size():
		_run(s, 421.0)
		seen[s.memo.id] = true
		s.next_day()
		s.clock_in()
	assert_int(seen.size()).is_equal(data.memos.size())


func test_quota_is_raised_once_when_met_early() -> void:
	var s := _shift()
	for i in 6:
		s.record(Inspection.COMPLIANT)
	assert_int(s.quota).is_equal(5)


func test_quota_is_not_raised_in_the_last_minute() -> void:
	var s := _shift()
	_run(s, 365.0)
	for i in 4:
		s.record(Inspection.BOOK)
	assert_int(s.quota).is_equal(4)


func test_rejected_presents_do_not_count() -> void:
	var s := _shift()
	s.record(Inspection.REJECTED)
	assert_int(s.stats.accepted).is_equal(0)
	assert_int(s.stats.rejected).is_equal(1)


func test_states_cannot_be_skipped() -> void:
	var s := _shift()
	s.next_day()
	assert_int(s.state).is_equal(Shift.State.WORKING)
	_run(s, 421.0)
	s.clock_in()
	assert_int(s.state).is_equal(Shift.State.REVIEW)


func test_grades_at_their_limits() -> void:
	for c: Array in [[3, 3, 0, "S"], [3, 2, 0, "A"], [2, 0, 0, "B"], [1, 0, 0, "C"], [0, 0, 4, "F"]]:
		assert_str(Review.grade({"accepted": c[0], "book": c[1], "rejected": c[2]}, 3)).is_equal(c[3])


func test_most_embarrassing_number_is_the_furthest_above_normal() -> void:
	var normal: Dictionary = data.tuning.review.normal
	assert_str(Review.most_embarrassing({"rejected": 2, "glue": 9, "wasted": 30, "dropped": 0, "stolen": 0, "falls": 0}, normal)).is_equal("glue")
	assert_str(Review.most_embarrassing({"rejected": 1, "glue": 0, "wasted": 5, "dropped": 0, "stolen": 1, "falls": 1}, normal)).is_equal("")


func test_mine_shift_is_short_and_has_no_memo_and_no_raise() -> void:
	var rng := RandomNumberGenerator.new()
	var s := Shift.new(data, rng)
	s.plan(3, 0, true)
	s.clock_in()
	for i in 12:
		s.record(Inspection.BOOK)
	assert_int(s.quota).is_equal(int(data.tuning.shift.mine_quota))
	_run(s, 89.0)
	assert_bool(s.memo.is_empty()).is_true()
	_run(s, 2.0)
	assert_int(s.state).is_equal(Shift.State.REVIEW)


func test_quota_follows_the_day_and_grows_with_the_week() -> void:
	var s := Shift.new(data, RandomNumberGenerator.new())
	s.plan(4, 2)
	assert_int(s.quota).is_equal(int(data.tuning.shift.quotas[4]) + 2)
