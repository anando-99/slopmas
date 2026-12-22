class_name Themes
extends RefCounted
## A theme per week from week 2 on: its own intro, decoration and music, so the week feels new. The decoration is plain props
## in one node that is freed when the theme goes. Data: tuning.modes.themes, text TH_<ID>_NAME / _INTRO / _SIGN. Design: design/gdd/modes.md

var main: Main
var current := {}                  ## the theme in force, {} in week one
var _t: Array
var _decor: Node3D
var _lamp: OmniLight3D
var _sign: Label3D


func setup(m: Main) -> void:
	main = m
	_t = m.data.tuning.modes.themes


## The theme of a week (0 is the first week, which has none).
func of_week(week: int) -> Dictionary:
	return {} if week < int(main.data.tuning.modes.clause.from_week) else _t[(week - 1) % _t.size()]


func name_of(id: String) -> String:
	return TranslationServer.translate("TH_%s_NAME" % id.to_upper())


## Put the week's decoration up (or take it down for week one). Doing it twice for the same week changes nothing.
func apply(week: int) -> void:
	var theme := of_week(week)
	if theme.get("id", "") == current.get("id", ""):
		return
	clear()
	current = theme
	if theme.is_empty():
		return
	_decor = Node3D.new()
	_decor.name = "ThemeDecor"
	main.room.add_child(_decor)
	var cols: Array[Color] = []
	for c: String in theme.colors:
		cols.append(Color(c))
	for kit: String in theme.kit:
		call("_" + kit, cols)
	_lamp = OmniLight3D.new()
	_lamp.position = Vector3(0.0, 3.0, 0.6)
	_lamp.light_color = Color(theme.lamp)
	_lamp.light_energy = 0.9
	_lamp.omni_range = 11.0
	_decor.add_child(_lamp)
	var plank := _blob(BoxMesh.new(), Vector3(3.3, 0.6, 0.06), Vector3(-3.3, 3.02, -4.46), cols[0].darkened(0.35))      # the week's banner, on the back wall over the belt
	_sign = Label3D.new()
	_sign.text = TranslationServer.translate("TH_%s_SIGN" % String(theme.id).to_upper())
	_sign.font = Ui.BOLD
	_sign.font_size = 52
	_sign.pixel_size = 0.0032
	_sign.width = 960
	_sign.autowrap_mode = TextServer.AUTOWRAP_WORD
	_sign.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sign.modulate = cols[0].lightened(0.6)
	_sign.outline_size = 0
	_sign.position = plank.position + Vector3(0, 0, 0.06)
	_decor.add_child(_sign)


func clear() -> void:
	current = {}
	if is_instance_valid(_decor):
		_decor.queue_free()
	_decor = null


## A cylinder one metre across and one tall, so the size says what it is.
static func _cyl() -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = 0.5
	c.bottom_radius = 0.5
	c.height = 1.0
	return c


func _blob(mesh: PrimitiveMesh, size: Vector3, at: Vector3, color: Color, glow := 0.0) -> MeshInstance3D:
	var m := Toon.blob(_decor, mesh, size, at, color, glow)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m


## Two strands of shiny beads across the ceiling.
func _garland(cols: Array[Color]) -> void:
	for z: float in [2.6, 0.4, -2.5]:
		for i in 26:
			_blob(SphereMesh.new(), Vector3.ONE * 0.19, Vector3(-6.0 + i * 0.48, 3.2 - 0.25 * absf(sin(i * 0.62)), z), cols[i % cols.size()], 0.5)


func _bunting(cols: Array[Color]) -> void:
	for z: float in [1.2, -2.2]:
		for i in 22:
			var flag := _blob(BoxMesh.new(), Vector3(0.24, 0.3, 0.02), Vector3(-5.8 + i * 0.55, 3.0 - 0.1 * absf(sin(i * 0.5)), z), cols[i % cols.size()])
			flag.rotation.z = PI / 4.0


