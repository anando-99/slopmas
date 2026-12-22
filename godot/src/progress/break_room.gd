class_name BreakRoom
extends CanvasLayer
## Between the review and the next shift: Gretchen's HR catalogue on a desk. Aura is spent here, from a wallet of its own, so the
## rank never suffers. Tabs: tools, looks, useless things, the teaser shelf, your employee file and the collection. One press skips it.
## Design: design/gdd/progression.md

const SIZE := Vector2(1920, 1080)
const CARD := Vector2(350, 296)
const PER_PAGE := 6
const TABS := [["tool", "PG_BR_TAB_tool"], ["look", "PG_BR_TAB_look"], ["junk", "PG_BR_TAB_junk"], ["locked", "PG_BR_TAB_locked"], ["file", "PG_BR_TAB_file"], ["col", "PG_BR_TAB_col"]]
const CATS := ["toys", "presents", "junk", "villains", "memos", "incidents"]
const HUES := [Color("fff7d6"), Color("e3f2ff"), Color("ffe3ee"), Color("e6f7d9")]

var is_open := false
var tab := "tool"
var cat := "toys"
var pages := {}

var _main: Main
var _p: Progress
var _l: Ledger
var _cat: Catalog
var _then: Callable
var _browse := false
var _held_screen := ""
var _mouse := Input.MOUSE_MODE_CAPTURED
var _shade: ColorRect
var _stage: Control
var _page: Control
var _binder: Control
var _body: Control
var _wallet: Label
var _gain: Label
var _goal_name: Label
var _goal_bar: Control
var _goal_note: Label
var _goal_buy: Button
var _flavor: Label
var _tabs := {}
var _busy := false
var _cam: Camera3D
var _shown_wallet := 0.0
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	layer = 12
	process_mode = Node.PROCESS_MODE_ALWAYS


func setup(main: Main, progress: Progress) -> void:
	_main = main
	_p = progress
	_l = progress.ledger
	_cat = progress.catalog
	_shade = ColorRect.new()
	_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shade.mouse_filter = Control.MOUSE_FILTER_STOP         # nothing underneath (the pause slip) may be clicked
	_shade.color = Color(0.08, 0.04, 0.12, 0.66)
	_shade.visible = false
	add_child(_shade)
	get_viewport().size_changed.connect(_fit)
	_rng.randomize()


func still() -> bool:
	return bool(_main.data.tuning.fx.reduced_motion)


func _fit() -> void:
	if _stage != null:
		_stage.position = ((get_viewport().get_visible_rect().size - SIZE) / 2.0).round()


# ---------------------------------------------------------------- opening and closing

## `then` runs when the player walks back out. `browse`: opened from the pause slip, nothing to go back to.
func open(then: Callable, browse: bool) -> void:
	if is_open:
		return
	is_open = true
	_then = then
	_browse = browse
	_held_screen = _main.menu.screen
	_mouse = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if not browse:
		_main.menu.screen = "break"
		_main.elf.frozen = true
		_main.hud.visible = false
	_shade.visible = true
	_p._poll_rank()
	var news := _promote()
	if not news.is_empty():
		_ceremony(news)
	else:
		_desk()


func _leave() -> void:
	if _busy or not is_open:
		return
	_clear()
	is_open = false
	_shade.visible = false
	_p.flush()
	if _browse:
		Input.mouse_mode = _mouse
	else:
		_main.menu.screen = _held_screen
		_main.elf.frozen = false
		_main.hud.visible = true
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if _then.is_valid():
		_then.call_deferred()


func _clear() -> void:
	if _page != null:
		_page.queue_free()
		_page = null
	_stage = null
	_tabs.clear()


func _stage_new() -> Control:
	_clear()
	_page = Control.new()
	_page.set_anchors_preset(Control.PRESET_FULL_RECT)
	_page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_page.theme = Ui.theme()
	add_child(_page)
	_stage = Control.new()
	_stage.size = SIZE
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_page.add_child(_stage)
	_fit()
	return _stage


func _input(event: InputEvent) -> void:
	if not is_open:
		return
	if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"free_mouse"):
		get_viewport().set_input_as_handled()
		_leave()
	elif _binder != null and not _busy:
		if event.is_action_pressed(&"ui_page_down") or (event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_RIGHT_SHOULDER):
			_step_tab(1)
		elif event.is_action_pressed(&"ui_page_up") or (event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_LEFT_SHOULDER):
			_step_tab(-1)


func _step_tab(by: int) -> void:
	var i := 0
	for t in TABS.size():
		if TABS[t][0] == tab:
			i = t
	_goto((TABS[posmod(i + by, TABS.size())] as Array)[0])


# ---------------------------------------------------------------- the promotion

## Hand out the workshop gifts of every rank reached since last time. Returns what to announce, {} when nothing.
func _promote() -> Dictionary:
	if _l.best_rank <= _l.celebrated:
		return {}
	var items: Array[String] = []
	var gifts: Array[String] = []
	for r in range(_l.celebrated + 1, _l.best_rank + 1):
		var n := _cat.rank_news(r)
		for id: String in n.items:
			if not items.has(id):
				items.append(id)
		if n.gift != "":
			gifts.append(n.gift)
			_l.give(n.gift)
	var rank := _l.best_rank
	_l.celebrated = rank
	_p.looks.apply()
	_p.perks.apply()
	_p.flush()
	return {"rank": rank, "items": items, "gifts": gifts}


