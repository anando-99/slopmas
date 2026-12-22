class_name Interruption
extends PanelContainer
## A window in the way of your job. The shift carries on behind it. Each kind has its own look (popup_art.gd) and three
## versions of its words; the rules (F is the only key, timings from data) are the same for all. Design: design/gdd/chaos.md

signal closed(id: String)
signal clicked

const COLORS := {"ad": "ff5ab0", "cookies": "fff1d6", "update": "dfe6f2", "captcha": "ffffff", "wellness": "8fd8c8",
	"reply_all": "ff8a3d", "tos": "ffffff", "survey": "5ce0cf"}
## Per kind: width and picture height, title bar colour, and the colour of the line at the bottom.
const LOOK := {
	"ad": {"w": 860, "h": 250, "bar": "ffe14a", "foot": "c8c8d0", "fill": "ff3a8a"},
	"cookies": {"w": 820, "h": 230, "bar": "8a5a2b", "foot": "d9d2c0", "fill": "d9a066"},
	"update": {"w": 820, "h": 190, "bar": "2f6fe0", "foot": "f4f8ff", "fill": "2f6fe0"},
	"captcha": {"w": 520, "h": 380, "bar": "3a6fe0", "foot": "e6ecf8", "fill": "3a6fe0"},
	"wellness": {"w": 760, "h": 300, "bar": "4aa0c8", "foot": "dff7f1", "fill": "ffffff"},
	"reply_all": {"w": 680, "h": 150, "bar": "e0202e", "foot": "fff3d0", "fill": "e0202e"},
	"tos": {"w": 560, "h": 420, "bar": "7a5cff", "foot": "efeaff", "fill": "7a5cff"},
	"survey": {"w": 780, "h": 240, "bar": "12a150", "foot": "ffffff", "fill": "12a150"},
}
const MAIL_CAP := 16
const MAIL_SUBJECTS := 20

## How the last window ended: "done" when the player did it, "timeout" when HR gave up.
var how := ""

var event := {}
var _left := 0.0
var _age := 0.0
var _presses := 0
var _variant := 1
var _title: Label
var _text: Label
var _foot: Label
var _bar: ProgressBar
var _bar_box: PanelContainer
var _foot_box: PanelContainer
var _art := PopupArt.new()
var _ready_look := false
var _refit := 0
var _queue: Array[Dictionary] = []
var _slipped := false
var _mails: Array[Control] = []    ## reply-all storm: the first one is the one F deletes
var _deleted := 0
var _pile: Control
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_rng.randomize()
	var v := VBoxContainer.new()
	v.add_theme_constant_override(&"separation", 10)
	add_child(v)
	_bar_box = PanelContainer.new()
	_bar_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(_bar_box)
	_title = Ui.label("", 56, Color.WHITE, Ui.BOLD, 12)
	_text = Ui.label("", 32)
	_foot = Ui.label("", 30, Ui.INK, Ui.BOLD)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_bar_box.add_child(_title)
	v.add_child(_art)
	v.add_child(_text)
	_bar = ProgressBar.new()
	_bar.custom_minimum_size.y = 30
	_bar.show_percentage = false
	_bar.add_theme_stylebox_override(&"background", Ui.box(Color.WHITE, 2, 4, 4))
	v.add_child(_bar)
	_foot_box = PanelContainer.new()
	_foot_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_foot_box.add_child(_foot)
	v.add_child(_foot_box)
	for l: Label in [_title, _text, _foot]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_pile = Control.new()          # the mail goes on the glass, not in the window
	_pile.top_level = true
	_pile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pile.z_index = -1
	add_child(_pile)


## The words of this window's version. Version 1 is the original text, where there was one.
func _k(field: String) -> String:
	var old := "POP_%s_%s" % [event.id, field]
	if _variant == 1 and tr(old) != old:
		return tr(old)
	return tr("PP_%s_%d_%s" % [event.id, _variant, field])


