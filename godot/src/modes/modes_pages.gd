class_name ModesPages
extends RefCounted
## The full screens of the modes, all objects on Gretchen's desk: the Overtime report, the shift of the day with its calendar,
## and the daily result card. Each is built in a stage the Menu opened. Design: design/gdd/modes.md

const MEDAL_COLORS := [Color("c27a3e"), Color("8f9aa8"), Color("d9a400"), Color("3fb0e8")]
const GRID := {"B": Color("30c060"), "C": Color("f2c21a"), "R": Color("e0475a")}


static func _row(left: String, right: String, size := 28, color := Ui.INK) -> Control:
	var h := HBoxContainer.new()
	var a := Desk.typed(left, size, color)
	a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(a)
	h.add_child(Desk.typed(right, size, color))
	return h


static func _wrap(l: Label, width: float) -> Label:
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = width
	return l


# ---------------------------------------------------------------- Overtime

## `r`: {score, secs, toys, perfect, absurd, epitaph, medal, place (-1 not in the table), best_before (score or -1), next (score of the next medal or 0)}.
## `table`: the saved best runs. `medals`: [[id, score]...].
static func overtime_over(m: Menu, stage: Control, r: Dictionary, table: Array, medals: Array, again: Callable, leave: Callable) -> void:
	var paper := Desk.sheet(Desk.PAPER, {"margin": 30, "width": 820.0, "ruled": 46.0, "ring": 58.0, "ring_at": Vector2(0.9, 0.08), "fold": 34.0})
	var v := VBoxContainer.new()
	v.add_theme_constant_override(&"separation", 0)
	paper.add_child(v)
	v.add_child(Desk.typed(m.tr("OT_RES_HEAD"), 24, Color("7a7266")))
	v.add_child(Ui.label(Hud._commas(int(r.score)), 150, Ui.INK, Ui.BOLD))
	v.add_child(Desk.typed(m.tr("OT_RES_SCORE"), 28, Color("7a7266")))
	var gap := Control.new()
	gap.custom_minimum_size.y = 12
	v.add_child(gap)
	var rows := VBoxContainer.new()
	rows.custom_minimum_size.x = 440.0      # the medal lies to the right of the numbers
	v.add_child(rows)
	rows.add_child(_row(m.tr("OT_RES_TIME"), ModesUi.clock(float(r.secs))))
	rows.add_child(_row(m.tr("OT_RES_TOYS"), str(int(r.toys))))
	rows.add_child(_row(m.tr("OT_RES_PERFECT"), str(int(r.perfect))))
	rows.add_child(_row(m.tr("OT_RES_ABSURD"), str(int(r.absurd))))
	if int(r.next) > 0:
		v.add_child(Desk.typed(m.tr("OT_RES_MEDAL_NEXT").format({"n": Hud._commas(int(r.next))}), 24, Color("7a7266")))
	paper.position = Vector2(80, 70)
	paper.rotation = -0.012
	stage.add_child(paper)
	var medal := int(r.medal)
	if medal >= 0:
		var id := String(medals[medal][0]).to_upper()
		var st := Desk.stamp(m.tr("MEDAL_STAMP_" + id), 72, MEDAL_COLORS[medal], 0.1)
		st.position = Vector2(560, 120)
		stage.add_child(st)
		var name := Desk.sticky(m.tr("MEDAL_" + id), 30, Desk.STICKIES[3], 300)
		name.position = Vector2(560, 205)
		name.rotation = 0.04
		stage.add_child(name)
	else:
		var none := Desk.sticky(m.tr("OT_RES_MEDAL_NONE"), 28, Desk.STICKIES[0], 300)
		none.position = Vector2(560, 150)
		none.rotation = 0.04
		stage.add_child(none)
	var grave := Desk.sheet(Color("e9e4d6"), {"margin": 20, "width": 760.0, "border": 5.0, "shadow": 9.0})
	var gv := VBoxContainer.new()
	grave.add_child(gv)
	gv.add_child(Desk.typed(m.tr("OT_RES_EPITAPH"), 24, Color("7a7266")))
	gv.add_child(_wrap(Ui.label(m.tr(String(r.epitaph)), 54, Ui.INK, Ui.BOLD), 720.0))
	grave.position = Vector2(110, 660)
	grave.rotation = 0.008
	stage.add_child(grave)
	# the table
	var tab := Desk.sheet(Desk.MANILA, {"margin": 26, "width": 840.0, "border": 5.0, "shadow": 10.0})
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override(&"separation", 4)
	tab.add_child(tv)
	tv.add_child(Ui.label(m.tr("OT_RES_TABLE"), 52, Ui.INK, Ui.BOLD))
	for i in table.size():
		var e: Dictionary = table[i]
		var mine := i == int(r.place)
		var row := HBoxContainer.new()
		row.add_theme_constant_override(&"separation", 14)
		var rank := Desk.typed("%d." % (i + 1), 30, Desk.STAMP_RED if mine else Ui.INK)
		rank.custom_minimum_size.x = 44
		row.add_child(rank)
		var col := VBoxContainer.new()
		col.add_theme_constant_override(&"separation", -4)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var head := HBoxContainer.new()
		var sc := Ui.label(Hud._commas(int(e.score)), 38, Desk.STAMP_RED if mine else Ui.INK, Ui.BOLD)
		sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.add_child(sc)
		head.add_child(Desk.typed("%s   %s" % [ModesUi.clock(float(e.secs)), m.tr("MEDAL_STAMP_" + String(medals[int(e.medal)][0]).to_upper()) if int(e.medal) >= 0 else ""], 24, Color("5a4a30")))
		col.add_child(head)
		if String(e.epitaph) != "":
			col.add_child(_wrap(Desk.typed(m.tr(String(e.epitaph)), 24, Color("5a4a30")), 700.0))
		row.add_child(col)
		tv.add_child(row)
	if table.is_empty():
		tv.add_child(Desk.typed(m.tr("OT_RES_EMPTY"), 28))
	tab.position = Vector2(1000, 90)
	tab.rotation = 0.012
	stage.add_child(tab)
	if int(r.place) == 0:
		var nb := Desk.stamp(m.tr("OT_RES_NEW_BEST"), 68, Desk.STAMP_GREEN, -0.1)
		nb.position = Vector2(1400, 870)
		stage.add_child(nb)
	var go := Desk.paper_button(m.tr("OT_RES_AGAIN"), Color("8be3a0"), 100)
	go.position = Vector2(1000, 830)
	stage.add_child(go)
	m.wire(go, again)
	var back := Desk.paper_button(m.tr("OT_RES_TITLE"), Color("d9d3c0"), 36)
	back.position = Vector2(1560, 980)
	stage.add_child(back)
	m.wire(back, leave)
	go.focus_neighbor_bottom = back.get_path()
	go.focus_neighbor_right = back.get_path()
	back.focus_neighbor_top = go.get_path()
	back.focus_neighbor_left = go.get_path()
	m._finish(go)