func _focus_safe(c: Control) -> void:
	if not is_instance_valid(c) or c.is_queued_for_deletion() or not c.is_visible_in_tree():
		return
	var target: Control = c
	if target.focus_mode == Control.FOCUS_NONE:
		target = _first_focusable(c)
	if target != null and is_instance_valid(target) and not target.is_queued_for_deletion() and target.is_visible_in_tree() and target.focus_mode != Control.FOCUS_NONE:
		target.grab_focus()


func _first_focusable(root: Node) -> Control:
	if root == null or not is_instance_valid(root):
		return null
	for child: Node in root.get_children():
		if child is Control:
			var cc := child as Control
			if cc.is_visible_in_tree() and not cc.is_queued_for_deletion() and cc.focus_mode != Control.FOCUS_NONE:
				return cc
			var nested := _first_focusable(cc)
			if nested != null:
				return nested
	return null


func _ceremony(news: Dictionary) -> void:
	var stage := _stage_new()
	var cert := Desk.sheet(Desk.PAPER, {"margin": 34, "width": 1000.0, "ruled": 44.0, "ring": 54.0, "ring_at": Vector2(0.88, 0.12), "fold": 40.0})
	var v := VBoxContainer.new()
	v.add_theme_constant_override(&"separation", 8)
	cert.add_child(v)
	v.add_child(Desk.typed(tr("PG_BR_RANKUP_FORM"), 24, Color("7a7266")))
	v.add_child(Ui.label(tr("PG_BR_RANKUP"), 110, Desk.STAMP_RED, Ui.BOLD))
	v.add_child(Ui.label(tr("PG_BR_RANKUP_TO").format({"name": tr("AURA_RANK_%d" % int(news.rank))}), 60, Ui.INK, Ui.BOLD))
	var quip := Desk.typed(tr("PG_RANKUP_%d" % int(news.rank)), 28, Color("4a4256"))
	quip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	quip.custom_minimum_size.x = 920
	v.add_child(quip)
	v.add_child(Ui.label(tr("PG_BR_RANKUP_NEW"), 38, Desk.BIRO, Ui.BOLD))
	var names: Array[String] = []
	for id: String in news.items:
		names.append(tr("PG_I_" + id))
	var list := Desk.typed(", ".join(names) if not names.is_empty() else tr("PG_BR_RANKUP_NONE"), 28)
	list.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	list.custom_minimum_size.x = 920
	v.add_child(list)
	for g: String in news.gifts:
		v.add_child(Ui.label(tr("PG_BR_RANKUP_GIFT"), 38, Desk.BIRO, Ui.BOLD))
		var gl := Desk.typed("%s. %s" % [tr("PG_I_" + g), tr("PG_I_%s_D1" % g)], 28)
		gl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		gl.custom_minimum_size.x = 920
		v.add_child(gl)
	var ok := Desk.paper_button(tr("PG_BR_RANKUP_OK"), Color("8be3a0"), 44)
	v.add_child(ok)
	stage.add_child(cert)
	cert.reset_size()
	cert.position = ((SIZE - cert.size) / 2.0).round()
	cert.rotation = -0.012
	Desk.pin(cert, Desk.tape(150, -0.3), Vector2(430, -16))
	var seal := Desk.stamp(tr("PG_BR_RANKUP"), 70, Desk.STAMP_GREEN, 0.16)
	stage.add_child(seal)
	seal.reset_size()
	seal.position = cert.position + Vector2(cert.size.x - seal.size.x - 40.0, 40.0)
	_noise("paper")
	Desk.deal([cert], still(), 0.0)
	var ws: WeakRef = weakref(self)
	var wseal: WeakRef = weakref(seal)
	get_tree().create_timer(0.0 if still() else 0.5, true, false, true).timeout.connect(func() -> void:
		var br := ws.get_ref() as BreakRoom
		var sr := wseal.get_ref() as Control
		if br != null and sr != null:
			Desk.slam(sr, br.still(), 0.16)
			br._noise("stamp")
			br._noise("fanfare_3")
			br._noise("airhorn"))
	ok.pressed.connect(func() -> void:
		_noise("ui_click")
		if not (news.gifts as Array).is_empty():
			await _showcase(String(news.gifts[0]))
		_desk())
	_focus_safe.call_deferred(ok)


func _noise(n: String) -> void:
	_main.sound.ui(n)


## Cut away to the thing you just got: the stage hides, a camera goes to the spot (or your own hands are simply in view).
func _showcase(id: String) -> void:
	_busy = true
	var spec := _p.looks.showcase(id)
	var prev_cam := get_viewport().get_camera_3d()
	if _page != null:
		_page.visible = false
	_shade.color.a = 0.0
	if not spec.is_empty():
		_cam = Camera3D.new()
		_cam.fov = 62.0
		_main.add_child(_cam)
		Toon.ink(_cam)
		_p.looks.hide_view(true)
		_cam.global_position = spec.from
		_cam.look_at(spec.to)
		_cam.make_current()
	var banner := Desk.stamp(tr("PG_BR_INSTALLED"), 90, Desk.STAMP_GREEN, -0.08)
	add_child(banner)
	banner.reset_size()
	banner.position = Vector2((get_viewport().get_visible_rect().size.x - banner.size.x) / 2.0, 60.0)
	Desk.slam(banner, still(), 0.16)
	_noise("stamp")
	_noise("sparkle")
	await get_tree().create_timer(1.0 if still() else float(_p.cfg.break.showcase), true, false, true).timeout
	if is_instance_valid(banner):
		banner.queue_free()
	if _cam != null:
		_cam.queue_free()
		_cam = null
		_p.looks.hide_view(false)
		if is_instance_valid(prev_cam):
			prev_cam.make_current()
		elif is_instance_valid(_main) and is_instance_valid(_main.elf) and is_instance_valid(_main.elf.camera):
			_main.elf.camera.make_current()
	_shade.color.a = 0.66
	if _page != null:
		_page.visible = true
	_busy = false


