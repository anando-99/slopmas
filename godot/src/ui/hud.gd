class_name Hud
extends CanvasLayer
## Everything on the glass during a shift, laid out as one desk by Lanes: punch card and goal note top left, quota, pay slip and
## combo top right, key caps and Gretchen's call at the bottom, verdict stamps in the middle. Shows only, changes nothing.
## Design: ui-style.md, shift-hud.md, performance-review.md, aura.md

const PADS := {"Click": "A", "Right click": "RB", "Scroll": "D-pad", "G": "X", "E": "Y", "F": "B", "R": "LB", "mouse": "R-stick"}
const MOUSE := {"Click": 1, "Right click": 2, "Scroll": 3, "mouse": 0}
const FLY := 0.7

signal noise(name: String)            ## a sound for the paperwork: main plays it

var typing: bool:
	get: return _form.typing
var chat := Chat.new()
var popup := Interruption.new()
var main: Main                    ## set by Main: the goal note reads the workshop through it
var lanes: Lanes
var card_hook := Callable()       ## a mode (Overtime, the daily shift) may rewrite the card and the quota box: returns {} or day, clock, late, bar, quota_head, quota_num
var pad := false                  ## the last thing the player touched was a gamepad
var _pad_changed := false
var _fx: Dictionary
var _card: Control
var _day: Label
var _clock: Label
var _holes: Gauges.Holes
var _note: Control
var _note_head: Label
var _note_text: Label
var _note_foot: Label
var _tick: Control
var _note_body := ""
var _peel: Tween
var _tutorial := ""
var _goal_read := 0.0
var _goal_seen := ""
var _goal_since := 0.0
var _quota_box: Control
var _quota_head: Label
var _quota_num: Label
var _presents: Gauges.Presents
var _slip: Control
var _aura: Label
var _rank: Label
var _printed: Array[Label] = []
var _aura_shown := 0.0
var _flame: Gauges.Flame
var _flame_box: Control
var _writeups: Control
var _writeups_text: Label
var _pinned: Control
var _pinned_text: Label
var _keys: HFlowContainer
var _keys_text := ""
var _msg: Control
var _msg_text: Label
var _verdict: Control
var _stamp: PanelContainer
var _stamp_why: Label
var _speech: Control
var _subtitle: Label
var _subtitle_left := 0.0
var _subtitle_age := 0.0
var _memo := MemoSlip.new()
var _form := ReviewForm.new()
var _flash: ColorRect
var _bored: Control
var _closeup: SubViewport
var _was_late := -1
var _last_day_mode := -1
var _last_day := -1
var _last_clock_mode := -1
var _last_clock_min := -1
var _last_quota_mode := -1
var _last_acc := -1
var _last_quota := -1
var _last_writeups := -1
var _last_aura := -(1 << 30)
var _last_rank := -1
var _last_pinned_id := ""
var _last_subtitle_ratio := -1.0
var _last_closeup_mode := SubViewport.UPDATE_DISABLED


## `show` is the runner channel, `face` the world spot of Gretchen's screen.
func setup(data: GameData, ev: Events, channel: SubViewport, face: Vector3) -> void:
	_fx = data.tuning.fx
	lanes = Lanes.new()
	add_child(lanes)
	lanes.still = _fx.reduced_motion
	_flash = ColorRect.new()
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.color = Color.TRANSPARENT
	add_child(_flash)
	_make_left()
	_make_right()
	_make_centre()
	_make_keys()
	_make_speech(face)
	lanes.add(chat, &"chat", self, 3)
	_make_bored(channel)
	_make_memo()
	add_child(popup)
	_make_form(data, ev)
	for c: Control in [popup, _memo, _form]:
		lanes.solid(c)
	ev.message.connect(say)


