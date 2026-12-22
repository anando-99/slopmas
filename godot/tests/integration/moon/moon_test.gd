extends GdUnitTestSuite
## Stand still, become a present, go to the Moon, come back, and leave everything as it was.
## Design: design/gdd/moon-trip.md

const SAVE := "user://test_moon.json"
var main: Main
var trip: MoonTrip
var news: Array[StringName] = []


func before_test() -> void:
	main = auto_free(load("res://main.tscn").instantiate())
	main.save_path = SAVE
	add_child(main)
	main.rng.seed = 3
	main.conveyor.position.y = -30.0
	var m: Dictionary = main.data.tuning.moon
	m.wrap_time = 0.8
	m.carry_time = 0.8
	m.count_time = 0.6
	m.flight_time = 3.0
	m.landing_time = 0.4
	m.depart_wrap = 0.6
	m.ride_time = 0.4
	m.home_time = 0.8
	m.unwrap_time = 0.3
	main.events.happened.connect(func(what: StringName, _a: Vector3, _b: Dictionary) -> void: news.append(what))
	news.clear()
	trip = main.features[0]
	await ticks(2)


func after_test() -> void:
	trip.stop()
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	await ticks(2)


func ticks(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func until(phase: StringName, frames := 900) -> bool:
	for i in frames:
		if trip.phase == phase:
			return true
		await ticks(1)
	return false


func until_done(frames := 2400) -> void:
	for i in frames:
		if not trip.active:
			return
		await ticks(1)


func working() -> void:
	main.playing = true
	main.shift.clock_in()
	await ticks(30)


func assert_restored(at: Vector3) -> void:
	assert_bool(trip.active).is_false()
	assert_float(main.elf.pull).is_equal(1.0)
	assert_float(main.elf.pace).is_equal(1.0)
	assert_bool(main.elf.frozen).is_false()
	assert_bool(main.elf.camera.current).is_true()
	assert_object(main.elf.camera.environment).is_null()
	assert_int(main.magic.process_mode).is_equal(Node.PROCESS_MODE_INHERIT)
	assert_float(main.hud.popup.modulate.a).is_equal(1.0)
	if at != Vector3.ZERO:
		assert_float(main.elf.global_position.distance_to(at)).is_less(0.2)


func test_the_whole_trip_and_back() -> void:
	await working()
	var parts_before := get_tree().get_nodes_in_group(&"parts").duplicate()
	assert_bool(trip.go("test")).is_true()
	assert_bool(trip.go("again")).is_false()
	assert_bool(await until(&"carry")).is_true()
	assert_bool(await until(&"flight")).is_true()
	assert_bool(await until(&"moon")).is_true()
	assert_float(main.elf.pull).is_less(0.5)
	assert_float(main.elf.global_position.y).is_greater(500.0)
	trip._depart(true)
	await until_done()
	assert_restored(Vector3.ZERO)
	assert_float(main.elf.global_position.y).is_less(3.0)
	for e: StringName in [&"gift_wrapped", &"moon_launch", &"moon_landing", &"moon_return"]:
		assert_bool(news.has(e)).override_failure_message(str(e)).is_true()
	for p: Part in parts_before:
		assert_bool(is_instance_valid(p) and not p.is_queued_for_deletion() or p.global_position.y < -20.0).is_true()
	assert_int(main.aura.total).is_less(0)


func test_leaving_to_the_title_in_every_phase_puts_you_back() -> void:
	await working()
	var home := main.elf.global_position
	for phase: StringName in [&"wrap", &"carry", &"flight", &"moon"]:
		assert_bool(trip.go("test")).is_true()
		assert_bool(await until(phase)).override_failure_message(str(phase)).is_true()
		await ticks(4)
		main.to_title()
		trip.stop()
		await ticks(2)
		assert_restored(Vector3.ZERO)
		assert_float(main.elf.global_position.distance_to(Vector3(-2.2, 0.05, 2.7))).is_less(0.5)
		main.elf.global_position = home
		await working()


func test_the_shift_ending_mid_trip_undoes_it() -> void:
	await working()
	assert_bool(trip.go("test")).is_true()
	assert_bool(await until(&"flight")).is_true()
	main.shift.elapsed = 9999.0
	await ticks(4)
	assert_bool(trip.active).is_false()
	assert_bool(main.elf.camera.current).is_true()
	assert_float(main.elf.pull).is_equal(1.0)
	trip.stop()


func test_it_will_not_start_in_the_last_seconds() -> void:
	await working()
	main.shift.elapsed = 9999.0
	await ticks(2)
	assert_bool(trip.go("test")).is_false()
	main.shift.abandon()
	main.shift.clock_in()
	main.shift.elapsed = main.shift.time_left() + main.shift.elapsed - 5.0
	assert_bool(trip.go("test")).is_false()


func test_a_minute_of_standing_warns_twice_and_then_boxes_you() -> void:
	await working()
	main.idle = 36.0
	await ticks(3)
	assert_int(trip._warned).is_equal(1)
	main.idle = 51.0
	await ticks(3)
	assert_int(trip._warned).is_equal(2)
	main.idle = 61.0
	await ticks(3)
	assert_bool(trip.active).is_true()
	assert_bool(news.has(&"gift_wrapped")).is_true()
	trip.stop()


func test_moving_clears_the_warnings() -> void:
	await working()
	main.idle = 40.0
	await ticks(3)
	assert_int(trip._warned).is_equal(1)
	main.idle = 0.0
	await ticks(3)
	assert_int(trip._warned).is_equal(0)
	assert_bool(trip.active).is_false()


func test_the_machine_says_67_and_then_gives_you_a_stamp() -> void:
	await working()
	trip.go("test")
	assert_bool(await until(&"moon")).is_true()
	var stage: MoonStage = trip._stage
	main.elf.global_position = stage._machine.global_position + Vector3(0, 0.1, 1.0)
	await ticks(10)
	assert_int(stage.ticket).is_equal(68)
	assert_str(stage._display.text).is_equal("67")
	for i in 400:
		if stage.stamps > 0:
			break
		await ticks(1)
	assert_int(stage.stamps).is_equal(1)


func test_every_text_key_exists() -> void:
	for k: String in ["MOON_TAG_1", "MOON_FINE", "MOON_REPORT", "MOON_LABEL_1", "MOON_GOOSE_1", "MOON_NPC_CLERK_1", "MOON_G_WARN2_1"]:
		assert_str(tr(k)).is_not_equal(k)
