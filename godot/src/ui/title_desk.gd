class_name TitleDesk
extends RefCounted
## The title screen: a job ad, your folder, sticky notes and a resignation letter on a desk, under a bouncing logo.
## Leave it alone and Gretchen notices, then the workshop behind it starts to misbehave.

const BEAT := 60.0 / 140.0         ## the title music is 140 bpm
const WORD := "SLOPMAS"
const COLOURS := [Color("ff3a48"), Color("3dff8a"), Color.WHITE]
## Seconds without a press -> what the workshop does about it.
const IDLE := [[14.0, ""], [26.0, "toy"], [42.0, "peek"], [60.0, "toy"], [85.0, ""], [110.0, "peek"], [140.0, "toy"], [175.0, ""]]
const SPOTS := [Vector2(70, 720), Vector2(400, 780), Vector2(640, 700), Vector2(110, 890), Vector2(430, 910), Vector2(700, 880)]     ## below the extra shifts

var m: Menu
var _stage: Control
var _letters: Array[Label] = []
var _base: Array[float] = []
var _eyes: Array[Control] = []
var _tag: Label
var _tag_left := 6.0
var _idle := 0.0
var _level := -1
var _notes: Array[Control] = []
var _letter: Button                ## the resignation letter
var _letter_paper: Control
var _letter_label: Label
var _last_mouse := Vector2(-1e9, -1e9)


func _init(menu: Menu) -> void:
	m = menu


func build(stage: Control, has_save: bool, career: Career, rank: int) -> void:
	_stage = stage
	_logo()
	var ad := _ad(has_save)
	var skip: Button = null
	var settings: Button
	var ach: Button = null
	var main_button: Button = ad
	if has_save and career != null:
		main_button = _folder(career, rank)
	else:
		skip = _object(Vector2(1530, 70), Vector2(340, 215), 0.045, _sticky(m.tr("MT_SKIP"), m.tr("MT_SKIP_SMALL"), Desk.STICKY, 56), func() -> void: m.start(true), m.tr("MT_SKIP"))
	settings = _object(Vector2(1530, 330 if not has_save else 60), Vector2(340, 118), -0.03, _sticky(m.tr("MENU_SETTINGS"), m.tr("MT_SETTINGS_SMALL"), Desk.STICKIES[1], 46), func() -> void: m.options("title"), m.tr("MENU_SETTINGS"))
	if m.achievements != null:
		ach = _object(Vector2(1530, 480 if not has_save else 210), Vector2(340, 118), 0.025, _sticky(m.tr("MENU_ACHIEVEMENTS"), m.tr("MT_ACH_SMALL"), Desk.STICKIES[2], 46), m.show_achievements, m.tr("MENU_ACHIEVEMENTS"))
	var file: Button = null
	if m.file.is_valid():
		file = _object(Vector2(1530, 360 if has_save else 630), Vector2(340, 118), -0.02, _sticky(m.tr("MT_FILE"), m.tr("MT_FILE_SMALL"), Desk.STICKIES[3], 46), m.file, m.tr("MT_FILE"))
	_resignation(has_save)
	var picks := _picker()
	var small := Ui.label(m.tr("MENU_SMALL"), 24, Color.WHITE, Ui.TEXT, 8)
	small.position = Vector2(1860 - 740, 1040)
	small.custom_minimum_size.x = 740
	small.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	stage.add_child(small)
	if not has_save:
		var watching := Desk.sticky(m.tr("MT_WATCHING"), 34, Desk.STICKIES[1], 250)
		watching.position = Vector2(1580, 770)
		watching.rotation = -0.05
		stage.add_child(watching)
	m.noise.emit("paper")
	Desk.deal(stage.get_children().slice(_letters.size()).filter(func(c: Node) -> bool: return c != small), m.still(), 0.09)
	m._first(main_button)
	_link(main_button, skip, settings, ach, ad if has_save else null, file)
	_link_picker(picks, main_button)