# ---------------------------------------------------------------- the desk

func _desk() -> void:
	var stage := _stage_new()
	var pieces: Array = []
	pieces.append(_wallet_slip(stage))
	pieces.append(_kpi_recap(stage, _p.take_milestones()))
	pieces.append(_goal_note_make(stage))
	pieces.append(_back_button(stage))
	_binder = _make_binder(stage)
	pieces.append(_binder)
	_noise("paper")
	Desk.deal(pieces, still(), 0.09)
	_goto(tab if tab != "locked" or not _cat.teasers(_l).is_empty() else "tool")
	_flavor_say(tr("PG_INTRO_1") if not _l.noted(0) else _main._line("PG_BR_LINE"))
	_focus_safe.call_deferred(stage.find_child("Back", true, false) as Control)


func _label(text: String, size: int, color := Ui.INK, font: Font = Ui.TEXT) -> Label:
	var l := Ui.label(text, size, color, font)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func _wallet_slip(stage: Control) -> Control:
	var s := Desk.sheet(Desk.PAPER, {"margin": 24, "width": 540.0, "ruled": 40.0, "ring": 46.0, "ring_at": Vector2(0.9, 0.1)})
	var v := VBoxContainer.new()
	v.add_theme_constant_override(&"separation", 0)
	s.add_child(v)
	v.add_child(Desk.typed(tr("PG_BR_SUB"), 24, Color("7a7266")))
	v.add_child(Ui.label(tr("PG_BR_TITLE"), 76, Desk.STAMP_RED, Ui.BOLD))
	v.add_child(Desk.typed(tr("PG_BR_WALLET"), 26, Color("5b5368")))
	_wallet = Ui.label("", 100, Desk.BIRO, Ui.BOLD)
	_shown_wallet = _l.wallet
	_wallet.text = Hud._commas(_l.wallet)
	v.add_child(_wallet)
	v.add_child(Desk.typed(tr("PG_BR_SPENDABLE"), 24, Color("5b5368")))
	_gain = Ui.label("", 40, Ui.GOOD, Ui.BOLD)
	var earned := int(_p.report.get("gain", 0))
	_gain.text = "+%s %s" % [Hud._commas(earned), tr("PG_BR_EARNED")] if earned > 0 else ""
	_gain.visible = earned > 0
	v.add_child(_gain)
	s.position = Vector2(50, 30)
	s.rotation = -0.012
	stage.add_child(s)
	Desk.pin(s, Desk.tape(130, -0.35), Vector2(300, -14))
	return s


func _kpi_recap(stage: Control, ms: Array[Dictionary]) -> Control:
	var s := Desk.sheet(Color("dcf3e4"), {"margin": 18, "width": 540.0, "fold": 24.0, "border": 4.0, "shadow": 7.0})
	var v := VBoxContainer.new()
	v.add_theme_constant_override(&"separation", 2)
	s.add_child(v)
	v.add_child(Desk.typed(tr("PG_BR_KPI_HEAD"), 24, Color("2f5a40")))
	var stamps: Array = _p.report.get("stamps", [])
	if stamps.is_empty():
		var none := _label(tr("PG_BR_KPI_NONE"), 28)
		none.custom_minimum_size.x = 500
		v.add_child(none)
	for r: Dictionary in stamps.slice(0, 4):
		var h := HBoxContainer.new()
		h.add_theme_constant_override(&"separation", 8)
		h.add_child(Ui.label("OK", 28, Desk.STAMP_GREEN, Ui.BOLD))
		var t := _label(tr("PG_K_" + String(r.id)).format({"n": r.get("n", "")}), 28)
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t.custom_minimum_size.x = 340
		h.add_child(t)
		h.add_child(Ui.label("+%d" % int(r.pay), 30, Ui.GOOD, Ui.BOLD))
		v.add_child(h)
	if stamps.size() > 4:
		v.add_child(_label("+%d" % (stamps.size() - 4), 28, Color("5b5368")))
	if int(_p.report.get("bonus", 0)) > 0:
		v.add_child(Ui.label("%s  +%d" % [tr("PG_KS_BONUS"), int(_p.report.bonus)], 34, Desk.STAMP_GREEN, Ui.BOLD))
	for m: Dictionary in ms.slice(0, 2):
		var h := HBoxContainer.new()
		var name := _label("%s: %s" % [tr("PG_BR_MS"), tr("PG_M_" + String(m.id))], 28, Color("1f3f8a"), Ui.BOLD)
		name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name.custom_minimum_size.x = 400
		h.add_child(name)
		h.add_child(Ui.label("+%s" % Hud._commas(int(m.reward)), 30, Ui.GOOD, Ui.BOLD))
		v.add_child(h)
	if not ms.is_empty():
		_noise("ach_jingle")
	s.position = Vector2(70, 440)
	s.rotation = 0.01
	stage.add_child(s)
	return s


