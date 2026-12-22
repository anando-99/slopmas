class_name KpiSlip
extends Node
## The slip on the glass: three personal targets with live progress, a stamp when one is done, a bonus for a full slip, and the
## next one sliding in from the queue. Lives in the right-hand lane under the pay slip. Design: design/gdd/progression.md

const GHOST := 1.5                 ## seconds a finished row stays, stamped, before it is replaced

var _main: Main
var _progress: Progress
var _kpis: Kpis
var _root: Control
var _head: Label
var _count: Label
var _rows: VBoxContainer
var _kit: Label
var _bonus: Control
var _bonus_text: Label
var _shown := {}                   ## KPI id -> {row, fill, track, num, box, text}
var _ghosts: Array[Array] = []     ## [row, seconds left]
var _tick := 0.0
var _last_kit := ""


func setup(main: Main, progress: Progress) -> void:
	_main = main
	_progress = progress
	var paper := Desk.sheet(Color("dcf3e4"), {"margin": 14, "width": 400.0, "border": 4.0, "shadow": 7.0, "fold": 18.0})
	paper.name = "Kpis"
	var v := VBoxContainer.new()
	v.add_theme_constant_override(&"separation", 6)
	paper.add_child(v)
	var top := HBoxContainer.new()
	v.add_child(top)
	_head = Desk.typed(tr("PG_KS_HEAD"), 24, Color("2f5a40"))
	_head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_head)
	_count = Ui.label("", 34, Ui.INK, Ui.BOLD)
	top.add_child(_count)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override(&"separation", 8)
	v.add_child(_rows)
	_kit = Desk.typed("", 24, Color("5b5368"))
	v.add_child(_kit)
	paper.rotation = -0.012
	paper.set_meta(&"rest_rot", -0.012)
	paper.visible = false
	_root = paper
	main.hud.lanes.add(paper, &"edge", main.hud, 9)
	_bonus = Desk.stamp(tr("PG_KS_BONUS"), 96, Desk.STAMP_GREEN, -0.08)
	var column := VBoxContainer.new()
	column.name = "KpiBonus"
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override(&"separation", 10)
	column.add_child(_bonus)
	_bonus_text = Ui.label("", 40, Color.WHITE, Ui.BOLD, 10)
	_bonus_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_bonus_text)
	main.hud.lanes.add(column, &"centre", main.hud, 7)
	_bonus.set_meta(&"column", column)


func open(kpis: Kpis) -> void:
	_kpis = kpis
	_clear()
	_root.visible = true
	refresh()
	if not _main.data.tuning.fx.reduced_motion:
		Desk.slide(_root, Vector2(500, 0), false, 0.4)
	_main.sound.ui("paper")


func close() -> void:
	_root.visible = false
	_clear()
	_kpis = null


func _clear() -> void:
	for c in _rows.get_children():
		c.queue_free()
		_rows.remove_child(c)
	_shown.clear()
	_ghosts.clear()


## Make the rows match what is on the slip.
func refresh() -> void:
	if _kpis == null:
		return
	var live: Array[String] = []
	for s: Dictionary in _kpis.active:
		live.append(s.id)
		if not _shown.has(s.id):
			var entry: Dictionary = _row(s)
			var row: Control = entry.row
			_rows.add_child(row)
			_shown[s.id] = entry
			if not _main.data.tuning.fx.reduced_motion:           # not a slide: the container owns where a row sits
				row.modulate.a = 0.0
				row.create_tween().tween_property(row, "modulate:a", 1.0, 0.3)
				Ui.pop(row, 0.9, 0.3)
	for id: String in _shown.keys():
		if not live.has(id):
			var entry: Dictionary = _shown[id]
			var row: Control = entry.row
			_shown.erase(id)
			if row.has_meta(&"done"):
				_ghosts.append([row, GHOST])
			else:
				row.queue_free()
	var head_text := tr("PG_KS_HEAD") if _kpis.finished < int(_main.data.tuning.progress.kpi.slots) else tr("PG_KS_OT")
	if _head.text != head_text:
		_head.text = head_text
	_update()


