class_name SettingsForm
extends RefCounted
## Settings, as a maintenance request. Sliders make the sound they control, so you can hear what you asked for.

var m: Menu
var _last_preview := -9.0
var _fields := {}                  ## key -> the control, so a reset can put the values back


func _init(menu: Menu) -> void:
	m = menu


func build(stage: Control) -> void:
	var sheet := Desk.sheet(Color("e8f1e4"), {"margin": 32, "width": 1060.0, "ring": 64.0, "ring_at": Vector2(0.92, 0.08)})
	stage.add_child(sheet)
	var v := VBoxContainer.new()
	v.add_theme_constant_override(&"separation", 10)
	sheet.add_child(v)
	v.add_child(Desk.typed(m.tr("SET_CODE"), 24, Color("6a7a66")))
	v.add_child(Ui.label(m.tr("SET_TITLE"), 66, Ui.BAD, Ui.BOLD))
	v.add_child(Desk.typed(m.tr("SET_INTRO"), 26, Color("4a4256")))
	_slider(v, "volume", 0.0, 1.0, 0.05, "honk")
	_slider(v, "music", 0.0, 1.0, 0.05, "bell")
	_slider(v, "mouse", 0.2, 3.0, 0.05, "")
	_slider(v, "fov", 60.0, 110.0, 1.0, "")
	for k: String in ["invert_y", "reduced_motion", "brainrot", "fullscreen"]:
		var c := CheckButton.new()
		c.button_pressed = m.settings.values[k]
		c.toggled.connect(func(x: bool) -> void:
			m._change(k, x)
			m.noise.emit("ui_click"))
		_row(v, k).add_child(c)
		_fields[k] = c
	var note := Desk.typed(m.tr("SET_brainrot_NOTE"), 24, Color("6a7a66"))
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size.x = 980
	v.add_child(note)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 20)
	v.add_child(row)
	var done := Desk.paper_button(m.tr("SET_BACK"), Color("8be3a0"), 44)
	var reset := Desk.paper_button(m.tr("SET_RESET"), Color("ffd9a0"), 34)
	row.add_child(done)
	row.add_child(reset)
	m.wire(done, m.go_back)
	m.wire(reset, _reset)
	m.place(sheet)
	var stamp := Desk.stamp(m.tr("SET_STAMP"), 44, Desk.STAMP_GREEN, 0.15)
	stamp.position = sheet.position + Vector2(1060 - 330, -26)
	stage.add_child(stamp)
	m._finish(_fields["volume"])


func tick(_delta: float) -> void:
	pass


func _row(to: Control, key: String) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override(&"separation", 20)
	var l := Ui.label(m.tr("SET_" + key), 34, Ui.INK, Ui.BOLD)
	l.custom_minimum_size.x = 340
	h.add_child(l)
	to.add_child(h)
	return h


func _slider(to: Control, key: String, lo: float, hi: float, step: float, preview: String) -> void:
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = m.settings.values[key]
	s.custom_minimum_size = Vector2(440, 50)
	var shown := Ui.label(_text(key, s.value), 32, Ui.INK, Ui.BOLD)
	shown.custom_minimum_size.x = 100
	s.value_changed.connect(func(x: float) -> void:
		m._change(key, x)
		shown.text = _text(key, x)
		if preview != "" and m._time - _last_preview > 0.16:
			_last_preview = m._time
			m.noise.emit(preview)
		elif preview == "":
			m.noise.emit("ui_tick"))
	var h := _row(to, key)
	h.add_child(s)
	h.add_child(shown)
	_fields[key] = s


func _text(key: String, x: float) -> String:
	if key == "fov":
		return "%d°" % int(x)
	return "%d%%" % int(round(x * 100.0))


func _reset() -> void:
	m.settings.reset()
	for k: String in m.settings.values:
		m.changed.emit(k, m.settings.values[k])
	m.noise.emit("paper")
	m.options(m.screen.trim_prefix("settings:"))