## Top left: a punch card whose holes go as the day does, and one sticky note with what to do next.
func _make_left() -> void:
	var card := Desk.sheet(Color("f1dba0"), {"margin": 16, "width": 388.0, "border": 4.0, "shadow": 7.0})
	card.name = "Card"
	var v := VBoxContainer.new()
	v.add_theme_constant_override(&"separation", 4)
	card.add_child(v)
	var row := HBoxContainer.new()
	v.add_child(row)
	_day = Ui.label("", 40, Ui.INK, Ui.BOLD)
	_day.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_day)
	_clock = Desk.typed("", 40)
	row.add_child(_clock)
	_holes = Gauges.Holes.new()
	v.add_child(_holes)
	card.set_meta(&"rest_rot", 0.0)
	_card = card
	lanes.add(card, &"tl", self, 9)
	var note := Desk.sheet(Desk.STICKY, {"margin": 16, "fold": 22.0, "width": 400.0, "border": 3.0, "shadow": 6.0})
	note.name = "Goal"
	var nv := VBoxContainer.new()
	nv.add_theme_constant_override(&"separation", 2)
	note.add_child(nv)
	_note_head = Desk.typed("", 24, Color("6b5a10"))
	_note_text = Ui.label("", 32, Ui.INK, Ui.BOLD)
	_note_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note_text.custom_minimum_size.x = 366.0
	_note_foot = Desk.typed("", 24, Color("6b5a10"))
	nv.add_child(_note_head)
	nv.add_child(_note_text)
	nv.add_child(_note_foot)
	_tick = Control.new()
	_tick.visible = false
	_tick.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tick.draw.connect(func() -> void:
		var s := _tick.size
		_tick.draw_polyline(PackedVector2Array([Vector2(s.x * 0.18, s.y * 0.55), Vector2(s.x * 0.4, s.y * 0.85), Vector2(s.x * 0.84, s.y * 0.15)]), Color(Desk.STAMP_GREEN, 0.92), 22.0))
	note.add_child(_tick)
	note.rotation = 0.03
	note.set_meta(&"rest_rot", 0.03)
	note.visible = false
	lanes.add(note, &"tl", self, 10)
	_note = note


## Top right: the quota as presents, the pay slip with the rank badge, the combo fire, write-up slips, the memo in force.
func _make_right() -> void:
	var quota := Desk.sheet(Desk.PAPER, {"margin": 14, "width": 400.0, "border": 4.0, "shadow": 7.0})
	quota.name = "Quota"
	var h := HBoxContainer.new()
	h.add_theme_constant_override(&"separation", 14)
	quota.add_child(h)
	var v := VBoxContainer.new()
	v.add_theme_constant_override(&"separation", -4)
	h.add_child(v)
	_quota_head = Desk.typed("", 24, Color("6b5f4a"))
	_quota_num = Ui.label("", 50, Ui.INK, Ui.BOLD)
	v.add_child(_quota_head)
	v.add_child(_quota_num)
	_presents = Gauges.Presents.new()
	_presents.still = _fx.reduced_motion
	h.add_child(_presents)
	_quota_box = quota
	lanes.add(quota, &"tr", self, 10)
	var slip := Desk.sheet(Desk.PAPER, {"margin": 14, "width": 400.0, "border": 4.0, "shadow": 7.0 })
	slip.name = "Slip"
	var sv := VBoxContainer.new()
	sv.add_theme_constant_override(&"separation", 0)
	slip.add_child(sv)
	var top := HBoxContainer.new()
	sv.add_child(top)
	var aura_word := Desk.typed(tr("UI_SLIP_AURA"), 28)
	aura_word.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(aura_word)
	_aura = Ui.label("", 50, Ui.INK, Ui.BOLD)
	top.add_child(_aura)
	for i in 2:
		var l := Desk.typed("", 24, Color("5b5368"))
		_printed.append(l)
		sv.add_child(l)
	var badge := PanelContainer.new()
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bs := Ui.box(Color.WHITE, 6, 4, 8)
	bs.shadow_size = 0
	bs.shadow_color = Color.TRANSPARENT
	badge.add_theme_stylebox_override(&"panel", bs)
	var bv := VBoxContainer.new()
	bv.add_theme_constant_override(&"separation", 0)
	badge.add_child(bv)
	var strip := Ui.label(tr("UI_SLIP_BADGE"), 24, Color.WHITE, Ui.BOLD)
	strip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var sbox := StyleBoxFlat.new()
	sbox.bg_color = Desk.STAMP_RED
	sbox.set_corner_radius_all(4)
	sbox.content_margin_top = 0
	sbox.content_margin_bottom = 0
	strip.add_theme_stylebox_override(&"normal", sbox)
	bv.add_child(strip)
	_rank = Ui.label("", 38, Desk.BIRO, Ui.BOLD)
	_rank.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bv.add_child(_rank)
	var gap := Control.new()
	gap.custom_minimum_size.y = 6.0
	sv.add_child(gap)
	sv.add_child(badge)
	_slip = slip
	lanes.add(slip, &"tr", self, 9)
	var back := Desk.pill(0.86, 6, 16)
	back.name = "Combo"
	_flame = Gauges.Flame.new()
	_flame.still = _fx.reduced_motion
	_flame.word = tr("UI_COMBO")
	back.add_child(_flame)
	back.visible = false
	_flame_box = back
	lanes.add(back, &"tr", self, 8)
	var wu := Desk.sheet(Color("ffa6c9"), {"margin": 12, "border": 3.0, "shadow": 6.0, "width": 400.0})
	wu.name = "Writeups"
	_writeups_text = Ui.label("", 34, Ui.INK, Ui.BOLD)
	wu.add_child(_writeups_text)
	wu.rotation = -0.02
	wu.set_meta(&"rest_rot", -0.02)
	wu.visible = false
	_writeups = wu
	lanes.add(wu, &"tr", self, 7)
	var memo_note := Desk.sheet(Color("9fe8ff"), {"margin": 16, "fold": 20.0, "border": 3.0, "shadow": 6.0, "width": 400.0})
	memo_note.name = "Memo"
	var mv := VBoxContainer.new()
	mv.add_theme_constant_override(&"separation", 0)
	memo_note.add_child(mv)
	mv.add_child(Desk.typed(tr("UI_MEMO_PIN"), 24, Color("27566a")))
	_pinned_text = Ui.label("", 32, Ui.INK, Ui.BOLD)
	_pinned_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_pinned_text.custom_minimum_size.x = 360.0
	mv.add_child(_pinned_text)
	var pin := Desk.drawing_pin()
	pin.position = Vector2(184.0, -22.0)
	memo_note.add_child(_loose(pin))
	memo_note.rotation = 0.025
	memo_note.set_meta(&"rest_rot", 0.025)
	memo_note.visible = false
	_pinned = memo_note
	lanes.add(memo_note, &"tr", self, 6)


