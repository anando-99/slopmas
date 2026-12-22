extends SceneTree
## One robot shift, log to the console. godot --headless --fixed-fps 60 --path godot -s tests/robot/play.gd -- day=0 skill=average seed=1
var args := {"day": "0", "skill": "average", "seed": "1"}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=")
		if kv.size() == 2:
			args[kv[0]] = kv[1]
	run()


func run() -> void:
	await process_frame
	var r: Dictionary = await PaceRun.shift(self, int(args.day), String(args.skill), int(args.seed), {"verbose": true})
	print(JSON.stringify(r, "  "))
	quit()
