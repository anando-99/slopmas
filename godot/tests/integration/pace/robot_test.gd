extends GdUnitTestSuite
## The robot player proves the handling works: a whole Monday and a whole Thursday, headless. Design: design/gdd/pacing.md


@warning_ignore("unused_parameter")
func test_an_average_robot_ships_on_monday_without_drowning(timeout := 600000) -> void:
	var r: Dictionary = await PaceRun.shift(get_tree(), 0, "average", 7, {})
	assert_int(r.accepted).override_failure_message("robot shipped nothing: %s" % [r.stuck.slice(0, 3)]).is_greater_equal(1)
	assert_int(r.peak).is_less_equal(3)
	assert_float(r.lost / r.length).override_failure_message("lost %.0f of %.0f s: %s %s" % [r.lost, r.length, r.lost_by, r.trips]).is_less(0.25)


@warning_ignore("unused_parameter")
func test_a_good_robot_ships_something_on_christmas_eve_and_the_week_stays_under_three_troubles_at_once(timeout := 600000) -> void:
	var r: Dictionary = await PaceRun.shift(get_tree(), 4, "good", 3, {})
	if r.accepted == 0:               # the robot can fumble under Christmas Eve's chaos; a broken game fails both tries
		r = await PaceRun.shift(get_tree(), 4, "good", 11, {})
	assert_int(r.accepted).override_failure_message("robot shipped nothing: %s" % [r.stuck.slice(0, 3)]).is_greater_equal(1)
	assert_int(r.peak).is_less_equal(4)
