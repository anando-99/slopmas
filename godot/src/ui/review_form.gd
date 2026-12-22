class_name ReviewForm
extends Control
## The performance review as a short show: the form slides in, numbers tick up with margin notes by Gretchen, a photo of
## your worst moment is clipped on, then the quota, the aura, the grade (which hovers over a better one first) and a
## teaser for tomorrow. One press skips to the end. Design: design/gdd/performance-review.md

signal noise(name: String)

const W := 1240.0
const H := 830.0
const ROWS := ["accepted", "book", "rejected", "glue", "wasted", "dropped", "stolen", "falls"]
## What can be photographed: event -> [kind, how bad it is]. The worst moment of the shift is kept.
const MOMENTS := {&"bananaslip": ["banana", 6], &"bitten": ["bite", 7], &"nut_bite": ["bite", 7], &"gift_chomp": ["bite", 7],
	&"moon_launch": ["moon", 8], &"moon_landing": ["moon", 10], &"rejected": ["reject", 3], &"crash": ["crash", 5],
	&"ceiling_bonk": ["bonk", 4], &"heist": ["kevin", 4], &"dropped_toy": ["drop", 2]}
const NOTE_FIGURE := {"rejected": "sad", "glue": "glue", "wasted": "skull", "dropped": "gift", "stolen": "kevin", "falls": "banana",
	"book": "star", "accepted": "gift", "aura": "bolt", "clean": "star", "none": "sad"}
const PHOTO_FIGURE := {"banana": "banana", "bite": "gift", "moon": "moon", "reject": "sad", "crash": "bolt", "bonk": "star",
	"kevin": "kevin", "drop": "gift", "none": "star"}

static var _pool_counts := {}

var typing := false                  ## the show is running; one press ends it
var context := {}                    ## from main: {career, aura, before, save}
var data: GameData
var still := false                   ## reduced motion: it is all simply there
var best_kind := ""                  ## the worst moment of this shift, "" when there was none
var best_image: Texture2D

var _best_score := 0
var _seen := {}
var _ignored := 0
var _rng := RandomNumberGenerator.new()
var _dim: ColorRect
var _sheet: Control
var _canvas: Control
var _button: Button
var _hint: Label
var _cues: Array = []
var _next := 0
var _t := 0.0
var _end := 0.0
var _fast := false
var _tweens: Array[Tween] = []
var _leaving: Tween
var _shaking := false
var records_new: Array[String] = []  ## keys of the records this review called out


class Row extends Control:
	var label := ""
	var of := -1
	var full := 0.0
	var hot := false
	var shown := 0.0:
		set(v):
			shown = v
			queue_redraw()
	var ring := 0.0:
		set(v):
			ring = v
			queue_redraw()

	func _init() -> void:
		custom_minimum_size = Vector2(560, 44)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var val := "%d / %d" % [int(shown), of] if of >= 0 else str(int(shown))
		var lw := Desk.TYPE.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x
		var vw := Ui.BOLD.get_string_size(val, HORIZONTAL_ALIGNMENT_LEFT, -1, 38).x
		draw_string(Desk.TYPE, Vector2(0, 32), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Ui.INK)
		var x := lw + 14.0
		while x < size.x - vw - 20.0:
			draw_circle(Vector2(x, 30), 2.0, Color(Ui.INK, 0.5))
			x += 14.0
		draw_string(Ui.BOLD, Vector2(size.x - vw, 36), val, HORIZONTAL_ALIGNMENT_LEFT, -1, 38, Desk.STAMP_RED if hot else Ui.INK)
		if ring > 0.0:
			Doodle.ring(self, Rect2(size.x - vw - 12, -2, vw + 24, 48), ring)


class Fill extends Control:
	var part := 0.0:
		set(v):
			part = v
			queue_redraw()

	func _init() -> void:
		custom_minimum_size = Vector2(340, 28)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Ui.INK)
		draw_rect(Rect2(4, 4, size.x - 8, size.y - 8), Color("e8e0ff"))
		draw_rect(Rect2(4, 4, (size.x - 8) * clampf(part, 0.0, 1.0), size.y - 8), Color("6a3df0"))


