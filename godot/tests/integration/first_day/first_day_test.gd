extends GdUnitTestSuite
## A robot that only follows the arrow must ship a present on its first morning. If this fails, new players are lost.
## Design: design/gdd/first-day.md

const SAVE := "user://test_first_day.json"
var main: Main
var news: Array[StringName] = []


func before_test() -> void:
	main = auto_free(load("res://main.tscn").instantiate())
	main.save_path = SAVE
	add_child(main)
	main.rng.seed = 3
	news.clear()
	main.events.happened.connect(func(what: StringName, _a: Vector3, _b: Dictionary) -> void: news.append(what))
	main.begin(true)
	main.elf.robot = Vector2.ZERO
	await ticks(20)


func after_test() -> void:
	for p: Part in get_tree().get_nodes_in_group(&"parts"):
		p.discard()
	for f: String in [SAVE, SAVE.get_basename() + ".achievements.json"]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	await ticks(2)


func ticks(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func look(at: Vector3) -> void:
	var e := main.elf
	e.look_at(Vector3(at.x + 0.001, e.global_position.y, at.z))
	var d := at - e.camera.global_position
	(e.camera.get_parent() as Node3D).rotation.x = atan2(d.y, Vector2(d.x, d.z).length())


## Look there and hold things there.
func aim(at: Vector3) -> void:
	look(at)
	main.magic._dist = main.elf.camera.global_position.distance_to(at)


func walk(at: Vector3) -> void:
	for i in 600:
		if Vector2(at.x - main.elf.global_position.x, at.z - main.elf.global_position.z).length() < 0.35:
			break
		look(Vector3(at.x, 1.0, at.z))
		main.elf.robot = Vector2(0, -1)
		await ticks(1)
	main.elf.robot = Vector2.ZERO


func part(id: String) -> Part:
	return get_tree().get_nodes_in_group(&"parts").filter(func(p: Part) -> bool: return p.id == id)[0]


func test_following_the_arrow_ships_a_present_in_under_half_a_minute() -> void:
	var start := Engine.get_physics_frames()
	assert_float(main.first_day.next_target().distance_to(main.room.punch_clock.global_position)).is_less(1.0)
	await walk(Vector3(-4.6, 0, 0.6))
	look(main.room.punch_clock.global_position)
	await ticks(3)
	main.magic.use()
	assert_int(main.shift.state).is_equal(Shift.State.WORKING)
	await ticks(60)
	var train := part("chassis")
	var cab := part("cab")
	assert_dict(train.facts().missing).is_equal({"cab": 1})
	await walk(Vector3(-3.4, 0, 0.3))
	look(main.first_day.next_target() - Vector3(0, 0.25, 0))
	await ticks(5)
	main.magic.use()
	assert_object(main.magic.held).is_same(cab)
	for i in 120:
		if train.facts().missing.is_empty():
			break
		aim(main.first_day.next_target())
		await ticks(1)
	assert_dict(train.facts().missing).override_failure_message("the blue piece never clicked on").is_empty()
	assert_float(train.global_position.y).override_failure_message("the train was knocked off the bench").is_greater(0.8)
	look(train.global_position)
	await ticks(10)
	main.magic.use()
	assert_object(main.magic.held).is_same(train)
	await walk(Vector3(3.0, 0, 0.25))
	aim(Room.TABLE + Vector3(0, 0.35, 0))
	await ticks(60)
	main.magic.let_go()
	await ticks(40)
	look(main.room.roll.global_position)
	await ticks(5)
	main.magic.use()
	assert_object(main.wrapping.toy).override_failure_message("the table did not take the toy").is_same(train)
	await ticks(150)
	look(train.global_position + Vector3(0, 0, -0.6))
	await ticks(5)
	main.magic.use()
	assert_bool(main.wrapping.holding()).is_true()
	for i in 40:
		aim(train.global_position + Vector3(0, 0.1, -0.4))
		await ticks(1)
	main.magic.glue()
	assert_object(main.wrapping.stamp()).is_not_null()
	await ticks(20)
	look(train.global_position)
	await ticks(5)
	main.magic.use()
	await walk(Vector3(1.1, 0, 0.25))
	await walk(Vector3(4.7, 0, 0.1))
	look(main.room.chute_mouth + Vector3(0.4, 0.35, 0))
	await ticks(30)
	main.magic.throw_held()
	await ticks(60)
	assert_int(main.shift.stats.accepted).is_equal(1)
	assert_float((Engine.get_physics_frames() - start) / 60.0).is_less(30.0)


func test_nobody_bothers_you_until_the_first_present_is_out() -> void:
	main.room.punch_clock.used.emit()
	await ticks(60 * 60)
	assert_bool(main.kevin.working).is_false()
	assert_array(news).not_contains([&"sneaking", &"lunch", &"gravity", &"heist"])
	main.first_day.shipped()
	await ticks(60 * 5)
	assert_bool(main.kevin.working).is_true()


func test_a_loose_part_in_the_chute_comes_back_for_free_on_the_first_day_only() -> void:
	main.room.punch_clock.used.emit()
	await ticks(5)
	var duck := main.factory.make("duck", Room.CHUTE + Vector3(0.45, 0.1, 0))
	await ticks(30)
	assert_bool(is_instance_valid(duck)).is_true()
	assert_int(main.shift.stats.rejected).is_equal(0)
	main.first_day.teaching = false
	duck.global_position = Room.CHUTE + Vector3(0.45, 0.1, 0)
	await ticks(30)
	assert_int(main.shift.stats.rejected).is_equal(1)


func test_a_quick_turn_of_the_head_does_not_drop_what_you_carry() -> void:
	main.room.punch_clock.used.emit()
	main.elf.global_position = Vector3(0, 0.05, 2.2)
	var d := main.factory.make("duck", Vector3(0, 1.2, 0.4))
	look(d.global_position)
	main.magic.lift(d)
	main.magic._dist = 2.0
	await ticks(20)
	main.elf.rotate_y(PI)
	await ticks(90)
	assert_object(main.magic.held).is_same(d)


func test_help_comes_back_until_something_is_shipped_and_then_never() -> void:
	main.career.day = 1
	main.start_day()
	main.room.punch_clock.used.emit()
	await ticks(5)
	assert_bool(main.first_day.teaching).is_true()
	main.shift.elapsed = 9999.0
	await ticks(3)
	main.career.shipped = 1
	main.advance_review()
	main.advance_review()
	main.room.punch_clock.used.emit()
	await ticks(5)
	assert_bool(main.first_day.teaching).is_false()
	assert_bool(main.first_day.calm()).is_false()
