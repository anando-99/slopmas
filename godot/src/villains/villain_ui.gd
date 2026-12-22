class_name VillainUi
extends CanvasLayer
## What the visitors put on the glass: speech bubbles over their heads, subtitles on the desk, a case file on the right edge that
## says how to beat them, the sack, and the rhyme battle. Design: design/gdd/villains.md, ui-style.md

signal chosen(index: int)            ## 0 to 2: the answer the player picked

const KEYS := ["1", "2", "3"]
const PAD := ["◀", "▲", "▶"]

var camera: Camera3D
var reduced_motion := false
var lanes: Lanes
var _bubbles: Array[Dictionary] = []     ## {who, panel, tail, left}
var _sub: Control
var _sub_name: Label
var _sub_text: Label
var _sub_left := 0.0
var _pending := {}                       ## the last banner: title, job, colour; the case file is made when the tag comes
var _tag_rows := {}                      ## id -> {panel, status}
var _sack: ColorRect
var _sack_text: Label
var _sack_t := 0.0
var _battle: Control
var _b_head: Label
var _b_line: Label
var _b_opts: Array[Label] = []
var _b_bar: ProgressBar
var _b_fill_good: StyleBoxFlat
var _b_fill_bad: StyleBoxFlat
var _b_fill_is_bad := false
var _b_note: Label
var _b_open := false
var _b_ready := false


func _init() -> void:
	layer = 3
	process_mode = Node.PROCESS_MODE_PAUSABLE


func build(cam: Camera3D, reduced: bool) -> void:
	camera = cam
	reduced_motion = reduced
	lanes = Lanes.ensure(self)
	_make_subtitle()
	_sack = ColorRect.new()
	_sack.color = Color(0.03, 0.02, 0.01, 0.0)
	_sack.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sack.visible = false
	add_child(_sack)
	_sack_text = Ui.label("", 46, Color("d8b480"), Ui.BOLD, 10)
	_sack_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sack.add_child(_sack_text)
	_sack_text.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_sack_text.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_make_battle()


## The subtitle is a slip of paper in Gretchen's lane, with the speaker's name on a coloured chip.
func _make_subtitle() -> void:
	var card := Desk.sheet(Desk.PAPER, {"margin": 12, "border": 4.0, "shadow": 6.0})
	card.name = "Subtitle"
	var h := HBoxContainer.new()
	h.add_theme_constant_override(&"separation", 12)
	card.add_child(h)
	_sub_name = Ui.label("", 32, Ui.INK, Ui.BOLD)
	_sub_name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(_sub_name)
	_sub_text = Ui.label("", 30, Ui.INK, Ui.TEXT)
	_sub_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	h.add_child(_sub_text)
	card.visible = false
	_sub = card
	lanes.add(card, &"desk", self, 5)


func _make_battle() -> void:
	var sheet := Desk.sheet(Desk.PAPER, {"margin": 18, "border": 5.0, "shadow": 8.0, "width": 960.0})
	sheet.name = "Battle"
	var v := VBoxContainer.new()
	v.add_theme_constant_override(&"separation", 10)
	sheet.add_child(v)
	_b_head = Desk.typed("", 30, Color("7a2f4f"))
	_b_line = Ui.label("", 50, Ui.INK, Ui.BOLD)
	_b_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_b_line.custom_minimum_size.x = 920
	v.add_child(_b_head)
	v.add_child(_b_line)
	for i in 3:
		var row := Desk.sheet([Color("ffe9a8"), Color("cfe8ff"), Color("ffd0e0")][i], {"margin": 10, "border": 3.0, "shadow": 4.0})
		var l := Ui.label("", 34)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 880
		row.add_child(l)
		v.add_child(row)
		_b_opts.append(l)
	_b_bar = ProgressBar.new()
	_b_bar.custom_minimum_size = Vector2(920, 22)
	_b_bar.show_percentage = false
	_b_bar.max_value = 1.0
	_b_fill_good = Ui.box(Ui.GOOD, 2, 4, 4)
	_b_fill_bad = Ui.box(Ui.BAD, 2, 4, 4)
	_b_fill_is_bad = false
	_b_bar.add_theme_stylebox_override(&"background", Ui.box(Color.WHITE, 2, 4, 4))
	_b_bar.add_theme_stylebox_override(&"fill", _b_fill_good)
	v.add_child(_b_bar)
	_b_note = Ui.label("", 30, Color("7a2f4f"), Ui.BOLD)
	_b_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_b_note)
	add_child(sheet)
	_battle = sheet
	_battle.visible = false
	lanes.solid(_battle)


