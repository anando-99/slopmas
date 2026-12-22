class_name Menu
extends CanvasLayer
## Everything outside the shift, as objects on Gretchen's desk. This file opens and closes the screens and deals the paper;
## each screen is built in its own file: TitleDesk, ApplicationForm, PauseSlip, SettingsForm, AchievementsPage, EndingPage.
## Works while the game is paused. Design: design/gdd/menus-and-save.md

signal began(fresh: bool)
signal resumed
signal left_to_title
signal changed(key: String, value: Variant)
signal noise(sound: String)
signal mode_chosen(id: String, arg: String)    ## Overtime, the shift of the day: Modes listens

const SIZE := Vector2(1920, 1080)      ## every screen is laid out on this and centred, whatever the window is

var settings: Settings
var achievements: Achievements     ## set by the Punish feature; the title shows a button only when there is one
var line: Callable
var file: Callable                 ## set by the Progress feature: opens the break room (employee file, collection, catalogue)
var brief: Callable                ## set by Main: today's facts for the out-of-office slip
var antic: Callable                ## set by Main: (id, text) makes something happen in the workshop behind the title
var screen := ""                   ## "" when closed
var _shade: ColorRect
var _page: Control
var _stage: Control                ## 1920x1080 and centred; everything of the current screen is in here
var _live: RefCounted              ## the current screen's per-frame part, if it has one
var _time := 0.0
var _has_save := false
var _career: Career
var _rank := 0
var _since := 0                    ## unix time of the last start, so the ending can say what you unlocked meanwhile
var _sure := {}                    ## buttons that were pressed once and want to be pressed again
var _agree: CheckBox


func _init() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS


func setup(s: Settings, pick_line: Callable) -> void:
	settings = s
	line = pick_line
	_shade = ColorRect.new()
	_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shade.visible = false
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_shade)
	get_viewport().size_changed.connect(_fit)


func still() -> bool:
	return bool(settings.values.reduced_motion)


func close() -> void:
	_clear()
	screen = ""
	_shade.visible = false


func _clear() -> void:
	_sure.clear()
	_agree = null
	if _page != null:
		_page.set_meta(&"owner", _live)       # lambdas don't keep their screen object alive, and the old page still draws for a moment
		_discard(_page)
		_page = null
	_live = null
	_stage = null


