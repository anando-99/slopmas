class_name ApplicationForm
extends RefCounted
## The job application. Every field fights back a little, none can stop you: it can always be finished, and skipped.

const SHEET_W := 1300.0

var m: Menu
var _who: LineEdit
var _fights := 0
var _prev := ""
var _busy := false
var _note: Label
var _tall: HSlider
var _tall_text: Label
var _figure: Control
var _caption: Label
var _remark: Label
var _pen: Control
var _agree: CheckBox
var _sign_line: Control
var _sign_t := -1.0
var _dodges := 0
var _sign_button: Button
var _last_tall_val := -1.0
var _last_tall_cm := -1


func _init(menu: Menu) -> void:
	m = menu


func build(stage: Control) -> void:
	var sheet := Desk.sheet(Desk.PAPER, {"margin": 34, "width": SHEET_W, "ring": 70.0, "ring_at": Vector2(0.9, 0.08)})
	stage.add_child(sheet)
	var v := VBoxContainer.new()
	v.add_theme_constant_override(&"separation", 8)
	sheet.add_child(v)
	v.add_child(Desk.typed(m.tr("FORM_CODE"), 24, Color("7a7266")))
	v.add_child(Ui.label(m.tr("FORM_TITLE"), 66, Ui.BAD, Ui.BOLD))
	v.add_child(Desk.typed(m.tr("FORM_INTRO"), 26, Color("4a4256")))
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override(&"separation", 34)
	v.add_child(cols)
	var left := _column(cols)
	_name_field(left)
	_height_field(left)
	var mid := _column(cols)
	_experience(mid)
	_why(mid)
	_photo_box(cols)
	_terms(v)
	_buttons(v)
	var tiny := Desk.typed(m.tr("FORM_TINY"), 24, Color("9a9286"))
	tiny.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tiny.custom_minimum_size.x = SHEET_W - 68.0
	v.add_child(tiny)
	m.place(sheet)
	var stamp := Desk.stamp(m.tr("FORM_COPY"), 40, Color("7a1a6b"), 0.2)    # HR's own mark, in the corner
	stamp.position = sheet.position + Vector2(SHEET_W - 300.0, -34.0)
	stage.add_child(stamp)
	m._agree = _agree
	m._finish(_who)


func _column(to: Control) -> VBoxContainer:
	var c := VBoxContainer.new()
	c.add_theme_constant_override(&"separation", 8)
	c.custom_minimum_size.x = 460
	to.add_child(c)
	return c


func _label(text: String) -> Label:
	var l := Desk.typed(text, 26, Color("4a4256"))
	return l


func _name_field(to: Control) -> void:
	to.add_child(_label(m.tr("FORM_NAME")))
	_who = LineEdit.new()
	_who.max_length = 24
	_who.placeholder_text = m.tr("FORM_NAME_HINT")
	_who.custom_minimum_size = Vector2(460, 56)
	_who.add_theme_font_override(&"font", Desk.TYPE)
	_who.add_theme_font_size_override(&"font_size", 32)
	to.add_child(_who)
	_note = Desk.typed(" ", 24, Desk.STAMP_RED)
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note.custom_minimum_size = Vector2(460, 30)
	to.add_child(_note)
	_who.text_changed.connect(_autocorrect)
	var fix := func() -> void:         # left it empty, or typed it all: HR knows better
		if _who.text != m.tr("FORM_YOU"):
			_who.text = m.tr("FORM_YOU")
			m.noise.emit("v_kevin")
			_filled()
	_who.focus_exited.connect(func() -> void:
		if _who.text != "":
			fix.call())
	_who.text_submitted.connect(func(_t: String) -> void: fix.call())


## One letter at a time, the form puts back what it thinks you meant.
func _autocorrect(now: String) -> void:
	if _busy:
		return
	var want := m.tr("FORM_YOU")
	if now.length() <= _prev.length():
		_prev = now
		return
	var fixed := want.substr(0, mini(now.length(), want.length()))
	if now != fixed:
		_fights += 1
		_busy = true
		_who.text = fixed
		_who.caret_column = fixed.length()
		_busy = false
		_note.text = m.tr("FORM_AC_%d" % mini(_fights, 6)).format({"c": now.substr(now.length() - 1) if now.length() <= want.length() else "…"})
		m.noise.emit("error" if _fights % 3 == 1 else "type")
	else:
		m.noise.emit("type")
	_prev = _who.text
	if _who.text == want:
		_filled()


