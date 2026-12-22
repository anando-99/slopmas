class_name GameData
extends RefCounted
## Everything in data/*.json, loaded once and handed to each system. Design: design/gdd/toy-data.md

## Each feature brings its own data/modules/<name>.json: parts, toys, memos, tuning (under its own key), aura points, chaos events.
const MODULES := ["moon", "villains", "gifts", "punish", "progress", "modes", "pace", "guns", "santa"]

var tuning: Dictionary
var parts: Dictionary
var toys: Dictionary
var memos: Array
var _recipes := {}


static func load_all() -> GameData:
	var d := GameData.new()
	d.tuning = _read("res://data/tuning.json")
	var t := _read("res://data/toys.json")
	d.parts = t.parts
	d.toys = t.toys
	d.memos = _read("res://data/memos.json").memos
	for m: String in MODULES:
		d._merge(_read("res://data/modules/%s.json" % m))
	for problem in d.problems():
		push_error(problem)
	return d


func _merge(m: Dictionary) -> void:
	parts.merge(m.get("parts", {}))
	toys.merge(m.get("toys", {}))
	memos.append_array(m.get("memos", []))
	tuning.merge(m.get("tuning", {}))
	tuning.aura.points.merge(m.get("aura", {}))
	tuning.chaos.events.append_array(m.get("chaos", []))


static func _read(path: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	assert(parsed is Dictionary, "Broken data file: " + path)
	return parsed


## Names used by toys that no part has. Empty when the data is sound.
func problems() -> Array[String]:
	var out: Array[String] = []
	for id: String in toys:
		if not parts.has(toys[id].base):
			out.append("Toy '%s' has unknown base '%s'" % [id, toys[id].base])
		for s: Dictionary in toys[id].sockets:
			if not parts.has(s.part):
				out.append("Toy '%s' has a socket for unknown part '%s'" % [id, s.part])
	return out


## The toy whose base is this part, or "" when the part is not a base.
func toy_of_base(part_id: String) -> String:
	for id: String in toys:
		if toys[id].base == part_id:
			return id
	return ""


## How many of each part a finished toy has, base included.
func recipe(toy_id: String) -> Dictionary:
	if _recipes.has(toy_id):
		return _recipes[toy_id] as Dictionary
	var need := {toys[toy_id].base: 1}
	for s: Dictionary in toys[toy_id].sockets:
		need[s.part] = int(need.get(s.part, 0)) + 1
	_recipes[toy_id] = need
	return need


static func vec(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])