## A sheet stretches every child over itself; a thing that should keep its own spot goes in a plain holder.
func _loose(c: Control) -> Control:
	var h := Control.new()
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(c)
	return h


## The middle: one message, or one verdict, at a time and never on the aim point.
func _make_centre() -> void:
	var msg := Desk.sheet(Desk.PAPER, {"margin": 18, "border": 5.0, "shadow": 8.0})
	msg.name = "Message"
	_msg_text = Ui.label("", 50, Ui.INK, Ui.BOLD)
	_msg_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_msg_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	msg.add_child(_msg_text)
	var tape := Desk.tape(110.0, -0.1)
	tape.position = Vector2(20.0, -30.0)
	msg.add_child(_loose(tape))
	msg.rotation = -0.012
	msg.set_meta(&"rest_rot", -0.012)
	_msg = msg
	lanes.add(msg, &"centre", self, 4, {"on_show": func() -> void: Desk.slide(_msg, Vector2(0, -90), _fx.reduced_motion, 0.25)})
	var v := VBoxContainer.new()
	v.name = "Verdict"
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override(&"separation", 26)
	var top := Control.new()
	top.custom_minimum_size.y = 34.0
	v.add_child(top)
	var wrap := CenterContainer.new()
	v.add_child(wrap)
	_stamp = Desk.stamp("X", 120, Desk.STAMP_RED, -0.09)
	wrap.add_child(_stamp)
	var why := Desk.sheet(Desk.PAPER, {"margin": 12, "border": 3.0, "shadow": 5.0})
	_stamp_why = Desk.typed("", 26)
	_stamp_why.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_stamp_why.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	why.add_child(_stamp_why)
	var wc := CenterContainer.new()
	wc.add_child(why)
	v.add_child(wc)
	_verdict = v
	lanes.add(v, &"centre", self, 8, {"on_show": func() -> void: Desk.slam(_stamp, _fx.reduced_motion)})


func _make_keys() -> void:
	_keys = HFlowContainer.new()
	_keys.alignment = FlowContainer.ALIGNMENT_CENTER
	_keys.add_theme_constant_override(&"h_separation", 14)
	_keys.add_theme_constant_override(&"v_separation", 8)
	_keys.name = "Keys"
	_keys.visible = false
	lanes.add(_keys, &"desk", self, 10, {"moon": true})


