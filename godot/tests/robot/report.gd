extends SceneTree
## The pacing report: robots play whole shifts, one table comes out. Run by hand:
##   godot --headless --fixed-fps 60 --path godot -s tests/robot/report.gd -- levels=newcomer,average,good days=0,1,2,3,4 runs=4
## Or all three levels at once: tests/robot/report.sh
var args := {"levels": "newcomer,average,good", "days": "0,1,2,3,4", "runs": "4", "week": "0", "seed": "1", "conductor": "1", "stuck": "0"}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=")
		if kv.size() == 2:
			args[kv[0]] = kv[1]
	run()


func run() -> void:
	await process_frame
	var names := ["Mon", "Tue", "Wed", "Thu", "Eve"]
	print("lvl      day  quota ship  met%  rej  1st  toy-s  gap  peak >2s  lost%  aura   stops")
	for level: String in String(args.levels).split(","):
		for d: String in String(args.days).split(","):
			var rows: Array[Dictionary] = []
			for i in int(args.runs):
				rows.append(await PaceRun.shift(self, int(d), level, int(args.seed) * 100 + i, {"week": int(args.week), "conductor": args.conductor == "1"}))
			print(summary(level, names[int(d)], rows))
			if args.stuck == "1":
				for r in rows:
					for st: Dictionary in r.stuck.slice(0, 6):
						print("      seed %d @%ds %s: %s" % [r.seed, int(st.at), st.task, st.what])
	quit()


static func summary(level: String, day: String, rows: Array[Dictionary]) -> String:
	var n := float(rows.size())
	var ship := 0.0
	var met := 0
	var rej := 0.0
	var first := 0.0
	var firsts := 0
	var interval := 0.0
	var intervals := 0
	var gap := 0.0
	var peak := 0
	var over := 0.0
	var lost := 0.0
	var aura := 0.0
	var stops := {}
	for r in rows:
		ship += r.accepted
		met += int(r.accepted >= r.quota)
		rej += r.rejected
		var at: Array = r.shipped_at
		if not at.is_empty():
			first += at[0]
			firsts += 1
			intervals += at.size()
			interval += at[-1]
		gap = maxf(gap, r.gap)
		peak = maxi(peak, r.peak)
		over += r.over_two
		lost += r.lost / maxf(r.length, 1.0)
		aura += r.aura
		var why := String(r.ended)
		if not r.stuck.is_empty():
			why = String(r.stuck[0].task) + ": " + String(r.stuck[0].what).substr(0, 28)
		stops[why] = int(stops.get(why, 0)) + 1
	var top := ""
	var best := 0
	for k: String in stops:
		if stops[k] > best:
			best = stops[k]
			top = k
	return "%-9s %-4s %3d   %4.1f  %3d%%  %3.1f  %3d  %5.1f  %3d  %3d  %3.0f   %3.0f%%  %6d  %s" % [level, day, rows[0].quota, ship / n,
			100 * met / rows.size(), rej / n, int(first / maxf(firsts, 1)), interval / maxf(intervals, 1) if intervals > 0 else 0.0, int(gap), peak, over / n,
			100 * lost / n, int(aura / n), top]