# ---------------------------------------------------------------- words

## A bubble over someone's head that follows them.
func say(who: Villain, text: String, secs := 3.0) -> void:
	for i in range(_bubbles.size() - 1, -1, -1):
		var b: Dictionary = _bubbles[i]
		if b.who == who:
			(b.panel as Control).queue_free()
			(b.tail as Control).queue_free()
			_bubbles.remove_at(i)
	var panel := Desk.bubble(text)
	var tail := Desk.bubble_tail()
	add_child(panel)
	add_child(tail)
	_bubbles.append({"who": who, "panel": panel, "tail": tail, "left": secs + text.length() * 0.03})
	panel.reset_size()
	subtitle(who.title, text, who.tint)


## The same words on the desk, with the speaker's name on a chip in their colour.
func subtitle(speaker: String, text: String, color: Color) -> void:
	_sub_name.text = speaker
	_sub_name.add_theme_color_override(&"font_color", Color.WHITE if color.get_luminance() < 0.45 else Ui.INK)
	var chip := StyleBoxFlat.new()
	chip.bg_color = color
	chip.border_color = Ui.INK
	chip.set_border_width_all(3)
	chip.set_corner_radius_all(8)
	chip.content_margin_left = 10.0
	chip.content_margin_right = 10.0
	_sub_name.add_theme_stylebox_override(&"normal", chip)
	_sub_text.text = text
	_sub_text.custom_minimum_size.x = clampf(Ui.TEXT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x + 4.0, 160.0, 560.0)
	_sub_left = 2.4 + text.length() * 0.05
	_sub.visible = true


## Remembered until the name tag comes a moment later, when the case file is made.
func banner(title: String, job: String, color: Color) -> void:
	_pending = {"title": title, "job": job, "color": color}


## The case file in the corner for as long as the visitor is here: who, what they do, and how to beat them.
func tag(id: String, title: String, status: String, color: Color) -> void:
	if _tag_rows.has(id):
		(_tag_rows[id].status as Label).text = status
		return
	var job: String = _pending.get("job", "") if _pending.get("title", "") == title else ""
	var key := "VIL_BEAT_" + id.to_upper()
	var beat := tr(key) if tr(key) != key else tr("UI_BEAT_DEFAULT")
	var card := Desk.sheet(Desk.MANILA, {"margin": 14, "border": 4.0, "shadow": 7.0, "width": 400.0, "fold": 20.0})
	card.name = "File_" + id
	var v := VBoxContainer.new()
	v.add_theme_constant_override(&"separation", 2)
	card.add_child(v)
	var head := HBoxContainer.new()
	head.add_theme_constant_override(&"separation", 10)
	v.add_child(head)
	var chip := Ui.label(title, 38, Color.WHITE if color.get_luminance() < 0.45 else Ui.INK, Ui.BOLD)
	var cs := StyleBoxFlat.new()
	cs.bg_color = color
	cs.border_color = Ui.INK
	cs.set_border_width_all(3)
	cs.set_corner_radius_all(8)
	cs.content_margin_left = 10.0
	cs.content_margin_right = 10.0
	chip.add_theme_stylebox_override(&"normal", cs)
	head.add_child(chip)
	var s := Ui.label(status, 26, Ui.BAD, Ui.BOLD)
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	s.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	head.add_child(s)
	if job != "":
		var j := Desk.typed(job, 22, Color("5b4a2a"))
		j.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		j.custom_minimum_size.x = 370.0
		v.add_child(j)
	v.add_child(Desk.typed(tr("UI_BEAT_HEAD"), 22, Desk.STAMP_RED))
	var b := Ui.label(beat, 28, Ui.INK, Ui.TEXT)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.custom_minimum_size.x = 370.0
	v.add_child(b)
	card.visible = true
	lanes.add(card, &"edge", self, 9)
	Desk.slide(card, Vector2(460, 0), reduced_motion)
	_tag_rows[id] = {"panel": card, "status": s}


func tag_remove(id: String) -> void:
	if _tag_rows.has(id):
		lanes.drop(_tag_rows[id].panel)
		_tag_rows.erase(id)