## Arrow keys and the d-pad: the big object on the left, the notes in a column on the right, the letter below.
func _link(main_button: Button, skip: Button, settings: Button, ach: Button, ad: Button, file: Button = null) -> void:
	var column: Array[Button] = [skip, settings, ach, file]
	column = column.filter(func(b: Button) -> bool: return b != null)
	for i in column.size():
		column[i].focus_neighbor_left = main_button.get_path()
		column[i].focus_neighbor_right = column[i].get_path()
		column[i].focus_neighbor_top = column[maxi(i - 1, 0)].get_path()
		column[i].focus_neighbor_bottom = (column[i + 1] if i + 1 < column.size() else _letter).get_path()
	main_button.focus_neighbor_right = column[0].get_path()
	main_button.focus_neighbor_bottom = (ad if ad != null else _letter).get_path()
	if ad != null:
		ad.focus_neighbor_top = main_button.get_path()
		ad.focus_neighbor_bottom = _letter.get_path()
		ad.focus_neighbor_right = column[0].get_path()
		ad.focus_neighbor_left = ad.get_path()
		_letter.focus_neighbor_top = ad.get_path()
	main_button.focus_neighbor_top = main_button.get_path()
	main_button.focus_neighbor_left = main_button.get_path()
	if ad == null:
		_letter.focus_neighbor_top = main_button.get_path()
	_letter.focus_neighbor_right = column[column.size() - 1].get_path()
	_letter.focus_neighbor_left = _letter.get_path()
	_letter.focus_neighbor_bottom = _letter.get_path()


func _object(at: Vector2, size: Vector2, tilt: float, paper: Control, act: Callable, name: String) -> Button:
	var b := Desk.object(size, tilt, m.still(), name)
	b.position = at
	paper.rotation = 0.0
	paper.size = size
	b.add_child(paper)
	m.wire(b, act)
	_stage.add_child(b)
	return b


func _sticky(head: String, small: String, color: Color, size: int) -> Control:
	var s := Desk.sheet(color, {"margin": 16, "fold": 24.0, "border": 3.0, "shadow": 6.0})
	var v := VBoxContainer.new()
	v.add_theme_constant_override(&"separation", -4)
	s.add_child(v)
	v.add_child(Ui.label(head, size, Ui.INK, Ui.BOLD))
	var l := Ui.label(small, 24, Color("4a4256"))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 290
	v.add_child(l)
	return s


# ---------------------------------------------------------------- the extra shifts

## Overtime and the shift of the day, as two notes under the logo: far from the big button, but never hidden. A locked one says what unlocks it.
func _picker() -> Array[Button]:
	var out: Array[Button] = []
	var main := m.get_parent() as Main
	if main == null or main.modes == null:
		return out
	var f: Dictionary = main.modes.title_facts()
	var ot: Dictionary = f.overtime
	var dy: Dictionary = f.daily
	var best := m.tr("OT_BEST").format({"n": Hud._commas(int(ot.best))}) if int(ot.best) >= 0 else m.tr("OT_NO_BEST")
	out.append(_pick(Vector2(70, 490), Vector2(430, 190), -0.03, "OVERTIME", m.tr("OT_TITLE"), m.tr("OT_LOCKED_SMALL") if ot.locked else best + "\n" + m.tr("OT_SMALL"),
		Desk.STICKIES[1], ot.locked, ot.new, func() -> void: m.mode_chosen.emit("overtime", "")))
	var line: String = m.tr("DY_DONE") if dy.met else m.tr("DY_SMALL")
	out.append(_pick(Vector2(550, 510), Vector2(430, 190), 0.025, "SHIFT_OF_THE_DAY", m.tr("DY_TITLE"), m.tr("DY_LOCKED_SMALL") if dy.locked else dy.title + "\n" + line,
		Desk.STICKIES[2], dy.locked, dy.new, func() -> void: m.mode_chosen.emit("daily", "")))
	return out


