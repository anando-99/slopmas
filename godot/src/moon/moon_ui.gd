class_name MoonUi
extends CanvasLayer
## Everything the moon trip draws flat on the glass: the price tag that warns you, the PLEASE DO NOT PEEK stamp, the black
## between scenes, the stamp counter, and the trip report. All of it goes through Lanes and counts as "for the moon", so the
## workshop's own readouts tuck away while it is up. Shows only.

var lanes: Lanes
var _fx: Dictionary
var _dark: ColorRect
var _tag: Control
var _tag_text: Label
var _label_text: Label
var _fine_box: Control
var _fine: PanelContainer
var _fine_why: Label
var _big_box: Control
var _big: PanelContainer
var _goal: Control
var _goal_text: Label
var _goal_marks: Label
var _ticket: Control
var _ticket_text: Label
var _card: Control
var _card_text: Label
var _peek_box: Control
var _peek: Label
var _fade: Tween


func setup(fx: Dictionary) -> void:
	_fx = fx
	layer = 2
	lanes = Lanes.ensure(self)
	_dark = ColorRect.new()
	_dark.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dark.color = Color(0, 0, 0, 0)
	add_child(_dark)
	_make_tag()
	_make_stamps()
	var goal := Desk.sheet(Desk.STICKY, {"margin": 16, "fold": 22.0, "border": 3.0, "shadow": 6.0, "width": 400.0})
	goal.name = "MoonGoal"
	var gv := VBoxContainer.new()
	gv.add_theme_constant_override(&"separation", 0)
	goal.add_child(gv)
	_goal_text = Ui.label("", 34, Ui.INK, Ui.BOLD)
	_goal_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_goal_text.custom_minimum_size.x = 366.0
	_goal_marks = Ui.label("", 50, Desk.STAMP_RED, Ui.BOLD)
	gv.add_child(_goal_text)
	gv.add_child(_goal_marks)
	goal.rotation = 0.03
	goal.set_meta(&"rest_rot", 0.03)
	goal.visible = false
	_goal = goal
	lanes.add(goal, &"tl", self, 10, {"moon": true})
	var ticket := Desk.sheet(Desk.PAPER, {"margin": 12, "border": 3.0, "shadow": 6.0, "width": 400.0})
	ticket.name = "Ticket"
	_ticket_text = Desk.typed("", 36)
	_ticket_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ticket_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_ticket_text.custom_minimum_size.x = 370.0
	ticket.add_child(_ticket_text)
	ticket.rotation = -0.04
	ticket.set_meta(&"rest_rot", -0.04)
	ticket.visible = false
	_ticket = ticket
	lanes.add(ticket, &"tl", self, 6, {"moon": true})
	var card := Desk.sheet(Desk.PAPER, {"margin": 28, "border": 5.0, "shadow": 9.0, "width": 760.0, "ring": 30.0})
	card.name = "TripReport"
	_card_text = Ui.label("", 38, Ui.INK, Ui.TEXT)
	_card_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_card_text.custom_minimum_size.x = 700.0
	card.add_child(_card_text)
	card.visible = false
	_card = card
	lanes.add(card, &"tl", self, 10, {"moon": true, "modal": true})
	var peek := Desk.pill(0.82, 10, 16)
	peek.name = "Peek"
	_peek = Ui.label("", 34, Color.WHITE, Ui.TEXT)
	peek.add_child(_peek)
	peek.visible = false
	_peek_box = peek
	lanes.add(peek, &"desk", self, 9, {"moon": true})


## A pad of paper in the centre lane for the stamps; `pad` keeps room for the tilt.
func _centre_pad(inner: Control, name_: String) -> MarginContainer:
	var pad := MarginContainer.new()
	pad.name = name_
	for side: StringName in [&"margin_left", &"margin_right", &"margin_top", &"margin_bottom"]:
		pad.add_theme_constant_override(side, 36)
	pad.add_child(inner)
	return pad


func _make_stamps() -> void:
	var v := VBoxContainer.new()
	v.add_theme_constant_override(&"separation", 24)
	_fine = Desk.stamp("X", 112, Desk.STAMP_RED, -0.07)
	var wrap := CenterContainer.new()
	wrap.add_child(_fine)
	v.add_child(wrap)
	var why := Desk.sheet(Desk.PAPER, {"margin": 12, "border": 3.0, "shadow": 5.0})
	_fine_why = Desk.typed("", 30)
	_fine_why.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_fine_why.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	why.add_child(_fine_why)
	var wc := CenterContainer.new()
	wc.add_child(why)
	v.add_child(wc)
	_fine_box = _centre_pad(v, "Fine")
	lanes.add(_fine_box, &"centre", self, 8, {"moon": true, "on_show": func() -> void: Desk.slam(_fine, _fx.reduced_motion)})
	_big = Desk.stamp("X", 100, Desk.STAMP_RED, -0.05)
	_big_box = _centre_pad(_big, "Big")
	lanes.add(_big_box, &"centre", self, 7, {"moon": true, "on_show": func() -> void: Desk.slam(_big, _fx.reduced_motion)})


