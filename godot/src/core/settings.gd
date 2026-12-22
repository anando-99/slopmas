class_name Settings
extends RefCounted
## What the player chose, kept between sessions in user://settings.cfg. Design: design/gdd/menus-and-save.md

const DEFAULTS := {"volume": 0.8, "music": 0.7, "mouse": 1.0, "fov": 78.0, "invert_y": false, "reduced_motion": false, "brainrot": true, "fullscreen": false}
## Numbers are forced into these, so a hand-edited file or a stray slider can't break the camera.
const RANGES := {"volume": [0.0, 1.0], "music": [0.0, 1.0], "mouse": [0.2, 3.0], "fov": [60.0, 110.0]}

var path := "user://settings.cfg"  ## tests point this somewhere else
var values := DEFAULTS.duplicate()


func load_all() -> void:
	var f := ConfigFile.new()
	if f.load(path) != OK:
		return
	for k: String in values:
		var v: Variant = f.get_value("settings", k, values[k])
		if typeof(v) == typeof(values[k]):
			values[k] = _clamped(k, v)


func put(key: String, value: Variant) -> void:
	values[key] = _clamped(key, value)
	save()


func reset() -> void:
	values = DEFAULTS.duplicate()
	save()


func save() -> void:
	var f := ConfigFile.new()
	for k: String in values:
		f.set_value("settings", k, values[k])
	f.save(path)


static func _clamped(key: String, v: Variant) -> Variant:
	if v is float and RANGES.has(key):
		return clampf(v, RANGES[key][0], RANGES[key][1])
	return v