func _pick(at: Vector2, size: Vector2, tilt: float, name: String, head: String, small: String, color: Color, locked: bool, fresh: bool, act: Callable) -> Button:
	var paper := _sticky(head, small, Color("cfc9bc") if locked else color, 44)
	var b := _object(at, size, tilt, paper, (func() -> void: m.noise.emit("nope")) if locked else act, name)
	if locked:
		var lock := Desk.stamp(m.tr("OT_LOCKED"), 34, Desk.STAMP_RED, 0.12)
		lock.position = Vector2(size.x - 170, -22)
		b.add_child(lock)
	elif fresh:
		var tag := Desk.stamp(m.tr("MD_NEW"), 34, Desk.STAMP_RED, 0.14)
		tag.position = Vector2(size.x - 120, -24)
		b.add_child(tag)
	return b


func _link_picker(picks: Array[Button], main_button: Button) -> void:
	if picks.is_empty():
		return
	for b in picks:
		b.focus_neighbor_top = b.get_path()
		b.focus_neighbor_bottom = b.get_path()
	picks[0].focus_neighbor_left = picks[0].get_path()
	picks[0].focus_neighbor_right = picks[1].get_path()
	picks[1].focus_neighbor_left = picks[0].get_path()
	picks[1].focus_neighbor_right = main_button.get_path()
	main_button.focus_neighbor_left = picks[1].get_path()


# ---------------------------------------------------------------- logo

func _logo() -> void:
	var x := 90.0
	for i in WORD.length():
		var l := Ui.label(WORD[i], 250, COLOURS[i % 3], Ui.BOLD, 44)
		l.add_theme_color_override(&"font_shadow_color", Color(Ui.INK, 0.7))
		l.add_theme_constant_override(&"shadow_offset_x", 12)
		l.add_theme_constant_override(&"shadow_offset_y", 12)
		l.position = Vector2(x, 20)
		l.size = l.get_minimum_size()
		l.pivot_offset = l.size / 2.0
		_stage.add_child(l)
		_letters.append(l)
		_base.append(l.position.y)
		x += l.size.x - 8.0
		if WORD[i] in ["A", "O"]:      # the round letters get eyes
			var eyes := MenuArt.canvas(l.size, _paint_eyes)
			l.add_child(eyes)
			_eyes.append(eyes)
	_tag = Ui.label(m.line.call("TAGLINE"), 46, Ui.INK, Ui.BOLD)
	var ribbon := Desk.sheet(Desk.MANILA, {"margin": 14, "border": 4.0, "shadow": 7.0})
	ribbon.add_child(_tag)
	ribbon.position = Vector2(120, 330)
	ribbon.rotation = -0.03
	_stage.add_child(ribbon)
	Desk.pin(ribbon, Desk.tape(110, -0.5), Vector2(-30, 8))


## Two googly eyes in the A, looking at the mouse.
func _paint_eyes(c: Control) -> void:
	var look := (c.get_global_mouse_position() - c.global_position - c.size / 2.0)
	for at: Vector2 in [Vector2(0.4, 0.62), Vector2(0.62, 0.62)]:
		var centre := c.size * at
		c.draw_circle(centre, 17.0, Ui.INK)
		c.draw_circle(centre, 14.0, Color.WHITE)
		c.draw_circle(centre + look.normalized() * minf(look.length() * 0.05, 6.0), 7.0, Ui.INK)


# ---------------------------------------------------------------- the desk

