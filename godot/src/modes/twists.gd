class_name Twists
extends RefCounted
## Twists: one rule of the room bent for a while (Goose Monday, Gravity Is On Leave, a second Kevin). Each is built from the systems
## that exist, switched on with `on` and fully undone by `off` or `clear`. Used by Overtime, the shift of the day and week clauses.
## Data: tuning.modes.twists, text: TW_<ID>_TITLE / _TEXT / _SAY. Design: design/gdd/modes.md

var main: Main
var defs := {}                     ## id -> definition
var active: Array[String] = []
var _t: Dictionary
var _undo := {}                    ## id -> Array[Callable]
var _clock := 0.0
var _gravity := 9.8
var _pull := 1.0                   ## the gravity multiplier in force
var _ducks := 0.0
var _banana := 0.0
var _noise_at := -9.0
var _kevins := {}                  ## twist id -> the extra Kevin


func setup(m: Main) -> void:
	main = m
	_t = m.data.tuning.modes
	_gravity = float(ProjectSettings.get_setting("physics/3d/default_gravity"))
	for d: Dictionary in _t.twists:
		defs[d.id] = d


func is_on(id: String) -> bool:
	return id in active


func title(id: String) -> String:
	return TranslationServer.translate("TW_%s_TITLE" % id.to_upper())


func text(id: String) -> String:
	return TranslationServer.translate("TW_%s_TEXT" % id.to_upper())


func say(id: String) -> String:
	return TranslationServer.translate("TW_%s_SAY" % id.to_upper())


## The twists that make a gentle clause in a normal week.
func mild() -> Array[String]:
	var out: Array[String] = []
	for id: String in defs:
		if defs[id].mild:
			out.append(id)
	return out


## Switch one on. False when it is unknown or already on.
func on(id: String) -> bool:
	if not defs.has(id) or is_on(id):
		return false
	var d: Dictionary = defs[id]
	var undo: Array[Callable] = []
	_undo[id] = undo
	active.append(id)
	match d.kind:
		"pool":
			main.conveyor.pool.assign(d.toys)
			undo.append(func() -> void: main.conveyor.pool.clear())
		"gravity":
			_pull = float(d.mult)
			_set_gravity()
			undo.append(func() -> void:
				_pull = 1.0
				_set_gravity())
		"mood":
			main.room.mood(StringName(d.mood))
			undo.append(func() -> void: main.room.mood(&"normal"))
		"fov":
			main.elf.fov = float(d.fov)
			undo.append(func() -> void: main.elf.fov = float(main.settings.values.fov))
		"turbo":
			main.conveyor.turbo = true
			undo.append(func() -> void: main.conveyor.turbo = false)
		"tune":
			for row: Array in d.set:
				if not main.data.tuning.has(row[0]) or not main.data.tuning[row[0]].has(row[1]):
					continue               # somebody renamed a number: the twist is a little milder, not broken
				var section: Dictionary = main.data.tuning[row[0]]
				var old: float = float(section[row[1]])
				section[row[1]] = old * float(row[3]) if row[2] == "mul" else float(row[3])
				undo.append(func() -> void: section[row[1]] = old)
		"invert":
			main.elf.invert_y = not main.elf.invert_y
			undo.append(func() -> void: main.elf.invert_y = bool(main.settings.values.invert_y))
		"twin":
			_twin(id, undo)
		"ducks":
			_ducks = 3.0
		"bananas":
			_banana = 2.0
		"memo":
			var memo := main.data.memos.filter(func(m: Dictionary) -> bool: return m.id == d.memo)
			if not memo.is_empty() and main.shift.state == Shift.State.WORKING:
				main.shift.memo = memo[0]
				main.shift.memo_age = 999.0
				undo.append(func() -> void:
					if main.shift.memo.get("id", "") == d.memo:
						main.shift.memo = {})
		"silent":
			main.events.happened.connect(_noise)
			undo.append(func() -> void: main.events.happened.disconnect(_noise))
		"wrapped":
			main.events.happened.connect(_parcels)
			undo.append(func() -> void:
				main.events.happened.disconnect(_parcels)
				for p: Part in main.get_tree().get_nodes_in_group(&"parts"):
					_open(p, false))
	return true


