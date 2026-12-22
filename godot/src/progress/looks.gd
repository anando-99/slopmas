class_name Looks
extends Node3D
## Everything you bought to look at: mittens, sleeves, hat brim and foam finger in first person; decorations, the junk shelf and the
## rank gifts in the workshop. Rebuilt from what is owned, so it can be called any time. Design: design/gdd/progression.md

var _main: Main
var _ledger: Ledger
var _cat: Catalog
var _cfg: Dictionary
var _room := {}                    ## item id -> Node3D
var _spin: Array = []              ## [node, speed]
var _wiggle := {}                  ## item id -> Node3D (the thing that wiggles when the fish sings)
var _light: OmniLight3D
var _shelf: Node3D
var _brim: Node3D
var _bell: Node3D
var _finger: Node3D
var _time := 0.0


func setup(main: Main, ledger: Ledger, cat: Catalog) -> void:
	_main = main
	_ledger = ledger
	_cat = cat
	_cfg = cat.cfg
	main.events.happened.connect(_on_news)


func still() -> bool:
	return bool(_main.data.tuning.fx.reduced_motion)


## Put everything as the ledger says.
func apply() -> void:
	_first_person()
	_workshop()


# ---------------------------------------------------------------- first person

func _worn(slot: String) -> Dictionary:
	var id := String(_ledger.worn.get(slot, ""))
	return _cat.items[id].look if id != "" and _cat.has(id) else {}


func _first_person() -> void:
	var def: Dictionary = _cfg.default
	var mit := _worn("mittens")
	var slv := _worn("sleeves")
	var sleeve := Toon.mat(Props.color(String(slv.get("sleeve", def.sleeve))), float(slv.get("glow", 0.0)))
	var mitten := Toon.mat(Props.color(String(mit.get("mitten", def.mitten))), float(mit.get("glow", 0.0)), true)
	var cuff := Toon.mat(Props.color(String(mit.get("cuff", def.cuff))), float(mit.get("glow", 0.0)) * 0.6)
	for a: Dictionary in _main.elf._arms:
		(a.sleeve as MeshInstance3D).material_override = sleeve
		(a.cuff as MeshInstance3D).material_override = cuff
		(a.mitten as MeshInstance3D).material_override = mitten
		for c in (a.mitten as MeshInstance3D).get_children():
			if c is MeshInstance3D:
				(c as MeshInstance3D).material_override = mitten
	_make_brim(_worn("brim"))
	_make_finger(_worn("finger"))


func _make_brim(look: Dictionary) -> void:
	if _brim != null:
		_brim.queue_free()
		_brim = null
		_bell = null
	if look.is_empty():
		return
	_brim = Node3D.new()
	_brim.position = Vector3(0, 0.36, 0.0)
	_brim.rotation_degrees.x = 6.0
	var disc := CylinderMesh.new()
	disc.top_radius = 0.64
	disc.bottom_radius = 0.64
	disc.height = 0.012
	disc.radial_segments = 40
	var m := MeshInstance3D.new()
	m.mesh = disc
	m.material_override = Toon.mat(Props.color(String(look.brim)), float(look.get("glow", 0.0)))
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_brim.add_child(m)
	if look.get("bell", false):
		_bell = Node3D.new()
		_bell.position = Vector3(0, -0.03, -0.64)
		Toon.blob(_bell, SphereMesh.new(), Vector3(0.09, 0.09, 0.09), Vector3.ZERO, Color("ffd21a"), 0.3).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_brim.add_child(_bell)
	_main.elf.camera.add_child(_brim)


func _make_finger(look: Dictionary) -> void:
	if _finger != null:
		_finger.queue_free()
		_finger = null
	if look.is_empty():
		return
	var arms: Array = _main.elf._arms
	var hand: MeshInstance3D = arms[arms.size() - 1].mitten
	_finger = Node3D.new()
	_finger.position = Vector3(0, 0.05, 0)
	hand.add_child(_finger)
	var col := Props.color(String(look.finger))
	var tube := CylinderMesh.new()
	tube.top_radius = 0.5
	tube.bottom_radius = 0.5
	tube.height = 1.0
	var m := Toon.blob(_finger, tube, Vector3(0.07, 0.3, 0.07), Vector3(0, 0.16, 0), col)
	var tip := Toon.blob(_finger, SphereMesh.new(), Vector3(0.07, 0.07, 0.07), Vector3(0, 0.31, 0), col)
	var band := Toon.blob(_finger, tube, Vector3(0.076, 0.04, 0.076), Vector3(0, 0.09, 0), Color.WHITE)
	for n: MeshInstance3D in [m, tip, band]:
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_finger.rotation_degrees = Vector3(-35.0, 0, 8.0)


# ---------------------------------------------------------------- the workshop

