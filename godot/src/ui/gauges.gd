class_name Gauges
extends RefCounted
## Little drawn instruments for the HUD: the holes of a punch card, a row of presents, the combo fire and a countdown ring.
## Each only draws what it is told; nothing here knows the rules.

const BOX_COLORS := [Color("e0202e"), Color("2f6fe0"), Color("12a150"), Color("f08a00"), Color("9a4ff0")]


## A punch card: eight hours of five holes. Holes are punched as the day goes.
class Holes extends Control:
	const COLS := 8
	const ROWS := 5
	var punched := 0
	var late := false

	func _init() -> void:
		custom_minimum_size = Vector2(352.0, 100.0)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_state(n: int, red: bool) -> void:
		if n != punched or red != late:
			punched = n
			late = red
			queue_redraw()

	func _draw() -> void:
		var cw := size.x / COLS
		var rh := size.y / ROWS
		var tint := Desk.STAMP_RED if late else Ui.INK
		for i in COLS * ROWS:
			var p := Vector2((i / ROWS + 0.5) * cw, (i % ROWS + 0.5) * rh)
			if i < punched:
				draw_circle(p, 8.0, tint)
				draw_circle(p + Vector2(-2, -2), 3.0, Color(1, 1, 1, 0.25))
			else:
				draw_arc(p, 7.5, 0.0, TAU, 20, Color(tint, 0.35), 2.5)
		for c in range(1, COLS):
			var x := c * cw
			for y in range(0, int(size.y), 10):
				draw_line(Vector2(x, y), Vector2(x, y + 4), Color(Ui.INK, 0.18), 2.0)