func _filled() -> void:
	_prev = _who.text
	_caption.text = _who.text
	_note.text = m.tr("FORM_FINAL")


func _height_field(to: Control) -> void:
	to.add_child(_label(m.tr("FORM_HEIGHT")))
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 16)
	to.add_child(row)
	_tall = HSlider.new()
	_tall.min_value = 90
	_tall.max_value = 210
	_tall.value = 170
	_tall.custom_minimum_size = Vector2(300, 50)
	_tall.value_changed.connect(func(_x: float) -> void: m.noise.emit("ui_tick"))
	row.add_child(_tall)
	_tall_text = Ui.label("", 34, Ui.INK, Ui.BOLD)
	row.add_child(_tall_text)


func _experience(to: Control) -> void:
	to.add_child(_label(m.tr("FORM_EXP")))
	var grid := GridContainer.new()
	grid.columns = 1
	grid.add_theme_constant_override(&"v_separation", 0)
	to.add_child(grid)
	var boxes: Array[CheckBox] = []
	_remark = Desk.typed(" ", 24, Color("4a4256"))
	_remark.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_remark.custom_minimum_size = Vector2(460, 30)
	for i in 4:
		var c := CheckBox.new()
		c.text = m.tr("FORM_EXP_%d" % (i + 1))
		c.add_theme_font_override(&"font", Ui.TEXT)
		c.add_theme_font_size_override(&"font_size", 28)
		_ink(c)
		grid.add_child(c)
		boxes.append(c)
		c.toggled.connect(func(on: bool) -> void:
			if not on:
				return
			for o in boxes:
				if o != c:
					o.set_pressed_no_signal(false)
			_remark.text = m.tr("FORM_EXP_%d_NOTE" % (i + 1))
			m.noise.emit("ui_click"))
	to.add_child(_remark)


func _why(to: Control) -> void:
	to.add_child(_label(m.tr("FORM_WHY")))
	var why := OptionButton.new()
	for i in 5:
		why.add_item(m.tr("FORM_WHY_%d" % (i + 1)))
	why.add_theme_font_override(&"font", Ui.TEXT)
	why.add_theme_font_size_override(&"font_size", 30)
	why.get_popup().add_theme_font_size_override(&"font_size", 30)
	why.custom_minimum_size = Vector2(460, 56)
	why.item_selected.connect(func(_i: int) -> void: m.noise.emit("ui_click"))
	to.add_child(why)


func _ink(c: CheckBox) -> void:
	for k: StringName in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_focus_color", &"font_hover_pressed_color"]:
		c.add_theme_color_override(k, Ui.INK)


func _terms(to: Control) -> void:
	_agree = CheckBox.new()
	_agree.text = m.tr("FORM_AGREE")
	_agree.add_theme_font_override(&"font", Ui.TEXT)
	_agree.add_theme_font_size_override(&"font_size", 30)
	_ink(_agree)
	_pen = Control.new()               # room to run around in
	_pen.custom_minimum_size = Vector2(SHEET_W - 68.0, 96)
	_pen.add_child(_agree)
	_agree.position = Vector2(0, 30)
	to.add_child(_pen)
	_agree.mouse_entered.connect(dodge)
	_agree.toggled.connect(func(on: bool) -> void:
		_sign_t = 0.0 if on else -1.0
		_sign_line.queue_redraw()
		if on:
			m.noise.emit("scratch"))
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 16)
	to.add_child(row)
	row.add_child(Desk.typed(m.tr("FORM_SIGNED"), 28))
	_sign_line = MenuArt.canvas(Vector2(430, 64), _paint_signature)
	row.add_child(_sign_line)
	row.add_child(Desk.typed(m.tr("FORM_DATE"), 24, Color("7a7266")))


