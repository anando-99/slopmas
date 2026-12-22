class_name BodyMods
extends RefCounted
## What every punishment wants the player's body to be. Each has a source name; clearing a source gives its part back.
## Only touches the fields it changed itself, so other features can bend the elf too.

var _mods := {}                    ## source -> {size, pace, pull, icy, flipped, frozen}; any key optional
var _applied := {"size": 1.0, "pace": 1.0, "pull": 1.0, "icy": false, "flipped": false, "frozen": false}


func set_source(source: StringName, mod: Dictionary) -> void:
	_mods[source] = mod


func clear_source(source: StringName) -> void:
	_mods.erase(source)


func has_source(source: StringName) -> bool:
	return _mods.has(source)


## The combined wish: smallest size, product of speeds and pulls, any flag wins.
func wanted() -> Dictionary:
	var w := {"size": 1.0, "pace": 1.0, "pull": 1.0, "icy": false, "flipped": false, "frozen": false}
	for m: Dictionary in _mods.values():
		w.size = minf(w.size, float(m.get("size", 1.0)))
		w.pace *= float(m.get("pace", 1.0))
		w.pull *= float(m.get("pull", 1.0))
		for k: String in ["icy", "flipped", "frozen"]:
			w[k] = w[k] or bool(m.get(k, false))
	return w


func apply(e: Elf) -> void:
	if not is_instance_valid(e):
		return
	var w := wanted()
	e.pace = e.pace / float(_applied.pace) * float(w.pace)
	e.pull = e.pull / float(_applied.pull) * float(w.pull)
	if not is_equal_approx(float(w.size), float(_applied.size)):
		e.size = float(w.size)
	for k: String in ["icy", "flipped", "frozen"]:
		if w[k] != _applied[k]:
			e.set(k, w[k])
	_applied = w