func _goal_note_make(stage: Control) -> Control:
	var s := Desk.sheet(Desk.STICKY, {"margin": 18, "width": 540.0, "fold": 26.0, "border": 3.0, "shadow": 6.0})
	var v := VBoxContainer.new()
	v.add_theme_constant_override(&"separation", 2)
	s.add_child(v)
	v.add_child(Desk.typed(tr("PG_BR_NEXT"), 24, Color("6b5a10")))
	_goal_name = _label("", 36, Ui.INK, Ui.BOLD)
	_goal_name.custom_minimum_size.x = 500
	v.add_child(_goal_name)
	var track := ColorRect.new()
	track.color = Color(Ui.INK, 0.25)
	track.custom_minimum_size = Vector2(500, 16)
	track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_goal_bar = ColorRect.new()
	(_goal_bar as ColorRect).color = Color("2bb673")
	_goal_bar.size = Vector2(0, 16)
	track.add_child(_goal_bar)
	v.add_child(track)
	_goal_note = Desk.typed("", 24, Color("6b5a10"))
	v.add_child(_goal_note)
	_goal_buy = Desk.paper_button("", Color("8be3a0"), 34)
	_goal_buy.pressed.connect(func() -> void:
		var g := _cat.goal(_l)
		if not g.is_empty():
			_act(String(g.id)))
	v.add_child(_goal_buy)
	s.position = Vector2(60, 700)
	s.rotation = -0.02
	stage.add_child(s)
	_refresh_goal()
	return s


func _refresh_goal() -> void:
	var g := _cat.goal(_l)
	if g.is_empty():
		_goal_name.text = tr("PG_BR_NO_SHELF")
		_goal_bar.size.x = 0.0
		_goal_note.text = ""
		_goal_buy.visible = false
		return
	var id := String(g.id)
	_goal_name.text = tr("PG_I_" + id)
	_goal_bar.size.x = 500.0 * float(g.part)
	var can := int(g.need) == 0
	_goal_note.text = tr("PG_BR_AFFORD") if can else tr("PG_BR_NEED").format({"n": Hud._commas(int(g.need))})
	_goal_buy.visible = can
	_goal_buy.text = tr("PG_BR_BUY").format({"n": Hud._commas(int(g.price))})


func _back_button(stage: Control) -> Control:
	var b := Desk.paper_button(tr("PG_BR_BACK"), Color("8be3a0"), 56)
	b.name = "Back"
	b.position = Vector2(70, 948)
	stage.add_child(b)
	b.pressed.connect(func() -> void:
		_noise("ui_click")
		_leave())
	b.mouse_entered.connect(func() -> void: _noise("ui_tick"))
	b.focus_entered.connect(func() -> void: _noise("ui_tick"))
	return b


# ---------------------------------------------------------------- the binder

func _make_binder(stage: Control) -> Control:
	var b := Desk.sheet(Color("c79a63"), {"margin": 22, "width": 1150.0, "border": 6.0, "shadow": 10.0})
	var v := VBoxContainer.new()
	v.add_theme_constant_override(&"separation", 8)
	b.add_child(v)
	var row := HFlowContainer.new()
	row.add_theme_constant_override(&"h_separation", 10)
	v.add_child(row)
	for t: Array in TABS:
		var btn := Desk.paper_button(tr(String(t[1])), Color("fff3c4"), 28)
		btn.name = "Tab_" + String(t[0])
		btn.pressed.connect(func() -> void:
			_noise("ui_click")
			_goto(String(t[0])))
		btn.focus_entered.connect(func() -> void: _noise("ui_tick"))
		row.add_child(btn)
		_tabs[t[0]] = btn
	_body = VBoxContainer.new()
	_body.custom_minimum_size = Vector2(1100, 800)
	v.add_child(_body)
	_flavor = Desk.typed("", 24, Color("3a2a1a"))
	_flavor.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_flavor.custom_minimum_size.x = 1100
	v.add_child(_flavor)
	b.position = Vector2(690, 30)
	b.rotation = 0.004
	stage.add_child(b)
	return b


func _flavor_say(text: String) -> void:
	if _flavor != null:
		_flavor.text = text


func _goto(t: String) -> void:
	tab = t
	for k: String in _tabs:
		var btn: Button = _tabs[k]
		var on := k == t
		for c: StringName in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_focus_color"]:
			btn.add_theme_color_override(c, Desk.STAMP_RED if on else Ui.INK)
	for c in _body.get_children():
		_body.remove_child(c)
		c.queue_free()
	match t:
		"file":
			_tab_file()
		"col":
			_tab_col()
		_:
			_tab_shop(t)
	var owner := get_viewport().gui_get_focus_owner()
	if owner == null or not is_instance_valid(owner) or owner.is_queued_for_deletion() or not owner.is_inside_tree() or not owner.is_visible_in_tree():
		var target := _first_focusable(_body)
		if target == null and _tabs.has(t):
			target = _tabs[t] as Control
		if target == null and _stage != null:
			target = _stage.find_child("Back", true, false) as Control
		_focus_safe.call_deferred(target)


