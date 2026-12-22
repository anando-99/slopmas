class_name AchievementsPage
extends RefCounted
## The sticker board: one sticker per badge. Locked ones are silhouettes with a hint, the newest one wears tape.
## Scrolls, so it holds any number of badges.

const COLUMNS := 3
const CARD := Vector2(540, 212)
const HUES := [Color("ff9fc6"), Color("9fe8ff"), Color("b6f29a"), Color("ffe95c"), Color("ffb870"), Color("c7b3ff")]


static func build(m: Menu, stage: Control, a: Achievements) -> void:
	var board := Desk.sheet(Color("c79a63"), {"margin": 28, "width": 1780.0, "border": 6.0, "shadow": 10.0})
	stage.add_child(board)
	var v := VBoxContainer.new()
	v.add_theme_constant_override(&"separation", 10)
	board.add_child(v)
	var head := HBoxContainer.new()
	head.add_theme_constant_override(&"separation", 36)
	v.add_child(head)
	var title := Ui.label(tr_key("PU_ACH_TITLE"), 72, Color.WHITE, Ui.BOLD, 14)
	head.add_child(title)
	var count := Ui.label(tr_key("PU_ACH_COUNT").format({"n": a.count_done(), "of": a.list.size()}), 40, Ui.INK, Ui.BOLD)
	count.size_flags_vertical = Control.SIZE_SHRINK_END
	head.add_child(count)
	var newest := _newest(a)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(1724, 730)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	v.add_child(scroll)
	var pad := MarginContainer.new()
	for side: StringName in [&"margin_left", &"margin_right", &"margin_top", &"margin_bottom"]:
		pad.add_theme_constant_override(side, 24)
	scroll.add_child(pad)
	var grid := GridContainer.new()
	grid.columns = COLUMNS
	grid.add_theme_constant_override(&"h_separation", 28)
	grid.add_theme_constant_override(&"v_separation", 28)
	pad.add_child(grid)
	var first: Control = null
	for i in a.list.size():
		var d: Dictionary = a.list[i]
		var card := _card(m, d, i, a, d.id == newest)
		grid.add_child(card)
		if first == null or (newest != "" and d.id == newest):
			first = card
	var back := Desk.paper_button(m.tr("SET_BACK"), Color("8be3a0"), 44)
	v.add_child(back)
	m.wire(back, m.go_back)
	m.place(board)
	m._finish(first if first != null else back)


static func _newest(a: Achievements) -> String:
	var best := ""
	var at := 0
	for id: String in a.done:
		if int(a.done[id]) >= at:
			at = int(a.done[id])
			best = id
	return best


static func _card(m: Menu, d: Dictionary, i: int, a: Achievements, is_new: bool) -> Control:
	var got := a.done.has(d.id)
	var b := Desk.object(CARD, 0.0, m.still(), tr_key("PU_ACH_" + String(d.id)) if got else tr_key("PU_ACH_LOCKED"))
	b.custom_minimum_size = CARD
	b.focus_entered.connect(func() -> void: m.noise.emit("ui_tick"))
	b.pressed.connect(func() -> void: m.noise.emit("ui_click" if got else "nope"))
	var s := Desk.sheet(Color("fff7d6") if got else Color("cfc8b4"), {"margin": 14, "fold": 22.0, "border": 4.0, "shadow": 6.0})
	s.size = CARD
	b.add_child(s)
	var h := HBoxContainer.new()
	h.add_theme_constant_override(&"separation", 10)
	s.add_child(h)
	h.add_child(MenuArt.medal(96, HUES[i % HUES.size()], got, i))
	var v := VBoxContainer.new()
	v.add_theme_constant_override(&"separation", -2)
	v.custom_minimum_size.x = 380
	h.add_child(v)
	var name := Ui.label(tr_key("PU_ACH_" + String(d.id)) if got else tr_key("PU_ACH_LOCKED"), 32, Ui.INK if got else Color("5a5266"), Ui.BOLD)
	name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name.custom_minimum_size.x = 380
	v.add_child(name)
	var desc := Ui.label(tr_key("PU_ACH_%s_DESC" % d.id) if got else tr_key("PU_ACH_%s_HINT" % d.id), 24, Color("4a4256"))
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.custom_minimum_size.x = 380
	desc.max_lines_visible = 3
	v.add_child(desc)
	if not got and int(d.n) > 1:
		var shown := mini(int(a.progress.get(d.id, 0)), int(d.n))
		v.add_child(Desk.typed("%d / %d" % [shown, int(d.n)], 24, Color("5a5266")))
	if is_new:
		var tape := Desk.tape(110, -0.35)
		tape.position = Vector2(-18, 12)
		b.add_child(tape)
		var star := Desk.stamp(tr_key("PU_ACH_NEWEST"), 30, Desk.STAMP_RED, 0.12)
		b.add_child(star)
		star.position = Vector2(CARD.x - 110, -18)
	return b


static func tr_key(k: String) -> String:
	return TranslationServer.translate(k)
