class_name ModesUi
extends RefCounted
## What the modes put on the glass during a shift: a sticky tag under the goal note (the twist, the old you), the customer's order slip,
## and the rewritten card. Everything lives in the HUD's own lanes, so nothing overlaps. Design: design/gdd/modes.md

var main: Main
var _tag: Control
var _head: Label
var _body: Label
var _slip: Control
var _slip_from: Label
var _slip_ask: Label


func setup(m: Main) -> void:
	main = m
	var lanes := main.hud.lanes
	_tag = Desk.sheet(Desk.STICKIES[2], {"margin": 14, "fold": 20.0, "width": 400.0, "border": 3.0, "shadow": 6.0})
	_tag.name = "ModeTag"
	var v := VBoxContainer.new()
	v.add_theme_constant_override(&"separation", 0)
	_tag.add_child(v)
	_head = Desk.typed("", 24, Color("27566a"))
	_head.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_head.custom_minimum_size.x = 366.0
	_body = Ui.label("", 30, Ui.INK, Ui.BOLD)
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.custom_minimum_size.x = 366.0
	v.add_child(_head)
	v.add_child(_body)
	_tag.rotation = -0.015
	_tag.set_meta(&"rest_rot", -0.015)
	_tag.visible = false
	lanes.add(_tag, &"tl", main.hud, 7)
	_slip = Desk.sheet(Color("ffd9e8"), {"margin": 14, "fold": 20.0, "width": 400.0, "border": 3.0, "shadow": 6.0})
	_slip.name = "OrderSlip"
	var sv := VBoxContainer.new()
	sv.add_theme_constant_override(&"separation", 0)
	_slip.add_child(sv)
	sv.add_child(Desk.typed(main.tr("OR_SLIP_HEAD"), 24, Desk.STAMP_RED))
	_slip_from = Desk.typed("", 24, Color("6b5f4a"))
	sv.add_child(_slip_from)
	_slip_ask = Ui.label("", 30, Ui.INK, Ui.BOLD)
	_slip_ask.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_slip_ask.custom_minimum_size.x = 366.0
	sv.add_child(_slip_ask)
	var reward := Desk.typed(main.tr("OR_SLIP_REWARD"), 24, Desk.BIRO)
	reward.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	reward.custom_minimum_size.x = 366.0
	sv.add_child(reward)
	var pin := Desk.drawing_pin()
	pin.position = Vector2(184.0, -22.0)
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(pin)
	_slip.add_child(holder)
	_slip.rotation = 0.02
	_slip.set_meta(&"rest_rot", 0.02)
	_slip.visible = false
	lanes.add(_slip, &"tr", main.hud, 7)


## The tag under the goal note. An empty body hides it.
func tag(head: String, body: String, color := Ui.INK) -> void:
	_tag.visible = body != ""
	_head.text = head
	_head.visible = head != ""
	_body.text = body
	_body.add_theme_color_override(&"font_color", color)


## The customer's order on the wall, or null to take it down.
func order(o: Variant) -> void:
	_slip.visible = o != null and not o.is_empty()
	if not _slip.visible:
		return
	var u := String(o.id).to_upper()
	_slip_from.text = main.tr("OR_SLIP_FROM").format({"from": main.tr("OR_%s_FROM" % u)})
	_slip_ask.text = main.tr("OR_%s_ASK" % u)
	if not main.hud.lanes.still:
		Ui.pop(_slip, 1.12, 0.25)


func hide_all() -> void:
	_tag.visible = false
	_slip.visible = false


## "1:23" from seconds.
static func clock(secs: float) -> String:
	var s := maxi(0, ceili(secs))
	return "%d:%02d" % [s / 60, s % 60]