class Soot extends Control:
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		for i in 12:                                   # smudges along the edges, never over the words
			var edge := Vector2(size.x * (0.1 + 0.8 * fmod(i * 0.37, 1.0)), 0.0 if i % 2 == 0 else size.y)
			if i % 3 == 0:
				edge = Vector2(0.0 if i % 2 == 0 else size.x, size.y * fmod(i * 0.29, 1.0))
			Doodle.blob(self, edge, Vector2(34 + (i % 4) * 14, 16 + (i % 3) * 8), Color(0.08, 0.06, 0.1, 0.22), false, 0.0, i * 0.7)
		for i in 5:
			draw_arc(Vector2(size.x - 150, size.y - 120), 14.0 + i * 7.0, 0.5, 5.5, 18, Color(0.08, 0.06, 0.1, 0.25), 3.0)


class Marker extends Control:
	var part := 0.0:
		set(v):
			part = v
			queue_redraw()

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		Doodle.ring(self, Rect2(size.x * 0.5 - 60, size.y * 0.5 - 40, 120, 80), part)


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_rng.randomize()


# ---------------------------------------------------------------- what happened during the shift

func on_event(what: StringName, _at: Vector3, _info: Dictionary) -> void:
	if what == &"punched":
		_reset_shift()
		return
	if visible:
		return
	_seen[what] = int(_seen.get(what, 0)) + 1
	if not MOMENTS.has(what):
		return
	var m: Array = MOMENTS[what]
	if int(m[1]) < _best_score or (int(m[1]) == _best_score and _rng.randf() < 0.5):
		return
	best_kind = m[0]
	_best_score = int(m[1])
	best_image = null
	if DisplayServer.get_name() != "headless" and is_inside_tree():
		_grab()


func popup_closed(how: String) -> void:
	_ignored += int(how == "timeout")


func _reset_shift() -> void:
	_seen.clear()
	_ignored = 0
	best_kind = ""
	_best_score = 0
	best_image = null


## A small picture of the view, a frame after it happened. Cheap: only when it is the worst so far.
func _grab() -> void:
	var kind := best_kind
	await RenderingServer.frame_post_draw
	if not is_inside_tree() or visible or kind != best_kind:
		return
	var img := get_viewport().get_texture().get_image()
	if img == null or img.is_empty():
		return
	img.resize(336, 189, Image.INTERPOLATE_BILINEAR)
	best_image = ImageTexture.create_from_image(img)


## The numbers records are made of.
func today(stats: Dictionary, aura_earned: int) -> Dictionary:
	var d := {}
	for k: String in ["accepted", "rejected", "glue", "wasted", "dropped", "stolen", "falls"]:
		d[k] = int(stats[k])
	d.banana = int(_seen.get(&"bananaslip", 0))
	d.bitten = int(_seen.get(&"bitten", 0)) + int(_seen.get(&"nut_bite", 0)) + int(_seen.get(&"gift_chomp", 0))
	d.moon = int(_seen.get(&"moon_launch", 0))
	d.ignored = _ignored
	d.aura = maxi(aura_earned, 0)
	d.shame = maxi(-aura_earned, 0)
	return d


# ---------------------------------------------------------------- tomorrow

## What the next shift is: {kind: day | mine | back | end, day}. Same rules as Career.finish, without booking anything.
static func tomorrow(career: Career, accepted: int, quota: int, days: int, max_writeups: int) -> Dictionary:
	if career.mine:
		return {"kind": "end" if career.day >= days else "back", "day": career.day}
	if career.writeups + int(accepted < quota) >= max_writeups:
		return {"kind": "mine", "day": career.day}
	if career.day + 1 >= days:
		return {"kind": "end", "day": career.day + 1}
	return {"kind": "day", "day": career.day + 1}