func _row(s: Dictionary) -> Dictionary:
	var d: Dictionary = s.def
	var row := PanelContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_stylebox_override(&"panel", StyleBoxEmpty.new())
	row.set_meta(&"id", s.id)
	var h := HBoxContainer.new()
	h.add_theme_constant_override(&"separation", 10)
	row.add_child(h)
	var box := Control.new()
	box.custom_minimum_size = Vector2(30, 30)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.name = "Box"
	box.draw.connect(func() -> void:
		box.draw_rect(Rect2(2, 2, 26, 26), Color.WHITE)
		box.draw_rect(Rect2(2, 2, 26, 26), Ui.INK, false, 3.0)
		if box.has_meta(&"on"):
			box.draw_polyline(PackedVector2Array([Vector2(6, 16), Vector2(13, 24), Vector2(27, 4)]), Desk.STAMP_GREEN, 5.0))
	h.add_child(box)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override(&"separation", 2)
	h.add_child(col)
	var text := tr("PG_K_" + String(s.id)).format({"n": int(d.get("shown_n", s.n))})
	var l := Ui.label(text, 27, Ui.INK, Ui.TEXT)
	l.name = "Text"
	Desk.fit(l, 250.0)
	col.add_child(l)
	var track := ColorRect.new()
	track.name = "Track"
	track.color = Color(Ui.INK, 0.18)
	track.custom_minimum_size = Vector2(250, 8)
	track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fill := ColorRect.new()
	fill.name = "Fill"
	fill.color = Color("2bb673") if d.tier != "silly" else Color("ff7ab8")
	fill.size = Vector2(0, 8)
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	track.add_child(fill)
	col.add_child(track)
	var num := Desk.typed("", 24, Color("5b5368"))
	num.name = "Num"
	num.custom_minimum_size.x = 64
	num.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	h.add_child(num)
	return {"row": row, "fill": fill, "track": track, "num": num, "box": box, "text": l}


func _update() -> void:
	if _kpis == null:
		return
	for s: Dictionary in _kpis.active:
		var found: Variant = _shown.get(s.id)
		if found == null:
			continue
		var entry: Dictionary = found
		var fill: ColorRect = entry.fill
		var track: ColorRect = entry.track
		var num: Label = entry.num
		fill.size.x = track.size.x * _kpis.part(s)
		var pt := _kpis.progress_text(s)
		if num.text != pt:
			num.text = pt
	var slots := int(_main.data.tuning.progress.kpi.slots)
	var ct := "%d/%d" % [mini(_kpis.finished, slots), slots] if _kpis.finished < slots else "%d" % _kpis.finished
	if _count.text != ct:
		_count.text = ct
	var kit := ""
	if _progress.perks.left.slippers > 0 or _progress.perks.left.pen > 0 or _progress.perks.intern.max_trips > 0:
		kit = tr("PG_KS_KIT").format({"a": _progress.perks.left.slippers, "b": _progress.perks.left.pen, "c": maxi(0, _progress.perks.intern.max_trips - _progress.perks.intern.trips)})
	if kit != _last_kit:
		_last_kit = kit
		if _kit.text != kit:
			_kit.text = kit
	_kit.visible = kit != ""


## A tick, a stamp slammed on the row, the money flying off it.
func stamp(s: Dictionary, pay: int) -> void:
	var found: Variant = _shown.get(s.id)
	if found == null:
		return
	var entry: Dictionary = found
	var row: Control = entry.row
	row.set_meta(&"done", true)
	var box: Control = entry.box
	box.set_meta(&"on", true)
	box.queue_redraw()
	var stamp_c := Desk.stamp(tr("PG_KS_DONE"), 34, Desk.STAMP_GREEN, -0.18)
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(holder)
	holder.add_child(stamp_c)
	stamp_c.reset_size()
	stamp_c.position = Vector2(row.size.x - stamp_c.size.x - 70.0, 4.0)
	Desk.slam(stamp_c, bool(_main.data.tuning.fx.reduced_motion), 0.14)
	(entry.text as Label).add_theme_color_override(&"font_color", Color("5b5368"))
	var num: Label = entry.num
	var rew := tr("PG_KS_REWARD").format({"n": pay})
	if num.text != rew:
		num.text = rew
	_main.events.message.emit(tr("PG_KS_MSG").format({"text": tr("PG_K_" + String(s.id)).format({"n": int(s.def.get("shown_n", s.n))}), "n": pay}), 2.2)
	if not _main.data.tuning.fx.reduced_motion:
		Ui.pop(_root, 1.04, 0.25)
	_main.hud.flash(Color("30ff80"), 0.12)
	if not _main.sound.speaking and _main.rng.randf() < 0.4:
		_main._say(_main._line("PG_KDONE"))


## All three: a big stamp in the middle and a line from Gretchen.
func bonus(n: int) -> void:
	_bonus_text.text = tr("PG_KS_BONUS_AURA").format({"n": n})
	var column: Control = _bonus.get_meta(&"column")
	_main.hud.lanes.announce(column, 2.6)
	Desk.slam(_bonus, bool(_main.data.tuning.fx.reduced_motion), 0.18)
	_main.sound.ui("fanfare_2")
	_main.sound.ui("airhorn")
	_main._say(_main._line("PG_KBONUS"))


func _process(delta: float) -> void:
	if _kpis == null:
		return
	if not _ghosts.is_empty():
		for i in range(_ghosts.size() - 1, -1, -1):
			var g: Array = _ghosts[i]
			var left := float(g[1]) - delta
			g[1] = left
			if left <= 0.0:
				var c: Variant = g[0]
				_ghosts.remove_at(i)
				if is_instance_valid(c):
					(c as Control).queue_free()
	_tick -= delta
	if _tick <= 0.0:
		_tick = 0.2
		_update()