func _workshop() -> void:
	for id: String in _room.keys():
		if _ledger.level(id) < 1 or _ledger.hidden.has(id):
			_room[id].queue_free()
			_room.erase(id)
			_wiggle.erase(id)
	_spin = _spin.filter(func(s: Array) -> bool: return is_instance_valid(s[0]) and not s[0].is_queued_for_deletion())
	for id in _cat.order:
		var it: Dictionary = _cat.items[id]
		if _ledger.level(id) < 1 or _ledger.hidden.has(id) or _room.has(id):
			continue
		if it.has("room"):
			_room[id] = _decor(id, it.room)
		elif it.kind == "junk":
			_room[id] = _junk(id, it)


func _decor(id: String, spec: Dictionary) -> Node3D:
	var n := Node3D.new()
	n.name = "Item_" + id
	n.position = GameData.vec(spec.at)
	n.rotation_degrees.y = float(spec.get("yaw", 0.0))
	add_child(n)
	var made := Props.build(n, spec.props)
	if spec.has("label"):
		var l: Dictionary = spec.label
		var node := Props.label(n, TranslationServer.translate(String(l.key)), GameData.vec(l.at), int(l.get("size", 40)), Props.color(String(l.color)), bool(l.get("glow", false)))
		node.pixel_size = 0.0025 if int(l.get("size", 40)) < 50 else 0.0035
	if spec.has("spin"):
		_spin.append([made[int(spec.spin)], 1.2])
	if spec.has("wiggle"):
		_wiggle[id] = made[int(spec.wiggle)]
	if spec.get("light", false):
		var lamp := OmniLight3D.new()
		lamp.position = Vector3(0, 1.8, 0)
		lamp.omni_range = 3.5
		lamp.light_energy = 0.7
		lamp.shadow_enabled = false
		n.add_child(lamp)
		_light = lamp
	return n


func _junk(id: String, it: Dictionary) -> Node3D:
	var s: Dictionary = _cfg.shelf
	if _shelf == null:
		_shelf = Node3D.new()
		_shelf.name = "ShelfOfNothing"
		add_child(_shelf)
		var at := GameData.vec(s.at)
		for r in int(s.rows):
			var board := Props.solid(_shelf, Vector3(float(s.step) * int(s.per_row) + 0.2, 0.04, 0.3), at + Vector3(float(s.step) * (int(s.per_row) - 1) / 2.0, float(s.row_height) * r - 0.02, 0.05), Color("a8693a"))
			board.collision_layer = 0
		Props.label(_shelf, TranslationServer.translate("PG_SHELF"), at + Vector3(float(s.step) * (int(s.per_row) - 1) / 2.0, float(s.row_height) * int(s.rows) - 0.02, 0.18), 34, Color("fff6d8")).width = 420
	var n := Node3D.new()
	n.name = "Junk_" + id
	var i := int(it.shelf)
	var base := GameData.vec(s.at) + Vector3(float(s.step) * (i % int(s.per_row)), float(s.row_height) * (i / int(s.per_row)), 0.0)
	n.position = base
	n.rotation_degrees.y = float(((i * 37) % 21) - 10)
	_shelf.add_child(n)
	Props.build(n, it.props)
	return n


## Where a camera should go to see this item: {"from", "to"} or {} when it is a first-person look.
func showcase(id: String) -> Dictionary:
	if not _room.has(id):
		return {}
	var it: Dictionary = _cat.items[id]
	var n: Node3D = _room[id]
	var to := n.global_position + Vector3(0, 0.5 if n.global_position.y < 1.0 else 0.0, 0)
	if it.has("room") and (it.room as Dictionary).has("focus"):
		to = GameData.vec(it.room.focus)
	var cam := Vector3(0.9, 0.4, 2.0)
	if it.has("room") and (it.room as Dictionary).has("cam"):
		cam = GameData.vec(it.room.cam)
	return {"from": to + cam, "to": to}


## Your own arms and hat belong to the first-person camera: hide them while another camera looks round the room.
func hide_view(on: bool) -> void:
	for c in _main.elf.camera.get_children():
		if (c is MeshInstance3D and (c as MeshInstance3D).layers != Toon.INK_LAYER) or c == _brim:
			(c as Node3D).visible = not on


func _on_news(what: StringName, _at: Vector3, _info: Dictionary) -> void:
	if what == &"fish" and _wiggle.has("fish2") and not still():
		var f: Node3D = _wiggle.fish2
		if is_instance_valid(f):
			var tw := f.create_tween()
			for i in 6:
				tw.tween_property(f, "rotation:y", 0.5 if i % 2 == 0 else -0.5, 0.25)
			tw.tween_property(f, "rotation:y", 0.0, 0.2)


func _process(delta: float) -> void:
	_time += delta
	if still():
		return
	for s: Array in _spin:
		(s[0] as Node3D).rotation.y += float(s[1]) * delta
	if is_instance_valid(_light):
		_light.light_color = Color.from_hsv(fmod(_time * 0.12, 1.0), 0.7, 1.0)
	if _bell != null and is_instance_valid(_bell):
		_bell.position.y = -0.03 + sin(_time * 5.0) * 0.012 * clampf(Vector2(_main.elf.velocity.x, _main.elf.velocity.z).length(), 0.0, 3.0)