## One line about what is new tomorrow, from the real data: toys that start that day, windows, visitors.
static func teaser(d: GameData, next: Dictionary, rng: RandomNumberGenerator) -> String:
	match String(next.kind):
		"mine": return TranslationServer.translate("TEASE_MINE")
		"back": return TranslationServer.translate("TEASE_BACK")
		"end": return TranslationServer.translate("TEASE_END")
	var day := int(next.day)
	var found: Array[String] = []
	for id: String in d.toys:
		if int(d.toys[id].day) == day and day > 0:
			found.append(TranslationServer.translate("TEASE_TOY_" + id))
	for e: Dictionary in d.tuning.chaos.events:
		if int(e.day) == day and day > 0:
			found.append(TranslationServer.translate("TEASE_EVT_" + String(e.id)))
	var visits: Array = d.tuning.villains.visits
	if day > 0 and day < visits.size() and int(visits[day]) > int(visits[day - 1]):
		found.append(TranslationServer.translate("TEASE_VILLAINS_1" if int(visits[day]) == 1 else "TEASE_VILLAINS_2").format({"n": visits[day]}))
	found = found.filter(func(s: String) -> bool: return not s.begins_with("TEASE_"))
	return TranslationServer.translate("TEASE_SAME") if found.is_empty() else found[rng.randi() % found.size()]


# ---------------------------------------------------------------- the show

func setup(game: GameData) -> void:
	data = game


func _pick(prefix: String) -> String:
	var n: int = _pool_counts.get(prefix, -1)
	if n < 0:
		n = 0
		while tr("%s_%d" % [prefix, n + 1]) != "%s_%d" % [prefix, n + 1]:
			n += 1
		_pool_counts[prefix] = n
	return tr("%s_%d" % [prefix, _rng.randi_range(1, maxi(n, 1))])


func _tw() -> Tween:
	var t := create_tween()
	_tweens.append(t)
	return t


func _cue(at: float, f: Callable) -> void:
	_cues.append([at, f])
	_end = maxf(_end, at)


func _put(c: Control, at: Vector2, rot := 0.0, hidden := true) -> Control:
	c.position = at
	c.rotation = rot
	if hidden:
		c.modulate.a = 0.0
	_canvas.add_child(c)
	return c


func _appear(c: Control, pop := true) -> void:
	c.modulate.a = 1.0
	if pop and not _fast and not still:
		Ui.pop(c, 0.6, 0.22)


func _sound(n: String) -> void:
	if not _fast:
		noise.emit(n)


func _clear() -> void:
	for t in _tweens:
		if t.is_valid():
			t.kill()
	_tweens.clear()
	if _leaving != null:
		_leaving.kill()
	for c in get_children():
		c.queue_free()
	_cues.clear()
	_next = 0
	_t = 0.0
	_end = 0.0
	_fast = false


func show_review(stats: Dictionary, quota: int, grade: String, lines: Array[String], title: String, extra: String) -> void:
	_clear()
	var career: Career = context.get("career")
	var mine := career != null and career.mine
	var earned := int(context.get("aura", 0)) - int(context.get("before", 0))
	var normal: Dictionary = data.tuning.review.normal if data != null else {}
	records_new = []
	if not mine and context.get("save", "") != "":
		var rec := Records.new()
		var path := Records.path_for(context.save)
		rec.load_from(path)
		records_new = rec.update(today(stats, earned))
		rec.save(path)
	_dim = ColorRect.new()
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim.color = Color(Ui.INK, 0.0)
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_dim)
	_sheet = Desk.sheet(Color("e6dfcf") if mine else Desk.PAPER, {"ruled": 0.0 if mine else 46.0, "ring": 62.0, "ring_at": Vector2(0.5, 0.1), "margin": 36, "shadow": 12.0})
	_canvas = Control.new()
	_canvas.custom_minimum_size = Vector2(880, 560) if mine else Vector2(W, H)
	_sheet.add_child(_canvas)
	add_child(_sheet)
	_sheet.modulate.a = 0.0
	visible = true
	_sheet.reset_size()
	_sheet.position = (get_viewport_rect().size - _sheet.size) / 2.0
	if mine:
		var soot := Soot.new()
		soot.size = _canvas.custom_minimum_size + Vector2(72, 72)
		soot.position = Vector2(-36, -36)
		soot.show_behind_parent = false
		_canvas.add_child(soot)
	_build(stats, quota, grade, lines, title, extra, mine, earned, normal)
	var button_text := _pick("REVW_NEXT")
	_button = Ui.button(button_text, Ui.GOOD, 44)
	_button.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_button.focus_mode = Control.FOCUS_NONE
	_button.modulate.a = 0.0
	add_child(_button)
	_button.reset_size()
	_button.position = _sheet.position + Vector2(_sheet.size.x - _button.size.x - 30, _sheet.size.y - 24)
	_button.pivot_offset = _button.size / 2.0
	_hint = Ui.label(tr("REVW_SKIP"), 28, Color.WHITE, Ui.BOLD, 8)
	add_child(_hint)
	_hint.position = _sheet.position + Vector2(10, _sheet.size.y + 4)
	var show_at := _end + 0.5
	_cue(show_at, func() -> void:
		_appear(_button)
		_hint.hide()
		_sound("yay" if grade in ["S", "A"] else "ui_tick")
		if not _fast and not still:
			var pulse := _tw().set_loops()
			pulse.tween_property(_button, "scale", Vector2.ONE * 1.05, 0.8).set_trans(Tween.TRANS_SINE)
			pulse.tween_property(_button, "scale", Vector2.ONE, 0.8).set_trans(Tween.TRANS_SINE))
	_cues.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	typing = true
	if still:
		_finish_all()
		_end = 0.8
		_next = _cues.size()
		_t = 0.0
		_hint.hide()
	else:
		_dim_in()
		_sheet.modulate.a = 1.0
		Desk.slide(_sheet, Vector2(0, 1100), false, 0.5)
		_sound("paper")


