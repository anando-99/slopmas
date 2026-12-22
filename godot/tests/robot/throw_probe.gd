extends SceneTree
## How far can a robot hand throw a present into the chute? One line per distance.
func _initialize() -> void:
	run()
func run() -> void:
	await process_frame
	var main: Main = load("res://main.tscn").instantiate()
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
	robot.setup(main, "good", 1)
	var got := [0]
	main.events.happened.connect(func(w, _a, _b): if w == &"accepted" or w == &"rejected": got[0] += 1)
	for x in [4.7, 3.5, 3.0, 2.5, 2.0, 1.5, 1.0]:
		for trial in 2:
			var before: int = got[0]
			for p in robot.parts(): p.discard()
			var base := main.factory.make("box", Vector3(x, 1.2, 0.2))
			base.sealed_facts = {"toy": "jack", "missing": {}, "glued": 0, "worst_tilt": 0, "wheels": 0, "ducks": 0, "chimneys": 0, "fish": 0, "pipes": 0, "bananas": 0, "sloppiness": 0, "tapes": 1, "wrapped": 90.0, "part": "box", "upside_down": 0, "running": 0}
			main.elf.global_position = Vector3(x, 0.05, 0.2)
			main.elf.rotation.y = -PI / 2.0
			for i in 20: await physics_frame
			main.magic.lift(base)
			for i in 30: await physics_frame
			await robot.throw_at(main.room.chute_mouth + Vector3(0.3, 0.05, 0.0))
			if false: print("  v after ", base.linear_velocity, " pos ", base.global_position, " cam ", main.elf.camera.global_position, " pitch ", main.elf.camera.get_parent().rotation.x, " mass ", base.mass, " damp ", base.linear_damp)
			for i in 90: await physics_frame
			print("from x=%.1f (%.1f m): %s" % [x, 6.15 - x, "IN" if got[0] > before else "missed, landed %s" % (base.global_position if is_instance_valid(base) else "gone")])
	for ext in [".json", ".achievements.json", ".records.json", ".settings.cfg", ".pace.json", ".progress.json", ".modes.json"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://probe" + ext))
	quit()
