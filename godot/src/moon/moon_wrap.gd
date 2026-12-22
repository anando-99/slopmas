class_name MoonWrap
extends Node3D
## Wrapping paper that folds over the view from four sides, then ribbon, tape, a label and a bow. Sits in front of a camera.

const REACH := 0.35                ## how far in front of the lens the paper is
signal slapped(what: StringName)

var _flaps: Array[Node3D] = []
var _bits: Node3D
var _bow: Node3D
var _label: Node3D
var _gentle := false
var _w := 0.5
var _h := 0.3


## `camera` is where it goes; `gentle` is reduced motion: the flaps fade in a calm order instead of swinging.
func build(camera: Camera3D, gentle: bool) -> void:
	_gentle = gentle
	camera.add_child(self)
	_h = REACH * tan(deg_to_rad(camera.fov) / 2.0)
	_w = _h * maxf(get_viewport().get_visible_rect().size.aspect(), 1.4) + 0.05
	var paper := MoonKit.paper()
	# bottom, top, left, right: a hinge on each edge of the view and a sheet reaching past the middle
	var specs := [[Vector3.RIGHT, Vector3(0, -_h, 0), 1.0, Vector2(_w * 2.2, _h + 0.06)], [Vector3.RIGHT, Vector3(0, _h, 0), -1.0, Vector2(_w * 2.2, _h + 0.08)],
			[Vector3.UP, Vector3(-_w, 0, 0), 1.0, Vector2(_w + 0.08, _h * 2.2)], [Vector3.UP, Vector3(_w, 0, 0), -1.0, Vector2(_w + 0.1, _h * 2.2)]]
	for i in specs.size():
		var spec: Array = specs[i]
		var axis: Vector3 = spec[0]
		var s: float = spec[2]
		var size: Vector2 = spec[3]
		var hinge := Node3D.new()
		hinge.position = (spec[1] as Vector3) + Vector3(0, 0, -REACH + 0.003 * i)    # later sheets lie on top of earlier ones
		add_child(hinge)
		var sheet := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = size
		sheet.mesh = q
		sheet.material_override = paper
		sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sheet.position = Vector3(0, s * size.y / 2.0, 0) if axis == Vector3.RIGHT else Vector3(s * size.x / 2.0, 0, 0)
		hinge.add_child(sheet)
		hinge.set_meta(&"axis", axis)
		hinge.set_meta(&"open", s * PI if axis == Vector3.RIGHT else -s * PI)    # swings out through the near side, past the edge
		_set_fold(hinge, 1.0)
		_flaps.append(hinge)
	_bits = Node3D.new()
	add_child(_bits)
	_bits.visible = false


func _set_fold(hinge: Node3D, open: float) -> void:
	var a: float = hinge.get_meta(&"open")
	hinge.basis = Basis(hinge.get_meta(&"axis"), a * open)


## Fold everything shut over `seconds`. Await the returned tween.
func close(seconds: float) -> Tween:
	var tw := create_tween()
	var each := seconds * 0.1
	for i in _flaps.size():
		var f := _flaps[i]
		tw.tween_method(func(v: float) -> void: _set_fold(f, v), 1.0, 0.0, each * (1.4 if _gentle else 1.0)).set_trans(Tween.TRANS_QUAD if _gentle else Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_callback(slapped.emit.bind(&"fold"))
		tw.tween_interval(seconds * 0.02)
	tw.tween_callback(_ribbon.bind(seconds * 0.15))
	tw.tween_interval(seconds * 0.15)
	tw.tween_callback(_label_on)
	tw.tween_interval(seconds * 0.08)
	tw.tween_callback(_bow_on)
	tw.tween_interval(seconds * 0.1)
	return tw


## Tape across the seams and a ribbon each way.
func _ribbon(seconds: float) -> void:
	_bits.visible = true
	slapped.emit(&"ribbon")
	for horizontal in [true, false]:
		var m := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(_w * 2.3, 0.07) if horizontal else Vector2(0.07, _h * 2.3)
		m.mesh = q
		m.material_override = MoonKit.flat(Color("f2c21a"))
		m.position = Vector3(0, 0, -REACH + 0.014)
		_bits.add_child(m)
		m.scale = Vector3(0.01, 1, 1) if horizontal else Vector3(1, 0.01, 1)
		create_tween().tween_property(m, "scale", Vector3.ONE, seconds * 0.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	for y: float in [-0.012, 0.012]:    # two strips of tape across the seam, a little crooked
		var t := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(0.12, 0.17)
		t.mesh = q
		t.material_override = MoonKit.flat(Color("e8f0f0"), 0.7)
		t.position = Vector3(-_w * 0.45 + y * 20.0, y * 6.0, -REACH + 0.016)
		t.rotation.z = y * 14.0
		_bits.add_child(t)


func _label_on() -> void:
	slapped.emit(&"label")
	_label = Node3D.new()
	_label.position = Vector3(-_w * 0.42, _h * 0.38, -REACH + 0.018)
	_label.rotation.z = 0.12
	_bits.add_child(_label)
	var back := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.34, 0.2)
	back.mesh = q
	back.material_override = MoonKit.flat(Color("fdf6e3"))
	_label.add_child(back)
	var edge := MeshInstance3D.new()
	var e := QuadMesh.new()
	e.size = Vector2(0.36, 0.22)
	edge.mesh = e
	edge.material_override = MoonKit.flat(Color("1a1022"))
	edge.position.z = -0.001
	_label.add_child(edge)
	MoonKit.text3d(_label, tr("MOON_LABEL_1"), Vector3(0, 0.045, 0.002), 29, Color("d0202a"), 0.0011).outline_size = 0
	MoonKit.text3d(_label, tr("MOON_LABEL_2"), Vector3(0, -0.05, 0.002), 30, Ui.INK, 0.0011).outline_size = 0
	if _gentle:
		return
	_label.scale = Vector3.ONE * 3.0
	_label.position.z += 0.12
	var tw := create_tween().set_parallel()
	tw.tween_property(_label, "scale", Vector3.ONE, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(_label, "position:z", -REACH + 0.018, 0.14)


func _bow_on() -> void:
	slapped.emit(&"bow")
	_bow = MoonKit.model("bow", {}, 0.0)
	_bow.position = Vector3(0, _h * 0.14, -REACH + 0.03)
	_bow.rotation_degrees = Vector3(-90, 0, 0)
	_bow.scale = Vector3.ONE * 0.12
	_bits.add_child(_bow)
	if not _gentle:
		_bow.scale = Vector3.ONE * 0.01
		create_tween().tween_property(_bow, "scale", Vector3.ONE * 0.12, 0.45).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


## Rip it all open. The flaps burst outwards.
func tear(seconds: float) -> Tween:
	var tw := create_tween()
	tw.tween_callback(func() -> void:
		_bits.visible = false)
	tw.tween_interval(0.05)
	for i in _flaps.size():
		var f := _flaps[i]
		tw.parallel().tween_method(func(v: float) -> void: _set_fold(f, v), 0.0, 1.0, seconds * (0.9 if _gentle else 0.4)).set_trans(Tween.TRANS_BACK if not _gentle else Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	return tw


## Already wrapped, no ceremony.
func shut() -> void:
	for f in _flaps:
		_set_fold(f, 0.0)
	_ribbon(0.01)
	_label_on()
	_bow_on()