func _poles(cols: Array[Color]) -> void:
	for at: Vector2 in [Vector2(-6.0, 2.6), Vector2(-6.0, 0.6), Vector2(6.0, -1.7), Vector2(6.0, 3.2), Vector2(-1.1, 4.1), Vector2(2.4, 4.1)]:
		for s in 8:
			_blob(_cyl(), Vector3(0.22, 0.24, 0.22), Vector3(at.x, 0.12 + s * 0.24, at.y), cols[s % cols.size()])
		_blob(SphereMesh.new(), Vector3(0.3, 0.3, 0.3), Vector3(at.x, 2.05, at.y), cols[0])


func _drifts(_cols: Array[Color]) -> void:
	for a: Array in [[-6.1, 0.9, 0.5], [5.9, 3.2, 0.55], [-3.0, 4.3, 0.4], [6.0, -3.5, 0.45], [-6.0, -3.2, 0.5]]:
		_blob(SphereMesh.new(), Vector3(a[2] * 2.4, a[2], a[2] * 1.9), Vector3(a[0], 0.0, a[1]), Color("f4f8ff"))


func _balloons(cols: Array[Color]) -> void:
	var i := 0
	for at: Vector2 in [Vector2(-5.8, 3.8), Vector2(5.8, 3.8), Vector2(-5.8, -3.6), Vector2(5.8, -3.6), Vector2(0.0, 3.9), Vector2(-5.9, 1.4)]:
		for k in 3:
			var h := 2.5 + k * 0.28
			var x: float = at.x + (k - 1) * 0.28
			_blob(SphereMesh.new(), Vector3(0.42, 0.5, 0.42), Vector3(x, h, at.y), cols[(i + k) % cols.size()])
			_blob(_cyl(), Vector3(0.01, h - 0.3, 0.01), Vector3(x, (h - 0.3) / 2.0, at.y), Color.WHITE)
		i += 1


func _boxes(cols: Array[Color]) -> void:
	var i := 0
	for at: Vector2 in [Vector2(-6.0, 3.3), Vector2(5.9, 3.7), Vector2(-6.0, -3.5), Vector2(6.0, -2.9)]:
		var y := 0.0
		for k in 3:
			var size := 0.7 - k * 0.14
			_blob(BoxMesh.new(), Vector3(size, size, size), Vector3(at.x, y + size / 2.0, at.y), cols[(i + k) % cols.size()])
			_blob(BoxMesh.new(), Vector3(size + 0.02, size + 0.02, 0.08), Vector3(at.x, y + size / 2.0, at.y), cols[(i + k + 1) % cols.size()])
			y += size
		i += 1


func _mugs(cols: Array[Color]) -> void:
	for at: Vector2 in [Vector2(-5.9, 2.0), Vector2(5.9, 1.4), Vector2(-5.9, -3.0), Vector2(5.9, -3.2)]:
		_blob(_cyl(), Vector3(0.7, 0.8, 0.7), Vector3(at.x, 0.4, at.y), cols[1])
		_blob(_cyl(), Vector3(0.6, 0.06, 0.6), Vector3(at.x, 0.78, at.y), cols[0])
		_blob(SphereMesh.new(), Vector3(0.28, 0.4, 0.1), Vector3(at.x - signf(at.x) * 0.4, 0.4, at.y), cols[1])


## Clothes on a line, every sweater worse than the last.
func _sweaters(cols: Array[Color]) -> void:
	for i in 9:
		var at := Vector3(-4.8 + i * 1.2, 2.5, 3.75)
		_blob(BoxMesh.new(), Vector3(0.55, 0.62, 0.05), at, cols[i % cols.size()])
		_blob(BoxMesh.new(), Vector3(0.57, 0.1, 0.06), at + Vector3(0, 0.06, 0), cols[(i + 1) % cols.size()])
		_blob(BoxMesh.new(), Vector3(0.57, 0.1, 0.06), at + Vector3(0, -0.14, 0), cols[(i + 2) % cols.size()])
		_blob(BoxMesh.new(), Vector3(0.8, 0.12, 0.05), at + Vector3(0, 0.22, 0), cols[(i + 3) % cols.size()])
	_blob(_cyl(), Vector3(0.012, 10.8, 0.012), Vector3(0.0, 2.85, 3.75), Color("6a4a2a")).rotation.z = PI / 2.0
