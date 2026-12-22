class_name Doodle
extends Control
## Cartoon figures with fat ink outlines, in the style of runner.gd. The static functions draw on any CanvasItem from its
## own _draw(); the node draws one figure by name. `pen` swaps the fills for Gretchen's blue biro: margin doodles.

const SKIN := Color("f6c9a0")
const BROWN := Color("3a2415")

static var _boxes := {}

var kind := ""
var s := 1.0
var t := 0.0             ## time or amount, whatever the figure animates with
var pen := false
var mood := 0
var flip := 1.0


func _draw() -> void:
	figure(self, kind, size / 2.0, s, t, pen, mood)


static func figure(ci: CanvasItem, what: String, p: Vector2, k: float, t := 0.0, pen := false, mood := 0) -> void:
	match what:
		"elf": elf(ci, p + Vector2(0, 50) * k, k, mood, false, pen)
		"kevin": elf(ci, p + Vector2(0, 50) * k, k, mood, true, pen)
		"yeti": yeti(ci, p, k, t)
		"banana": banana(ci, p, k, t, pen)
		"skull": skull(ci, p, k, pen)
		"glue": glue(ci, p, k, pen)
		"gift": gift(ci, p, k, pen)
		"rocket": rocket(ci, p, k, t, pen)
		"moon": moon(ci, p, k, pen)
		"sad": sad(ci, p, k, pen)
		"star": star(ci, p, 26.0 * k, Color("ffd21a"), pen)
		"coal": coal(ci, p, k, pen)
		"gretchen": gretchen(ci, p, k, pen)
		"whale": whale(ci, p, k, t)
		"fish": fish(ci, p, k, pen)
		"bolt": bolt(ci, p, k, pen)


static func ball(ci: CanvasItem, p: Vector2, r: float, fill: Color, pen := false, w := 4.0) -> void:
	if pen:
		ci.draw_arc(p, r, 0.0, TAU, 20, Desk.BIRO, 3.0, true)
	else:
		ci.draw_circle(p, r + w, Ui.INK)
		ci.draw_circle(p, r, fill)


static func poly(ci: CanvasItem, pts: PackedVector2Array, fill: Color, pen := false, w := 4.0) -> void:
	var loop := pts.duplicate()
	loop.append(pts[0])
	if not pen:
		ci.draw_colored_polygon(pts, fill)
	ci.draw_polyline(loop, Desk.BIRO if pen else Ui.INK, 3.0 if pen else w, true)


static func line(ci: CanvasItem, a: Vector2, b: Vector2, pen := false, w := 3.0, color := Ui.INK) -> void:
	ci.draw_line(a, b, Desk.BIRO if pen else color, w, true)


static func blob(ci: CanvasItem, p: Vector2, r: Vector2, fill: Color, pen := false, w := 4.0, rot := 0.0) -> void:
	var pts := PackedVector2Array()
	for i in 28:
		var a := TAU * i / 28.0
		pts.append(p + Vector2(cos(a) * r.x, sin(a) * r.y).rotated(rot))
	poly(ci, pts, fill, pen, w)


static func _rect(ci: CanvasItem, r: Rect2, fill: Color, pen: bool) -> void:
	if pen:
		ci.draw_rect(r, Desk.BIRO, false, 3.0)
	else:
		box(ci, r, fill, 3.0, 4)


static func box(ci: CanvasItem, r: Rect2, fill: Color, w := 4.0, round_by := 8) -> void:
	var key := "%x_%d_%d" % [fill.to_rgba32(), int(w), round_by]
	var sb: StyleBoxFlat = _boxes.get(key)
	if sb == null:
		sb = Ui.box(fill, 0, int(w), round_by)
		_boxes[key] = sb
	ci.draw_style_box(sb, r)