## Her call: a little video tile with her real face, and a typed transcript beside it.
func _make_speech(face: Vector3) -> void:
	var h := HBoxContainer.new()
	h.name = "Call"
	h.add_theme_constant_override(&"separation", 14)
	var tile := PanelContainer.new()
	tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_theme_stylebox_override(&"panel", Ui.box(Ui.INK, 5, 5, 12))
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override(&"separation", 2)
	tile.add_child(tv)
	var hole := SubViewportContainer.new()
	hole.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tv.add_child(hole)
	_closeup = SubViewport.new()
	_closeup.size = Vector2i(176, 128)
	_closeup.positional_shadow_atlas_size = 0
	_closeup.render_target_update_mode = SubViewport.UPDATE_DISABLED
	hole.add_child(_closeup)
	var cam := Camera3D.new()
	cam.fov = 40.0
	cam.cull_mask = Gretchen.GRETCHEN_LAYER
	cam.far = 2.5
	_closeup.add_child(cam)
	cam.position = face + Vector3(0, 0, 1.75)
	var cap := Ui.label(tr("UI_CALL_NAME"), 24, Color.WHITE, Ui.BOLD)
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tv.add_child(cap)
	h.add_child(tile)
	var paper := Desk.sheet(Desk.PAPER, {"margin": 14, "border": 4.0, "shadow": 7.0, "ring": 22.0, "ring_at": Vector2(0.92, 0.12)})
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override(&"separation", 2)
	paper.add_child(pv)
	pv.add_child(Desk.typed(tr("UI_CALL_HEAD"), 24, Color("7a7266")))
	_subtitle = Desk.typed("", 28)
	_subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_subtitle.custom_minimum_size = Vector2(600, 64)
	pv.add_child(_subtitle)
	h.add_child(paper)
	h.visible = false
	_speech = h
	lanes.add(h, &"desk", self, 6)


func _make_bored(channel: SubViewport) -> void:
	var b := Ui.panel(Ui.INK, 0, 8)
	b.name = "Bored"
	var v := VBoxContainer.new()
	b.add_child(v)
	var screen := TextureRect.new()
	screen.texture = channel.get_texture()
	screen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	screen.stretch_mode = TextureRect.STRETCH_SCALE
	screen.custom_minimum_size = Vector2(176, 261)
	v.add_child(screen)
	var l := Ui.label(tr("HUD_BORED"), 26, Color.WHITE, Ui.BOLD)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 176.0
	v.add_child(l)
	b.visible = false
	_bored = b
	lanes.add(b, &"edge", self, 8)


func _make_memo() -> void:
	add_child(_memo)
	_memo.noise.connect(noise.emit)
	_memo.target = func() -> Rect2: return _pinned.get_global_rect()
	_memo.docked.connect(func() -> void:
		if _pinned.visible:
			Ui.pop(_pinned, 1.4, 0.3))


func _make_form(data: GameData, ev: Events) -> void:
	_form.setup(data)
	_form.still = _fx.reduced_motion
	_form.noise.connect(noise.emit)
	add_child(_form)
	ev.happened.connect(_form.on_event)
	popup.closed.connect(func(_id: String) -> void: _form.popup_closed(popup.how))


## What the review needs to know that its arguments do not say: {career, aura, before, save}.
func review_context(info: Dictionary) -> void:
	_form.context = info


# ---------------------------------------------------------------- showing things

