class_name Chat
extends VBoxContainer
## The workshop is livestreamed for transparency. The viewers are not helpful. Every line sits on a dark pill so it reads on
## any scene; now and then Kevin pins something. Design: design/gdd/aura.md, ui-style.md

const ROWS := 6
const NAMES := ["xX_Rudolph_Xx", "SleighMain", "kevin_fan_67", "NotSanta", "gingerbred", "elf_hr_official", "MrsClausPlays", "icicle.exe", "tinselitis", "coal_enjoyer", "GrinderFan99", "sn0wman_irl", "ho_ho_no", "Kevin", "Kevin_alt", "grandma_wraps", "toy_story_lawyer", "northpole_npc"]
const COLORS := ["ff6b6b", "5ad1ff", "7bed7b", "ffd21a", "ff8ad8", "b79bff", "ffab5a"]
const PINS := 9
const PIN_SECS := 14.0

var on := true
var line: Callable                 ## pool -> a random translated line
var _rng := RandomNumberGenerator.new()
var _wait: Array[Dictionary] = []  ## {left, pool}
var _idle := 3.0
var _viewers := 12.0
var _crowd := 12.0
var _last_viewers := -1
var _count: Label
var _pin: PanelContainer
var _pin_text: Label
var _pin_left := 0.0
var _pin_next := 25.0
var _rows: Array[Control] = []


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size.x = 430
	add_theme_constant_override(&"separation", 6)
	var head := HBoxContainer.new()
	head.add_theme_constant_override(&"separation", 8)
	add_child(head)
	var live := Label.new()
	live.text = tr("UI_LIVE")
	live.add_theme_font_override(&"font", Ui.BOLD)
	live.add_theme_font_size_override(&"font_size", 26)
	live.add_theme_color_override(&"font_color", Color.WHITE)
	var lb := StyleBoxFlat.new()
	lb.bg_color = Desk.STAMP_RED
	lb.set_corner_radius_all(8)
	lb.set_content_margin_all(4)
	lb.content_margin_left = 12
	lb.content_margin_right = 12
	live.add_theme_stylebox_override(&"normal", lb)
	head.add_child(live)
	var count_pill := Desk.pill(0.8, 5, 8)
	_count = Ui.label("", 26, Color.WHITE, Ui.BOLD)
	count_pill.add_child(_count)
	head.add_child(count_pill)
	_pin = PanelContainer.new()
	_pin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pin.add_theme_stylebox_override(&"panel", Ui.box(Desk.STICKY, 8, 4, 8))
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override(&"separation", -2)
	_pin.add_child(pv)
	pv.add_child(Desk.typed(tr("UI_PIN_HEAD"), 22, Color("6b5a10")))
	_pin_text = Ui.label("", 26, Ui.INK, Ui.BOLD)
	_pin_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_pin_text.custom_minimum_size.x = 390
	pv.add_child(_pin_text)
	_pin.visible = false
	add_child(_pin)


## `drama` is how many people come to look.
func react(pool: String, messages := 2, drama := 0) -> void:
	for i in messages:
		_wait.append({"left": _rng.randf_range(0.25, 0.8) + i * 0.45, "pool": pool})
	_crowd = clampf(_crowd + drama, 3.0, 99999.0)


func clear() -> void:
	_wait.clear()
	for r in _rows:
		r.queue_free()
		remove_child(r)
	_rows.clear()
	_pin.visible = false
	_pin_left = 0.0


## Kevin pins a message. Pass nothing for one of his own.
func pin(text := "") -> void:
	_pin_text.text = text if text != "" else tr("UI_PIN_%d" % _rng.randi_range(1, PINS))
	_pin.visible = true
	_pin_left = PIN_SECS


func is_pinned() -> bool:
	return _pin.visible


func _process(delta: float) -> void:
	visible = on
	_viewers = lerpf(_viewers, _crowd, 1.0 - exp(-1.5 * delta))
	_crowd = lerpf(_crowd, 12.0, 0.01 * delta)
	var v_int := int(_viewers)
	if v_int != _last_viewers:
		_last_viewers = v_int
		var s := tr("UI_WATCHING").format({"n": _commas(v_int)})
		if _count.text != s:
			_count.text = s
	_idle -= delta
	if _idle <= 0.0:
		_idle = _rng.randf_range(4.0, 8.0)
		react("CHAT_IDLE", 1)
	_pin_left -= delta
	_pin_next -= delta
	if _pin.visible and _pin_left <= 0.0:
		_pin.visible = false
	if _pin_next <= 0.0:
		_pin_next = _rng.randf_range(45.0, 80.0)
		pin()
	if not _wait.is_empty():
		for i in range(_wait.size() - 1, -1, -1):
			var w: Dictionary = _wait[i]
			var left := float(w.left) - delta
			w.left = left
			if left <= 0.0:
				var pool := String(w.pool)
				_wait.remove_at(i)
				_post(line.call(pool))


static func _commas(n: int) -> String:
	var s := str(n)
	var i := s.length() - 3
	while i > 0:
		s = s.insert(i, ",")
		i -= 3
	return s


func _post(text: String) -> void:
	var back := Desk.pill(0.78, 7, 10)
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.custom_minimum_size.x = 406
	r.add_theme_font_override(&"normal_font", Ui.TEXT)
	r.add_theme_font_override(&"bold_font", Ui.BOLD)
	r.add_theme_font_size_override(&"normal_font_size", 25)
	r.add_theme_font_size_override(&"bold_font_size", 25)
	r.add_theme_color_override(&"default_color", Color.WHITE)
	var who := _rng.randi_range(0, NAMES.size() - 1)
	r.text = "[b][color=#%s]%s[/color][/b]  %s" % [COLORS[who % COLORS.size()], NAMES[who], text]
	back.add_child(r)
	add_child(back)
	_rows.append(back)
	if _rows.size() > ROWS:
		var old: Control = _rows.pop_front()
		remove_child(old)
		old.queue_free()