## Our elf, from the runner: green body, red hat. Kevin is the same with a blue shirt, a gold badge and a smirk.
static func elf(ci: CanvasItem, p: Vector2, k: float, mood := 0, kevin := false, pen := false) -> void:
	var body := Color("3b6ee0") if kevin else Color("3fae49")
	var hat := Color("3fae49") if kevin else Color("e0202e")
	for side: float in [-1.0, 1.0]:
		ball(ci, p + Vector2(side * 9, -5) * k, 7 * k, BROWN, pen, 3.0 * k)
	ball(ci, p + Vector2(0, -28) * k, 19 * k, body, pen, 4.0 * k)
	for side: float in [-1.0, 1.0]:
		poly(ci, PackedVector2Array([p + Vector2(side * 12, -58) * k, p + Vector2(side * 28, -68) * k, p + Vector2(side * 12, -47) * k]), SKIN, pen, 3.0 * k)
	ball(ci, p + Vector2(0, -54) * k, 14 * k, SKIN, pen, 4.0 * k)
	poly(ci, PackedVector2Array([p + Vector2(-15, -60) * k, p + Vector2(15, -60) * k, p + Vector2(10, -96) * k]), hat, pen, 3.5 * k)
	ball(ci, p + Vector2(10, -97) * k, 5 * k, Color.WHITE, pen, 3.0 * k)
	var ink := Desk.BIRO if pen else Ui.INK
	var eyes := p + Vector2(0, -56) * k
	for side: float in [-1.0, 1.0]:
		var e := eyes + Vector2(side * 6, 0) * k
		if mood == 3:
			ci.draw_line(e + Vector2(-3, -3) * k, e + Vector2(3, 3) * k, ink, 2.2 * k)
			ci.draw_line(e + Vector2(-3, 3) * k, e + Vector2(3, -3) * k, ink, 2.2 * k)
		else:
			ci.draw_circle(e, 2.4 * k, ink)
	var m := p + Vector2(0, -48) * k
	match mood:
		1:
			ci.draw_arc(m + Vector2(0, 4) * k, 5 * k, PI + 0.4, TAU - 0.4, 8, ink, 2.2 * k)
			ci.draw_circle(eyes + Vector2(9, 7) * k, 2.2 * k, Color("6fc7ff"))
		2:
			ci.draw_arc(m + Vector2(0, -2) * k, 6 * k, 0.3, PI - 0.3, 8, ink, 2.2 * k)
			ci.draw_line(eyes + Vector2(1, -6) * k, eyes + Vector2(11, -9) * k, ink, 2.2 * k)
		3:
			ci.draw_polyline(PackedVector2Array([m + Vector2(-6, 0) * k, m + Vector2(-2, 2) * k, m + Vector2(2, -1) * k, m + Vector2(6, 1) * k]), ink, 2.0 * k)
		4:
			ball(ci, m + Vector2(0, 1) * k, 4.5 * k, Color("8c1f33"), pen, 2.0 * k)
		_:
			ci.draw_line(m + Vector2(-5, 0) * k, m + Vector2(5, 0) * k, ink, 2.2 * k)
	if kevin:
		ball(ci, p + Vector2(8, -30) * k, 6 * k, Ui.GOLD, pen, 2.5 * k)
		star(ci, p + Vector2(8, -30) * k, 4.5 * k, Color("f08a00"), pen)


static func star(ci: CanvasItem, p: Vector2, r: float, fill: Color, pen := false) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		var a := -PI / 2.0 + TAU * i / 10.0
		pts.append(p + Vector2(cos(a), sin(a)) * r * (1.0 if i % 2 == 0 else 0.45))
	poly(ci, pts, fill, pen, maxf(2.0, r * 0.14))


static func banana(ci: CanvasItem, p: Vector2, k: float, rot := 0.0, pen := false) -> void:
	var pts := PackedVector2Array()
	for i in 11:
		pts.append(Vector2.from_angle(PI * 0.15 + PI * 0.7 * i / 10.0) * 40.0 * k)
	for i in 11:
		pts.append(Vector2.from_angle(PI * 0.85 - PI * 0.7 * i / 10.0) * (40.0 - 15.0 * sin(PI * (1.0 - i / 10.0))) * k)
	var moved := PackedVector2Array()
	for q in pts:
		moved.append(p + q.rotated(rot) + Vector2(0, -22 * k))
	poly(ci, moved, Color("ffd21a"), pen, 4.0 * k)
	ball(ci, moved[0], 4 * k, BROWN, pen, 2.0)


static func skull(ci: CanvasItem, p: Vector2, k: float, pen := false) -> void:
	ball(ci, p + Vector2(0, -6) * k, 22 * k, Color("f5f0e0"), pen)
	_rect(ci, Rect2(p + Vector2(-12, 8) * k, Vector2(24, 18) * k), Color("f5f0e0"), pen)
	for side: float in [-1.0, 1.0]:
		ball(ci, p + Vector2(side * 9, -6) * k, 6 * k, Ui.INK, pen, 1.0)
	poly(ci, PackedVector2Array([p + Vector2(0, 2) * k, p + Vector2(-3, 8) * k, p + Vector2(3, 8) * k]), Ui.INK, pen, 1.0)
	for i in 3:
		ci.draw_line(p + Vector2(-6 + i * 6, 14) * k, p + Vector2(-6 + i * 6, 25) * k, Desk.BIRO if pen else Ui.INK, 2.0)


