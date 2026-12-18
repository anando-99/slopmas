class_name Hud
extends CanvasLayer
## Clock, quota, memo, prompts, verdict stamps and the review form. Shows only, changes nothing.
## Design: shift-hud.md, performance-review.md

const INK := Color("22262b")
const GOOD := Color("1f9d55")
const MEH := Color("e08a00")
const BAD := Color("d0202a")

var typing := false
var _clock: Label
var _quota: Label
var _memo_note: Label
var _prompt: Label
var _message: Label
var _message_left := 0.0
var _subtitle: Label
var _subtitle_left := 0.0
var _stamp: Label
var _stamp_why: Label
var _stamp_left := 0.0
var _memo: PanelContainer
var _memo_move: Tween
var _memo_title: Label
var _memo_text: Label
var _form: PanelContainer
var _form_text: RichTextLabel
var _shown := 0.0
var _still := false                ## reduced motion


func setup(data: GameData, ev: Events) -> void:
	_still = data.tuning.fx.reduced_motion
	_clock = _label(44, Control.PRESET_TOP_LEFT, Vector2(36, 24), HORIZONTAL_ALIGNMENT_LEFT)
	_quota = _label(44, Control.PRESET_TOP_RIGHT, Vector2(-36, 24), HORIZONTAL_ALIGNMENT_RIGHT)
	_memo_note = _label(28, Control.PRESET_TOP_RIGHT, Vector2(-36, 86), HORIZONTAL_ALIGNMENT_RIGHT)
	_memo_note.add_theme_color_override(&"font_color", Color("ffe14d"))
	_prompt = _label(30, Control.PRESET_CENTER_BOTTOM, Vector2(0, -50), HORIZONTAL_ALIGNMENT_CENTER)
	_subtitle = _label(34, Control.PRESET_CENTER_BOTTOM, Vector2(0, -130), HORIZONTAL_ALIGNMENT_CENTER)
	_message = _label(38, Control.PRESET_CENTER, Vector2(0, 130), HORIZONTAL_ALIGNMENT_CENTER)
	_stamp = _label(110, Control.PRESET_CENTER, Vector2(0, -170), HORIZONTAL_ALIGNMENT_CENTER)
	_stamp_why = _label(34, Control.PRESET_CENTER, Vector2(0, -70), HORIZONTAL_ALIGNMENT_CENTER)
	_make_memo()
	_make_form()
	ev.message.connect(say)


func _label(size: int, preset: Control.LayoutPreset, offset: Vector2, align: HorizontalAlignment) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override(&"font_size", size)
	l.add_theme_color_override(&"font_color", Color.WHITE)
	l.add_theme_color_override(&"font_outline_color", INK)
	l.add_theme_constant_override(&"outline_size", maxi(8, size / 5))
	l.horizontal_alignment = align
	add_child(l)
	l.set_anchors_and_offsets_preset(preset)
	l.grow_horizontal = {HORIZONTAL_ALIGNMENT_LEFT: Control.GROW_DIRECTION_END, HORIZONTAL_ALIGNMENT_RIGHT: Control.GROW_DIRECTION_BEGIN}.get(align, Control.GROW_DIRECTION_BOTH)
	l.position += offset
	return l


func _paper_panel(width: float) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("f8f4e6")
	sb.set_content_margin_all(44)
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 18
	p.add_theme_stylebox_override(&"panel", sb)
	p.custom_minimum_size.x = width
	p.visible = false
	add_child(p)
	return p


func _make_memo() -> void:
	_memo = _paper_panel(760)
	var v := VBoxContainer.new()
	v.add_theme_constant_override(&"separation", 18)
	_memo.add_child(v)
	_memo_title = Label.new()
	_memo_title.add_theme_font_size_override(&"font_size", 48)
	_memo_title.add_theme_color_override(&"font_color", BAD)
	v.add_child(_memo_title)
	_memo_text = Label.new()
	_memo_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_memo_text.custom_minimum_size.x = 672   # without a width the sheet is laid out one letter wide
	_memo_text.add_theme_font_size_override(&"font_size", 34)
	_memo_text.add_theme_color_override(&"font_color", INK)
	v.add_child(_memo_text)


func _make_form() -> void:
	_form = _paper_panel(1000)
	_form_text = RichTextLabel.new()
	_form_text.bbcode_enabled = true
	_form_text.fit_content = true
	_form_text.scroll_active = false
	_form_text.custom_minimum_size = Vector2(900, 620)
	for k: StringName in [&"normal_font_size", &"bold_font_size", &"italics_font_size"]:
		_form_text.add_theme_font_size_override(k, 32)
	_form_text.add_theme_color_override(&"default_color", INK)
	_form.add_child(_form_text)


# ---------------------------------------------------------------- showing things