func _page_row(page: int, count: int, go: Callable) -> Control:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override(&"separation", 24)
	var prev := Desk.paper_button(tr("PG_BR_PREV"), Color("fff3c4"), 30)
	var next := Desk.paper_button(tr("PG_BR_NEXT_PAGE"), Color("fff3c4"), 30)
	prev.pressed.connect(func() -> void:
		_noise("ui_click")
		go.call(posmod(page - 1, count)))
	next.pressed.connect(func() -> void:
		_noise("ui_click")
		go.call(posmod(page + 1, count)))
	row.add_child(prev)
	row.add_child(Ui.label(tr("PG_BR_PAGE").format({"a": page + 1, "b": count}), 30, Ui.INK, Ui.BOLD))
	row.add_child(next)
	return row


## Everything of one kind that is on offer or already owned, in catalogue order; what is finished goes last.
func _shop_ids(kind: String) -> Array[String]:
	var out: Array[String] = []
	var done: Array[String] = []
	for id in _cat.shop_ids():
		if _cat.kind(id) != kind:
			continue
		var n := _cat.next_level(id, _l)
		if n == 0:
			done.append(id)
		elif _l.level(id) > 0 or _cat.locks(id, n, _l).is_empty():
			out.append(id)
	out.append_array(done)
	return out


func _tab_shop(t: String) -> void:
	var ids: Array[String] = _cat.teasers(_l) if t == "locked" else _shop_ids(t)
	if t == "locked":
		ids.sort_custom(func(a: String, b: String) -> bool: return _lock_order(a) < _lock_order(b))
	var count := maxi(1, ceili(ids.size() / float(PER_PAGE)))
	var page := clampi(int(pages.get(t, 0)), 0, count - 1)
	pages[t] = page
	if t == "locked":
		_body.add_child(Desk.typed(tr("PG_BR_SHELF_LEAD") if not ids.is_empty() else tr("PG_BR_LOCKED_EMPTY"), 24, Color("3a2a1a")))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override(&"h_separation", 20)
	grid.add_theme_constant_override(&"v_separation", 20)
	grid.custom_minimum_size = Vector2(1100, 620)
	_body.add_child(grid)
	var goal := _cat.goal(_l)
	for id in ids.slice(page * PER_PAGE, page * PER_PAGE + PER_PAGE):
		grid.add_child(_card(id, t == "locked", not goal.is_empty() and goal.id == id))
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.add_child(spacer)
	if count > 1:
		_body.add_child(_page_row(page, count, func(p: int) -> void:
			pages[t] = p
			_goto(t)))


func _lock_order(id: String) -> int:
	var lock := _cat.locks(id, _cat.next_level(id, _l), _l)
	return int(lock.get("rank", 0)) * 100 + int(lock.get("week", 0)) * 10 + (50 if lock.has("ms") else 0) + (5 if lock.has("need") else 0)


## One catalogue entry as a card on the desk.
func _card(id: String, locked: bool, is_goal: bool) -> Control:
	var it: Dictionary = _cat.items[id]
	var lv := _l.level(id)
	var n := _cat.next_level(id, _l)
	var lock := _cat.locks(id, n, _l) if n > 0 else {}
	var shown := n if n > 0 else lv
	var b := Desk.object(CARD, [0.012, -0.01, 0.008][id.hash() % 3], still(), tr("PG_I_" + id))
	b.custom_minimum_size = CARD
	b.set_meta(&"id", id)
	b.focus_entered.connect(func() -> void:
		_noise("ui_tick")
		_flavor_say(tr("PG_I_%s_F" % id)))
	b.mouse_entered.connect(func() -> void: _flavor_say(tr("PG_I_%s_F" % id)))
	b.pressed.connect(_act.bind(id))
	var s := Desk.sheet(Color("d8d2c0") if locked else HUES[id.hash() % HUES.size()], {"margin": 14, "fold": 22.0, "border": 4.0, "shadow": 6.0})
	s.size = CARD
	b.add_child(s)
	var v := VBoxContainer.new()
	v.add_theme_constant_override(&"separation", 4)
	s.add_child(v)
	var top := HBoxContainer.new()
	top.add_theme_constant_override(&"separation", 10)
	v.add_child(top)
	top.add_child(ItemIcon.make(it.icon if it.has("icon") else [], 88.0, locked))
	var title := tr("PG_I_" + id) + ("  " + _roman(shown) if shown > 1 else "")
	var name := _label(title, 32, Ui.INK, Ui.BOLD)
	name.custom_minimum_size.x = 210
	top.add_child(name)
	var desc := _label(tr("PG_I_%s_D%d" % [id, clampi(shown, 1, it.levels.size())]), 26, Color("3a3340"))
	desc.custom_minimum_size.x = 316
	v.add_child(desc)
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(gap)
	_card_foot(v, id, it, lv, n, lock, locked)
	if is_goal and not locked:
		var tag := Desk.stamp(tr("PG_BR_NEXT"), 24, Desk.STAMP_RED, 0.12)
		var holder := Control.new()
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(tag)
		tag.position = Vector2(CARD.x - 120.0, CARD.y - 70.0)
		s.add_child(holder)
	return b