func _dim_in() -> void:
	_tw().tween_property(_dim, "color:a", 0.55, 0.4)


func _build(stats: Dictionary, quota: int, grade: String, lines: Array[String], title: String, extra: String, mine: bool, earned: int, normal: Dictionary) -> void:
	var ink := Color("2a2230") if mine else Ui.BAD
	var head := Desk.typed(tr("REVW_MINE_HEAD") if mine else tr("REVW_HEAD"), 22, Color("7a7266"))
	_put(head, Vector2.ZERO, 0.0, false)
	if not mine:
		_put(Desk.typed(tr("REVW_FORM"), 22, Color("7a7266")), Vector2(650, 0), 0.0, false)
	var t := Ui.label(title, 72, ink, Ui.BOLD)
	_put(t, Vector2(0, 26), 0.0, false)
	var career: Career = context.get("career")
	var day_name := tr("HUD_MINE") if mine else tr("DAY_%d" % clampi(career.day if career != null else 0, 0, 4))
	var emp := Desk.typed("%s     %s" % [tr("REVW_EMP_%d" % _rng.randi_range(1, 3)), tr("REVW_DAY").format({"day": day_name})], 22)
	_put(emp, Vector2(0, 108), 0.0, false)
	# the rows
	var row_keys: Array = ["accepted", "dropped", "falls"] if mine else ROWS
	var rows: Array[Row] = []
	var hot_ratio := {}
	var at := 0.9
	for i in row_keys.size():
		var k: String = row_keys[i]
		var r := Row.new()
		r.label = tr("REVW_COAL" if mine and k == "accepted" else ("REVW_COAL_DROP" if mine and k == "dropped" else "REVIEW_" + k.to_upper()))
		r.full = float(stats[k])
		r.of = quota if k == "accepted" else -1
		var ratio := 0.0
		if normal.has(k):
			ratio = float(stats[k]) / float(normal[k])
			r.hot = ratio > 1.0
		elif k == "accepted":
			r.hot = int(stats[k]) < quota
		hot_ratio[k] = ratio
		_put(r, Vector2(0, 150 + 46 * i))
		rows.append(r)
		_cue(at, func() -> void:
			r.modulate.a = 1.0
			_count_row(r)
			if r.hot:
				_cue_hot(r)
			elif k == "accepted" and int(stats.accepted) >= quota:
				_sound("cash"))
		at += 0.44
	# margin notes
	if not mine:
		_notes(stats, quota, rows, hot_ratio, earned, at)
	else:
		_put_note(tr("REVW_MINE_%d" % _rng.randi_range(1, 3)), "none", Vector2(590, 200), at - 0.2)
	var hover_at := at + 0.6
	if not mine:
		hover_at = _right_column(stats, earned, at)
	_bottom(stats, quota, grade, lines, extra, mine, hover_at)