# ---------------------------------------------------------------- the shift of the day

## `d`: {day (Daily.make), title, twists: [{title, text}], goal_text, record (saved result or {}), date, today, cal: [{date, state: "future" | "locked" | "open" | "done" | "met", today}], names}.
static func daily(m: Menu, stage: Control, d: Dictionary, start: Callable, pick: Callable, leave: Callable) -> void:
	var paper := Desk.sheet(Desk.PAPER, {"margin": 30, "width": 800.0, "ruled": 46.0, "ring": 58.0, "ring_at": Vector2(0.92, 0.06), "fold": 34.0})
	var v := VBoxContainer.new()
	v.add_theme_constant_override(&"separation", 2)
	paper.add_child(v)
	v.add_child(Desk.typed("%s  %s" % [m.tr("DY_HEAD"), d.date_text], 24, Color("7a7266")))
	v.add_child(_wrap(Ui.label(d.title, 70, Ui.BAD, Ui.BOLD), 740.0))
	v.add_child(Desk.typed(m.tr("DY_NUMBER").format({"n": d.day.number}), 26, Color("7a7266")))
	for t: Dictionary in d.twists:
		if d.twists.size() > 1:
			v.add_child(_wrap(Ui.label(t.title, 40, Ui.INK, Ui.BOLD), 740.0))
		v.add_child(_wrap(Desk.typed(t.text, 26, Color("4a4256")), 740.0))
	var gap := Control.new()
	gap.custom_minimum_size.y = 14
	v.add_child(gap)
	v.add_child(Desk.typed(m.tr("DY_GOAL"), 24, Color("7a7266")))
	v.add_child(_wrap(Ui.label(d.goal_text, 46, Desk.BIRO, Ui.BOLD), 740.0))
	v.add_child(Desk.typed(m.tr("DY_SECONDS").format({"n": int(d.day.seconds)}), 24, Color("7a7266")))
	paper.position = Vector2(70, 60)
	paper.rotation = -0.012
	stage.add_child(paper)
	var rec: Dictionary = d.record
	if not rec.is_empty():
		var st := Desk.stamp(m.tr("DY_RES_STAMP_MET" if rec.met else "DY_RES_STAMP_MISS"), 64, Desk.STAMP_GREEN if rec.met else Desk.STAMP_RED, 0.1)
		st.position = Vector2(480, 640)
		stage.add_child(st)
	var go := Desk.paper_button(m.tr("DY_CLOCK_IN"), Color("8be3a0"), 90)
	go.position = Vector2(90, 810)
	stage.add_child(go)
	m.wire(go, start)
	var back := Desk.paper_button(m.tr("DY_BACK"), Color("d9d3c0"), 36)
	back.position = Vector2(90, 980)
	stage.add_child(back)
	m.wire(back, leave)
	# the calendar
	var cal := Desk.sheet(Desk.MANILA, {"margin": 24, "border": 5.0, "shadow": 10.0})
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override(&"separation", 6)
	cal.add_child(cv)
	cv.add_child(Ui.label(m.tr("DY_CAL"), 48, Ui.INK, Ui.BOLD))
	cv.add_child(_wrap(Desk.typed(m.tr("DY_CAL_PICK"), 24, Color("5a4a30")), 700.0))
	var grid := GridContainer.new()
	grid.columns = 7
	grid.add_theme_constant_override(&"h_separation", 6)
	grid.add_theme_constant_override(&"v_separation", 6)
	cv.add_child(grid)
	for w in 7:
		var l := Desk.typed(m.tr("WD_%d" % ((w + 1) % 7)).substr(0, 3), 24, Color("5a4a30"))
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		grid.add_child(l)
	var first: Button = null
	var selected: Button = null
	for c: Dictionary in d.cal:
		var b := _cell(m, c, c.date == d.date)
		grid.add_child(b)
		if c.state in ["open", "done", "met"]:
			m.wire(b, pick.bind(c.date))
		if c.date == d.date:
			selected = b
		if first == null and c.state in ["open", "done", "met"]:
			first = b
	cal.position = Vector2(960, 110)
	cal.rotation = 0.01
	stage.add_child(cal)
	go.focus_neighbor_bottom = back.get_path()
	back.focus_neighbor_top = go.get_path()
	if selected != null:
		go.focus_neighbor_right = selected.get_path()
		selected.focus_neighbor_left = go.get_path()
	m._finish(go)


