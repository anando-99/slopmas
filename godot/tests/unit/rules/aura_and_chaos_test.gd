extends GdUnitTestSuite
## design/gdd/aura.md, design/gdd/chaos.md

var data := GameData.load_all()


func test_streaks_multiply_and_one_failure_ends_them() -> void:
	var a := Aura.new(data)
	var one := a.add("clicked")
	assert_int(a.add("clicked")).is_equal(one * 2)
	assert_int(a.add("clicked")).is_equal(one * 3)
	a.add("rejected")
	assert_int(a.combo).is_equal(0)
	assert_int(a.add("clicked")).is_equal(one)


func test_combo_has_a_ceiling_and_runs_out() -> void:
	var a := Aura.new(data)
	for i in 30:
		a.add("clicked")
	assert_int(a.combo).is_equal(int(data.tuning.aura.max_combo))
	a.tick(float(data.tuning.aura.window) + 0.1)
	assert_int(a.combo).is_equal(0)


func test_things_nobody_cares_about_score_nothing() -> void:
	assert_int(Aura.new(data).add("step")).is_equal(0)


func test_rank_rises_with_aura() -> void:
	var a := Aura.new(data)
	a.total = -999999
	assert_int(a.rank()).is_equal(0)
	a.total = 999999
	assert_int(a.rank()).is_equal(data.tuning.aura.ranks.size())


func test_schedule_is_in_order_without_repeats_respects_the_day_and_leaves_room_to_breathe() -> void:
	var rng := RandomNumberGenerator.new()
	var t: Dictionary = data.tuning.chaos
	for day in 5:
		for length: float in [270.0, 360.0, 420.0]:
			for s in 20:
				rng.seed = s
				var plan := Chaos.schedule(t, day, rng, length)
				var pool: Array = t.events.filter(func(e: Dictionary) -> bool: return int(e.day) <= day)
				assert_int(plan.size()).is_equal(mini(mini(int(t.base_count) + day, int(t.max_count)), pool.size()))
				var seen := {}
				var last := -1.0
				for p in plan:
					assert_float(p.at).is_between(float(t.first), float(t.last))
					if last >= 0.0:
						assert_float((p.at - last) * length).is_greater_equal(float(t.min_gap) - 0.001)
					last = p.at
					assert_bool(seen.has(p.event.id)).is_false()
					seen[p.event.id] = true
					assert_int(int(p.event.day)).is_less_equal(day)


func test_a_week_has_more_than_before_but_never_crowds_the_shift() -> void:
	var t: Dictionary = data.tuning.chaos
	assert_int(int(t.base_count)).is_greater(2)
	assert_float(float(t.min_gap)).is_greater_equal(20.0)
	for day in 5:
		var most := mini(int(t.base_count) + day, int(t.max_count))
		assert_int(most * int(t.min_gap)).is_less((float(t.last) - float(t.first)) * 270.0)


func test_new_initiatives_unlock_by_day_and_the_first_day_stays_gentle() -> void:
	var by_day := {}
	for e: Dictionary in data.tuning.chaos.events:
		by_day[e.id] = int(e.day)
	for id: String in ["survey", "tos", "fake_end", "reply_all", "mannequin", "fire_drill", "low_ceiling", "bsod"]:
		assert_bool(by_day.has(id)).override_failure_message(id).is_true()
	assert_int(by_day.bsod).is_greater(by_day.survey)
	assert_int(by_day.low_ceiling).is_greater_equal(by_day.fire_drill)