func show_shift(s: Shift, aura: Aura, career: Career) -> void:
	var working := s.state == Shift.State.WORKING
	var review := s.state == Shift.State.REVIEW
	lanes.moon = main != null and main.away
	lanes.still = _fx.reduced_motion
	_presents.still = _fx.reduced_motion
	_flame.still = _fx.reduced_motion
	_card.visible = not review
	var over: Dictionary = card_hook.call() if card_hook.is_valid() else {}
	if over.has("day"):
		_last_day_mode = 2
		_set_text(_day, String(over.day))
	elif s.mine:
		if _last_day_mode != 1:
			_last_day_mode = 1
			_set_text(_day, tr("HUD_MINE"))
	elif _last_day_mode != 0 or career.day != _last_day:
		_last_day_mode = 0
		_last_day = career.day
		_set_text(_day, tr("DAY_%d" % career.day))
	if over.has("clock"):
		_last_clock_mode = 2
		_set_text(_clock, String(over.clock))
	elif working:
		var minutes := int(540.0 + s.progress() * 480.0)
		if _last_clock_mode != 1 or minutes != _last_clock_min:
			_last_clock_mode = 1
			_last_clock_min = minutes
			_set_text(_clock, s.clock_text())
	elif _last_clock_mode != 0:
		_last_clock_mode = 0
		_set_text(_clock, tr("UI_CLOCK_WAIT"))
	var late: bool = over.get("late", working and s.time_left() <= 30.0)
	if int(late) != _was_late:
		_was_late = int(late)
		_clock.add_theme_color_override(&"font_color", Desk.STAMP_RED if late else Ui.INK)
	_holes.set_state(40 if review else (int(float(over.get("bar", s.progress())) * 40.0) if working else 0), late)
	var card_rot := sin(Time.get_ticks_msec() * 0.018) * 0.012 if late and not _fx.reduced_motion else 0.0
	if _card.rotation != card_rot:
		_card.rotation = card_rot
	_quota_box.visible = working
	if over.has("quota_head"):
		_last_quota_mode = 2
		_set_text(_quota_head, String(over.quota_head))
	elif s.mine:
		if _last_quota_mode != 1:
			_last_quota_mode = 1
			_set_text(_quota_head, tr("HUD_COAL"))
	elif _last_quota_mode != 0:
		_last_quota_mode = 0
		_set_text(_quota_head, tr("HUD_QUOTA"))
	if over.has("quota_num"):
		_last_acc = -1
		_set_text(_quota_num, String(over.quota_num))
	else:
		var acc := int(s.stats.accepted)
		if acc != _last_acc or s.quota != _last_quota:
			_last_acc = acc
			_last_quota = s.quota
			_set_text(_quota_num, "%d / %d" % [acc, s.quota])
	_presents.visible = not over.has("quota_num")
	_presents.set_state(mini(int(s.stats.accepted), s.quota), s.quota)
	_pinned.visible = working and not s.memo.is_empty()
	if _pinned.visible:
		var mid := String(s.memo.id)
		if mid != _last_pinned_id:
			_last_pinned_id = mid
			_set_text(_pinned_text, tr("MEMO_%s_SHORT" % mid))
	_writeups.visible = working and career.writeups > 0 and over.is_empty()
	if _writeups.visible and career.writeups != _last_writeups:
		_last_writeups = career.writeups
		_set_text(_writeups_text, tr("HUD_WRITEUPS").format({"n": career.writeups, "of": 3}))
	_slip.visible = working
	_aura_shown = lerpf(_aura_shown, aura.total, 0.12)
	if absf(_aura_shown - aura.total) < 1.0:
		_aura_shown = aura.total
	var aura_i := int(_aura_shown)
	if aura_i != _last_aura:
		_last_aura = aura_i
		_set_text(_aura, _commas(aura_i))
	var r := aura.rank()
	if r != _last_rank:
		_last_rank = r
		_set_text(_rank, tr("AURA_RANK_%d" % r))
	_flame_box.visible = working and aura.combo > 1
	if _flame_box.visible:
		_flame.sigma = 8 if main == null else int(main.data.tuning.aura.sigma_at)
		_flame.set_state(aura.combo, aura.left / (10.0 if main == null else float(main.data.tuning.aura.window)), aura.left)
	_update_note(s, working)


## The note is the tutorial step if there is one, else the next useful thing in the room. A changed step is ticked off and peeled.
func _update_note(s: Shift, working: bool) -> void:
	_note.visible = s.state != Shift.State.REVIEW
	var head := ""
	var body := ""
	if _tutorial != "":
		var parts := _tutorial.split("  ", true, 1)
		head = tr("UI_GOAL_STEP").format({"n": parts[0].get_slice("/", 0), "of": parts[0].get_slice("/", 1)}) if parts.size() == 2 and "/" in parts[0] else tr("UI_GOAL_HEAD_NOW")
		body = parts[1] if parts.size() == 2 and "/" in parts[0] else _tutorial
	elif main != null:
		var tc := Time.get_ticks_msec() / 1000.0
		if tc - _goal_read > 0.25:
			_goal_read = tc
			var state := GoalNote.read(main)
			var line := GoalNote.say(state)
			if line[1] != _goal_seen:
				_goal_seen = line[1]
				_goal_since = tc
			_set_text(_note_foot, GoalNote.foot(state))
			if tc - _goal_since > 0.45 or _note_body == "":
				head = line[0]
				body = line[1]
	if body != "":
		_set_note(head, body)
	_note_foot.visible = _tutorial == "" and _note_foot.text != "" and working