static func glue(ci: CanvasItem, p: Vector2, k: float, pen := false) -> void:
	poly(ci, PackedVector2Array([p + Vector2(-16, 22) * k, p + Vector2(16, 22) * k, p + Vector2(16, -8) * k, p + Vector2(5, -22) * k, p + Vector2(-5, -22) * k, p + Vector2(-16, -8) * k]), Color("fff3d0"), pen)
	poly(ci, PackedVector2Array([p + Vector2(-5, -22) * k, p + Vector2(5, -22) * k, p + Vector2(2, -34) * k, p + Vector2(-2, -34) * k]), Color("ff8a3d"), pen, 3.0)
	if not pen:
		ci.draw_rect(Rect2(p + Vector2(-12, 0) * k, Vector2(24, 12) * k), Color("2f6fe0"))
	ball(ci, p + Vector2(0, -42) * k, 4 * k, Color.WHITE, pen, 2.5)


static func gift(ci: CanvasItem, p: Vector2, k: float, pen := false) -> void:
	_rect(ci, Rect2(p + Vector2(-24, -14) * k, Vector2(48, 36) * k), Color("e0202e"), pen)
	if not pen:
		ci.draw_rect(Rect2(p + Vector2(-5, -14) * k, Vector2(10, 36) * k), Ui.GOLD)
	for side: float in [-1.0, 1.0]:
		blob(ci, p + Vector2(side * 10, -20) * k, Vector2(10, 7) * k, Ui.GOLD, pen, 3.0 * k, side * -0.5)


static func rocket(ci: CanvasItem, p: Vector2, k: float, t := 0.0, pen := false) -> void:
	blob(ci, p + Vector2(0, 14 + sin(t * 4.0) * 3) * k, Vector2(9, 18) * k, Color("ff8a3d"), pen, 3.0)
	blob(ci, p, Vector2(15, 34) * k, Color("f5f0e0"), pen)
	poly(ci, PackedVector2Array([p + Vector2(-13, -16) * k, p + Vector2(13, -16) * k, p + Vector2(0, -44) * k]), Color("e0202e"), pen)
	for side: float in [-1.0, 1.0]:
		poly(ci, PackedVector2Array([p + Vector2(side * 13, 8) * k, p + Vector2(side * 27, 32) * k, p + Vector2(side * 12, 26) * k]), Color("e0202e"), pen, 3.0)
	ball(ci, p + Vector2(0, -4) * k, 7 * k, Color("6fc7ff"), pen, 3.0)


static func moon(ci: CanvasItem, p: Vector2, k: float, pen := false) -> void:
	ball(ci, p, 28 * k, Color("fff3a0"), pen)
	for c: Vector3 in [Vector3(-9, -8, 6), Vector3(10, 4, 8), Vector3(-6, 14, 4)]:
		ball(ci, p + Vector2(c.x, c.y) * k, c.z * k, Color("e0d48a"), pen, 2.0)


static func sad(ci: CanvasItem, p: Vector2, k: float, pen := false) -> void:
	ball(ci, p, 24 * k, Color("ffe95c"), pen)
	var ink := Desk.BIRO if pen else Ui.INK
	for side: float in [-1.0, 1.0]:
		ci.draw_circle(p + Vector2(side * 9, -5) * k, 3 * k, ink)
	ci.draw_arc(p + Vector2(0, 17) * k, 9 * k, PI + 0.5, TAU - 0.5, 8, ink, 3.0)
	ci.draw_circle(p + Vector2(13, 5) * k, 3 * k, Color("6fc7ff"))


static func coal(ci: CanvasItem, p: Vector2, k: float, pen := false) -> void:
	poly(ci, PackedVector2Array([p + Vector2(-22, 12) * k, p + Vector2(-26, -4) * k, p + Vector2(-10, -20) * k, p + Vector2(10, -16) * k, p + Vector2(24, -2) * k, p + Vector2(18, 14) * k]), Color("3b3340"), pen)
	ci.draw_line(p + Vector2(-8, -12) * k, p + Vector2(-2, -4) * k, Color("8a8296") if not pen else Desk.BIRO, 3.0)


static func bolt(ci: CanvasItem, p: Vector2, k: float, pen := false) -> void:
	poly(ci, PackedVector2Array([p + Vector2(4, -26) * k, p + Vector2(-14, 4) * k, p + Vector2(-2, 4) * k, p + Vector2(-6, 26) * k, p + Vector2(14, -6) * k, p + Vector2(2, -6) * k]), Ui.GOLD, pen)