## The signature draws itself, the way a signature does when you aren't holding the pen.
func _paint_signature(c: Control) -> void:
	c.draw_line(Vector2(0, 58), Vector2(c.size.x, 58), Ui.INK, 3.0)
	if _sign_t < 0.0:
		return
	var pts := PackedVector2Array()
	var steps := int(110.0 * minf(_sign_t, 1.0))
	for i in steps:
		var t := i / 110.0
		pts.append(Vector2(14.0 + t * 400.0, 34.0 + sin(t * 31.0) * 20.0 * (0.4 + sin(t * 9.0) * 0.6) - t * 8.0))
	if pts.size() > 1:
		c.draw_polyline(pts, Desk.BIRO, 4.0, true)


func _buttons(to: Control) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 20)
	to.add_child(row)
	_sign_button = Desk.paper_button(m.tr("FORM_SIGN"), Color("8be3a0"), 44)
	row.add_child(_sign_button)
	m.wire(_sign_button, _submit)
	var skip := Desk.paper_button(m.tr("MT_SKIP"), Desk.STICKY, 36)
	row.add_child(skip)
	m.wire(skip, _ready_go)
	var back := Desk.paper_button(m.tr("SET_BACK"), Color("d9d3c0"), 36)
	row.add_child(back)
	m.wire(back, m.go_back)


func _submit() -> void:
	if _agree.button_pressed:
		_ready_go()
		return
	_sign_button.text = m.tr("FORM_UNSIGNED")
	m.noise.emit("error")


func _ready_go() -> void:
	m.start(true)


## The terms don't want to be agreed to. They give up after a few tries; keyboard and pad users are spared.
func dodge() -> void:
	if _dodges >= 4 or _agree.button_pressed:
		return
	_dodges += 1
	m.noise.emit("squeak")
	_agree.position = [Vector2(360, 56), Vector2(40, 0), Vector2(380, 0), Vector2(0, 30)][_dodges - 1]
	_agree.text = m.tr("FORM_DODGE_%d" % _dodges)


func _photo_box(to: Control) -> void:
	var box := Desk.sheet(Color.WHITE, {"margin": 12, "border": 4.0, "shadow": 6.0, "width": 250})
	var v := VBoxContainer.new()
	v.add_theme_constant_override(&"separation", 2)
	box.add_child(v)
	v.add_child(Desk.typed(m.tr("FORM_PHOTO"), 24, Color("7a7266")))
	var well := Control.new()
	well.custom_minimum_size = Vector2(220, 200)
	v.add_child(well)
	_figure = MenuArt.elf_figure()
	_figure.pivot_offset = Vector2(45, 214)
	_figure.position = Vector2(65, -14)
	well.add_child(_figure)
	var clip := Desk.clip(-0.1)
	clip.position = Vector2(180, -64)
	well.add_child(clip)
	_caption = Ui.label(m.tr("FORM_PENDING"), 30, Ui.INK, Ui.BOLD)
	_caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_caption.custom_minimum_size.x = 226
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_caption)
	to.add_child(box)


func tick(delta: float) -> void:
	if _tall == null:
		return
	if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and absf(_tall.value - 91.0) > 0.05:
		_tall.value = lerpf(_tall.value, 91.0, 1.0 - exp(-3.0 * delta))   # gravity, but for your self-esteem
		if absf(_tall.value - 91.0) <= 0.05:
			_tall.value = 91.0
	if _tall.value != _last_tall_val:
		_last_tall_val = _tall.value
		var cm := int(_tall.value) if _tall.value > 93.0 else -1
		if cm != _last_tall_cm:
			_last_tall_cm = cm
			var s := m.tr("FORM_CM").format({"n": cm}) if cm >= 0 else m.tr("FORM_SHORT")
			if _tall_text.text != s:
				_tall_text.text = s
		_figure.scale = Vector2.ONE * clampf(_tall.value / 170.0 * 0.72, 0.3, 0.88)
	if _sign_t >= 0.0 and _sign_t < 1.0:
		_sign_t = minf(1.0, _sign_t + delta / 0.9)
		_sign_line.queue_redraw()