func _count_row(r: Row) -> void:
	if _fast or r.full == 0.0:
		r.shown = r.full
		return
	var last := [-1]
	_tw().tween_method(func(v: float) -> void:
		r.shown = v
		var i := int(v)
		if i != last[0]:
			last[0] = i
			if r.full <= 12.0 or i % 3 == 0:
				_sound("ui_tick"), 0.0, r.full, clampf(0.12 + r.full * 0.02, 0.2, 0.42))


## A number worse than normal: the pen circles it and the page flinches.
func _cue_hot(r: Row) -> void:
	if _fast:
		r.ring = 1.0
		return
	var tw := _tw()
	tw.tween_interval(0.3)
	tw.tween_callback(func() -> void:
		_sound("slap")
		_shake())
	tw.tween_property(r, "ring", 1.0, 0.35)


func _shake() -> void:
	if still or _fast or _shaking or _sheet == null:
		return
	_shaking = true
	var rest := _sheet.position
	var tw := _tw()
	for o: Vector2 in [Vector2(7, 3), Vector2(-6, -2), Vector2(3, 0), Vector2.ZERO]:
		tw.tween_property(_sheet, "position", rest + o, 0.04)
	tw.tween_callback(func() -> void: _shaking = false)


func _put_note(text: String, figure: String, at: Vector2, when: float) -> float:
	var l := Ui.label(text, 24, Desk.BIRO, Ui.BOLD)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 218
	l.visible_ratio = 0.0
	var rot := _rng.randf_range(-0.05, 0.05)
	_put(l, at, rot)
	var d := Doodle.new()
	d.kind = figure
	d.pen = true
	d.s = 0.7
	d.custom_minimum_size = Vector2(60, 60)
	d.size = Vector2(60, 60)
	_put(d, at + Vector2(222, -4), rot)
	_cue(when, func() -> void:
		l.modulate.a = 1.0
		d.modulate.a = 1.0
		if _fast:
			l.visible_ratio = 1.0
		else:
			_sound("vil_scribble")
			_tw().tween_property(l, "visible_ratio", 1.0, 0.1 + text.length() * 0.012))
	return Ui.BOLD.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, 218.0, 24).y


func _notes(stats: Dictionary, quota: int, rows: Array[Row], hot_ratio: Dictionary, earned: int, from: float) -> void:
	var picks: Array = []        # [priority, row index, pool]
	var acc := int(stats.accepted)
	picks.append([9.0, 0, "accepted_zero" if acc == 0 else ("accepted_low" if acc < quota else "accepted_ok"), "accepted"])
	if acc > 0 and int(stats.book) == acc:
		picks.append([1.5, 1, "book_some", "book"])
	elif acc > 0 and int(stats.book) == 0:
		picks.append([1.2, 1, "book_zero", "book"])
	for i in range(2, ROWS.size()):
		if float(hot_ratio[ROWS[i]]) > 1.0:
			picks.append([float(hot_ratio[ROWS[i]]) + 2.0, i, ROWS[i], ROWS[i]])
	picks.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	picks = picks.slice(0, 4)
	picks.sort_custom(func(a: Array, b: Array) -> bool: return a[1] < b[1])
	var bottom := 150.0
	for p: Array in picks:
		var y := maxf(150.0 + 46.0 * int(p[1]) - 6.0, bottom)
		var h := _put_note(_pick("NOTE_" + String(p[2])), String(NOTE_FIGURE[p[3]]), Vector2(590, y), 0.9 + 0.44 * int(p[1]) + 0.7)
		bottom = y + h + 4.0