static func fish(ci: CanvasItem, p: Vector2, k: float, pen := false) -> void:
	poly(ci, PackedVector2Array([p + Vector2(18, 0) * k, p + Vector2(34, -12) * k, p + Vector2(34, 12) * k]), Color("4aa8ff"), pen, 3.0)
	blob(ci, p, Vector2(24, 14) * k, Color("4aa8ff"), pen)
	ci.draw_circle(p + Vector2(-12, -3) * k, 3 * k, Ui.INK if not pen else Desk.BIRO)
	ci.draw_arc(p + Vector2(-20, 6) * k, 5 * k, 0.3, 1.4, 6, Ui.INK if not pen else Desk.BIRO, 2.5)


## Gretchen from HR, from the shoulders up: grey bun, red glasses, no comment.
static func gretchen(ci: CanvasItem, p: Vector2, k: float, pen := false) -> void:
	blob(ci, p + Vector2(0, 34) * k, Vector2(34, 16) * k, Color("7a2f4f"), pen)
	ball(ci, p + Vector2(0, -34) * k, 13 * k, Color("a9a9b3"), pen)
	blob(ci, p, Vector2(24, 28) * k, SKIN, pen)
	blob(ci, p + Vector2(0, -16) * k, Vector2(25, 13) * k, Color("a9a9b3"), pen)
	var ink := Desk.BIRO if pen else Color("b01c2e")
	for side: float in [-1.0, 1.0]:
		ci.draw_arc(p + Vector2(side * 10, 0) * k, 8 * k, 0.0, TAU, 12, ink, 3.0)
		ci.draw_circle(p + Vector2(side * 10, 0) * k, 2.2 * k, Ui.INK)
	ci.draw_line(p + Vector2(-2, 0) * k, p + Vector2(2, 0) * k, ink, 3.0)
	ci.draw_line(p + Vector2(-7, 15) * k, p + Vector2(7, 15) * k, Ui.INK, 2.5)


## The fake mascot of the sleaziest ad in the workshop. Sunglasses, a gold tooth, a thumb.
static func yeti(ci: CanvasItem, p: Vector2, k: float, t := 0.0) -> void:
	var bob := Vector2(0, sin(t * 3.0) * 5.0 * k)
	var c := p + bob
	var fur := PackedVector2Array()
	for i in 20:
		var a := TAU * i / 20.0
		fur.append(c + Vector2(cos(a), sin(a)) * (62 if i % 2 == 0 else 50) * k)
	poly(ci, fur, Color("f4f8ff"), false, 4.0 * k)
	for side: float in [-1.0, 1.0]:
		poly(ci, PackedVector2Array([c + Vector2(side * 36, -40) * k, c + Vector2(side * 62, -86) * k, c + Vector2(side * 18, -50) * k]), Color("ffe9b0"), false, 3.5 * k)
	for side: float in [-1.0, 1.0]:
		blob(ci, c + Vector2(side * 22, -12) * k, Vector2(19, 12) * k, Color("1a1022"), false, 3.0 * k)
		ci.draw_line(c + Vector2(side * 28, -17) * k, c + Vector2(side * 18, -14) * k, Color.WHITE, 3.0)
	ci.draw_line(c + Vector2(-6, -12) * k, c + Vector2(6, -12) * k, Ui.INK, 4.0)
	box(ci, Rect2(c + Vector2(-30, 14) * k, Vector2(60, 26) * k), Color.WHITE, 3.0 * k, 12)
	ci.draw_rect(Rect2(c + Vector2(-6, 18) * k, Vector2(10, 14) * k), Ui.GOLD)
	for i in 3:
		ci.draw_line(c + Vector2(-20 + i * 20, 15) * k, c + Vector2(-20 + i * 20, 38) * k, Ui.INK, 2.0)
	var thumb := c + Vector2(78, 30) * k + Vector2(0, -abs(sin(t * 3.0)) * 8 * k)
	blob(ci, thumb, Vector2(15, 17) * k, Color("f4f8ff"), false, 3.5 * k)
	box(ci, Rect2(thumb + Vector2(-5, -42) * k, Vector2(11, 28) * k), Color("f4f8ff"), 3.0 * k, 5)