func _dress(id: String) -> void:
	var look: Dictionary = LOOK[id]
	var w := float(look.w)
	add_theme_stylebox_override(&"panel", Ui.box(Color(COLORS[id]), 20, 7, 18))
	_bar_box.add_theme_stylebox_override(&"panel", Ui.box(Color(look.bar), 8, 4, 8))
	_title.add_theme_color_override(&"font_color", Ui.BAD if id == "ad" else Color.WHITE)
	_art.custom_minimum_size = Vector2(w, float(look.h))
	_art.kind = id
	_art.variant = _variant
	_art.age = 0.0
	_art.frac = 0.0
	_art.presses = 0
	_art.scroll = 0.0
	_art.count = 0
	_art.need = int(event.get("presses", 1))
	for c: Control in [_title, _text, _foot, _bar]:
		c.custom_minimum_size.x = w - 8.0
	_bar.add_theme_stylebox_override(&"fill", Ui.box(Color(look.fill), 2, 4, 4))
	_foot_box.add_theme_stylebox_override(&"panel", Ui.box(Color(look.foot), 8, 4, 10))
	_text.custom_minimum_size.y = 74.0 if id == "survey" else 0.0
	var t := _k("TITLE")
	_art.queue_redraw()
	_title.add_theme_font_size_override(&"font_size", clampi(int(1.7 * w / maxf(t.length(), 1.0)), 32, 56))
	_set_text(_title, t)
	_set_text(_text, _k("TEXT"))
	match id:
		"ad":
			_art.texts = {"badge": _k("BADGE"), "fine": _k("FINE"), "ticker": _k("TICKER"), "hey": _k("HEY")}
		"cookies":
			_art.texts = {"accept": _k("ACCEPT")}
		"update":
			_art.texts = {"os": tr("PP_update_OS"), "eta_label": tr("PP_update_ETA"), "eta": tr("PP_update_ETA_1")}
		"captcha":
			_art.texts = {"ask": _k("ASK"), "verify": tr("PP_captcha_VERIFY")}
		"wellness":
			_art.texts = {"caption": _k("CAPTION")}
		"reply_all":
			_art.texts = {"unread": tr("PP_reply_all_UNREAD"), "to": tr("PP_reply_all_TO")}
		"tos":
			_art.texts = {"receipt": tr("PP_tos_RECEIPT"), "total": tr("PP_tos_TOTAL"), "end": tr("PP_tos_END")}
			_art.clauses = PackedStringArray(range(1, 8).map(func(i: int) -> String: return _k("CLAUSE_%d" % i)))
		"survey":
			_art.texts = {"answer": tr("PP_survey_ANSWER"), "fine": _k("TEXT")}


func open(e: Dictionary) -> void:
	if visible:
		_queue.append(e)
		return
	event = e
	_left = e.seconds
	_age = 0.0
	_presses = 0
	_variant = _rng.randi_range(1, 3)
	_ready_look = false
	how = ""
	_slipped = false
	_deleted = 0
	_mail_clear()
	_dress(String(e.id))
	_bar.visible = e.id in ["ad", "update", "wellness", "tos"]
	if e.id == "reply_all":
		for i in 6:
			_mail_add(i == 4)
	visible = true
	_show()
	_refit = 3
	Ui.middle(self, Vector2(0, -60))
	Ui.pop(self)


## F, while something is open. True when the press was used up here.
func press() -> bool:
	if not visible:
		return false
	clicked.emit()
	if _age < float(event.after):
		return true                # you may not skip yet. you may press it, though
	_presses += 1
	match String(event.id):
		"reply_all":
			_mail_press()
			return true
		"tos":
			if _presses == int(event.presses) - 3 and not _slipped:
				_slipped = true            # the terms have been updated; please scroll again
				_presses = int(event.presses) / 3
	_show()
	if _presses >= int(event.presses):
		how = "done"
		close()
	return true


func close() -> void:
	if not visible:
		return
	visible = false
	_mail_clear()
	closed.emit(event.id)
	if not _queue.is_empty():
		open(_queue.pop_front())


func clear() -> void:
	_queue.clear()
	close()


func _process(delta: float) -> void:
	if not visible:
		return
	_age += delta
	_left -= delta
	_show()
	_art.tick(delta)
	if _refit > 0:                 # wrapped labels know their height only after a layout pass
		_refit -= 1
		Ui.middle(self, Vector2(0, -60))
	if _left <= 0.0:
		how = "timeout"
		close()


static func _set_text(l: Label, s: String) -> void:
	if l.text != s:
		l.text = s


