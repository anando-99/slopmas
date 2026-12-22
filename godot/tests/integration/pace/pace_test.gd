extends GdUnitTestSuite
## The conductor, the moments, and the robot that proves the handling works. Design: design/gdd/pacing.md

const SAVE := "user://test_pace.json"
var main: Main
var conductor: Conductor
var moments: Moments


func before_test() -> void:
	main = auto_free(load("res://main.tscn").instantiate())
	main.save_path = SAVE
	add_child(main)
	main.begin(true)
	main.career.shipped = 1                 # an old hand: no calm first morning
	main.career.day = 2
	main.start_day()
	main.room.punch_clock.used.emit()
	conductor = main.features.filter(func(f: Node) -> bool: return f is Conductor)[0]
	moments = main.features.filter(func(f: Node) -> bool: return f is Moments)[0]
	await ticks(10)


func after_test() -> void:
	for p: Part in get_tree().get_nodes_in_group(&"parts"):
		p.discard()
	Engine.time_scale = 1.0
	for f: String in [SAVE, SAVE.get_basename() + ".achievements.json", SAVE.get_basename() + ".pace.json"]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	await ticks(2)


func ticks(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


# ---------------------------------------------------------------- handling

func test_parts_reach_sockets_near_the_bench_front_instead_of_being_pinned_against_it() -> void:
	conductor.stop()
	main.chaos.stop()
	main.kevin.stop()
	main.conveyor.stop()
	var robot := PaceRobot.new()
	main.add_child(robot)
	robot.setup(main, "average", 1)
	var clicked := 0
	for trial in 3:
		for p: Part in get_tree().get_nodes_in_group(&"parts"):
			p.discard()
		await ticks(2)
		var base := main.factory.make("tube", Vector3(-1.0, 0.97, -0.95))
		await ticks(30)
		main.elf.global_position = Vector3(-1.0, 0.05, -0.12)
		main.elf.rotation.y = 0.0
		for i in 3:
			var fin := main.factory.make("fin", Vector3(-2.0 + trial * 0.3, 1.0, -0.3))
			fin.rotation = Vector3(0, trial * 2.0, trial)
			await ticks(20)
			if await robot.lift(fin, 2.0) and await robot.snap(base, fin):
				clicked += 1
			main.magic.let_go()
	assert_int(clicked).override_failure_message("fins stayed pinned against the front of the bench").is_equal(9)


func test_a_part_that_lets_go_on_the_way_gets_its_collision_back() -> void:
	var base := main.factory.make("tube", Vector3(-1.0, 0.97, -0.95))
	var fin := main.factory.make("fin", Vector3(-1.2, 1.3, -0.5))
	await ticks(20)
	main.magic.lift(fin)
	await ticks(10)
	assert_int(fin.collision_mask & Part.WORLD).is_equal(0)
	main.magic.let_go()
	assert_int(fin.collision_mask & Part.WORLD).is_equal(Part.WORLD)
	assert_object(base).is_not_null()


# ---------------------------------------------------------------- the conductor

func test_without_a_conductor_everything_is_allowed() -> void:
	Conductor.active = null
	assert_bool(Conductor.ask(&"villain", "krampus")).is_true()
	assert_bool(Conductor.unseen("krampus")).is_false()


func test_nothing_heavy_starts_in_the_calm_opening_of_a_shift() -> void:
	main.shift.elapsed = 5.0
	assert_bool(conductor.permit(&"villain", "krampus")).is_false()
	assert_bool(conductor.permit(&"wheel", "wheel")).is_false()


func test_a_headline_waits_for_the_peak_and_then_only_one_runs_at_a_time() -> void:
	main.shift.elapsed = main.shift.time_left() * 0.7
	conductor._last_start = -999.0
	assert_bool(conductor.permit(&"villain", "humbug")).is_true()
	var v: Villains = main.features.filter(func(f: Node) -> bool: return f is Villains)[0]
	v.summon("humbug", false)
	await ticks(5)
	conductor._last_start = -999.0
	assert_bool(conductor.permit(&"villain", "cat")).override_failure_message("two headlines at once").is_false()
	assert_bool(conductor.permit(&"wheel", "wheel")).is_false()


func test_the_same_thing_does_not_come_twice_close_together() -> void:
	main.shift.elapsed = main.shift.time_left() * 0.7
	conductor._last_start = -999.0
	assert_bool(conductor.permit(&"chaos", "disco")).is_true()
	conductor._last_start = -999.0
	assert_bool(conductor.permit(&"chaos", "disco")).is_false()
	conductor._last_start = -999.0
	assert_bool(conductor.permit(&"chaos", "blackout")).override_failure_message("same family (dark) too soon").is_false()


func test_things_not_met_yet_come_first() -> void:
	conductor.seen = {"ad": 3, "cookies": 1}
	var rng := RandomNumberGenerator.new()
	for i in 20:
		var pick := Conductor.prefer(["ad", "cookies", "disco"], rng)
		assert_int(pick).is_equal(2)


func test_the_pressure_stays_under_the_curve_in_the_breather_and_opens_in_the_finale() -> void:
	var quiet := conductor.curve(main.shift.progress() + 0.0)
	assert_float(conductor.curve(0.02)).is_less(conductor.curve(0.58))
	var fin := 1.0 - 60.0 / main.shift.time_left()
	assert_float(conductor.curve(fin - 0.02)).is_less(conductor.curve(fin + 0.12))
	assert_float(conductor.curve(1.0)).is_equal_approx(float(main.data.tuning.pace.finale_cap), 0.001)
	assert_float(quiet).is_greater(-1.0)


func test_somebody_who_struggles_gets_a_lower_cap_and_a_free_part() -> void:
	conductor.struggling = false
	main.shift.elapsed = main.shift.time_left() * 0.5
	var normal := conductor.cap()
	main.shift.stats.accepted = 0
	conductor._judge()
	assert_bool(conductor.struggling).is_true()
	assert_float(conductor.cap()).is_less(normal)
	var base := main.factory.make("tube", Vector3(-1.0, 0.97, -0.95))
	await ticks(5)
	var before := get_tree().get_nodes_in_group(&"parts").size()
	conductor._next_help = 0.0
	conductor._mistakes = 99
	conductor._maybe_help()
	assert_int(get_tree().get_nodes_in_group(&"parts").size()).is_equal(before + 1)
	assert_int(conductor.helps).is_equal(1)
	assert_object(base).is_not_null()


func test_a_kind_mistake_counts_a_present_and_takes_back_a_rejection() -> void:
	main.shift.stats.rejected = 1
	var before: int = main.shift.stats.accepted
	conductor._kind_mistake()
	assert_int(main.shift.stats.accepted).is_equal(before + 1)
	assert_int(main.shift.stats.rejected).is_equal(0)


func test_somebody_cruising_gets_more_room_for_trouble() -> void:
	main.shift.elapsed = main.shift.time_left() * 0.4
	conductor.struggling = false
	conductor.cruising = false
	var normal := conductor.cap()
	main.shift.stats.accepted = main.shift.quota
	conductor._judge()
	assert_bool(conductor.cruising).is_true()
	assert_float(conductor.cap()).is_greater(normal)


func test_there_are_at_least_25_fillers_and_each_one_plays_without_a_script_error() -> void:
	var list: Array = main.data.tuning.pace.fillers
	assert_int(list.size()).is_greater_equal(25)
	var kinds := {}
	var news := 0
	main.events.happened.connect(func(what: StringName, _a: Vector3, _b: Dictionary) -> void: news += int(what == &"pace_filler"))
	var part := main.factory.make("duck", Vector3(-1.0, 1.0, -1.0))
	await ticks(5)
	for e: Dictionary in list:
		kinds[e.kind] = true
		assert_str(tr(String(e.text))).override_failure_message("no text for " + String(e.id)).is_not_equal(String(e.text))
		conductor.play_filler(e)
		await ticks(2)
	assert_int(kinds.size()).is_greater_equal(8)
	assert_object(part).is_not_null()


func test_a_quiet_stretch_brings_a_filler_and_a_busy_one_does_not() -> void:
	main.shift.elapsed = 100.0
	conductor._last_news = 100.0
	conductor._last_filler = -999.0
	conductor._maybe_filler()
	assert_int(conductor.fillers).is_equal(0)
	conductor._last_news = 80.0
	conductor._maybe_filler()
	assert_int(conductor.fillers).is_equal(1)
	conductor._last_news = 80.0
	conductor._maybe_filler()
	assert_int(conductor.fillers).override_failure_message("fillers came too fast").is_equal(1)


func test_what_the_player_has_met_is_remembered_in_its_own_file_and_a_broken_file_is_ignored() -> void:
	conductor.seen = {"krampus": 2}
	conductor._save()
	var f := FileAccess.open(SAVE.get_basename() + ".pace.json", FileAccess.READ)
	assert_bool(f != null and f.get_as_text().contains("krampus")).is_true()
	f = FileAccess.open(SAVE.get_basename() + ".pace.json", FileAccess.WRITE)
	f.store_string('{"seen": {"a": "x", "b": -5, "c": 3}}')
	f = null
	conductor._load()
	assert_dict(conductor.seen).is_equal({"b": 0, "c": 3})


func test_the_chaos_plan_waits_while_the_conductor_says_not_now() -> void:
	main.shift.elapsed = 3.0
	main.chaos._plan = [{"at": 0.0, "event": main.chaos.by_id("blackout")}]
	main.chaos._last_start = -999.0
	main.chaos.progress(0.5)
	assert_int(main.chaos._plan.size()).is_equal(1)
	Conductor.active = null
	main.chaos._ask_after = 0.0
	main.chaos.progress(0.5)
	assert_int(main.chaos._plan.size()).is_equal(0)


# ---------------------------------------------------------------- moments

func throw_present_from(x: float) -> Part:
	var p := main.factory.make("box", Vector3(x, 1.2, 0.2))
	p.sealed_facts = {"toy": "jack"}
	main.elf.global_position = Vector3(x, 0.05, 0.2)
	main.events.tell(&"threw", p.global_position, {"part": p})
	return p


func test_snaps_in_a_chain_ring_higher_and_start_over_after_a_pause() -> void:
	main.events.tell(&"clicked", Vector3(-1, 1, -1), {"part": null})
	main.events.tell(&"clicked", Vector3(-1, 1, -1), {"part": null})
	assert_int(moments.chain).is_equal(2)
	main.shift.elapsed += float(main.data.tuning.pace.moments.chain_window) + 1.0
	main.events.tell(&"clicked", Vector3(-1, 1, -1), {"part": null})
	assert_int(moments.chain).is_equal(1)


func test_a_far_throw_into_the_chute_gets_a_call_a_bonus_and_a_beat_of_slow_motion() -> void:
	var p := throw_present_from(2.0)
	p.discard()
	var before := main.aura.total
	main.events.tell(&"accepted", main.room.chute_mouth, {"book": false})
	assert_int(int(moments.counts.get("far_shot", 0)) + int(moments.counts.get("far_shot_xl", 0))).is_equal(1)
	assert_int(main.aura.total).is_greater(before)
	assert_float(Engine.time_scale).is_less(1.0)
	await get_tree().create_timer(0.8, true, false, true).timeout
	assert_float(Engine.time_scale).override_failure_message("slow motion was not given back").is_equal(1.0)


func test_a_close_throw_is_no_far_shot() -> void:
	var p := throw_present_from(5.0)
	p.discard()
	main.events.tell(&"accepted", main.room.chute_mouth, {"book": false})
	assert_int(int(moments.counts.get("far_shot", 0))).is_equal(0)
	assert_float(Engine.time_scale).is_equal(1.0)


func test_two_presents_within_twenty_seconds_are_a_double_and_the_last_of_the_quota_is_celebrated_after_its_call() -> void:
	main.shift.quota = 2
	main.shift.stats.accepted = 0
	main.events.tell(&"accepted", main.room.chute_mouth, {"book": false})
	main.shift.stats.accepted = 1
	main.shift.elapsed += 8.0
	main.events.tell(&"accepted", main.room.chute_mouth, {"book": false})
	assert_int(int(moments.counts.get("double", 0))).is_equal(1)
	assert_int(int(moments.counts.get("quota_met", 0))).override_failure_message("the celebration should wait for the double's call").is_equal(0)
	await get_tree().create_timer(2.0, true, false, true).timeout
	assert_int(int(moments.counts.get("quota_met", 0))).is_equal(1)
	main.events.tell(&"accepted", main.room.chute_mouth, {"book": false})
	assert_int(int(moments.counts.get("quota_met", 0))).override_failure_message("the same quota was celebrated twice").is_equal(1)


func test_a_present_that_lands_beside_the_chute_is_a_near_miss() -> void:
	var p := throw_present_from(4.0)
	p.global_position = main.room.chute_mouth + Vector3(-1.2, -1.0, 0.0)
	p.linear_velocity = Vector3.ZERO
	main.events.tell(&"landed", p.global_position, {"part": p, "speed": 3.0, "mass": 1.0, "other": null})
	assert_int(int(moments.counts.get("near_miss", 0))).is_equal(1)


func test_a_perfect_toy_gets_its_flourish() -> void:
	main.events.tell(&"accepted", main.room.chute_mouth, {"book": true})
	assert_int(int(moments.counts.get("perfect", 0))).is_equal(1)