func _ad(has_save: bool) -> Button:
	var size := Vector2(480, 380 if has_save else 500)
	var at := Vector2(1000, 560) if has_save else Vector2(1000, 50)
	var s := Desk.sheet(Desk.PAPER, {"margin": 22, "ring": 60.0, "ring_at": Vector2(0.8, 0.86)})
	var v := VBoxContainer.new()
	v.add_theme_constant_override(&"separation", 0)
	s.add_child(v)
	v.add_child(Desk.typed(m.tr("MT_AD_CODE"), 24, Color("7a7266")))
	v.add_child(Ui.label(m.tr("MT_AD_HEAD"), 80, Ui.BAD, Ui.BOLD))
	if not has_save:
		v.add_child(Ui.label(m.tr("MT_AD_SUB"), 46, Ui.INK, Ui.BOLD))
		for i in 3:
			var b := Desk.typed(m.tr("MT_AD_%d" % (i + 1)), 26)
			b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			b.custom_minimum_size.x = 430
			v.add_child(b)
		var gap := Control.new()
		gap.custom_minimum_size.y = 14
		v.add_child(gap)
	var apply := PanelContainer.new()
	apply.add_theme_stylebox_override(&"panel", Ui.box(Ui.GOOD, 8, 4, 3))
	apply.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var al := Ui.label(m.tr("MENU_NEW" if not has_save else "MT_AD_NEW"), 54, Color.WHITE, Ui.BOLD, 8)
	al.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	apply.add_child(al)
	v.add_child(apply)
	v.add_child(MenuArt.canvas(Vector2(430, 50), func(c: Control) -> void:     # tear-off tabs, mostly torn off
		for i in 7:
			var x := i * 61.0
			c.draw_rect(Rect2(x + 2, 10, 56, 40), Ui.INK, false, 3.0)
			if i != 2:
				c.draw_rect(Rect2(x + 5, 13, 50, 34), Color(Desk.PAPER.darkened(0.04)))
		c.draw_dashed_line(Vector2(0, 10), Vector2(430, 10), Ui.INK, 3.0, 8.0)))
	var me: Array[Button] = []
	var act := func() -> void:
		if has_save:
			m.twice(me[0], m.tr("MENU_NEW_SURE"), m.application, al)
		else:
			m.application()
	var b := _object(at, size, 0.02, s, act, m.tr("MENU_NEW"))
	me.append(b)
	var tape := Desk.tape(120, 0.4)
	tape.position = Vector2(size.x - 150, -16)
	b.add_child(tape)
	return b


func _folder(career: Career, rank: int) -> Button:
	var size := Vector2(500, 400)
	var s := Desk.sheet(Desk.MANILA, {"margin": 22, "border": 5.0, "shadow": 9.0})
	var v := VBoxContainer.new()
	v.add_theme_constant_override(&"separation", 2)
	s.add_child(v)
	var pad := Control.new()
	pad.custom_minimum_size.y = 26
	v.add_child(pad)
	v.add_child(Desk.typed(m.tr("MT_FOLDER_HEAD"), 26, Color("5a4a30")))
	var day := m.tr("MT_FOLDER_DAY").format({"day": m.tr("DAY_%d" % mini(career.day, 4)), "week": career.week + 1})
	v.add_child(Desk.typed(day, 28))
	v.add_child(Desk.typed(m.tr("MT_FOLDER_AURA").format({"n": Hud._commas(career.aura)}), 28))
	var r := Desk.typed(m.tr("MT_FOLDER_RANK").format({"rank": m.tr("AURA_RANK_%d" % rank)}), 28)
	r.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	r.custom_minimum_size.x = 300
	v.add_child(r)
	if career.mine:
		v.add_child(Desk.typed(m.tr("MT_FOLDER_MINE"), 26, Desk.STAMP_RED))
	var grow := Control.new()
	grow.custom_minimum_size.y = 20
	v.add_child(grow)
	var go := Ui.label(m.tr("MENU_CONTINUE"), 50, Ui.GOOD, Ui.BOLD, 0)
	go.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	go.custom_minimum_size.x = 300
	v.add_child(go)
	var b := _object(Vector2(1000, 90), size, -0.02, s, func() -> void: m.start(false), m.tr("MENU_CONTINUE"))
	var tab := Desk.sheet(Desk.MANILA, {"margin": 10, "border": 4.0, "shadow": 0.0})
	tab.add_child(Ui.label(m.tr("FORM_YOU"), 36, Ui.INK, Ui.BOLD))
	tab.position = Vector2(34, -50)
	tab.rotation = 0.0
	b.add_child(tab)
	var photo := Desk.sheet(Color.WHITE, {"margin": 8, "border": 3.0, "shadow": 5.0})
	photo.add_child(MenuArt.elf_head(120, MenuArt.HAT, -1 if career.mine else 0))
	photo.position = Vector2(size.x - 190, -36)
	photo.rotation = 0.07
	b.add_child(photo)
	var clip := Desk.clip(0.15)
	clip.position = Vector2(size.x - 120, -58)
	b.add_child(clip)
	return b


