class_name PaceRun
extends RefCounted
## Runs one whole shift with a robot and returns what happened. Used by report.gd, play.gd and the tests.


static func shift(tree: SceneTree, day: int, level: String, seed_value: int, opts := {}) -> Dictionary:
	var main: Main = load("res://main.tscn").instantiate()
	var save := "user://pace_robot_%s_%d.json" % [level, day]
	main.save_path = save
	tree.root.add_child(main)
	for i in 20:
		await tree.physics_frame
	main.data.tuning.pace.on = bool(opts.get("conductor", true))
	main.begin(true)
	main.rng.seed = seed_value
	seed(seed_value)                   # the global dice too, so a seed always plays the same shift
	main.career.day = day
	main.career.shipped = 0 if (level == "newcomer" and day == 0) else 1
	main.career.week = int(opts.get("week", 0))
	main.start_day()
	if opts.has("setup"):
		(opts.setup as Callable).call(main)
	var quota0: int = main.shift.quota
	var trips := []                    # what took the robot out of the building, for the report
	main.events.happened.connect(func(what: StringName, _w: Vector3, info: Dictionary) -> void:
		if what in [&"gift_wrapped", &"santa_wakes", &"consequence", &"shot", &"shot_hr"]:
			trips.append("%s %s @%ds" % [what, info.get("id", ""), int(main.shift.elapsed)]))
	var robot := PaceRobot.new()
	main.add_child(robot)
	robot.setup(main, level, seed_value)
	var start := Time.get_ticks_msec()
	await robot.play()
	var s := main.shift.stats
	var out := {
		"day": day, "level": level, "seed": seed_value, "quota": quota0, "accepted": s.accepted, "rejected": s.rejected,
		"book": s.book, "wasted": s.wasted, "falls": s.falls, "stolen": s.stolen, "dropped": s.dropped,
		"shipped_at": robot.shipped_at, "gap": robot.longest_gap(), "peak": robot.peak, "over_two": robot.over_two,
		"lost": robot.lost, "lost_by": robot.lost_by, "trips": trips, "length": main.shift.elapsed, "aura": main.aura.total, "ended": robot.ended,
		"stuck": robot.stuck, "windows": robot.popups_closed, "real_s": (Time.get_ticks_msec() - start) / 1000.0,
		"marks": robot.marks.size(), "fillers": _c(main, "fillers"), "helps": _c(main, "helps"), "denied": _c(main, "denied"),
	}
	if opts.get("verbose", false):
		print("tasks stuck: ", robot.stuck)
		print("reasons: ", "\n".join(robot.reasons))
		print("trace: ", robot.trace.slice(0, 120))
	main.queue_free()
	for ext in ["", ".achievements.json", ".records.json", ".settings.cfg", ".pace.json", ".progress.json", ".modes.json"]:
		var f: String = save if ext == "" else save.get_basename() + ext
		DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	await tree.physics_frame
	return out


static func _c(main: Main, what: String) -> int:
	for f in main.features:
		if f is Conductor:
			return int(f.get(what))
	return 0