func show_shift(s: Shift) -> void:
	var working := s.state == Shift.State.WORKING
	_clock.visible = working
	_quota.visible = working
	_memo_note.visible = working and not s.memo.is_empty()
	_clock.text = s.clock_text()
	_clock.modulate = Color("ff5a5a") if s.time_left() <= 30.0 else Color.WHITE
	_quota.text = "%s  %d / %d" % [tr("HUD_QUOTA"), s.stats.accepted, s.quota]
	if _memo_note.visible:
		_memo_note.text = "%s %s" % [tr("HUD_MEMO"), tr("MEMO_%s_SHORT" % s.memo.id)]


func prompt(keys: Array[String]) -> void:
	_prompt.text = "     ".join(keys.map(func(k: String) -> String: return tr(k)))


func say(text: String, seconds: float) -> void:
	_message.text = text
	_message_left = seconds


func subtitle(text: String) -> void:
	_subtitle.text = text
	_subtitle_left = 2.0 + text.length() * 0.055


func stamp(verdict: StringName, why: String) -> void:
	_stamp.text = tr("VERDICT_" + verdict)
	_stamp.add_theme_color_override(&"font_color", {Inspection.BOOK: GOOD, Inspection.COMPLIANT: MEH}.get(verdict, BAD))
	_stamp.add_theme_color_override(&"font_outline_color", Color.WHITE)
	_stamp_why.text = why
	_stamp_left = 3.2
	_stamp.pivot_offset = _stamp.get_minimum_size() / 2.0
	_stamp.rotation = -0.09
	if not _still:
		_stamp.scale = Vector2.ONE * 3.0
		create_tween().tween_property(_stamp, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


## The memo flutters down, slaps the view, and leaves after `seconds`.
func memo(id: String, seconds := 6.0) -> void:
	_memo_title.text = tr("MEMO_%s_TITLE" % id)
	_memo_text.text = tr("MEMO_%s_TEXT" % id)
	_memo.visible = true
	_memo.reset_size()
	var screen := get_viewport().get_visible_rect().size
	var rest := Vector2((screen.x - _memo.size.x) / 2.0, screen.y * 0.16)
	_memo.pivot_offset = _memo.size / 2.0
	_memo_move = create_tween()
	var tw := _memo_move
	if _still:
		_memo.position = rest
		tw.tween_interval(seconds)
	else:
		_memo.position = Vector2(rest.x - 200, -_memo.size.y - 60)
		_memo.rotation = -0.5
		tw.tween_property(_memo, "position", rest, 0.7).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(_memo, "rotation", 0.04, 0.7).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		tw.tween_interval(seconds)
		tw.tween_property(_memo, "position:y", screen.y + 80.0, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(_memo.hide)


func review(stats: Dictionary, quota: int, grade: String, lines: Array[String]) -> void:
	if _memo_move != null:
		_memo_move.kill()
	_memo.visible = false
	var t := "[b][font_size=52]%s[/font_size][/b]\n\n" % tr("REVIEW_TITLE")
	t += "%s:  [b]%d / %d[/b]\n" % [tr("REVIEW_ACCEPTED"), stats.accepted, quota]
	for k: String in ["book", "rejected", "glue", "wasted", "dropped"]:
		t += "%s:  [b]%d[/b]\n" % [tr("REVIEW_" + k.to_upper()), stats[k]]
	var color := GOOD if grade in ["S", "A"] else (MEH if grade in ["B", "C"] else BAD)
	t += "\n%s:  [b][font_size=90][color=#%s]%s[/color][/font_size][/b]\n\n" % [tr("REVIEW_GRADE"), color.to_html(false), grade]
	for l in lines:
		t += "[i]%s[/i]\n" % l
	t += "\n[right]%s[/right]" % tr("REVIEW_NEXT")
	_form_text.text = t
	_form_text.visible_characters = 0
	_shown = 0.0
	typing = true
	_form.visible = true
	_form.reset_size()
	_form.position = (get_viewport().get_visible_rect().size - _form.size) / 2.0


func finish_typing() -> void:
	typing = false
	_form_text.visible_characters = -1


func close_review() -> void:
	_form.visible = false
	typing = false


func _process(delta: float) -> void:
	_message_left -= delta
	_message.visible = _message_left > 0.0
	_subtitle_left -= delta
	_subtitle.visible = _subtitle_left > 0.0 and not _form.visible
	_stamp_left -= delta
	_stamp.visible = _stamp_left > 0.0 and not _form.visible
	_stamp_why.visible = _stamp.visible
	_prompt.visible = not _form.visible
	if typing:
		_shown += delta * 45.0
		_form_text.visible_characters = int(_shown)
		if _shown >= _form_text.get_total_character_count():
			finish_typing()