func _set_note(head: String, body: String) -> void:
	if body == _note_body:
		_set_text(_note_head, head)
		return
	var first := _note_body == ""
	_note_body = body
	if first or _fx.reduced_motion:
		_set_text(_note_head, head)
		_set_text(_note_text, body)
		return
	if _peel != null:
		_peel.kill()
	_note.position = Vector2.ZERO
	_note.modulate.a = 1.0
	_tick.visible = true
	Ui.pop(_tick, 0.5, 0.2)
	_peel = create_tween()
	_peel.tween_interval(0.32)
	_peel.tween_property(_note, "position", Vector2(90, 70), 0.26).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_peel.parallel().tween_property(_note, "rotation", 0.6, 0.26)
	_peel.parallel().tween_property(_note, "modulate:a", 0.0, 0.26)
	_peel.tween_callback(func() -> void:
		_note_head.text = head
		_note_text.text = body
		_tick.visible = false
		_note.position = Vector2.ZERO
		_note.rotation = 0.03
		_note.modulate.a = 1.0
		Ui.pop(_note, 1.18, 0.18))


func combo_left(_part: float) -> void:
	pass   # the fire reads the aura itself in show_shift


static func _set_text(l: Label, s: String) -> void:
	if l.text != s:
		l.text = s


static func _commas(n: int) -> String:
	var s := str(absi(n))
	var i := s.length() - 3
	while i > 0:
		s = s.insert(i, ",")
		i -= 3
	return ("-" if n < 0 else "") + s


## The tutorial step. Empty goes back to the room's own suggestion.
func goal(text: String) -> void:
	_tutorial = text


func bored(yes: bool) -> void:
	if yes != _bored.visible:
		_bored.visible = yes
		if yes:
			Ui.pop(_bored)


## Key caps with words. A string like "Click  lift     G  glue" is a list of (key, words); the pad shows its own button names.
func prompt(keys: Array[String]) -> void:
	var text := "     ".join(keys.map(func(k: String) -> String: return tr(k)))
	if text == _keys_text and not _pad_changed:
		return
	_pad_changed = false
	_keys_text = text
	for c in _keys.get_children():
		c.queue_free()
		_keys.remove_child(c)
	var width := 0.0
	if text != "":
		for seg in text.split("     ", false):
			var kv := seg.split("  ", true, 1)
			var pair := _key_pair(kv[0] if kv.size() == 2 else "", kv[1] if kv.size() == 2 else seg)
			_keys.add_child(pair)
			width += pair.get_combined_minimum_size().x + 14.0
	_keys.custom_minimum_size.x = minf(width, 900.0)
	_keys.visible = text != ""
	_keys.reset_size()


func _key_pair(key: String, words: String) -> Control:
	var p := Desk.pill(0.82, 8, 16)
	var h := HBoxContainer.new()
	h.add_theme_constant_override(&"separation", 8)
	p.add_child(h)
	if key != "":
		var i := 0
		for part in key.split(" + "):
			if i > 0:
				h.add_child(Ui.label("+", 30, Color.WHITE, Ui.BOLD))
			i += 1
			if pad:
				h.add_child(Desk.keycap(PADS.get(part, part)))
			elif MOUSE.has(part):
				h.add_child(Desk.mouse_glyph(MOUSE[part]))
			else:
				h.add_child(Desk.keycap(part))
	var l := Ui.label(words, 30, Color.WHITE, Ui.TEXT)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(l)
	return p


func _input(event: InputEvent) -> void:
	var now := pad
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf((event as InputEventJoypadMotion).axis_value) > 0.5):
		now = true
	elif event is InputEventKey or event is InputEventMouseButton:
		now = false
	if now != pad:
		pad = now
		_pad_changed = true


## Her words, in her call.
func subtitle(text: String) -> void:
	_set_text(_subtitle, text)
	_subtitle_left = 2.2 + text.length() * 0.055
	_subtitle_age = 0.0
	_last_subtitle_ratio = -1.0


func hush() -> void:
	_subtitle_left = 0.0


func say(text: String, seconds: float) -> void:
	if seconds <= 0.0 or text == "":
		lanes.cancel(_msg)
		return
	_msg_text.text = text
	Desk.fit(_msg_text, 820.0)
	lanes.announce(_msg, seconds)