# ---------------------------------------------------------------- the sack

## Dark and muffled. Not fully black under reduced motion, and it never flickers.
func sack(on: bool, text := "") -> void:
	_sack_t = 0.0
	_sack.visible = on
	_sack_text.text = text
	_sack.color.a = 0.0


func in_sack() -> bool:
	return _sack.visible


# ---------------------------------------------------------------- the rhyme battle

func battle_open(head: String) -> void:
	_b_open = true
	_b_ready = false
	_b_head.text = head
	_battle.visible = true
	_b_note.text = ""
	_battle.reset_size()
	_battle.position = Vector2((get_viewport().get_visible_rect().size.x - _battle.size.x) / 2.0, 90.0)
	Ui.pop(_battle, 0.9, 0.25)


## Her line, three answers, and how many seconds there are.
func battle_round(head: String, line: String, answers: Array[String]) -> void:
	_b_head.text = head
	_b_line.text = line
	for i in 3:
		_b_opts[i].text = "[%s]  (%s)   %s" % [KEYS[i], PAD[i], answers[i]]
		(_b_opts[i].get_parent() as Control).modulate = Color.WHITE
	_b_note.text = ""
	_b_bar.value = 1.0
	_b_fill_is_bad = false
	_b_bar.add_theme_stylebox_override(&"fill", _b_fill_good)
	_b_ready = true


func battle_time(fraction: float) -> void:
	_b_bar.value = clampf(fraction, 0.0, 1.0)
	var bad := fraction <= 0.35
	if bad != _b_fill_is_bad:
		_b_fill_is_bad = bad
		_b_bar.add_theme_stylebox_override(&"fill", _b_fill_bad if bad else _b_fill_good)


## Colour the picked answer and say how it went.
func battle_result(picked: int, note: String, good: bool) -> void:
	_b_ready = false
	if picked >= 0:
		(_b_opts[picked].get_parent() as Control).modulate = Color("9dffb4") if good else Color("ff9a9a")
	_b_note.text = note


func battle_close() -> void:
	_b_open = false
	_b_ready = false
	_battle.visible = false


func is_battle() -> bool:
	return _b_open


func clear() -> void:
	for b in _bubbles:
		(b.panel as Control).queue_free()
		(b.tail as Control).queue_free()
	_bubbles.clear()
	for id: String in _tag_rows.keys():
		tag_remove(id)
	_sub.visible = false
	_pending = {}
	sack(false)
	battle_close()


## The boxes of the bubbles on the glass now (for tests and for anything that wants to keep clear of them).
func bubble_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for b in _bubbles:
		if (b.panel as Control).visible:
			out.append(Rect2((b.panel as Control).position, (b.panel as Control).size))
	return out


# ---------------------------------------------------------------- every frame

func _input(event: InputEvent) -> void:
	if not _b_ready:
		return
	for i in 3:
		if event.is_action_pressed(&"rhyme_%d" % (i + 1)):
			get_viewport().set_input_as_handled()
			chosen.emit(i)
			return


func _process(delta: float) -> void:
	_sub_left -= delta
	_sub.visible = _sub_left > 0.0 and _sub.visible
	if _sack.visible:
		_sack_t += delta
		_sack.color.a = minf(_sack_t * 3.0, 1.0) * (0.86 if reduced_motion else 0.97)
		if not reduced_motion:
			_sack_text.position.y = sin(_sack_t * 6.0) * 10.0
	for i in range(_bubbles.size() - 1, -1, -1):
		var b: Dictionary = _bubbles[i]
		b.left = float(b.left) - delta
		var panel := b.panel as Control
		var tail := b.tail as Control
		if float(b.left) <= 0.0 or not is_instance_valid(b.who) or camera == null:
			panel.queue_free()
			tail.queue_free()
			_bubbles.remove_at(i)
			continue
		var at: Vector3 = (b.who as Villain).bubble_point()
		var behind := camera.is_position_behind(at)
		panel.visible = not behind
		tail.visible = not behind
		if behind:
			continue
		var p := camera.unproject_position(at)
		var size := panel.size
		var r := lanes.place(b.who, Rect2(Vector2(p.x - size.x / 2.0, p.y - size.y - 44.0), size))
		panel.position = r.position
		tail.position = Vector2(clampf(p.x, r.position.x + 24.0, r.end.x - 64.0), r.end.y - 5.0)