func _roman(n: int) -> String:
	return ["", "I", "II", "III", "IV", "V", "VI", "VII", "VIII"][clampi(n, 0, 8)]


func _card_foot(v: VBoxContainer, id: String, it: Dictionary, lv: int, n: int, lock: Dictionary, locked: bool) -> void:
	var text := ""
	var color := Ui.INK
	var fill := Color("ffd21a")
	if locked or not lock.is_empty():
		text = _cat.lock_text(lock)
		color = Ui.BAD
		fill = Color("e9e2d2")
	elif n == 0:
		text = tr("PG_BR_MAX") if it.levels.size() > 1 else tr("PG_BR_OWNED")
		if it.kind == "look" and it.get("slot", "room") != "room":
			text = tr("PG_BR_EQUIPPED") if _l.worn.get(it.slot, "") == id else tr("PG_BR_EQUIP")
		elif it.has("room") or it.kind == "junk":
			text = tr("PG_BR_OWNED") if not _l.hidden.has(id) else tr("PG_BR_EQUIP")
		fill = Color("b6f29a")
	else:
		var price := _cat.price(id, n)
		var poor := price > _l.wallet
		var label := tr("PG_BR_UPGRADE") if lv > 0 else tr("PG_BR_BUY")
		text = label.format({"n": Hud._commas(price)}) if not poor else "%s  (%s)" % [Hud._commas(price), tr("PG_BR_TOO_POOR").format({"n": Hud._commas(price - _l.wallet)})]
		fill = Color("ffd21a") if not poor else Color("e9e2d2")
	var pill := PanelContainer.new()
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_theme_stylebox_override(&"panel", Ui.box(fill, 6, 3, 8))
	var l := Ui.label(text, 26 if (locked or not lock.is_empty()) else 30, color, Ui.BOLD)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 300
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pill.add_child(l)
	v.add_child(pill)
	if it.levels.size() > 1 and not locked:
		var pips := HBoxContainer.new()
		pips.alignment = BoxContainer.ALIGNMENT_CENTER
		pips.add_theme_constant_override(&"separation", 6)
		for i in it.levels.size():
			var pip := ColorRect.new()
			pip.custom_minimum_size = Vector2(36, 8)
			pip.color = Color("2bb673") if i < lv else Color(Ui.INK, 0.25)
			pips.add_child(pip)
		v.add_child(pips)


# ---------------------------------------------------------------- buying

func _act(id: String) -> void:
	if _busy:
		return
	var it: Dictionary = _cat.items[id]
	var n := _cat.next_level(id, _l)
	if n > 0 and _cat.locks(id, n, _l).is_empty():
		if _cat.price(id, n) > _l.wallet:
			_noise("nope")
			_flavor_say(tr("PG_BR_TOO_POOR").format({"n": Hud._commas(_cat.price(id, n) - _l.wallet)}))
			_shake(id)
			return
		_buy(id)
		return
	if _l.level(id) > 0 and (it.has("room") or it.kind in ["junk", "look"]):
		_toggle(id)
		return
	_noise("nope")
	_shake(id)


func _shake(id: String) -> void:
	var c := _find_card(id)
	if c == null or still():
		return
	var tw := c.create_tween()
	var x := c.position.x
	for d: float in [10.0, -10.0, 6.0, 0.0]:
		tw.tween_property(c, "position:x", x + d, 0.05)


func _find_card(id: String) -> Control:
	if _body == null:
		return null
	for c in _body.find_children("*", "Button", true, false):
		if c.get_meta(&"id", "") == id:
			return c
	return null


func _buy(id: String) -> void:
	if _busy:
		return
	var it: Dictionary = _cat.items[id]
	var card := _find_card(id)
	if not _l.buy(id):
		return
	_busy = true
	_p.perks.apply()
	_p.looks.apply()
	_p._check = true
	_p.flush()
	_noise("cash")
	_noise("coin_jar")
	_noise("stamp")
	_count_wallet()
	if card != null:
		var paid := Desk.stamp(tr("PG_BR_PAID"), 56, Desk.STAMP_RED, -0.2)
		card.add_child(paid)
		paid.reset_size()
		paid.position = (CARD - paid.size) / 2.0
		Desk.slam(paid, still(), 0.12)
		if not still():
			Ui.pop(card, 1.12, 0.3)
	_flavor_say(tr("PG_BR_BOUGHT").format({"name": tr("PG_I_" + id)}))
	if it.kind == "junk":
		_main.sound.speak(tr("PG_J_" + id))
	await get_tree().create_timer(0.25 if still() else 0.5, true, false, true).timeout
	if not is_open:
		_busy = false
		return
	if it.kind != "tool":
		await _showcase(id)
	if not is_open:
		_busy = false
		return
	_p._milestones()
	var ms := _p.take_milestones()
	if not ms.is_empty():
		_noise("ach_jingle")
		_flavor_say("%s: %s  (+%s)" % [tr("PG_BR_MS"), tr("PG_M_" + String(ms[0].id)), Hud._commas(int(ms[0].reward))])
		_count_wallet()
	_goto(tab)
	_refresh_goal()
	var again := _find_card(id)
	if again != null:
		_focus_safe.call_deferred(again)
	elif _stage != null:
		_focus_safe.call_deferred(_stage.find_child("Back", true, false) as Control)
	_busy = false