## The quota as presents on a shelf. A stamped one is a wrapped box with a tick; the rest are chalk outlines.
class Presents extends Control:
	var total := 0
	var got := 0
	var pop := 0.0
	var still := false
	var _tw: Tween

	func _init() -> void:
		custom_minimum_size = Vector2(250.0, 56.0)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_process(false)

	func set_state(n_got: int, n_total: int) -> void:
		if n_got == got and n_total == total:
			return
		if n_got > got and not still:
			pop = 1.0
			set_process(true)
			if _tw != null and _tw.is_valid():
				_tw.kill()
			_tw = create_tween()
			_tw.tween_property(self, "pop", 0.0, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			_tw.finished.connect(func() -> void:
				if pop <= 0.0:
					set_process(false))
		got = n_got
		total = n_total
		queue_redraw()

	func _process(_delta: float) -> void:
		if pop > 0.0:
			queue_redraw()
		elif _tw == null or not _tw.is_running():
			set_process(false)

	func _draw() -> void:
		var n := maxi(total, 1)
		var gap := 8.0
		var bw := minf(54.0, (size.x - gap * (n - 1)) / n)
		for i in n:
			var box := Rect2(i * (bw + gap), size.y - bw, bw, bw)
			if i >= got:
				for edge: Array in [[box.position, Vector2(box.end.x, box.position.y)], [Vector2(box.end.x, box.position.y), box.end], [box.end, Vector2(box.position.x, box.end.y)], [Vector2(box.position.x, box.end.y), box.position]]:
					var a: Vector2 = edge[0]
					var b: Vector2 = edge[1]
					var len := a.distance_to(b)
					var d := (b - a) / len
					var t := 0.0
					while t < len:
						draw_line(a + d * t, a + d * minf(t + 7.0, len), Color(Ui.INK, 0.4), 3.0)
						t += 13.0
				continue
			var k := 1.0 + (pop * 0.8 if i == got - 1 else 0.0)
			var mid := box.get_center()
			draw_set_transform(mid, (pop * 0.3 if i == got - 1 else 0.0), Vector2.ONE * k)
			var r := Rect2(-bw / 2.0, -bw / 2.0, bw, bw)
			draw_rect(r, BOX_COLORS[i % BOX_COLORS.size()])
			draw_rect(Rect2(-bw * 0.09, -bw / 2.0, bw * 0.18, bw), Ui.GOLD)
			draw_rect(Rect2(-bw / 2.0, -bw * 0.09, bw, bw * 0.18), Ui.GOLD)
			draw_rect(r, Ui.INK, false, 3.0)
			var tick := Vector2(bw * 0.2, bw * 0.2)
			draw_circle(tick, bw * 0.24, Color.WHITE)
			draw_polyline(PackedVector2Array([tick + Vector2(-bw * 0.12, 0), tick + Vector2(-bw * 0.03, bw * 0.1), tick + Vector2(bw * 0.13, -bw * 0.1)]), Desk.STAMP_GREEN, 4.0)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## The combo as a fire that grows with every point and burns down along a fuse. Blue at sigma.
class Flame extends Control:
	var combo := 0
	var part := 1.0        ## share of the window left
	var secs := 0.0
	var sigma := 8
	var still := false
	var word := "COMBO"
	var _t := 0.0

	func _init() -> void:
		custom_minimum_size = Vector2(400.0, 104.0)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_state(n: int, share: float, seconds: float) -> void:
		var p := clampf(share, 0.0, 1.0)
		if n == combo and p == part and seconds == secs:
			return
		combo = n
		part = p
		secs = seconds
		if is_visible_in_tree():
			queue_redraw()

	func _process(delta: float) -> void:
		if is_visible_in_tree() and not still:
			_t += delta
			queue_redraw()

	func _drop(base: Vector2, w: float, h: float, sway: float) -> PackedVector2Array:
		var pts := PackedVector2Array()
		var right := PackedVector2Array()
		for i in range(0, 13):
			var u := i / 12.0
			var half := w * sin(PI * pow(u, 0.62)) * (1.0 - u * 0.1)
			var x := sway * u * u
			pts.append(base + Vector2(x - half, -u * h))
			right.append(base + Vector2(x + half, -u * h))
		right.reverse()
		pts.append_array(right)
		return pts

	func _draw() -> void:
		var grow := clampf(combo / 10.0, 0.0, 1.0)
		var k := 0.5 + 0.5 * grow
		var sway := sin(_t * 5.0) * 5.0 * k
		var base := Vector2(46.0, size.y - 8.0)
		var hot := combo >= sigma
		var outer := Color("3aa0ff") if hot else Color("e8431f")
		var mid := Color("9fe8ff") if hot else Color("f59a1a")
		var inner := Color.WHITE if hot else Color("ffe95c")
		var big := _drop(base, 34.0 * k, 92.0 * k * (1.0 + sin(_t * 7.0) * 0.04), sway)
		draw_colored_polygon(big, outer)
		draw_polyline(big, Ui.INK, 4.0)
		draw_colored_polygon(_drop(base + Vector2(0, -3), 22.0 * k, 62.0 * k, sway * 0.7), mid)
		draw_colored_polygon(_drop(base + Vector2(0, -6), 11.0 * k, 34.0 * k, sway * 0.4), inner)
		var font := Ui.BOLD
		var num := "x%d" % combo
		draw_string_outline(font, Vector2(98.0, size.y - 22.0), num, HORIZONTAL_ALIGNMENT_LEFT, -1, 76, 14, Ui.INK)
		draw_string(font, Vector2(98.0, size.y - 22.0), num, HORIZONTAL_ALIGNMENT_LEFT, -1, 76, Ui.GOLD)
		# the fuse
		var x0 := 220.0
		var x1 := size.x - 66.0
		var y := size.y - 34.0
		var low := part < 0.3
		draw_line(Vector2(x0, y), Vector2(x1, y), Color(Ui.INK, 0.35), 12.0)
		var end := x0 + (x1 - x0) * part
		draw_line(Vector2(x0, y), Vector2(end, y), Desk.STAMP_RED if low else Ui.GOLD, 8.0)
		draw_circle(Vector2(end, y), 8.0 + (sin(_t * 9.0) * 2.0 if not still else 0.0), Color("ffe95c"))
		draw_circle(Vector2(end, y), 4.0, Color.WHITE)
		draw_string(Ui.TEXT, Vector2(x0, y - 18.0), word, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color.WHITE)
		draw_string_outline(Ui.BOLD, Vector2(x1 + 14.0, y + 12.0), "%ds" % ceili(secs), HORIZONTAL_ALIGNMENT_LEFT, -1, 36, 8, Ui.INK)
		draw_string(Ui.BOLD, Vector2(x1 + 14.0, y + 12.0), "%ds" % ceili(secs), HORIZONTAL_ALIGNMENT_LEFT, -1, 36, Desk.STAMP_RED if low else Color.WHITE)


## A countdown ring with the seconds inside.
class Ring extends Control:
	var value := 0.0
	var span := 1.0
	var color := Desk.STAMP_RED

	func _init() -> void:
		custom_minimum_size = Vector2(60.0, 60.0)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_state(v: float, of: float, c: Color) -> void:
		var s := maxf(of, 0.001)
		if v == value and s == span and c == color:
			return
		value = v
		span = s
		color = c
		if is_visible_in_tree():
			queue_redraw()

	func _draw() -> void:
		var mid := size / 2.0
		draw_circle(mid, 29.0, Color(Ui.INK, 0.9))
		draw_arc(mid, 23.0, 0.0, TAU, 32, Color(1, 1, 1, 0.2), 6.0)
		draw_arc(mid, 23.0, -PI / 2.0, -PI / 2.0 + TAU * clampf(value / span, 0.0, 1.0), 32, color, 6.0)
		var t := str(ceili(value))
		var w := Ui.BOLD.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x
		draw_string(Ui.BOLD, mid + Vector2(-w / 2.0, 10.0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color.WHITE)
