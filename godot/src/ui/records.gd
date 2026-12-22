class_name Records
extends RefCounted
## Personal bests, kept in a small json next to the save file. A file can hold anything, so it is checked on load.
## Each key has a floor: below it, a "record" is just a thing that happened once.

const NOTABLE := {"accepted": 4, "rejected": 3, "glue": 4, "wasted": 30, "dropped": 4, "stolen": 2, "falls": 2, "banana": 2,
	"bitten": 1, "moon": 1, "ignored": 3, "aura": 1000, "shame": 500}

var best := {}


static func path_for(save_path: String) -> String:
	return save_path.get_basename() + ".records.json"


## False when there is no usable file; `best` is then empty.
func load_from(path: String) -> bool:
	best = {}
	if not FileAccess.file_exists(path):
		return false
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not d is Dictionary or not d.get("best") is Dictionary:
		return false
	for k: Variant in d.best:
		var v: Variant = d.best[k]
		if k is String and NOTABLE.has(k) and (v is float or v is int):
			best[k] = int(clampf(v, 0.0, 1e9))
	return true


func save(path: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"best": best}))


## Today's numbers against the bests. Returns the keys that beat them (and were worth noticing), and keeps the new bests.
func update(today: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for k: String in NOTABLE:
		var v := int(today.get(k, 0))
		if v > int(best.get(k, 0)):
			if v >= int(NOTABLE[k]):
				out.append(k)
			best[k] = v
	return out