func _right_column(stats: Dictionary, earned: int, from: float) -> float:
	var at := from
	var photo := Desk.sheet(Color.WHITE, {"margin": 12, "width": 336, "border": 3, "shadow": 7.0})
	var col := VBoxContainer.new()
	col.add_theme_constant_override(&"separation", 6)
	photo.add_child(col)
	var frame := Control.new()
	frame.custom_minimum_size = Vector2(336, 189)
	frame.clip_contents = true
	col.add_child(frame)
	var kind := best_kind if best_kind != "" else "none"
	if best_image != null:
		var pic := TextureRect.new()
		pic.texture = best_image
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_SCALE
		pic.size = Vector2(336, 189)
		frame.add_child(pic)
	else:
		var sky := ColorRect.new()
		sky.color = Color("9fd8ff") if kind != "moon" else Color("1a1840")
		sky.size = Vector2(336, 189)
		frame.add_child(sky)
		var floor_ := ColorRect.new()
		floor_.color = Color("b98a5a") if kind != "moon" else Color("8a8a94")
		floor_.position = Vector2(0, 150)
		floor_.size = Vector2(336, 40)
		frame.add_child(floor_)
		var who := Doodle.new()
		who.kind = "elf"
		who.mood = {"banana": 3, "bite": 4, "moon": 4, "none": 2}.get(kind, 1)
		who.s = 1.3
		who.size = Vector2(150, 189)
		who.position = Vector2(30, 8)
		frame.add_child(who)
		var other := Doodle.new()
		other.kind = String(PHOTO_FIGURE[kind])
		other.s = 1.6
		other.size = Vector2(120, 120)
		other.position = Vector2(190, 50)
		frame.add_child(other)
	var mark := Marker.new()
	mark.size = Vector2(336, 189)
	frame.add_child(mark)
	var cap := Ui.label(_pick("PHOTO_" + kind), 24, Desk.BIRO, Ui.BOLD)
	cap.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cap.custom_minimum_size.x = 336
	cap.visible_ratio = 0.0
	col.add_child(cap)
	_put(photo, Vector2(884, 62), 0.035)
	var over := Control.new()                  # a free layer, so the tape does not stretch over the picture
	over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	photo.add_child(over)
	var tape := Desk.tape(120, -0.15)
	tape.position = Vector2(110, -30)
	over.add_child(tape)
	var tag := Desk.typed(_pick("REVW_PHOTO_TAG"), 22, Desk.STAMP_RED)
	_put(tag, Vector2(884, 32), -0.03, false)
	tag.modulate.a = 0.0
	_cue(at, func() -> void:
		photo.modulate.a = 1.0
		tag.modulate.a = 1.0
		if _fast:
			cap.visible_ratio = 1.0
			mark.part = 1.0
			return
		photo.pivot_offset = photo.size / 2.0
		photo.scale = Vector2.ONE * 1.7
		_tw().tween_property(photo, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_sound("slap")
		var tw := _tw()
		tw.tween_interval(0.25)
		tw.tween_property(mark, "part", 1.0, 0.4)
		tw.tween_property(cap, "visible_ratio", 1.0, 0.9))
	# records, write-up
	var y := 360.0
	if not records_new.is_empty():
		var txt := "\n".join(records_new.slice(0, 1).map(func(k: String) -> String: return tr("REVW_RECORD").format({"what": tr("REVW_REC_" + k), "n": int(today(stats, earned)[k])})))
		var rec := Desk.sticky(txt, 28, Ui.GOLD, 340)
		_put(rec, Vector2(890, y), -0.04)
		y += 106.0
		_cue(at + 1.1, func() -> void:
			_appear(rec)
			_sound("fanfare_2"))
	# aura
	var ay := y + 10.0
	var aura_total := int(context.get("aura", 0))
	var ranks: Array = data.tuning.aura.ranks if data != null else []
	var rank := 0
	var rank_before := 0
	for limit: float in ranks:
		rank += int(aura_total >= limit)
		rank_before += int(aura_total - earned >= limit)
	var floor_v := float(ranks[rank - 1]) if rank > 0 and not ranks.is_empty() else (float(ranks[0]) - 3000.0 if not ranks.is_empty() else 0.0)
	var top := rank >= ranks.size()
	var ceil_v := float(ranks[rank]) if not top else floor_v + 1.0
	var part := 1.0 if top else clampf((aura_total - floor_v) / maxf(ceil_v - floor_v, 1.0), 0.0, 1.0)
	var al := Ui.label(tr("REVW_AURA"), 28, Ui.INK, Ui.BOLD)
	_put(al, Vector2(890, ay))
	var av := Ui.label("+0", 54, Ui.GOOD if earned >= 0 else Ui.BAD, Ui.BOLD)
	_put(av, Vector2(1060, ay - 12))
	var bar := Fill.new()
	_put(bar, Vector2(890, ay + 50))
	var rank_name := tr("AURA_RANK_%d" % rank)
	var sub_text := tr("REVW_RANK_TOP").format({"rank": rank_name}) if top else tr("REVW_RANK_NEXT").format({"n": _commas(int(ceil_v - aura_total)), "rank": tr("AURA_RANK_%d" % (rank + 1))})
	var sub_color := Color("5a5260")
	if rank > rank_before:
		sub_text = tr("REVW_RANK_UP").format({"rank": rank_name})
		sub_color = Ui.GOOD
	elif rank < rank_before:
		sub_text = tr("REVW_RANK_DOWN").format({"rank": rank_name})
		sub_color = Ui.BAD
	var sub := Desk.typed(sub_text, 20, sub_color)
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.custom_minimum_size.x = 340
	_put(sub, Vector2(890, ay + 84))
	_cue(at + 2.4, func() -> void:
		for c: Control in [al, av, bar, sub]:
			c.modulate.a = 1.0
		_sound("coin_jar")
		if _fast:
			av.text = _signed(earned)
			bar.part = part
			return
		_tw().tween_method(func(v: float) -> void: av.text = _signed(int(v)), 0.0, float(earned), 0.8)
		_tw().tween_property(bar, "part", part, 0.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT))
	return at + 3.4


func _signed(n: int) -> String:
	return ("+" if n >= 0 else "-") + _commas(absi(n))


static func _commas(n: int) -> String:
	var s := str(absi(n))
	var i := s.length() - 3
	while i > 0:
		s = s.insert(i, ",")
		i -= 3
	return s


func _bottom(stats: Dictionary, quota: int, grade: String, lines: Array[String], extra: String, mine: bool, from: float) -> void:
	var gy := 150.0 + 46.0 * 3 + 56.0 if mine else 560.0
	var color := Ui.GOOD if grade in ["S", "A"] else (Ui.MEH if grade in ["B", "C"] else Ui.BAD)
	var better := {"A": "S", "B": "A", "C": "B", "F": "C", "S": "S+"}.get(grade, "A") as String
	var gl := Ui.label(tr("REVIEW_GRADE"), 28, Ui.INK, Ui.BOLD)
	_put(gl, Vector2(0, gy - 34), 0.0, false)
	var ghost := Desk.stamp(better, 150, Color(color, 0.55), -0.1)
	var final := Desk.stamp(grade, 150, color, -0.12)
	_put(ghost, Vector2(10, gy - 20))
	_put(final, Vector2(10, gy))
	var hover := Desk.typed(_pick("REVW_HOVER"), 20, Color("7a7266"))
	hover.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hover.custom_minimum_size.x = 270
	_put(hover, Vector2(0, gy + 172))
	var no := Ui.label(tr("REVW_TOP_DENIED") if grade == "S" else _pick("REVW_DENIED"), 26, Desk.BIRO, Ui.BOLD)
	no.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	no.custom_minimum_size.x = 180
	_put(no, Vector2(120, gy - 40), -0.05)
	var hover_at := from
	_cue(hover_at, func() -> void:
		ghost.modulate.a = 1.0
		hover.modulate.a = 1.0
		_sound("drumroll")
		if _fast:
			return
		var bob := _tw().set_loops(2)
		bob.tween_property(ghost, "position:y", gy - 34.0, 0.35).set_trans(Tween.TRANS_SINE)
		bob.tween_property(ghost, "position:y", gy - 14.0, 0.35).set_trans(Tween.TRANS_SINE))
	var slam_at := hover_at + 1.4
	_cue(slam_at, func() -> void:
		ghost.hide()
		hover.hide()
		final.modulate.a = 1.0
		no.modulate.a = 1.0
		Desk.slam(final, _fast or still)
		_sound("stamp")
		_sound("yay" if grade in ["S", "A"] else "dun")
		_shake())
	# her words
	var lt := Desk.typed("\n".join(lines), 22)
	lt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lt.custom_minimum_size.x = 560 if not mine else 330
	lt.visible_ratio = 0.0
	_put(lt, Vector2(300 if not mine else 260, gy + 4), 0.0, false)
	_cue(slam_at + 0.3, func() -> void:
		if _fast:
			lt.visible_ratio = 1.0
			return
		_tw().tween_property(lt, "visible_ratio", 1.0, minf(0.5 + lt.text.length() * 0.012, 2.4)))
	# the quota
	var met := int(stats.accepted) >= quota
	var q := Desk.stamp(tr("REVW_QUOTA_MET" if met else "REVW_QUOTA_MISS"), 38, Desk.STAMP_GREEN if met else Desk.STAMP_RED, -0.05)
	_put(q, Vector2(300 if not mine else 260, gy + 170 if mine else 716))
	_cue(from - 1.8 if not mine else from, func() -> void:
		q.modulate.a = 1.0
		Desk.slam(q, _fast or still, 0.14)
		_sound("stamp"))
	if extra != "" and not mine:
		var slip := Desk.sheet(Color("ffc6d8"), {"margin": 12, "width": 280, "border": 3, "fold": 20.0, "shadow": 6.0})
		var wl := Desk.typed(extra, 22, Desk.STAMP_RED)
		wl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		wl.custom_minimum_size.x = 256
		slip.add_child(wl)
		_put(slip, Vector2(590, 722), 0.03)
		_cue(from - 1.2, func() -> void:
			slip.modulate.a = 1.0
			Desk.slide(slip, Vector2(500, 0), _fast or still, 0.3)
			_sound("paper"))
	# tomorrow
	var career: Career = context.get("career")
	if career != null and data != null:
		var next := tomorrow(career, int(stats.accepted), quota, int(data.tuning.career.days), int(data.tuning.career.max_writeups))
		var tease := teaser(data, next, _rng)
		var sticky := Desk.sticky(tease, 30, Desk.STICKIES[_rng.randi_range(0, 3)], 340 if not mine else 250)
		_put(sticky, Vector2(884, 640) if not mine else Vector2(610, gy + 20), 0.04)
		_cue(slam_at + 1.2, func() -> void:
			sticky.modulate.a = 1.0
			Desk.slide(sticky, Vector2(0, 160), _fast or still, 0.3)
			_sound("paper"))
	_end = maxf(_end, slam_at + 1.6)


func _process(delta: float) -> void:
	if not typing:
		return
	_t += delta
	while _next < _cues.size() and float(_cues[_next][0]) <= _t:
		_cues[_next][1].call()
		_next += 1
	if _next >= _cues.size() and _t >= _end + 0.3:
		typing = false


## One press: everything lands where it was going.
func finish_typing() -> void:
	typing = false
	_finish_all()


func _finish_all() -> void:
	_fast = true
	for t in _tweens:
		if t.is_valid():
			t.custom_step(60.0)
	while _next < _cues.size():
		_cues[_next][1].call()
		_next += 1
	for t in _tweens:
		if t.is_valid():
			t.custom_step(60.0)
	if _hint != null:
		_hint.hide()
	if _sheet != null:
		_sheet.modulate.a = 1.0
		_dim.color.a = 0.55


## Next shift: the button squishes, the page is torn off and thrown away.
func leave() -> void:
	if not visible:
		return
	typing = false
	for t in _tweens:
		if t.is_valid():
			t.kill()
	_tweens.clear()
	if still or _sheet == null:
		visible = false
		return
	noise.emit("slap")
	var tw := create_tween()
	_leaving = tw
	_button.pivot_offset = _button.size / 2.0
	tw.tween_property(_button, "scale", Vector2.ONE * 0.85, 0.06)
	tw.tween_callback(noise.emit.bind("paper"))
	tw.set_parallel(true)
	tw.tween_property(_sheet, "position", _sheet.position + Vector2(260, -1100), 0.38).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN).set_delay(0.06)
	tw.tween_property(_sheet, "rotation", 0.3, 0.38).set_delay(0.06)
	tw.tween_property(_button, "modulate:a", 0.0, 0.1).set_delay(0.06)
	tw.tween_property(_dim, "color:a", 0.0, 0.3).set_delay(0.06)
	tw.set_parallel(false)
	tw.tween_callback(func() -> void: visible = false)
