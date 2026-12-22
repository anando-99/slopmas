extends GdUnitTestSuite
## HR gives up: the big Santa sequence runs to the notice, leaves the room as it was whenever it stops, and the debris never gets out of hand.
## Design: design/gdd/big-santa.md

const SAVE := "user://test_santa.json"
var main: Main
var santa: BigSanta
var news: Array[StringName] = []


func before_test() -> void:
	main = auto_free(load("res://main.tscn").instantiate())
	main.save_path = SAVE
	add_child(main)
	main.rng.seed = 5
	main.conveyor.position.y = -30.0
	main.data.tuning.santa.speed = 10.0
	santa = main.features.filter(func(f: Node) -> bool: return f is BigSanta)[0]
	main.events.happened.connect(func(what: StringName, _a: Vector3, _b: Dictionary) -> void: news.append(what))
	news.clear()
	await ticks(2)


func after_test() -> void:
	santa.stop()
	for f: String in [SAVE, main.save_path.get_basename() + ".santa.json", main.save_path.get_basename() + ".achievements.json"]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	Input.action_release(&"use")
	await ticks(2)


func ticks(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func until(phase: StringName, frames := 1800) -> bool:
	for i in frames:
		if santa.phase == phase:
			return true
		await ticks(1)
	return false


func working() -> void:
	main.career.shipped = 1
	main.playing = true
	main.hud.visible = true
	main.shift.clock_in()
	await ticks(30)


## Everything the sequence bends, as it was.
func assert_room_as_it_was() -> void:
	var e: Elf = main.elf
	assert_bool(santa.active).is_false()
	assert_bool(main.away).is_false()
	assert_bool(e.frozen).is_false()
	assert_float(e.pull).is_equal(1.0)
	assert_float(e.pace).is_equal(1.0)
	assert_bool(e.camera.current).is_true()
	assert_object(e.camera.environment).is_null()
	assert_int(main.magic.process_mode).is_equal(Node.PROCESS_MODE_INHERIT)
	assert_int(main.wind_up.process_mode).is_equal(Node.PROCESS_MODE_INHERIT)
	assert_int(main.kevin.process_mode).is_equal(Node.PROCESS_MODE_INHERIT)
	assert_bool(main.is_physics_processing()).is_true()
	var env: Environment = main.room.get_children().filter(func(c: Node) -> bool: return c is WorldEnvironment)[0].environment
	assert_int(env.background_mode).is_equal(Environment.BG_COLOR)
	assert_object(env.sky).is_null()
	assert_bool(main.room._sun.visible).is_true()
	assert_float(main.sound._mouth.volume_db).is_equal(0.0)
	assert_bool(santa._audio._loops.is_empty()).is_true()
	assert_float(main.kevin._body.scale.y).is_equal(1.0)
	assert_object(main.room._santa.get_parent()).is_same(main.room)


## The real wall and ceiling are back, solid, with nothing loose and nothing of his left over.
func assert_building_whole() -> void:
	var walls := main.room.get_children().filter(func(c: Node) -> bool: return c is StaticBody3D and (c as Node3D).position.distance_to(SantaWreck.WALL_AT) < 0.01)
	assert_int(walls.size()).is_equal(1)
	assert_bool((walls[0] as Node3D).visible).is_true()
	assert_int((walls[0] as StaticBody3D).collision_layer).is_equal(Part.WORLD)
	var ceilings := main.room.get_children().filter(func(c: Node) -> bool: return c is StaticBody3D and (c as Node3D).position.distance_to(SantaWreck.CEILING_AT) < 0.01)
	assert_bool((ceilings[0] as Node3D).visible).is_true()
	assert_int(santa.get_children().filter(func(c: Node) -> bool: return c is SantaWreck or c is SantaRig or c is SantaWorld or c is SantaDungeon or c is Camera3D).size()).is_equal(0)
	assert_int(get_tree().get_nodes_in_group(&"santa_debris").size()).is_equal(0)


func test_it_runs_to_the_notice_and_restart_starts_a_new_career() -> void:
	await working()
	main.career.shipped = 12
	main.aura.total = 4000
	assert_bool(santa.go("shooting")).is_true()
	assert_bool(santa.go("shooting")).is_false()
	assert_bool(santa.active).is_true()
	assert_bool(main.away).is_true()
	for p: StringName in [&"wake", &"smash", &"grab", &"carry", &"cell", &"feed", &"over"]:
		assert_bool(await until(p)).override_failure_message("never reached " + str(p)).is_true()
	await ticks(3)
	assert_str(main.menu.screen).is_equal("santa_over")
	for e: StringName in [&"santa_wakes", &"santa_breaks_in", &"santa_grabs", &"santa_dungeon", &"santa_feeds", &"game_over"]:
		assert_bool(news.has(e)).override_failure_message(str(e)).is_true()
	assert_int(santa.charcoal).is_equal(5)
	assert_bool(santa.seen).is_true()
	santa.restart()
	await ticks(4)
	assert_str(main.menu.screen).is_equal("title")
	assert_bool(main.playing).is_false()
	assert_int(main.career.shipped).is_equal(0)
	assert_int(main.aura.total).is_equal(0)
	assert_room_as_it_was()
	assert_building_whole()
	santa.stop()
	await ticks(2)


func test_it_will_not_start_on_the_title_or_on_the_moon() -> void:
	assert_bool(santa.go("shooting")).is_false()
	await working()
	main.away = true
	assert_bool(santa.go("shooting")).is_false()
	main.away = false
	assert_bool(santa.go("shot_hr")).is_true()
	assert_str(santa.reason).is_equal("shot_hr")


func test_leaving_to_the_title_in_every_phase_leaves_nothing_behind() -> void:
	for p: StringName in [&"wake", &"smash", &"grab", &"carry", &"cell", &"feed", &"over"]:
		await working()
		main.data.tuning.santa.speed = 10.0
		assert_bool(santa.go("shooting")).is_true()
		assert_bool(await until(p)).override_failure_message(str(p)).is_true()
		await ticks(6)
		main.to_title()
		await ticks(3)
		assert_room_as_it_was()
		assert_building_whole()
		assert_str(main.sound.track()).is_equal("title")
		assert_bool(main.hud.visible).is_false()
		assert_str(santa.phase).is_equal("")
		assert_int(main.career.day).is_greater_equal(0)


func test_stop_mid_sequence_gives_the_shift_screen_back() -> void:
	await working()
	assert_bool(santa.go("shooting")).is_true()
	assert_bool(await until(&"smash")).is_true()
	await ticks(40)
	santa.stop()
	await ticks(3)
	assert_room_as_it_was()
	assert_building_whole()
	assert_bool(main.hud.visible).is_true()


func test_the_debris_is_capped_and_goes_away() -> void:
	await working()
	main.data.tuning.santa.debris.life = 1.0
	assert_bool(santa.go("shooting")).is_true()
	assert_bool(await until(&"smash")).is_true()
	var peak := 0
	var cap := int(main.data.tuning.santa.debris.cap)
	for i in 300:
		await ticks(1)
		peak = maxi(peak, santa._wreck.piece_count() if santa._wreck != null else 0)
		assert_int(santa._wreck.piece_count()).is_less_equal(cap)
		assert_int(int(Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS))).is_less_equal(cap + 60)
	assert_int(peak).is_greater(20)
	await ticks(500)
	assert_int(santa._wreck.piece_count()).is_less(peak / 2)
	santa.stop()


