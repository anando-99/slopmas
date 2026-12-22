extends GdUnitTestSuite
## Guns on the belt: they shoot, HR warns, and enough shooting or one shot at HR wakes HIM. Design: design/gdd/guns.md

const SAVE := "user://test_guns.json"
var main: Main
var guns: Guns
var news: Array[StringName] = []


func before_test() -> void:
	main = auto_free(load("res://main.tscn").instantiate())
	main.save_path = SAVE
	add_child(main)
	guns = main.features.filter(func(f: Node) -> bool: return f is Guns)[0]
	main.events.happened.connect(func(what: StringName, _a: Vector3, _b: Dictionary) -> void: news.append(what))
	main.career.shipped = 1
	main.room.punch_clock.used.emit()
	news.clear()
	await ticks(5)


func after_test() -> void:
	for p: Part in get_tree().get_nodes_in_group(&"parts"):
		p.discard()
	for f: String in [SAVE, SAVE.get_basename() + ".achievements.json", SAVE.get_basename() + ".records.json", SAVE.get_basename() + ".progress.json", SAVE.get_basename() + ".modes.json"]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	await ticks(2)


func ticks(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func hold(id: String) -> Part:
	var g := main.factory.make(id, main.elf.camera.global_position - main.elf.camera.global_basis.z)
	main.magic.lift(g)
	return g


func fire(n: int) -> void:
	for i in n:
		main.magic.use()
		guns._wait = 0.0
		await ticks(1)


func test_a_gun_shoots_instead_of_dropping_and_pushes_what_it_hits() -> void:
	main.elf.global_position = Vector3(0, 0.05, 1.5)
	main.elf.look_at(Vector3(0, main.elf.global_position.y, -3.0))
	var duck := main.factory.make("duck", Vector3(0, 1.3, -0.3))
	await ticks(30)
	var g := hold("gun")
	main.elf.camera.look_at(duck.global_position)
	var before := duck.global_position
	await fire(1)
	await ticks(10)
	assert_object(main.magic.held).is_same(g)
	assert_array(news).contains([&"shot"])
	assert_float(duck.global_position.distance_to(before)).is_greater(0.05)
	assert_array(main.magic.prompts()).is_equal(["PROMPT_SHOOT"] as Array[String])


func test_hr_warns_step_by_step_and_forgives_slowly() -> void:
	hold("gun")
	main.elf.camera.look_at(Vector3(0, 0.3, 3.0))       # at the floor, nowhere near HR
	await fire(1)
	assert_int(guns.warned).is_equal(1)
	await fire(5)
	assert_int(guns.warned).is_equal(3)
	assert_bool(news.has(&"shot_hr")).is_false()
	var n := guns.shots
	guns._forgive = 0.0
	await ticks(2)
	assert_int(guns.shots).is_equal(n - 1)


func test_shooting_hr_or_too_much_tries_to_wake_him() -> void:
	hold("gun")
	main.elf.global_position = Vector3(-1.0, 0.05, 1.0)
	main.elf.camera.look_at(main.gretchen.global_position)
	await fire(1)
	assert_bool(news.has(&"shot_hr")).is_true()
	assert_int(main.aura.total).is_less(0)


func test_shooting_hr_brings_him_and_the_game_ends_in_a_restart(timeout := 120000) -> void:
	main.playing = true
	main.career.day = 2
	hold("gun")
	main.elf.global_position = Vector3(-1.0, 0.05, 1.0)
	main.elf.camera.look_at(main.gretchen.global_position)
	await fire(1)
	var santa: Node = main.features.filter(func(f: Node) -> bool: return (f.get_script() as Script).get_global_name() == "BigSanta")[0]
	assert_bool(santa.active).is_true()
	for i in 60 * 70:
		await ticks(1)
		if news.has(&"game_over"):
			break
	assert_array(news).contains([&"santa_wakes", &"santa_breaks_in", &"santa_grabs", &"santa_dungeon", &"santa_feeds", &"game_over"])
	santa.restart()
	await ticks(5)
	assert_int(main.career.day).is_equal(0)
	assert_bool(main.away).is_false()


func test_guns_spawn_on_the_first_morning_too() -> void:
	main.career.shipped = 0
	main.first_day.start(true)
	assert_bool(main.first_day.teaching).is_true()
	main.conveyor.start(0, false)
	await ticks(2)
	var hi := int(main.data.tuning.guns.every_max)
	var first := ""
	for i in hi:
		var id := main.conveyor.next_part()
		if id in ["gun", "ak47"]:
			first = id
			break
	assert_str(first).is_equal("ak47")          # the first one of a shift is always the obvious one


func test_guns_appear_every_10_to_15_parts() -> void:
	var lo := int(main.data.tuning.guns.every_min)
	var hi := int(main.data.tuning.guns.every_max)
	# (a) fill_bag never contains guns
	main.conveyor.start(0, false)
	main.conveyor.guns_ok = true
	for i in 40:
		assert_bool(main.conveyor.fill_bag().any(func(id: String) -> bool: return id in ["gun", "ak47"])).is_false()
	# (b) across 200 draws of next_part() (seeded), hits[0] and every gap is in [every_min, every_max]
	main.rng.seed = 42
	main.conveyor.start(0, false)
	var hits: Array[int] = []
	for i in 200:
		if main.conveyor.next_part() in ["gun", "ak47"]:
			hits.append(i + 1)
	assert_int(hits.size()).is_greater(10)
	assert_int(hits[0]).is_between(lo, hi)
	for i in range(1, hits.size()):
		assert_int(hits[i] - hits[i - 1]).is_between(lo, hi)
	# (c) Coal Mine yields 0 guns
	main.conveyor.start(0, true)
	for i in 40:
		assert_bool(main.conveyor.next_part() in ["gun", "ak47"]).is_false()
	# (d) live _physics_process delivery emits 1 gun on &"delivered" within every_max drops
	var delivered_guns := [0]
	var on_delivered := func(what: StringName, _at: Vector3, info: Dictionary) -> void:
		if what == &"delivered":
			var p := info.get("part") as Part
			if p != null and p.id in ["gun", "ak47"]:
				delivered_guns[0] += 1
	main.events.happened.connect(on_delivered)
	main.rng.seed = 99
	main.conveyor.start(0, false)
	for i in hi:
		main.conveyor._next = 0.0
		main.conveyor._physics_process(0.016)
	main.events.happened.disconnect(on_delivered)
	assert_int(delivered_guns[0]).is_equal(1)
	# (e) a burst at Gretchen emits &"shot_hr" only once
	news.clear()
	hold("ak47")
	main.elf.global_position = Vector3(-1.0, 0.05, 1.0)
	main.elf.camera.look_at(main.gretchen.global_position)
	await fire(1)
	await ticks(20)
	assert_int(news.count(&"shot_hr")).is_equal(1)


func test_the_ak47_fires_a_burst_that_counts_as_one_shot() -> void:
	hold("ak47")
	main.elf.camera.look_at(Vector3(0, 0.3, 3.0))       # at the floor, nowhere near HR
	var used := guns._tracer_idx
	await fire(1)
	assert_int(guns._tracer_idx - used).is_equal(1)
	await ticks(30)
	assert_int(guns._tracer_idx - used).is_equal(int(main.data.tuning.guns.ak47_burst))
	assert_int(guns.shots).is_equal(1)
	assert_int(news.count(&"shot")).is_equal(1)
	# letting go in the middle of a burst ends it
	await fire(1)
	used = guns._tracer_idx
	main.magic.throw_held()
	await ticks(30)
	assert_int(guns._tracer_idx).is_equal(used)


func test_a_part_falls_when_what_it_lies_on_goes() -> void:
	var low := main.factory.make("chassis", Vector3(-2.0, 0.4, 2.6))
	var duck := main.factory.make("duck", Vector3(-2.0, 0.9, 2.6))
	await ticks(150)                              # long enough to fall asleep
	var y := duck.global_position.y
	low.discard()
	await ticks(60)
	assert_float(duck.global_position.y).is_less(y - 0.03)