static func _cell(m: Menu, c: Dictionary, picked: bool) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(100, 84)
	b.text = str(int(c.date.substr(8, 2)))
	b.disabled = c.state in ["future", "locked"]
	b.focus_mode = Control.FOCUS_NONE if b.disabled else Control.FOCUS_ALL
	b.add_theme_font_override(&"font", Ui.BOLD)
	b.add_theme_font_size_override(&"font_size", 34)
	var fill: Color = {"future": Color("d8caa0"), "locked": Color("d8caa0"), "open": Color("fbf4e0"), "done": Color("fbf4e0"), "met": Color("a8e6b4")}[c.state]
	for s: StringName in [&"normal", &"hover", &"pressed", &"disabled"]:
		var box := Ui.box(fill.lightened(0.3) if s == &"hover" else fill, 6, 4 if picked else 2, 4)
		box.border_color = Desk.STAMP_RED if picked else Ui.INK
		box.shadow_size = 0
		box.shadow_color = Color.TRANSPARENT
		b.add_theme_stylebox_override(s, box)
	for col: StringName in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_focus_color", &"font_disabled_color"]:
		b.add_theme_color_override(col, Color("8a7a50") if b.disabled else Ui.INK)
	var ring := Ui.box(Color.TRANSPARENT, 6, 6, 4)
	ring.border_color = Ui.GOLD
	ring.shadow_size = 0
	ring.shadow_color = Color.TRANSPARENT
	ring.set_expand_margin_all(4)
	b.add_theme_stylebox_override(&"focus", ring)
	if c.state == "met" or c.state == "done":
		var tick := Ui.label("✓" if c.state == "met" else "·", 30, Desk.STAMP_GREEN if c.state == "met" else Desk.STAMP_RED, Ui.BOLD)
		tick.position = Vector2(72, 2)
		b.add_child(tick)
	if c.today:
		var t := Desk.typed(m.tr("DY_CAL_TODAY"), 24, Desk.STAMP_RED)
		t.position = Vector2(8, 52)
		t.add_theme_font_size_override(&"font_size", 24)
		b.add_child(t)
	return b