func test_holding_use_skips_it_but_only_the_second_time() -> void:
	await working()
	main.data.tuning.santa.speed = 1.0
	assert_bool(santa.seen).is_false()
	assert_bool(santa.go("shooting")).is_true()
	Input.action_press(&"use")
	await ticks(150)
	assert_str(santa.phase).is_not_equal("over")
	Input.action_release(&"use")
	santa.skip()
	await ticks(3)
	assert_str(santa.phase).is_equal("over")
	assert_bool(santa.seen).is_true()
	assert_bool(FileAccess.file_exists(main.save_path.get_basename() + ".santa.json")).is_true()
	santa.stop()
	await ticks(2)
	santa.seen = true
	await working()
	assert_bool(santa.go("shooting")).is_true()
	Input.action_press(&"use")
	await ticks(130)
	Input.action_release(&"use")
	assert_str(santa.phase).is_equal("over")
	santa.stop()


func test_reduced_motion_shakes_nothing() -> void:
	main.data.tuning.fx.reduced_motion = true
	await working()
	assert_bool(santa.go("shooting")).is_true()
	for i in 500:
		await ticks(1)
		if santa._cam != null:
			assert_float(santa._cam.h_offset).is_equal(0.0)
			assert_float(santa._cam.v_offset).is_equal(0.0)
	santa.stop()
	main.data.tuning.fx.reduced_motion = false


func test_every_text_key_exists() -> void:
	for k: String in ["SANTA_G_WHISPER_1", "SANTA_CHAT_WAKE_1", "SANTA_CHAT_BREAK_1", "SANTA_BREAK_SHOOTING_1", "SANTA_BREAK_SHOT_HR_1", "SANTA_GRAB_SHOOTING_1", "SANTA_GRAB_SHOT_HR_1",
			"SANTA_CARRY_1", "SANTA_THROW_1", "SANTA_SLAM_1", "SANTA_FEED_5", "SANTA_OVER_TITLE", "SANTA_OVER_REASON_SHOOTING", "SANTA_OVER_REASON_SHOT_HR", "SANTA_OVER_RESTART",
			"SANTA_OVER_NOTE_SHOOTING", "SANTA_OVER_NOTE2_SHOT_HR", "SANTA_SIGN_WING", "SANTA_CAP_STEP_3"]:
		assert_str(tr(k)).override_failure_message(k).is_not_equal(k)


func test_the_cell_door_is_in_the_doorway_once_it_has_slammed() -> void:
	var d: SantaDungeon = auto_free(SantaDungeon.new())
	add_child(d)
	d.build()
	var bars := func() -> Array: return d.door.get_children().filter(func(c: Node) -> bool: return c is MeshInstance3D)
	for m: MeshInstance3D in bars.call():
		assert_float(m.global_position.y).is_greater(SantaDungeon.LOW)      # up and out of the way while you are thrown in
	d.slam(1.0)
	for m: MeshInstance3D in bars.call():
		assert_float(m.global_position.y).is_between(0.0, SantaDungeon.LOW)


func test_the_spoon_is_in_his_hand_and_the_bowl_reaches_your_mouth() -> void:
	await working()
	assert_bool(santa.go("shooting")).is_true()
	assert_bool(await until(&"feed")).is_true()
	var hand := santa._rig.joint("hand_r")
	assert_object(santa._spoon.get_parent()).is_same(hand)
	for key: Array in BigSanta.SPOONFUL:
		santa._spoonful(float(key[0]))
		santa._rig.pose_now()
		var bowl := santa._spoon.to_global(Vector3(0, 0, BigSanta.SPOON))
		assert_float(bowl.distance_to(BigSanta.CELL_AT + (key[1] as Vector3))).override_failure_message("cannot reach %s" % [key]).is_less(0.03)
		# the hand is still on the end of his arm
		assert_float((santa._rig.joint("forearm_r").global_transform * (santa._rig._rest["hand_r"] as Transform3D).origin).distance_to(hand.global_position)).is_less(0.03)