## The old screen is swept off the desk, downwards, and can't be touched on the way.
func _discard(old: Control) -> void:
	for c: Control in old.find_children("*", "Control", true, false):
		c.focus_mode = Control.FOCUS_NONE
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if still() or old.get_child_count() == 0:
		old.queue_free()
		return
	var tw := create_tween().set_parallel()
	for c: Control in old.get_child(0).get_children():
		tw.tween_property(c, "position:y", c.position.y + 1300.0, 0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		tw.tween_property(c, "rotation", c.rotation + 0.2, 0.3)
	tw.chain().tween_callback(old.queue_free)


func _open(id: String, shade: float) -> Control:
	_clear()
	screen = id
	_shade.visible = true
	_shade.color = Color(0.08, 0.04, 0.12, shade)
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


func _fit() -> void:
	if _stage != null:
		_stage.position = ((get_viewport().get_visible_rect().size - SIZE) / 2.0).round()


## Done building a screen: put its pieces down.
func _finish(first: Control = null) -> void:
	noise.emit("paper")
	Desk.deal(_stage.get_children(), still())
	if first != null:
		_first(first)


## Centre a piece on the stage, with an offset. Call after its content is in.
func place(c: Control, at := Vector2.ZERO) -> void:
	c.reset_size()
	c.position = ((SIZE - c.size) / 2.0 + at).round()


## Click sound, hover tick, and the thing itself.
func wire(b: BaseButton, act: Callable) -> void:
	b.pressed.connect(func() -> void:
		noise.emit("ui_click")
		act.call())
	b.mouse_entered.connect(func() -> void: noise.emit("ui_tick"))
	b.focus_entered.connect(func() -> void: noise.emit("ui_tick"))


## First press changes the label, second press means it.
func twice(b: Control, sure: String, act: Callable, label: Label = null) -> void:
	if _sure.has(b):
		act.call()
		return
	_sure[b] = true
	if label != null:
		label.text = sure
	elif b is Button:
		(b as Button).text = sure
	noise.emit("nope")


func _first(c: Control) -> void:
	_focus_safe.call_deferred(c)


func _focus_safe(c: Control) -> void:
	if not is_instance_valid(c) or c.is_queued_for_deletion() or not c.is_visible_in_tree():
		return
	var target: Control = c
	if target.focus_mode == Control.FOCUS_NONE:
		target = _first_focusable(c)
	if target != null and is_instance_valid(target) and not target.is_queued_for_deletion() and target.is_visible_in_tree() and target.focus_mode != Control.FOCUS_NONE:
		target.grab_focus()


func _first_focusable(root: Node) -> Control:
	for child: Node in root.get_children():
		if child is Control:
			var cc := child as Control
			if cc.is_visible_in_tree() and not cc.is_queued_for_deletion() and cc.focus_mode != Control.FOCUS_NONE:
				return cc
			var nested := _first_focusable(cc)
			if nested != null:
				return nested
	return null


## The big rubber stamp that lands on whatever comes next. It lives on this layer, so it outlasts the screen.
func stamp_over(text: String, color := Desk.STAMP_RED) -> void:
	var s := Desk.stamp(text, 150, color, -0.14)
	add_child(s)
	s.reset_size()
	s.position = (get_viewport().get_visible_rect().size - s.size) / 2.0
	Desk.slam(s, still(), 0.14)
	noise.emit("stamp")
	var ws: WeakRef = weakref(s)
	get_tree().create_timer(0.9).timeout.connect(func() -> void:
		var sr := ws.get_ref() as Node
		if sr != null:
			sr.queue_free())


## Starting for real: the screen is gone in this very call, so a new hire's stamp lands on the game itself.
func start(fresh: bool) -> void:
	_since = int(Time.get_unix_time_from_system())
	began.emit(fresh)
	if fresh:
		stamp_over(tr("FORM_STAMP"), Desk.STAMP_GREEN)


# ---------------------------------------------------------------- screens

func title(has_save: bool, career: Career = null, rank := 0) -> void:
	_has_save = has_save
	_career = career
	_rank = rank
	var t := TitleDesk.new(self)
	t.build(_open("title", 0.1), has_save, career, rank)
	_live = t


func application() -> void:
	var f := ApplicationForm.new(self)
	f.build(_open("application", 0.55))
	_live = f


## One of the form's tricks, kept here because the checkbox lives in the form and the test lives outside.
func _dodge() -> void:
	if _live is ApplicationForm:
		(_live as ApplicationForm).dodge()


func pause() -> void:
	PauseSlip.build(self, _open("pause", 0.62))


func options(back: String) -> void:
	var f := SettingsForm.new(self)
	f.build(_open("settings:" + back, 0.62))
	_live = f


func show_achievements() -> void:
	AchievementsPage.build(self, _open("achievements", 0.7), achievements)


## `facts` from Main: quota (of next week's Monday).
func ending(kind: String, career: Career, rank: int, facts := {}) -> void:
	EndingPage.build(self, _open("ending", 0.5), kind, career, rank, facts)


func _change(key: String, value: Variant) -> void:
	settings.put(key, value)
	changed.emit(key, value)


func _unhandled_input(event: InputEvent) -> void:
	if screen != "" and (event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"free_mouse")):
		get_viewport().set_input_as_handled()
		go_back()


func _input(event: InputEvent) -> void:
	if _live != null and _live.has_method("touched") and event.is_pressed() and not event is InputEventMouseMotion:
		_live.touched()


## A screen of the modes (src/modes): the same desk, drawn by their own files.
func open_screen(id: String, shade := 0.6) -> Control:
	return _open(id, shade)


## Esc: one step back.
func go_back() -> void:
	if screen == "settings:title" or screen == "application" or screen == "achievements" or screen == "daily":
		title(_has_save, _career, _rank)
	elif screen == "settings:pause":
		pause()
	elif screen == "pause":
		resumed.emit()
	elif screen == "overtime_over" or screen == "daily_over":
		left_to_title.emit()


func _process(delta: float) -> void:
	_time += delta
	if _live != null:
		_live.call("tick", delta)
