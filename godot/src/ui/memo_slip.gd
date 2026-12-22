class_name MemoSlip
extends Control
## A real memo: letterhead, distribution list, one big typed rule, a stamp, a coffee ring. It drops onto the view, gets read,
## then flies to the sticky note in the top right where the HUD pins the rule. Design: design/gdd/hr-memos.md

signal noise(name: String)
signal docked                        ## the memo has arrived at the pin

var still := false                   ## reduced motion: it is simply there
var target: Callable                 ## returns the Rect2 of the pin, in screen coordinates
var _page: Control
var _move: Tween
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rng.randomize()


## `id` is a memo from data/memos.json; its words are MEMO_<id>_TITLE / _TEXT / _SHORT.
func show_memo(id: String, seconds := 6.0) -> void:
	dismiss()
	_page = _build(id)
	add_child(_page)
	_page.reset_size()
	var screen := get_viewport().get_visible_rect().size
	var rest := Vector2((screen.x - _page.size.x) / 2.0, screen.y * 0.1)
	_page.pivot_offset = _page.size / 2.0
	var stamp: Control = _page.get_meta(&"stamp")
	_move = create_tween()
	if still:
		_page.position = rest
		_page.rotation = 0.0
		_move.tween_interval(seconds)
	else:
		stamp.modulate.a = 0.0
		_page.position = Vector2(rest.x - 200, -_page.size.y - 60)
		_page.rotation = -0.5
		_move.tween_callback(noise.emit.bind("paper"))
		_move.tween_property(_page, "position", rest, 0.7).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		_move.parallel().tween_property(_page, "rotation", 0.03, 0.7).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		_move.tween_callback(func() -> void:
			stamp.modulate.a = 1.0
			Desk.slam(stamp)
			noise.emit("stamp"))
		_move.tween_interval(maxf(seconds - 0.2, 0.5))
		_move.tween_callback(noise.emit.bind("paper"))
		var pin: Rect2 = target.call() if target.is_valid() else Rect2(screen.x - 300, 260, 260, 60)
		var k := clampf(pin.size.x / _page.size.x, 0.12, 0.6)
		var there := pin.get_center() - _page.size / 2.0
		_move.tween_property(_page, "position", there, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
		_move.parallel().tween_property(_page, "scale", Vector2.ONE * k, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
		_move.parallel().tween_property(_page, "rotation", 0.03, 0.55)
		_move.tween_property(_page, "modulate:a", 0.0, 0.08)
		_move.tween_callback(docked.emit)
	_move.tween_callback(dismiss)


func dismiss() -> void:
	if _move != null:
		_move.kill()
	if _page != null:
		_page.queue_free()
		_page = null


func is_open() -> bool:
	return _page != null


func _build(id: String) -> Control:
	var rule := tr("MEMO_%s_SHORT" % id).to_upper()
	var sheet := Desk.sheet(Desk.PAPER, {"margin": 28, "width": 780, "ring": 58.0, "ring_at": Vector2(0.9, 0.9), "shadow": 10.0})
	var col := VBoxContainer.new()
	col.add_theme_constant_override(&"separation", 8)
	sheet.add_child(col)
	var head := HBoxContainer.new()
	head.add_theme_constant_override(&"separation", 14)
	col.add_child(head)
	var logo := Doodle.new()
	logo.kind = "gretchen"
	logo.s = 0.9
	logo.custom_minimum_size = Vector2(84, 92)
	head.add_child(logo)
	var names := VBoxContainer.new()
	names.add_theme_constant_override(&"separation", -4)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.add_child(Ui.label(tr("MEMOP_LETTER"), 36, Ui.BAD, Ui.BOLD))
	names.add_child(Desk.typed(tr("MEMOP_DEPT"), 24))
	names.add_child(Desk.typed(tr("MEMOP_MOTTO"), 20, Color("7a7266")))
	head.add_child(names)
	var kind := VBoxContainer.new()
	kind.add_child(Ui.label(tr("MEMOP_TITLE"), 30, Ui.INK, Ui.BOLD))
	kind.add_child(Desk.typed(tr("MEMOP_NUM").format({"n": 4000 + _rng.randi_range(1, 899)}), 22, Color("7a7266")))
	head.add_child(kind)
	col.add_child(_rule_line())
	for row: Array in [["MEMOP_TO", "MEMOP_TO_%d" % _rng.randi_range(1, 4)], ["MEMOP_FROM", "MEMOP_FROM_%d" % _rng.randi_range(1, 3)],
			["MEMOP_CC", "MEMOP_CC_%d" % _rng.randi_range(1, 4)]]:
		col.add_child(_field(tr(row[0]), tr(row[1])))
	col.add_child(_field(tr("MEMOP_RE"), tr("MEMO_%s_TITLE" % id)))
	col.add_child(_rule_line())
	var tab := Desk.typed(tr("MEMOP_NEWRULE"), 24, Desk.STAMP_RED)
	col.add_child(tab)
	var big := PanelContainer.new()
	var b := StyleBoxFlat.new()
	b.bg_color = Desk.STICKY
	b.border_color = Ui.INK
	b.set_border_width_all(5)
	b.set_content_margin_all(14)
	big.add_theme_stylebox_override(&"panel", b)
	var rl := Desk.typed(rule, 64 if rule.length() <= 16 else (54 if rule.length() <= 26 else 44))
	rl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rl.custom_minimum_size.x = 700
	rl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	big.add_child(rl)
	col.add_child(big)
	var body := Desk.typed(tr("MEMO_%s_TEXT" % id), 24, Color("4a4250"))
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.custom_minimum_size.x = 700
	col.add_child(body)
	col.add_child(Desk.typed(tr("MEMOP_SIGN_%d" % _rng.randi_range(1, 4)), 22, Desk.BIRO))
	col.add_child(Desk.typed(tr("MEMOP_PAGE"), 20, Color("9a9286")))
	var over := Control.new()                  # a free layer on the paper, for the tape and the stamp
	over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sheet.add_child(over)
	var tape := Desk.tape(150, -0.12)
	tape.position = Vector2(300, -52)
	over.add_child(tape)
	var st := Desk.stamp(tr("MEMOP_STAMP_%d" % _rng.randi_range(1, 5)), 40, Desk.STAMP_RED, _rng.randf_range(-0.2, -0.08))
	st.position = Vector2(440, 270)
	over.add_child(st)
	sheet.set_meta(&"stamp", st)
	return sheet


func _field(label: String, value: String) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override(&"separation", 12)
	var k := Desk.typed(label, 24, Color("7a7266"))
	k.custom_minimum_size.x = 96
	h.add_child(k)
	var v := Desk.typed(value, 24)
	v.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.custom_minimum_size.x = 590
	h.add_child(v)
	return h


func _rule_line() -> ColorRect:
	var r := ColorRect.new()
	r.color = Ui.INK
	r.custom_minimum_size.y = 4
	return r