## "+500 AURA" flies to the pay slip and the slip prints the new line.
func aura_changed(points: int) -> void:
	var l := Ui.label("%s%s AURA" % ["+" if points > 0 else "-", _commas(absi(points))], clampi(40 + absi(points) / 25, 40, 84), Color("6dff9c") if points > 0 else Color("ff5a5a"), Ui.BOLD, 14)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	var screen := get_viewport().get_visible_rect().size
	var from := Vector2(screen.x / 2.0 + randf_range(-200, 200) - l.get_minimum_size().x / 2.0, screen.y * 0.3)
	l.position = from
	var to := _slip.get_global_transform() * (_slip.size / 2.0) - l.get_minimum_size() / 2.0
	if _fx.reduced_motion:
		l.queue_free()
		_print_line(points)
		return
	var tw := create_tween()
	tw.tween_property(l, "position", from + Vector2(0, -40 if points > 0 else 40), 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "position", to, FLY).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(l, "scale", Vector2.ONE * 0.4, FLY)
	tw.tween_callback(func() -> void:
		l.queue_free()
		_print_line(points))


## The slip types a new line and the old ones move up.
func _print_line(points: int) -> void:
	var pool := "UI_REC_BIG" if points >= 900 else ("UI_REC_UP" if points > 0 else "UI_REC_DOWN")
	var n := 3 if pool == "UI_REC_BIG" else 6
	var reason := tr("%s_%d" % [pool, randi_range(1, n)])
	var amount := "%s%d" % ["+" if points > 0 else "-", absi(points)]
	_printed[1].text = _printed[0].text
	_printed[1].visible_ratio = 1.0
	_printed[0].text = reason.substr(0, 14).rpad(25 - amount.length(), ".") + amount
	_printed[0].add_theme_color_override(&"font_color", Desk.STAMP_GREEN if points > 0 else Desk.STAMP_RED)
	_printed[0].visible_ratio = 1.0 if _fx.reduced_motion else 0.0
	if not _fx.reduced_motion:
		create_tween().tween_property(_printed[0], "visible_ratio", 1.0, 0.3)


## One soft wash of colour. Never a strobe.
func flash(color: Color, strength := 0.35) -> void:
	if _fx.reduced_motion:
		return
	_flash.color = Color(color, strength)
	create_tween().tween_property(_flash, "color:a", 0.0, 0.55)


## The verdict: a rubber stamp slams down and the reason is typed on a slip under it.
func stamp(verdict: StringName, word: String, why: String) -> void:
	var color: Color = {Inspection.BOOK: Desk.STAMP_GREEN, Inspection.COMPLIANT: Color("b87800")}.get(verdict, Desk.STAMP_RED)
	Desk.restamp(_stamp, word, color, 120 if word.length() <= 12 else 84)
	_stamp_why.text = why
	Desk.fit(_stamp_why, 760.0)
	lanes.announce(_verdict, 3.4)


## The memo drops onto the view, is read for `seconds`, then flies to the pin in the top right.
func memo(id: String, seconds := 6.0) -> void:
	_memo.still = _fx.reduced_motion
	_memo.show_memo(id, seconds)


func review(stats: Dictionary, quota: int, grade: String, lines: Array[String], title: String, extra: String) -> void:
	_memo.dismiss()
	popup.clear()
	bored(false)
	_form.still = _fx.reduced_motion
	_form.show_review(stats, quota, grade, lines, title, extra)


func finish_typing() -> void:
	_form.finish_typing()


func close_review() -> void:
	_form.leave()


func _process(delta: float) -> void:
	if _subtitle_left > 0.0:
		_subtitle_left -= delta
		_subtitle_age += delta
	var show_speech := visible and _subtitle_left > 0.0 and not _form.visible
	if _speech.visible != show_speech:
		_speech.visible = show_speech
	var mode := SubViewport.UPDATE_WHEN_VISIBLE if show_speech else SubViewport.UPDATE_DISABLED
	if mode != _last_closeup_mode:
		_last_closeup_mode = mode
		_closeup.render_target_update_mode = mode
	if show_speech:
		var ratio := 1.0 if _fx.reduced_motion else minf(1.0, _subtitle_age * 60.0 / maxf(1.0, _subtitle.text.length()))
		if ratio != _last_subtitle_ratio:
			_last_subtitle_ratio = ratio
			_subtitle.visible_ratio = ratio