## `r`: {day, title, met, stats {shipped, perfect, rejected, aura, left}, seq, goal_text, copied (bool)}.
static func daily_over(m: Menu, stage: Control, r: Dictionary, copy: Callable, again: Callable, calendar: Callable, leave: Callable) -> void:
	var paper := Desk.sheet(Desk.PAPER, {"margin": 30, "width": 840.0, "ruled": 46.0, "ring": 58.0, "ring_at": Vector2(0.9, 0.08), "fold": 34.0})
	var v := VBoxContainer.new()
	v.add_theme_constant_override(&"separation", 2)
	paper.add_child(v)
	v.add_child(Desk.typed("%s  %s" % [m.tr("DY_RES_HEAD"), m.tr("DY_NUMBER").format({"n": r.day.number})], 24, Color("7a7266")))
	v.add_child(_wrap(Ui.label(r.title, 64, Ui.BAD, Ui.BOLD), 780.0))
	v.add_child(_wrap(Ui.label(r.goal_text, 40, Desk.BIRO, Ui.BOLD), 780.0))
	var gap := Control.new()
	gap.custom_minimum_size.y = 10
	v.add_child(gap)
	var s: Dictionary = r.stats
	v.add_child(_row(m.tr("DY_RES_SHIPPED"), str(int(s.shipped))))
	v.add_child(_row(m.tr("DY_RES_PERFECT"), str(int(s.perfect))))
	v.add_child(_row(m.tr("DY_RES_REJECTED"), str(int(s.rejected))))
	v.add_child(_row(m.tr("DY_RES_AURA"), Hud._commas(int(s.aura))))
	v.add_child(_row(m.tr("DY_RES_TIME"), ModesUi.clock(float(s.left))))
	var squares := HBoxContainer.new()
	squares.add_theme_constant_override(&"separation", 8)
	for c in String(r.seq).substr(0, 12):
		var q := ColorRect.new()
		q.custom_minimum_size = Vector2(44, 44)
		q.color = GRID.get(c, Color.GRAY)
		squares.add_child(q)
	var pad := Control.new()
	pad.custom_minimum_size.y = 14
	v.add_child(pad)
	v.add_child(squares)
	v.add_child(_wrap(Desk.typed(m.line.call("DY_RES_LINE_MET" if r.met else "DY_RES_LINE_MISS"), 26, Color("4a4256")), 780.0))
	paper.position = Vector2(90, 70)
	paper.rotation = -0.012
	stage.add_child(paper)
	var st := Desk.stamp(m.tr("DY_RES_STAMP_MET" if r.met else "DY_RES_STAMP_MISS"), 110, Desk.STAMP_GREEN if r.met else Desk.STAMP_RED, 0.12)
	st.position = Vector2(1000, 150)
	stage.add_child(st)
	var again_b := Desk.paper_button(m.tr("DY_RES_AGAIN"), Color("8be3a0"), 72)
	again_b.position = Vector2(1000, 460)
	stage.add_child(again_b)
	m.wire(again_b, again)
	var copy_b := Desk.paper_button(m.tr("DY_RES_COPY"), Color("ffe95c"), 48)
	copy_b.position = Vector2(1000, 620)
	stage.add_child(copy_b)
	m.wire(copy_b, func() -> void:
		copy.call()
		copy_b.text = m.tr("DY_RES_COPIED"))
	var cal_b := Desk.paper_button(m.tr("DY_RES_CAL"), Color("9fc3ff"), 40)
	cal_b.position = Vector2(1000, 760)
	stage.add_child(cal_b)
	m.wire(cal_b, calendar)
	var back := Desk.paper_button(m.tr("DY_RES_TITLE"), Color("d9d3c0"), 36)
	back.position = Vector2(1560, 980)
	stage.add_child(back)
	m.wire(back, leave)
	again_b.focus_neighbor_bottom = copy_b.get_path()
	copy_b.focus_neighbor_top = again_b.get_path()
	copy_b.focus_neighbor_bottom = cal_b.get_path()
	cal_b.focus_neighbor_top = copy_b.get_path()
	cal_b.focus_neighbor_bottom = back.get_path()
	back.focus_neighbor_top = cal_b.get_path()
	m._finish(copy_b if r.met else again_b)
