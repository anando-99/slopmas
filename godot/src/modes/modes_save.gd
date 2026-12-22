class_name ModesSave
extends RefCounted
## What the modes remember, in a small json next to the career save: finished shifts, Overtime bests, daily stamps, orders.
## A file can hold anything, so every field is forced into range. The career save is never touched. Design: design/gdd/modes.md

const MAX_BEST := 8
const MAX_CURVE := 400

var shifts := 0                    ## normal shifts finished (unlocks the extra modes)
var seen: Array[String] = []       ## modes the player has opened: the NEW stamp goes away
var runs := 0                      ## Overtime runs
var best: Array[Dictionary] = []   ## {score, secs, toys, perfect, epitaph, medal}, best first
var curve: Array[int] = []         ## score every few seconds of the best run
var daily := {}                    ## "2026-12-21" -> {met, shipped, perfect, rejected, aura, left}
var orders := 0                    ## special orders filled, ever


static func path_for(save_path: String) -> String:
	return save_path.get_basename() + ".modes.json"


func has_seen(id: String) -> bool:
	return id in seen


func see(id: String) -> void:
	if id not in seen:
		seen.append(id)


## A run goes in the table if it is good enough; returns its place (0 is first) or -1. A new first place also keeps the curve.
func add_run(run: Dictionary, samples: Array[int], table: int) -> int:
	runs += 1
	var at := best.size()
	for i in best.size():
		if int(run.score) > int(best[i].score):
			at = i
			break
	if at >= table:
		return -1
	best.insert(at, run)
	best = best.slice(0, table)
	if at == 0:
		curve = samples.duplicate()
	return at


func to_dict() -> Dictionary:
	return {"shifts": shifts, "seen": seen, "runs": runs, "best": best, "curve": curve, "daily": daily, "orders": orders}


func save(path: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(to_dict()))


## False when there is no usable file; everything is then empty.
func load_from(path: String, epitaphs: Array) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var json := JSON.new()      # a broken file is just not usable: no error printed
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not json.data is Dictionary:
		return false
	var d: Dictionary = json.data
	shifts = _int(d.get("shifts"), 0, 9999)
	runs = _int(d.get("runs"), 0, 99999)
	orders = _int(d.get("orders"), 0, 99999)
	seen = []
	if d.get("seen") is Array:
		for s: Variant in d.seen:
			if s is String and s.length() < 20 and s not in seen:
				seen.append(s)
	best = []
	if d.get("best") is Array:
		for b: Variant in d.best:
			if b is Dictionary and best.size() < MAX_BEST:
				var e: Variant = b.get("epitaph")
				best.append({"score": _int(b.get("score"), 0, 100000000), "secs": _int(b.get("secs"), 0, 100000), "toys": _int(b.get("toys"), 0, 9999),
					"perfect": _int(b.get("perfect"), 0, 9999), "epitaph": e if e is String and e in epitaphs else "", "medal": _int(b.get("medal"), -1, 9, -1)})
	best.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.score > b.score)
	curve = []
	if d.get("curve") is Array:
		var last := 0
		for v: Variant in d.curve.slice(0, MAX_CURVE):
			last = maxi(last, _int(v, 0, 100000000))     # a score only goes up in the ghost
			curve.append(last)
	daily = {}
	if d.get("daily") is Dictionary:
		for k: Variant in d.daily:
			var v: Variant = d.daily[k]
			if k is String and Daily.valid(k) and v is Dictionary and daily.size() < 4000:
				daily[k] = {"met": v.get("met") is bool and v.met, "shipped": _int(v.get("shipped"), 0, 999), "perfect": _int(v.get("perfect"), 0, 999),
					"rejected": _int(v.get("rejected"), 0, 999), "aura": _int(v.get("aura"), -1000000, 100000000), "left": _int(v.get("left"), 0, 9999),
					"grid": v.get("grid") if v.get("grid") is String and v.grid.length() < 40 else ""}
	return true


static func _int(v: Variant, lo: int, hi: int, none := 0) -> int:
	return int(clampf(v, lo, hi)) if v is float or v is int else none