func _show() -> void:
	_art.age = _age
	_art.presses = _presses
	match String(event.id):
		"ad":                      # the countdown gets to 1, thinks about it, and starts again at 3
			var n := ceili(float(event.after) / 2.0 - _age) if _age < float(event.after) / 2.0 else ceili(float(event.after) - _age)
			var ready := _age >= float(event.after)
			_set_text(_foot, _k("WAIT").format({"n": n}) if not ready else _k("SKIP"))
			_bar.value = 100.0 * _age / float(event.seconds)
			if ready != _ready_look:
				_ready_look = ready
				_foot_box.add_theme_stylebox_override(&"panel", Ui.box(Ui.GOOD if ready else Color(LOOK.ad.foot), 8, 4, 10))
		"cookies":
			_set_text(_foot, _k(str(mini(_presses + 1, 3))))
			_art.frac = clampf(_age / float(event.seconds) + _presses * 0.12, 0.0, 1.0)
		"update":
			_bar.value = minf(99.0, _age * 60.0 - _presses * 8.0)
			_set_text(_foot, _k("FOOT").format({"n": int(_bar.value)}))
			_art.frac = _age / float(event.seconds)
			_art.texts.eta = tr("PP_update_ETA_%d" % clampi(1 + int(_art.frac * 5.0), 1, 5))
		"captcha":
			_set_text(_foot, _k("FOOT").format({"n": _presses, "of": int(event.presses)}))
		"reply_all":
			_set_text(_foot, _k("FOOT").format({"n": _mails.size()}))
			_art.count = _mails.size()
		"tos":
			_bar.value = 100.0 * _presses / float(event.presses)
			_set_text(_foot, _k("FOOT").format({"n": 1 + _presses * 187, "of": 4096}))
		"survey":
			_set_text(_text, _k("Q_%d" % (1 + mini(_presses, 2))).split("\n")[0])
			_set_text(_foot, _k("FOOT").format({"n": mini(_presses + 1, int(event.presses)), "of": int(event.presses)}))
		"wellness":
			_bar.value = 50.0 + 50.0 * sin(_age * 1.6 - 1.5)
			_set_text(_foot, _k("IN") if cos(_age * 1.6 - 1.5) > 0.0 else _k("OUT"))


# ---------------------------------------------------------------- reply-all storm

## One more email on the glass, a bit of paper. The unsubscribe one is the only one that stops it.
func _mail_add(unsub: bool) -> void:
	var card := Ui.panel(Color("c8ffd0") if unsub else Desk.PAPER, 0, 10)
	var col := VBoxContainer.new()
	col.add_theme_constant_override(&"separation", 0)
	card.add_child(col)
	col.add_child(Ui.label(tr("PP_reply_all_FROM_%d" % _rng.randi_range(1, 6)), 22, Color("7a7266"), Desk.TYPE))
	var t := Ui.label(_k("UNSUB") if unsub else tr("POP_reply_all_SUBJ_%d" % _rng.randi_range(1, MAIL_SUBJECTS)), 26, Ui.INK, Ui.BOLD)
	t.custom_minimum_size.x = 360
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(t)
	card.set_meta(&"unsub", unsub)
	card.position = Vector2(_rng.randf_range(430.0, 1120.0), _rng.randf_range(150.0, 880.0))     # never on the corners
	card.rotation = _rng.randf_range(-0.12, 0.12)
	_pile.add_child(card)
	_mails.append(card)
	_mail_front()


func _mail_front() -> void:
	for c in _mails:
		if is_instance_valid(c):
			(c as PanelContainer).add_theme_stylebox_override(&"panel", Ui.box(Color("c8ffd0") if c.get_meta(&"unsub") else Desk.PAPER, 10, 3, 3))
	if not _mails.is_empty():
		var f := _mails[0] as PanelContainer
		f.add_theme_stylebox_override(&"panel", Ui.box(Ui.GOLD if not f.get_meta(&"unsub") else Color("c8ffd0"), 10, 7, 3))
		_pile.move_child(f, -1)


## F on the top mail: delete it and receive two more, unless it is the one that says unsubscribe.
func _mail_press() -> void:
	if _mails.is_empty():
		how = "done"
		close()
		return
	var front: Control = _mails.pop_front()
	var was_unsub: bool = front.get_meta(&"unsub")
	front.queue_free()
	if was_unsub:
		how = "done"
		close()
		return
	_deleted += 1
	for i in 2:
		if _mails.size() < MAIL_CAP:
			_mail_add(false)
	if _deleted < 12 and _rng.randf() < 0.25:       # it moves. it is a mail; it can do that
		for c in _mails:
			if c.get_meta(&"unsub") and _mails.find(c) < 3:
				_mails.erase(c)
				_mails.append(c)
				break
	_mail_front()
	_show()


func _mail_clear() -> void:
	for c in _mails:
		if is_instance_valid(c):
			c.queue_free()
	_mails.clear()