## A cookie with `bites` taken out of it. `bg` is what shows through the holes.
static func cookie(ci: CanvasItem, p: Vector2, r: float, bites: int, bg: Color) -> void:
	ball(ci, p, r, Color("d9a066"), false, 4.0)
	for i in 5:
		var a := 1.3 * i + 0.4
		ci.draw_circle(p + Vector2.from_angle(a) * r * (0.35 + 0.1 * (i % 3)), r * 0.12, Color("4a2a18"))
	for i in bites:
		var a := -0.8 + 2.1 * i
		var b := p + Vector2.from_angle(a) * r * 1.02
		ci.draw_circle(b, r * 0.46, bg)
		ci.draw_arc(b, r * 0.46, a + PI - 1.1, a + PI + 1.1, 10, Ui.INK, 4.0)


static func whale(ci: CanvasItem, p: Vector2, k: float, breath := 0.0) -> void:
	var puff := 1.0 + breath * 0.07
	var body := PackedVector2Array()
	for i in 32:
		var a := TAU * i / 32.0
		var r := Vector2(130 * puff, 66 * puff)
		var q := Vector2(cos(a) * r.x, sin(a) * r.y)
		if q.x < -60.0:
			q.y -= (-60.0 - q.x) * 0.55   # the tail lifts
		body.append(p + q * k)
	poly(ci, PackedVector2Array([p + Vector2(-110, -34) * k, p + Vector2(-178, -84) * k, p + Vector2(-146, -30) * k, p + Vector2(-178, -2) * k, p + Vector2(-110, -22) * k]), Color("3f7fe0"), false, 4.0 * k)
	poly(ci, body, Color("3f7fe0"), false, 4.5 * k)
	blob(ci, p + Vector2(10, 26) * k * puff, Vector2(96, 28) * k * puff, Color("cfe6ff"), false, 0.0)
	ci.draw_arc(p + Vector2(60, 2) * k, 52 * k, 0.5, 1.45, 10, Ui.INK, 3.0)
	ball(ci, p + Vector2(70, -14) * k, 8 * k, Color.WHITE, false, 3.5 * k)
	ci.draw_circle(p + Vector2(72, -13) * k, 4 * k, Ui.INK)
	poly(ci, PackedVector2Array([p + Vector2(-10, 40) * k, p + Vector2(20, 76) * k, p + Vector2(28, 38) * k]), Color("3f7fe0"), false, 3.5 * k)
	for side: float in [-1.0, 1.0]:      # the spout
		var up := Vector2(side * 18, -74) * k
		ci.draw_polyline(PackedVector2Array([p + Vector2(40, -64) * k * puff, p + Vector2(40 + side * 6, -90) * k, p + Vector2(40, -64) * k + up * (0.4 + breath * 0.8)]), Color("9fe8ff"), 5.0, true)


## Cobweb in the corner `at`, spreading towards `to`.
static func web(ci: CanvasItem, at: Vector2, to: Vector2, size: float) -> void:
	var d := (to - at).normalized() * size
	var a0 := d.angle()
	for i in 5:
		ci.draw_line(at, at + Vector2.from_angle(a0 - 0.7 + i * 0.35) * size * 1.2, Color(1, 1, 1, 0.8), 2.0)
	for r in [0.4, 0.7, 1.0]:
		ci.draw_arc(at, size * 1.2 * r, a0 - 0.7, a0 + 0.7, 8, Color(1, 1, 1, 0.8), 2.0)


## A pen loop round something, `part` from 0 to 1 as she draws it.
static func ring(ci: CanvasItem, r: Rect2, part: float, color := Color("e0202e")) -> void:
	var c := r.get_center()
	var pts := PackedVector2Array()
	var n := int(36.0 * part)
	for i in n + 1:
		var a := -0.5 + TAU * 1.12 * i / 36.0
		var grow := 1.0 + 0.12 * (float(i) / 36.0)
		pts.append(c + Vector2(cos(a) * r.size.x * 0.56 * grow, sin(a) * r.size.y * 0.62 * grow))
	if pts.size() > 1:
		ci.draw_polyline(pts, color, 4.0, true)


static func arrow(ci: CanvasItem, from: Vector2, to: Vector2, bend := 30.0, color := Desk.BIRO) -> void:
	var mid := (from + to) / 2.0 + (to - from).orthogonal().normalized() * bend
	var pts := PackedVector2Array()
	for i in 13:
		var u := i / 12.0
		pts.append(from.lerp(mid, u).lerp(mid.lerp(to, u), u))
	ci.draw_polyline(pts, color, 3.5, true)
	var dir := (to - pts[11]).normalized()
	ci.draw_line(to, to - dir.rotated(0.5) * 18.0, color, 3.5, true)
	ci.draw_line(to, to - dir.rotated(-0.5) * 18.0, color, 3.5, true)
