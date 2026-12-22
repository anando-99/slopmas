extends SceneTree
## Snap probe: for every toy and part, a robot hand brings the part to its socket from a few starting turns.
var main: Main
func _initialize() -> void:
	run()
func run() -> void:
	await process_frame
	main = load("res://main.tscn").instantiate()
	main.save_path = "user://probe.json"
	root.add_child(main)
	for i in 20: await physics_frame
	main.begin(true)
	main.career.shipped = 1
	main.start_day()
	main.room.punch_clock.used.emit()
	main.chaos.stop(); main.kevin.stop(); main.conveyor.stop()
	for f in main.features: f.stop()
	var robot := PaceRobot.new()
	main.add_child(robot)
	robot.setup(main, OS.get_environment("LVL") if OS.get_environment("LVL") != "" else "average", 1)
	var only: String = OS.get_environment("TOY")
	for toy: String in main.data.toys:
		if only != "" and toy != only: continue
		var fails := {}
		for trial in 3:
			for p in robot.parts(): p.discard()
			await physics_frame
			var base := main.factory.make(main.data.toys[toy].base, Vector3(-1.0, 0.97, -0.95))
			for i in 30: await physics_frame
			main.elf.global_position = Vector3(-1.0, 0.05, -0.12)
			main.elf.rotation.y = 0
			var need := main.data.recipe(toy)
			for id: String in need:
				if id == main.data.toys[toy].base: continue
				for k in int(need[id]):
					var part := main.factory.make(id, Vector3(-2.0 + trial * 0.3, 1.0, -0.3))
					part.rotation = Vector3(0, trial * 2.0, trial * 1.0)
					for i in 20: await physics_frame
					robot.alive_override = true
					var ok: bool = await robot.lift(part, 2.0)
					if ok:
						ok = await robot.snap(base, part)
					if not ok:
						if OS.get_environment("DBG") != "" and is_instance_valid(part):
							var sk := robot.socket_for(base, id)
							print(id, " dist ", part.global_position.distance_to(sk.global_position) if sk else -1, " angle ", rad_to_deg(main.assembly._angle_off(part, sk)) if sk else -1, " held ", main.magic.held, " part y ", part.global_position.y, " sock ", sk.global_position if sk else null, " cam ", main.elf.camera.global_position, " dist_set ", main.magic._dist, " base ", base.global_position)
						fails[id] = int(fails.get(id, 0)) + 1
						main.magic.let_go()
		print(toy, " fails: ", fails)
	for ext in [".json", ".achievements.json", ".records.json", ".settings.cfg", ".pace.json", ".progress.json", ".modes.json"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://probe" + ext))
	quit()
