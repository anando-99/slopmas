extends GdUnitTestSuite
## Every feature at full blast on Christmas Eve. gdUnit fails the test on any script error.
## Afterwards the player, the room and the physics must be exactly as before.

const SAVE := "user://test_together.json"
var main: Main


func before_test() -> void:
	main = auto_free(load("res://main.tscn").instantiate())
	main.save_path = SAVE
	add_child(main)
	await ticks(30)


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


func feature(kind: String) -> Node:
	return main.features.filter(func(f: Node) -> bool: return (f.get_script() as Script).get_global_name() == kind)[0]


func begin(day: int) -> void:
	main.begin(true)
	main.career.day = day
	main.career.shipped = 1         # an old hand: no calm first morning
	main.start_day()
	main.room.punch_clock.used.emit()


func check_normal() -> void:
	var e := main.elf
	assert_bool(e.frozen or e.flipped or e.icy or main.away).is_false()
	assert_float(e.pace).is_equal_approx(1.0, 0.001)
	assert_float(e.pull).is_equal_approx(1.0, 0.001)
	assert_float(e.size).is_equal_approx(1.0, 0.001)
	assert_float(e.get_gravity().length()).is_greater(9.0)
	assert_int(main.room._shutter.collision_layer).is_equal(0)
	assert_bool(main.hud.popup.visible).is_false()
	assert_float(e.global_position.length()).is_less(12.0)
	assert_object(get_viewport().get_camera_3d()).is_same(e.camera)


@warning_ignore("unused_parameter")
func test_everything_at_once_for_three_shifts(timeout := 600000) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 21
	var villains: Node = feature("Villains")
	var punish: Node = feature("Punish")
	var moon: Node = feature("MoonTrip")
	for round_no in 3:
		begin(4)
		var t := 0
		while main.shift.state == Shift.State.WORKING and t < 60 * 100:
			await ticks(1)
			t += 1
			if t % 45 == 0:
				var parts := get_tree().get_nodes_in_group(&"parts")
				var p: Part = parts[dice.randi_range(0, parts.size() - 1)] if not parts.is_empty() else null
				match dice.randi_range(0, 11):
					0: villains.summon(["krampus", "humbug", "cat", "mari"][dice.randi_range(0, 3)], false)
					1: punish.spin()
					2: main.chaos.trigger(main.data.tuning.chaos.events[dice.randi_range(0, main.data.tuning.chaos.events.size() - 1)])
					3: main.press_button()
					4: main.hud.popup.press()
					5:
						if t > 1500:
							moon.go("wheel")
					6, 7:
						if p != null and p.toy != "":
							main.wind_up.wind(p)
					8:
						main.magic.use()
					9:
						main.magic.throw_held()
					10:
						main.elf.slip()
					11:
						main.kevin.hurry()
		if round_no == 1:
			main.to_title()
		else:
			main.shift.elapsed = 99999.0
		await ticks(20)
		check_normal()
		if main.shift.state == Shift.State.REVIEW:
			main.to_title()
		await ticks(5)


func test_nothing_in_the_workshop_can_touch_you_on_the_moon() -> void:
	begin(4)
	var seen: Array[StringName] = []
	main.events.happened.connect(func(what: StringName, _a: Vector3, _b: Dictionary) -> void: seen.append(what))
	var k: Node = feature("Villains").summon("krampus", false)
	feature("Punish").inflict("tiny")
	await ticks(5)
	assert_bool(feature("MoonTrip").go("wheel")).is_true()
	assert_bool(main.away).is_true()
	assert_float(main.elf.size).is_equal_approx(1.0, 0.001)      # nobody travels with a punishment on
	for i in 900:
		await ticks(1)
		if is_instance_valid(k):       # put him right under you
			k.global_position.x = main.elf.global_position.x
			k.global_position.z = main.elf.global_position.z
	assert_bool(seen.has(&"krampus_won")).is_false()
	assert_bool(seen.has(&"bitten")).is_false()
	main.to_title()
	await ticks(5)
	check_normal()