## The price tag (35 s) and then the shipping label with a barcode (50 s) stuck on the corner of your view.
func _make_tag() -> void:
	var tag := Desk.sheet(Color("fff27a"), {"margin": 14, "border": 3.0, "shadow": 6.0, "width": 400.0})
	tag.name = "Tag"
	tag.rotation = -0.05
	tag.set_meta(&"rest_rot", -0.05)
	var v := VBoxContainer.new()
	v.add_theme_constant_override(&"separation", 2)
	tag.add_child(v)
	_tag_text = Ui.label("", 42, Ui.INK, Ui.BOLD)
	_tag_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_tag_text)
	var bars := Control.new()
	bars.custom_minimum_size = Vector2(300, 46)
	bars.draw.connect(func() -> void:
		var x := 0.0
		var rng := RandomNumberGenerator.new()
		rng.seed = 67
		while x < 296.0:
			var w := float(rng.randi_range(2, 7))
			bars.draw_rect(Rect2(x, 0, w, 46), Ui.INK)
			x += w + float(rng.randi_range(2, 6)))
	v.add_child(bars)
	_label_text = Desk.typed("", 24)
	_label_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_label_text)
	tag.visible = false
	_tag = tag
	lanes.add(tag, &"tr", self, 9, {"moon": true})


## Warning stickers. `stage` 0 hides it, 1 is the price tag, 2 the shipping label that counts down.
func tag(stage: int, text: String, small: String) -> void:
	_tag.visible = stage > 0
	if stage == 0:
		return
	_tag_text.text = text
	_label_text.text = small
	Desk.repaper(_tag, Color("fff27a") if stage == 1 else Color.WHITE)
	if _tag.get_meta(&"stage", 0) != stage:
		_tag.set_meta(&"stage", stage)
		Desk.slide(_tag, Vector2(460, 0), _fx.reduced_motion, 0.3)


func tag_text(text: String, small: String) -> void:
	_tag_text.text = text
	_label_text.text = small


## PLEASE DO NOT PEEK, slapped on the view.
func fine(title: String, why: String, seconds := 2.4) -> void:
	Desk.restamp(_fine, title, Desk.STAMP_RED)
	_fine_why.text = why
	Desk.fit(_fine_why, 900.0)
	lanes.announce(_fine_box, seconds)


func big(text: String, seconds := 1.6, color := Ui.GOLD) -> void:
	Desk.restamp(_big, text, Desk.ink(color))
	lanes.announce(_big_box, seconds)


func peek_hint(text: String) -> void:
	_peek.text = text
	_peek_box.visible = text != ""


## Black over everything, then back. Smooth, never a strobe.
func black(to: float, seconds := 0.5) -> void:
	if _fade != null:
		_fade.kill()
	_fade = create_tween()
	_fade.tween_property(_dark, "color:a", to, seconds)


func is_black() -> bool:
	return _dark.color.a > 0.95


func objective(text: String, got: int, of: int) -> void:
	_goal.visible = text != ""
	_goal_text.text = text
	_goal_marks.text = "".join(range(of).map(func(i: int) -> String: return "●" if i < got else "○"))


func ticket(text: String) -> void:
	_ticket.visible = text != ""
	_ticket_text.text = text


func card(text: String, seconds := 5.0) -> void:
	_card_text.text = text
	_card.visible = true
	Ui.pop(_card)
	var ws: WeakRef = weakref(self)
	get_tree().create_timer(seconds, false).timeout.connect(func() -> void:
		var s := ws.get_ref() as MoonUi
		if s != null and is_instance_valid(s._card):
			s._card.visible = false)


## Everything off. Safe to call at any time.
func clear() -> void:
	if _fade != null:
		_fade.kill()
	_dark.color.a = 0.0
	_tag.visible = false
	lanes.cancel(_fine_box)
	lanes.cancel(_big_box)
	_goal.visible = false
	_ticket.visible = false
	_card.visible = false
	_peek.text = ""
	_peek_box.visible = false