func _toggle(id: String) -> void:
	var it: Dictionary = _cat.items[id]
	_noise("paper")
	if it.has("room") or it.kind == "junk":
		if _l.hidden.has(id):
			_l.hidden.erase(id)
		else:
			_l.hidden[id] = true
	else:
		var slot := String(it.slot)
		_l.worn[slot] = "" if _l.worn.get(slot, "") == id else id
	_p.looks.apply()
	_p.flush()
	_goto(tab)
	var again := _find_card(id)
	if again != null:
		_focus_safe.call_deferred(again)


func _count_wallet() -> void:
	var to := float(_l.wallet)
	if still():
		_shown_wallet = to
		_wallet.text = Hud._commas(int(to))
		_refresh_goal()
		return
	var tw := create_tween()
	tw.tween_method(func(v: float) -> void:
		_shown_wallet = v
		_wallet.text = Hud._commas(int(v)), _shown_wallet, to, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	Ui.pop(_wallet, 1.12, 0.25)
	_refresh_goal()


# ---------------------------------------------------------------- the file

const STAT_ROWS := ["shifts", "shipped", "books", "rejected", "kpis", "full_slips", "earned", "spent", "purchases", "falls", "bonks", "snatches", "fish", "cocoas", "best_combo",
	"villains_beaten", "best_shift"]


func _tab_file() -> void:
	var top := HBoxContainer.new()
	top.add_theme_constant_override(&"separation", 24)
	_body.add_child(top)
	var head := MenuArt.elf_head(190.0, MenuArt.HAT, 1)
	top.add_child(head)
	var col := VBoxContainer.new()
	col.add_theme_constant_override(&"separation", 2)
	col.custom_minimum_size.x = 860
	top.add_child(col)
	col.add_child(Ui.label(tr("PG_FL_TITLE"), 64, Desk.STAMP_RED, Ui.BOLD))
	var ranks: Array = _main.data.tuning.aura.ranks
	var total := int(_main.aura.total if _main.playing else _main.career.aura)
	var rank := 0
	for limit: float in ranks:
		rank += int(total >= limit)
	col.add_child(Ui.label(tr("AURA_RANK_%d" % rank), 52, Ui.INK, Ui.BOLD))
	var track := ColorRect.new()
	track.color = Color(Ui.INK, 0.25)
	track.custom_minimum_size = Vector2(800, 20)
	var fill := ColorRect.new()
	fill.color = Color("2bb673")
	track.add_child(fill)
	col.add_child(track)
	var note := ""
	if rank >= ranks.size():
		fill.size = Vector2(800, 20)
		note = tr("PG_FL_RANK_TOP")
	else:
		var floor_v := float(ranks[rank - 1]) if rank > 0 else float(ranks[0]) - 3000.0
		var ceil_v := float(ranks[rank])
		fill.size = Vector2(800.0 * clampf((total - floor_v) / maxf(ceil_v - floor_v, 1.0), 0.0, 1.0), 20)
		note = tr("PG_FL_RANK_NEXT").format({"n": Hud._commas(int(ceil_v) - total), "name": tr("AURA_RANK_%d" % (rank + 1))})
	col.add_child(Desk.typed(note, 26, Color("5b5368")))
	col.add_child(Desk.typed(tr("PG_FL_SINCE").format({"n": maxi(1, _l.first_week + 1)}), 26, Color("5b5368")))
	col.add_child(Desk.typed(tr("PG_FL_NOTE_%d" % (1 + (_l.stat("shifts") % 4))), 26, Desk.BIRO))
	var stats := GridContainer.new()
	stats.columns = 2
	stats.add_theme_constant_override(&"h_separation", 40)
	stats.add_theme_constant_override(&"v_separation", 2)
	_body.add_child(stats)
	var coll := catalog_total()
	var rows: Array = []
	for k: String in STAT_ROWS:
		rows.append([tr("PG_FL_" + k), Hud._commas(_l.stat(k))])
	rows.append([tr("PG_FL_owned"), "%d" % _l.owned.size()])
	rows.append([tr("PG_FL_col"), "%d%%" % int(100.0 * _l.seen_count("all") / maxf(coll, 1.0))])
	for r: Array in rows:
		var l := Desk.typed(PauseSlip._leader(String(r[0]), String(r[1]), 34), 26)
		stats.add_child(l)
	var ms_count := 0
	for m: Dictionary in _cat.milestones:
		ms_count += int(_l.done_ms.has(m.id))
	_body.add_child(Ui.label(tr("PG_FL_MS").format({"a": ms_count, "b": _cat.milestones.size()}), 36, Ui.INK, Ui.BOLD))
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(1100, 250)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	_body.add_child(scroll)
	var pad := MarginContainer.new()
	for side: StringName in [&"margin_left", &"margin_right", &"margin_top", &"margin_bottom"]:
		pad.add_theme_constant_override(side, 14)
	scroll.add_child(pad)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override(&"h_separation", 20)
	grid.add_theme_constant_override(&"v_separation", 16)
	pad.add_child(grid)
	var first: Control = null
	for m: Dictionary in _cat.milestones:
		var c := _milestone_card(m)
		grid.add_child(c)
		first = first if first != null else c


func catalog_total() -> float:
	var n := 0
	for c: String in _cat.collection(_main.data):
		n += (_cat.collection(_main.data)[c] as Array).size()
	return float(n)


func _milestone_card(m: Dictionary) -> Control:
	var got := _l.done_ms.has(m.id)
	var size := Vector2(520, 100)
	var b := Desk.object(size, 0.0, still(), tr("PG_M_" + String(m.id)) if got else tr("PG_FL_MS_LOCKED"))
	b.custom_minimum_size = size
	b.focus_entered.connect(func() -> void: _noise("ui_tick"))
	b.pressed.connect(func() -> void: _noise("ui_click" if got else "nope"))
	var s := Desk.sheet(Color("fff7d6") if got else Color("cfc8b4"), {"margin": 10, "fold": 18.0, "border": 3.0, "shadow": 5.0})
	s.size = size
	b.add_child(s)
	var v := VBoxContainer.new()
	v.add_theme_constant_override(&"separation", -2)
	s.add_child(v)
	var h := HBoxContainer.new()
	v.add_child(h)
	var name := Ui.label(tr("PG_M_" + String(m.id)), 30, Ui.INK if got else Color("5b5368"), Ui.BOLD)
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(name)
	h.add_child(Ui.label("+%s" % Hud._commas(int(m.reward)), 30, Ui.GOOD if got else Color("5b5368"), Ui.BOLD))
	var d := _label(tr("PG_M_%s_D" % m.id) if got else tr("PG_FL_MS_LOCKED"), 24, Color("3a3340"))
	d.custom_minimum_size.x = 480
	d.max_lines_visible = 2
	v.add_child(d)
	return b


# ---------------------------------------------------------------- the collection

func _tab_col() -> void:
	var all := _cat.collection(_main.data)
	var head := HBoxContainer.new()
	head.add_theme_constant_override(&"separation", 24)
	_body.add_child(head)
	head.add_child(Ui.label(tr("PG_CL_TITLE"), 60, Desk.STAMP_RED, Ui.BOLD))
	var found := 0
	var ids: Array = all[cat]
	for id: String in ids:
		found += int(_l.seen.has("%s:%s" % [cat, id]))
	var count := Ui.label(tr("PG_CL_COUNT").format({"a": found, "b": ids.size()}), 36, Ui.INK, Ui.BOLD)
	count.size_flags_vertical = Control.SIZE_SHRINK_END
	head.add_child(count)
	var row := HFlowContainer.new()
	row.add_theme_constant_override(&"h_separation", 8)
	_body.add_child(row)
	for c: String in CATS:
		var btn := Desk.paper_button(tr("PG_CL_CAT_" + c), Color("ffe14d") if c == cat else Color("fff3c4"), 26)
		btn.pressed.connect(func() -> void:
			_noise("ui_click")
			cat = c
			_goto("col"))
		btn.focus_entered.connect(func() -> void: _noise("ui_tick"))
		row.add_child(btn)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(1100, 590)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	_body.add_child(scroll)
	var pad := MarginContainer.new()
	for side: StringName in [&"margin_left", &"margin_right", &"margin_top", &"margin_bottom"]:
		pad.add_theme_constant_override(side, 14)
	scroll.add_child(pad)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override(&"h_separation", 20)
	grid.add_theme_constant_override(&"v_separation", 20)
	pad.add_child(grid)
	for id: String in ids:
		grid.add_child(_col_card(cat, id))


func _col_card(c: String, id: String) -> Control:
	var key := "%s:%s" % [c, id]
	var got := _l.seen.has(key)
	var size := Vector2(340, 200)
	var name := _p.collection_name(c, id)
	var b := Desk.object(size, [0.01, -0.012, 0.006][id.hash() % 3], still(), name if got else tr("PG_CL_UNSEEN"))
	b.custom_minimum_size = size
	b.focus_entered.connect(func() -> void: _noise("ui_tick"))
	b.pressed.connect(func() -> void: _noise("ui_click" if got else "nope"))
	var s := Desk.sheet(HUES[id.hash() % HUES.size()] if got else Color("cfc8b4"), {"margin": 12, "fold": 20.0, "border": 4.0, "shadow": 6.0})
	s.size = size
	b.add_child(s)
	var v := VBoxContainer.new()
	v.add_theme_constant_override(&"separation", 2)
	s.add_child(v)
	if got:
		var n := _label(name, 32, Ui.INK, Ui.BOLD)
		n.custom_minimum_size.x = 310
		v.add_child(n)
		var blurb_key := "PG_C_%s_%s_BLURB" % [c, id] if c != "memos" else "PG_C_memos_BLURB"
		var blurb := _label(tr(blurb_key), 24, Color("3a3340"))
		blurb.custom_minimum_size.x = 310
		v.add_child(blurb)
		var e: Dictionary = _l.seen[key]
		var when := _label(tr("PG_CL_SEEN").format({"w": int(e.w) + 1, "n": int(e.n)}), 24, Color("5b5368"))
		when.custom_minimum_size.x = 310
		v.add_child(when)
	else:
		v.add_child(Ui.label(tr("PG_CL_UNSEEN"), 56, Color("5b5368"), Ui.BOLD))
		var clue_key := "PG_C_%s_%s_CLUE" % [c, id] if c != "memos" else "PG_C_memos_CLUE"
		var clue := _label(tr(clue_key).trim_prefix("??? "), 24, Color("3a3340"))
		clue.custom_minimum_size.x = 310
		v.add_child(clue)
	return b