func _resignation(has_save: bool) -> void:
	var size := Vector2(440, 300)
	var at := Vector2(1030, 700) if not has_save else Vector2(1480, 520)
	_letter_paper = Desk.sheet(Desk.PAPER, {"margin": 20, "ruled": 34.0, "fold": 30.0})
	var v := VBoxContainer.new()
	v.add_theme_constant_override(&"separation", 0)
	_letter_paper.add_child(v)
	v.add_child(Desk.typed(m.tr("MT_QUIT_HEAD"), 24, Color("7a7266")))
	_letter_label = Desk.typed(m.tr("MT_QUIT_BODY"), 26)
	_letter_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_letter_label.custom_minimum_size.x = 390
	v.add_child(_letter_label)
	v.add_child(Ui.label(m.tr("MENU_QUIT"), 56, Ui.BAD, Ui.BOLD))
	_letter = _object(at, size, -0.035, _letter_paper, _quit, m.tr("MENU_QUIT"))


## The first one rips. She has more copies.
func _quit() -> void:
	if m._sure.has(_letter):
		m.get_tree().quit()
		return
	m._sure[_letter] = true
	m.noise.emit("paper")
	_letter_label.text = m.tr("MENU_QUIT_SURE")
	if m.still():
		return
	var tw := _letter.create_tween()
	tw.tween_property(_letter, "rotation", 0.5, 0.12)
	tw.parallel().tween_property(_letter, "position:y", _letter.position.y + 90.0, 0.12)
	tw.tween_property(_letter, "rotation", -0.035, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(_letter, "position:y", _letter.position.y, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# ---------------------------------------------------------------- the waiting

func touched() -> void:
	_idle = 0.0
	if _level < 0:
		return
	_level = -1
	for n in _notes:
		n.queue_free()
	_notes.clear()
	for l in _letters:
		l.rotation = 0.0
	m.noise.emit("squeak")


func tick(delta: float) -> void:
	var beat := fmod(m._time, BEAT) / BEAT
	var pulse := exp(-beat * 6.0)
	var fall := clampf((_idle - IDLE[4][0]) / 60.0, 0.0, 1.0)
	for i in _letters.size():
		var l := _letters[i]
		var sway := 0.0 if m.still() else sin(m._time * 2.2 + i * 0.7) * 0.03
		l.scale = Vector2.ONE * (1.0 + (0.0 if m.still() else 0.1 * pulse * (1.0 + 0.2 * (i % 2))))
		l.rotation = sway + (0.0 if m.still() else (-1 if i % 2 == 0 else 1) * fall * 0.6 * minf(1.0, fall * 7.0 - i * 0.5))
		l.position.y = _base[i] + (0.0 if m.still() else pow(clampf(fall * 7.0 - i, 0.0, 1.0), 2.0) * 900.0)
	if _stage != null:
		var mouse := _stage.get_global_mouse_position()
		if mouse != _last_mouse:
			_last_mouse = mouse
			for e in _eyes:
				e.queue_redraw()
	_tag_left -= delta
	if _tag_left <= 0.0:
		_tag_left = 6.5
		_tag.text = m.line.call("TAGLINE")
	_idle += delta
	while _level + 1 < IDLE.size() and _idle >= IDLE[_level + 1][0]:
		_level += 1
		_complain(_level, IDLE[_level][1])


func _complain(level: int, antic: String) -> void:
	var text := m.tr("MT_IDLE_%d" % (level + 1))
	if m.antic.is_valid():
		if antic != "":
			m.antic.call(antic, "")
		m.antic.call("say", text)
	var note := Desk.sticky(text, 30, Desk.STICKIES[level % 4], 330)
	note.position = SPOTS[level % SPOTS.size()]
	note.rotation = (-0.06 if level % 2 == 0 else 0.05)
	_stage.add_child(note)
	_notes.append(note)
	m.noise.emit("peel")
	Desk.slam(note, m.still(), 0.12)
