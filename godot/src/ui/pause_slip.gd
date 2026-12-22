class_name PauseSlip
extends RefCounted
## The pause screen: an out-of-office slip with the day so far, and a laminated cheat sheet of controls.

const KEYS := [["W A S D", "CTL_WALK"], ["MOUSE", "CTL_LOOK"], ["LEFT CLICK", "CTL_USE"], ["RIGHT CLICK", "CTL_THROW"], ["WHEEL", "CTL_FAR"],
	["R (HOLD)", "CTL_TURN"], ["G", "CTL_TAPE"], ["E", "CTL_WIND"], ["F", "CTL_STAMP"], ["ESC", "CTL_PAUSE"]]
const PAD := [["L STICK", "CTL_WALK"], ["R STICK", "CTL_LOOK"], ["A", "CTL_USE"], ["RB", "CTL_THROW"], ["D-PAD ↑↓", "CTL_FAR"],
	["LB (HOLD)", "CTL_TURN"], ["X", "CTL_TAPE"], ["Y", "CTL_WIND"], ["B", "CTL_STAMP"], ["START", "CTL_PAUSE"]]


static func build(m: Menu, stage: Control) -> void:
	var facts: Dictionary = m.brief.call() if m.brief.is_valid() else {}
	_slip(m, stage, facts)
	_cheat_sheet(m, stage)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 24)
	row.position = Vector2(110, 860)
	stage.add_child(row)
	var back := Desk.paper_button(m.tr("PAUSE_RESUME"), Color("8be3a0"), 48)
	var settings := Desk.paper_button(m.tr("MENU_SETTINGS"), Color("9fc3ff"), 40)
	var leave := Desk.paper_button(m.tr("PAUSE_TITLE_SCREEN"), Color("ffb0a8"), 40)
	for b: Button in [back, settings, leave]:
		row.add_child(b)
	if m.file.is_valid():
		var file := Desk.paper_button(m.tr("PG_PAUSE_FILE"), Color("ffe14d"), 40)
		row.add_child(file)
		m.wire(file, m.file)
	m.wire(back, func() -> void: m.resumed.emit())
	m.wire(settings, m.options.bind("pause"))
	m.wire(leave, func() -> void: m.twice(leave, m.tr("PAUSE_TITLE_SURE"), func() -> void: m.left_to_title.emit()))
	m._finish(back)


static func _slip(m: Menu, stage: Control, f: Dictionary) -> void:
	var s := Desk.sheet(Desk.PAPER, {"margin": 28, "width": 660.0, "ruled": 38.0, "fold": 36.0, "ring": 52.0, "ring_at": Vector2(0.86, 0.1)})
	var v := VBoxContainer.new()
	v.add_theme_constant_override(&"separation", 2)
	s.add_child(v)
	v.add_child(Desk.typed(m.tr("PAUSE_CODE"), 24, Color("7a7266")))
	v.add_child(Ui.label(m.tr("PAUSE_TITLE"), 84, Ui.BAD, Ui.BOLD))
	var back_at := Desk.typed(m.line.call("PAUSE_LINE"), 26, Color("4a4256"))
	back_at.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	back_at.custom_minimum_size.x = 600
	v.add_child(back_at)
	var gap := Control.new()
	gap.custom_minimum_size.y = 12
	v.add_child(gap)
	v.add_child(Desk.typed(_leader(m.tr("PAUSE_DAY"), m.tr("DAY_%d" % clampi(int(f.get("day", 0)), 0, 4)) + " W" + str(int(f.get("week", 1)))), 26))
	var goal := Desk.typed(m.tr("PAUSE_GOAL").format({"goal": f.get("goal", "")}), 26, Desk.BIRO)
	goal.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	goal.custom_minimum_size.x = 600
	v.add_child(goal)
	v.add_child(Desk.typed(m.tr("PAUSE_SO_FAR"), 26, Color("7a7266")))
	for k: Array in [["PAUSE_OK", "%d / %d" % [int(f.get("accepted", 0)), int(f.get("quota", 0))]], ["PAUSE_REJECTED", str(int(f.get("rejected", 0)))],
			["PAUSE_GRINDER", str(int(f.get("wasted", 0)))], ["PAUSE_FALLS", str(int(f.get("falls", 0)))], ["PAUSE_STOLEN", str(int(f.get("stolen", 0)))],
			["PAUSE_AURA", Hud._commas(int(f.get("aura", 0)))]]:
		v.add_child(Desk.typed(_leader(m.tr(k[0]), k[1]), 26))
	var sign := Desk.typed(m.tr("PAUSE_SIGNED"), 24, Color("7a7266"))
	v.add_child(sign)
	s.position = Vector2(110, 100)
	s.rotation = -0.015
	stage.add_child(s)
	Desk.pin(s, Desk.tape(130, -0.35), Vector2(300, -14))


static func _leader(label: String, value: String, width := 36) -> String:
	return label + " " + ".".repeat(maxi(2, width - label.length() - value.length() - 2)) + " " + value


static func _cheat_sheet(m: Menu, stage: Control) -> void:
	var s := Desk.sheet(Color("eaf3ff"), {"margin": 28, "width": 1000.0, "border": 5.0})
	var v := VBoxContainer.new()
	v.add_theme_constant_override(&"separation", 6)
	s.add_child(v)
	v.add_child(Ui.label(m.tr("CTL_TITLE"), 60, Color("2440b8"), Ui.BOLD))
	v.add_child(Desk.typed(m.tr("CTL_SMALL"), 24, Color("5a5266")))
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override(&"separation", 36)
	v.add_child(cols)
	for c: Array in [[m.tr("CTL_KEYS"), KEYS], [m.tr("CTL_PAD"), PAD]]:
		var col := VBoxContainer.new()
		col.add_theme_constant_override(&"separation", 6)
		col.custom_minimum_size.x = 450
		cols.add_child(col)
		col.add_child(Ui.label(c[0], 38, Ui.INK, Ui.BOLD))
		for r: Array in c[1]:
			col.add_child(_row(m, r[0], m.tr(r[1])))
	s.position = Vector2(830, 80)
	s.rotation = 0.012
	stage.add_child(s)
	Desk.pin(s, Desk.tape(120, 0.45), Vector2(900, -14))


static func _row(m: Menu, key: String, what: String) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override(&"separation", 14)
	var cap := PanelContainer.new()
	cap.add_theme_stylebox_override(&"panel", Ui.box(Color.WHITE, 6, 3, 6))
	cap.custom_minimum_size.x = 170
	cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var k := Ui.label(key, 28, Ui.INK, Ui.BOLD)
	k.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cap.add_child(k)
	h.add_child(cap)
	h.add_child(Ui.label(what, 30, Ui.INK))
	return h
