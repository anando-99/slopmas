extends GdUnitTestSuite
## A robot elf builds, winds, wraps and ships real toys with real physics.
## Design: toy-assembly.md, wind-up.md, wrap-and-ship.md, conveyor.md, elf-magic-handling.md

const BENCH := Vector3(-4.3, 1.02, -1.1)   ## chassis resting on the stand

var main: Main


func before_test() -> void:
	main = auto_free(load("res://main.tscn").instantiate())
	main.save_path = "user://test_no_such_save.json"
	add_child(main)
	main._place_elf()                      # the title screen stands you somewhere prettier
	main.rng.seed = 3
	main.conveyor.position.y = -30.0       # out of the way unless a test wants it
	await ticks(2)


func after_test() -> void:
	for g: StringName in [&"parts"]:
		for p: Part in get_tree().get_nodes_in_group(g):
			p.discard()
	await ticks(2)


func ticks(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


## Attach every part of a toy except those in `skip`; tilted parts go on at `tilts[n]` degrees (nth tilting part).
func build(toy_id: String, at: Vector3, tilts := [], skip := []) -> Part:
	var base := main.factory.make(main.data.toys[toy_id].base, at)
	await ticks(1)
	var nth := 0
	var left := skip.duplicate()
	for s in base.get_children().filter(func(c: Node) -> bool: return c is Marker3D):
		var id: String = s.get_meta(&"part")
		if id in left:
			left.erase(id)
			continue
		var p := main.factory.make(id, s.global_position)
		p.global_basis = s.global_basis
		if main.data.parts[id].get("tilts", false):
			var lean: float = tilts[nth] if nth < tilts.size() else 0.0
			nth += 1
			p.global_basis = Basis(Vector3.UP if toy_id == "train" else Vector3.FORWARD, deg_to_rad(lean)) * p.global_basis
		main.assembly.touch(p)
		main.assembly._try_socket(s)
	await ticks(20)
	return base


func run_once(toy: Part) -> Vector3:
	var from := toy.global_position
	main.wind_up.wind(toy)
	await ticks(60 * 8)
	return toy.global_position - from


func aim(at: Vector3) -> void:
	main.elf.camera.look_at(at)


func test_straight_train_drives_straight_and_stays_on_the_bench() -> void:
	var t := await build("train", BENCH)
	assert_int(t.wheels.size()).is_equal(4)
	var d := await run_once(t)
	assert_float(d.x).is_between(3.5, 7.8)
	assert_float(rad_to_deg(Vector2(d.x, d.z).angle())).is_between(-5.0, 5.0)
	assert_float(t.global_basis.y.y).is_greater(0.9)
	assert_float(t.global_position.y).is_greater(0.8)


func test_one_crooked_wheel_makes_the_train_veer() -> void:
	var t := await build("train", BENCH, [25.0])
	assert_float(t.worst_tilt).is_between(24.0, 26.0)
	var d := await run_once(t)
	assert_float(absf(rad_to_deg(Vector2(d.x, d.z).angle()))).is_greater(10.0)


func test_same_train_from_the_same_spot_goes_the_same_distance() -> void:
	var runs: Array[float] = []
	var t := await build("train", BENCH, [14.0])
	var start := t.global_transform
	var offsets := t.wheels.map(func(w: Part) -> Transform3D: return start.affine_inverse() * w.global_transform)
	for i in 3:
		t.global_transform = start
		for k in t.wheels.size():
			t.wheels[k].global_transform = start * (offsets[k] as Transform3D)
		for b: Part in [t] + t.wheels:
			b.linear_velocity = Vector3.ZERO
			b.angular_velocity = Vector3.ZERO
		await ticks(20)
		runs.append((await run_once(t)).length())
	assert_float(runs.max() - runs.min()).override_failure_message("distances: %s" % [runs]).is_less(runs.max() * 0.15)


func test_train_without_wheels_fizzles() -> void:
	var t := await build("train", BENCH, [], ["wheel", "wheel", "wheel", "wheel"])
	main.wind_up.wind(t)
	await ticks(60)
	assert_bool(t.is_running()).is_false()


func test_jack_with_straight_head_jumps_up() -> void:
	var j := await build("jack", Vector3(-1.0, 1.1, -1.1))
	main.wind_up.wind(j)
	await ticks(60 * 3 + 15)
	assert_bool(j.is_running()).is_true()
	var y := j.global_position.y
	var top := y
	var from := j.global_position
	for i in 50:
		await ticks(1)
		top = maxf(top, j.global_position.y)
	assert_float(top - y).is_greater(0.4)
	assert_float(Vector2(j.global_position.x - from.x, j.global_position.z - from.z).length()).is_less(0.3)


func test_jack_with_crooked_head_jumps_sideways() -> void:
	var j := await build("jack", Vector3(-1.0, 1.1, -1.1), [25.0])
	var from := j.global_position
	main.wind_up.wind(j)
	await ticks(60 * 3 + 70)
	assert_float(absf(j.global_position.x - from.x)).is_greater(0.3)


func test_jack_without_lid_pops_at_once() -> void:
	var j := await build("jack", Vector3(-1.0, 1.1, -1.1), [], ["lid"])
	var y := j.global_position.y
	main.wind_up.wind(j)
	await ticks(50)
	assert_float(j.global_position.y).is_greater(y + 0.2)


func test_held_wheel_does_not_spin() -> void:
	var w := main.factory.make("wheel", main.elf.camera.global_position - main.elf.camera.global_basis.z * 1.2)
	main.magic.lift(w)
	await ticks(90)
	assert_object(main.magic.held).is_same(w)
	assert_float(w.angular_velocity.length()).is_less(2.0)


func test_highlight_and_click_lift_what_you_look_at_even_on_a_near_miss() -> void:
	var w := main.factory.make("duck", Vector3(-3.4, 0.2, 0.9))
	await ticks(40)
	main.elf.camera.look_at(w.global_position + Vector3(0, 0.25, 0))
	await ticks(3)
	assert_object(main.magic.target).is_same(w)
	main.magic.use()
	assert_object(main.magic.held).is_same(w)


func test_waiting_gives_a_straight_wheel_and_rushing_a_crooked_one() -> void:
	for c: Array in [[0.45, 0.0, 8.0], [0.0, 8.0, 31.0]]:
		var base := main.factory.make("chassis", BENCH)
		await ticks(20)
		var sock: Marker3D = null
		for s in base.get_children():
			if s is Marker3D and s.get_meta(&"part") == "wheel" and (sock == null or s.global_position.z > sock.global_position.z):
				sock = s
		var goal := sock.global_position
		main.elf.global_position = Vector3(goal.x, 0.05, 0.6)
		var w := main.factory.make("wheel", goal + Vector3(0, 0.25, 0.75))
		main.elf.camera.look_at(goal + Vector3(0, c[0] * 0.3, c[0]))
		main.magic.lift(w)
		main.magic._dist = main.elf.camera.global_position.distance_to(goal + Vector3(0, c[0] * 0.3, c[0]))
		await ticks(80)
		for i in 30:                       # turn the head like a person, over half a second
			var look: Vector3 = goal + Vector3(0, c[0] * 0.3, c[0]) * (1.0 - (i + 1) / 30.0)
			main.elf.camera.look_at(look)
			main.magic._dist = main.elf.camera.global_position.distance_to(look)
			await ticks(1)
		await ticks(60)
		assert_object(w.hinged_to).override_failure_message("the wheel never clicked on").is_same(base)
		assert_float(base.worst_tilt).is_between(c[1], c[2])
		base.discard()
		await ticks(2)


func test_gluing_a_duck_on_marks_the_toy_as_bodged() -> void:
	var t := await build("train", BENCH)
	var duck := main.factory.make("duck", BENCH + Vector3(0, 0.9, 0))
	main.assembly.glue_together(duck, t)
	await ticks(2)
	assert_int(t.facts().glued).is_equal(1)
	assert_int(t.facts().ducks).is_equal(1)


func test_wrapped_stamped_train_is_shipped_by_the_book() -> void:
	main.shift.clock_in()
	var t := await build("train", Room.TABLE + Vector3(0, 0.25, 0))
	main.wrapping.pull_sheet()
	assert_object(main.wrapping.toy).is_same(t)
	await ticks(150)
	assert_object(main.wrapping.stamp()).is_null()          # no tape yet
	main.wrapping.grab(10)
	for i in 60:
		main.wrapping.pull_to(t.global_position + Vector3(0, 0.1, -0.5), 1.0 / 60.0)
		await ticks(1)
	assert_bool(main.wrapping.tape()).is_true()
	var p := main.wrapping.stamp()
	assert_object(p).is_not_null()
	assert_float(p.facts().wrapped).is_greater(60.0)
	p.linear_velocity = Vector3(3, 2, 0)
	await ticks(60)
	p.global_position = Room.CHUTE + Vector3(0.45, 0.1, 0)   # down the chute
	await ticks(5)
	assert_int(main.shift.stats.accepted).is_equal(1)
	assert_int(main.shift.stats.rejected).is_equal(0)


func test_toy_wound_under_paper_is_still_alive_inside() -> void:
	var t := await build("train", Room.TABLE + Vector3(0, 0.25, 0))
	main.wrapping.pull_sheet()
	main.wind_up.wind(t)
	await ticks(60 * 6)
	assert_bool(t.is_running()).is_true()
	main.wrapping.grab(10)
	main.wrapping.held_pos = t.global_position + Vector3(0, 0.1, -0.45)
	main.wrapping.tape()
	var p := main.wrapping.stamp()
	await ticks(60 * 6)
	assert_int(p.facts().running).is_equal(1)


func test_loose_duck_down_the_chute_is_rejected_once() -> void:
	main.shift.clock_in()
	main.factory.make("duck", Room.CHUTE + Vector3(0.45, 0.1, 0))
	await ticks(20)
	assert_int(main.shift.stats.rejected).is_equal(1)


func test_belt_bag_holds_exactly_one_whole_toy_plus_junk() -> void:
	main.conveyor.day = 4
	for i in 60:
		var bag := main.conveyor.fill_bag()
		var toy := main.data.toy_of_base(bag.back())
		var need := main.data.recipe(toy)
		for part: String in need:
			assert_int(bag.count(part)).is_equal(need[part])


func test_unattended_belt_feeds_the_grinder_and_stays_under_the_cap() -> void:
	main.conveyor.position.y = 0.0
	main.shift.clock_in()
	main.shift.elapsed = 150.0             # fast belt
	await ticks(60 * 60)
	assert_int(main.shift.stats.wasted).is_greater(5)
	assert_int(main.conveyor.loose_parts()).is_less(int(main.data.tuning.conveyor.cap))
