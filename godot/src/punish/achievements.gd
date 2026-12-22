class_name Achievements
extends RefCounted
## Sarcastic badges, counted from the news and kept in a small JSON file. Design: design/gdd/punishments.md
## Each entry in tuning.punish.achievements: {id, event, n} plus optional {sum: info key to add up, flag: {info key: value}}.

signal unlocked(id: String)

var path := "user://achievements.json"
var list: Array = []               ## the definitions, in display order
var done := {}                     ## id -> unix time it was earned
var progress := {}                 ## id -> count so far
var stats := {"days_dry": 0, "pity": 0, "pulls": 0}   ## things other parts of Punish want remembered


func _init(defs: Array = []) -> void:
	list = defs


## Count one piece of news. Returns the ids earned by it.
func note(what: StringName, info := {}) -> Array[String]:
	var out: Array[String] = []
	for d: Dictionary in list:
		if done.has(d.id) or StringName(d.get("event", "")) != what or not _flags_match(d, info):
			continue
		var add := int(info.get(d.sum, 0)) if d.has("sum") else 1
		progress[d.id] = int(progress.get(d.id, 0)) + add
		if int(progress[d.id]) >= int(d.n):
			out.append(d.id)
	for id in out:
		earn(id)
	return out


## Earn one directly (also used for badges that depend on more than one event). False when already earned or unknown.
func earn(id: String) -> bool:
	if done.has(id) or not known(id):
		return false
	done[id] = int(Time.get_unix_time_from_system())
	save()
	unlocked.emit(id)
	return true


func known(id: String) -> bool:
	return list.any(func(d: Dictionary) -> bool: return d.id == id)


func count_done() -> int:
	return done.size()


static func _flags_match(d: Dictionary, info: Dictionary) -> bool:
	for k: String in d.get("flag", {}):
		if info.get(k) != d.flag[k]:
			return false
	return true


func save() -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"version": 1, "done": done, "progress": progress, "stats": stats}))


## Reads the file, throwing out anything that is not a known id with a sane number. A broken file is an empty one.
func load_file() -> void:
	done = {}
	progress = {}
	stats = {"days_dry": 0, "pity": 0, "pulls": 0}
	if not FileAccess.file_exists(path):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not parsed is Dictionary:
		return
	for k: Variant in parsed.get("done", {}) if parsed.get("done") is Dictionary else {}:
		if k is String and known(k) and (parsed.done[k] is float or parsed.done[k] is int):
			done[k] = int(parsed.done[k])
	for k: Variant in parsed.get("progress", {}) if parsed.get("progress") is Dictionary else {}:
		if k is String and known(k) and (parsed.progress[k] is float or parsed.progress[k] is int) and parsed.progress[k] >= 0:
			progress[k] = int(parsed.progress[k])
	for k: String in stats:
		var v: Variant = parsed.get("stats", {}).get(k, 0) if parsed.get("stats") is Dictionary else 0
		if (v is float or v is int) and v >= 0:
			stats[k] = int(v)