func off(id: String) -> void:
	if not is_on(id):
		return
	for u: Callable in _undo[id]:
		u.call()
	_undo.erase(id)
	active.erase(id)


## Everything back to normal.
func clear() -> void:
	for id: String in active.duplicate():
		off(id)
	if main != null and main.progress != null and main.progress.perks != null:
		main.progress.perks.apply()


func tick(delta: float) -> void:
	_clock += delta
	if _clock >= 0.5:                  # a HR initiative that ends must not undo a twist that is still on
		_clock = 0.0
		if is_on("gravity") or is_on("heavy"):
			_set_gravity()
		for id: String in active:
			if defs[id].kind == "mood":
				main.room.mood(StringName(defs[id].mood))
			elif defs[id].kind == "turbo":
				main.conveyor.turbo = true
	if is_on("ducks"):
		_ducks -= delta
		if _ducks <= 0.0:
			_ducks = float(_t.ducks.every)
			if main.data.tuning.chaos.events.any(func(e: Dictionary) -> bool: return e.id == "ducks"):
				main.chaos.trigger(main.chaos.by_id("ducks"))
	if is_on("bananas"):
		_banana -= delta
		if _banana <= 0.0:
			_banana = float(_t.banana.every)
			_drop_banana()


func _set_gravity() -> void:
	PhysicsServer3D.area_set_param(main.room.get_world_3d().space, PhysicsServer3D.AREA_PARAM_GRAVITY, _gravity * _pull)


func _twin(id: String, undo: Array[Callable]) -> void:
	var k := Kevin.new()
	main.add_child(k)
	k.setup(main.factory, main.events, main.magic, main.rng)
	k.position = Vector3(-3.6, 0.05, 3.2)
	k.start(main.career.day + main.career.week)
	_kevins[id] = k
	undo.append(func() -> void:
		k.stop()
		k.queue_free()
		_kevins.erase(id))


func _drop_banana() -> void:
	var n := 0
	for p: Part in main.get_tree().get_nodes_in_group(&"parts"):
		n += int(p.id == "banana")
	if n < int(_t.banana.cap):
		main.factory.make("banana", Vector3(main.rng.randf_range(-4.5, 4.5), 0.5, main.rng.randf_range(-0.2, 3.6)))


## Silent Shift: the loud things cost aura, at most one charge every little while.
func _noise(what: StringName, _where: Vector3, info: Dictionary) -> void:
	var n: Dictionary = _t.noise
	if main.shift.state != Shift.State.WORKING or not (String(what) in n.events or (what == &"landed" and float(info.get("speed", 0.0)) > float(n.landed_speed))):
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now - _noise_at < float(n.gap):
		return
	_noise_at = now
	main.aura.total -= int(n.cost)
	main.hud.aura_changed(-int(n.cost))
	main.sound.ui("aura_down")


## Already Wrapped: every part comes in a parcel. Lifting it opens it.
func _parcels(what: StringName, where: Vector3, info: Dictionary) -> void:
	var p: Variant = info.get("part")
	if not p is Part or not is_instance_valid(p):
		return
	if what == &"delivered":
		_wrap(p)
	elif what == &"lifted" and _open(p, true):
		main.comedy.burst(where + Vector3(0, 0.1, 0), 40, Comedy._party(), 2.5)
		main.sound.ui("paper")


func _wrap(p: Part) -> void:
	var b := p.bounds().grow(0.07)
	var box := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = b.size
	box.mesh = mesh
	box.position = b.get_center()
	box.material_override = Toon.mat(Color(_t.parcel.color))
	for axis in 2:
		var ribbon := MeshInstance3D.new()
		var rm := BoxMesh.new()
		rm.size = Vector3(b.size.x + 0.02 if axis == 0 else 0.1, b.size.y + 0.02, 0.1 if axis == 0 else b.size.z + 0.02)
		ribbon.mesh = rm
		ribbon.material_override = Toon.mat(Color(_t.parcel.ribbon))
		box.add_child(ribbon)
	p.add_child(box)
	p.set_meta(&"parcel", box)


func _open(p: Part, burst: bool) -> bool:
	if not p.has_meta(&"parcel"):
		return false
	var box: Variant = p.get_meta(&"parcel")
	if is_instance_valid(box):
		(box as Node).queue_free()
	p.remove_meta(&"parcel")
	return burst
