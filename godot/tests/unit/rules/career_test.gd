extends GdUnitTestSuite
## design/gdd/work-week.md

var data := GameData.load_all()


func _week(accepted: Array) -> Array:
	var c := Career.new(data)
	var steps := []
	for a: int in accepted:
		steps.append(c.finish({"accepted": a}, 3))
	return [c, steps]


func test_five_good_days_end_in_promotion() -> void:
	var r := _week([3, 3, 4, 3, 5])
	assert_array(r[1]).is_equal([Career.Next.DAY, Career.Next.DAY, Career.Next.DAY, Career.Next.DAY, Career.Next.ENDING])
	assert_str(r[0].ending()).is_equal("PROMOTED")
	assert_int(r[0].shipped).is_equal(18)


func test_three_write_ups_send_you_to_the_mine_once_and_clear_the_file() -> void:
	var r := _week([0, 0, 0, 10, 3, 3])
	assert_array(r[1]).is_equal([Career.Next.DAY, Career.Next.DAY, Career.Next.MINE, Career.Next.DAY, Career.Next.DAY, Career.Next.ENDING])
	assert_int(r[0].writeups).is_equal(0)
	assert_str(r[0].ending()).is_equal("FIRED")


func test_mine_after_the_last_day_still_reaches_the_ending() -> void:
	var r := _week([3, 3, 0, 0, 0, 0])
	assert_int(r[1][4]).is_equal(Career.Next.MINE)
	assert_int(r[1][5]).is_equal(Career.Next.ENDING)


func test_one_write_up_is_survival() -> void:
	assert_str(_week([3, 0, 3, 3, 3])[0].ending()).is_equal("SURVIVED")


func test_saving_and_loading_gives_the_same_career() -> void:
	var c: Career = _week([0, 0, 0])[0]
	c.aura = -420
	var d := Career.new(data)
	d.from_dict(JSON.parse_string(JSON.stringify(c.to_dict())))
	assert_dict(d.to_dict()).is_equal(c.to_dict())


func test_a_broken_save_is_forced_into_range() -> void:
	var c := Career.new(data)
	c.from_dict({"day": 900, "week": -4, "writeups": "many", "mine": 1, "aura": [], "shipped": -5})
	assert_int(c.day).is_equal(4)
	assert_int(c.week).is_equal(0)
	assert_int(c.writeups).is_equal(0)
	assert_bool(c.mine).is_false()
	assert_int(c.shipped).is_equal(0)
