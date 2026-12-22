class_name PopupArt
extends Control
## The picture inside each popup window: one drawn scene per kind, driven by `age` and the presses so far. Text that
## belongs to the picture comes in through `texts`. Cartoon style of runner.gd. Design: design/gdd/chaos.md

const SCROLL_STEP := 70.0       ## receipt pixels per press
const BLOCK := 118.0

var kind := ""
var variant := 1
var age := 0.0
var frac := 0.0                 ## 0 to 1: how far along the window is (cookies eaten, update ageing)
var presses := 0
var need := 1
var count := 0                  ## reply-all: mails on the glass
var texts := {}
var clauses := PackedStringArray()
var scroll := 0.0
var _last_kind := ""
var _last_scroll := -1.0
var _last_presses := -1
var _last_count := -1


func _init() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func tick(delta: float) -> void:
	var target := presses * SCROLL_STEP
	if scroll != target:
		scroll = lerpf(scroll, target, 1.0 - exp(-delta * 9.0))
		if absf(scroll - target) < 0.1:
			scroll = target
	if kind in ["ad", "cookies", "update", "wellness"] or kind != _last_kind or scroll != _last_scroll or presses != _last_presses or count != _last_count:
		_last_kind = kind
		_last_scroll = scroll
		_last_presses = presses
		_last_count = count
		queue_redraw()


func _draw() -> void:
	match kind:
		"ad": _ad()
		"cookies": _cookies()
		"update": _update()
		"captcha": _captcha()
		"wellness": _wellness()
		"reply_all": _reply_all()
		"tos": _tos()
		"survey": _survey()


func _s(t: String, at: Vector2, sz: int, color: Color, font: Font = Ui.BOLD, align := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0, outline := 0) -> void:
	var p := at + Vector2(0, sz * 0.8)
	if outline > 0:
		draw_string_outline(font, p, t, align, w, sz, outline, Ui.INK)
	draw_string(font, p, t, align, w, sz, color)


# ---------------------------------------------------------------- ad: the sleaziest thing in the building

func _ad() -> void:
	var c := Vector2(190, 140)
	for i in 14:
		var a := age * 0.1 + TAU * i / 14.0
		draw_colored_polygon(PackedVector2Array([c, c + Vector2.from_angle(a) * 900.0, c + Vector2.from_angle(a + TAU / 28.0) * 900.0]), Color("ffe14a") if i % 2 == 0 else Color("ffb23d"))
	Doodle.yeti(self, c + Vector2(10, 22), 1.2, age)
	var hey := String(texts.get("hey", ""))
	Doodle.box(self, Rect2(20, 6, 190, 46), Color.WHITE, 4.0, 14)
	_s(hey, Vector2(20, 12), 32, Ui.INK, Ui.BOLD, HORIZONTAL_ALIGNMENT_CENTER, 190)
	var star := PackedVector2Array()
	for i in 24:
		star.append(Vector2.from_angle(TAU * i / 24.0) * (82.0 if i % 2 == 0 else 66.0))
	draw_set_transform(Vector2(640, 96), -0.14 + sin(age * 1.4) * 0.05, Vector2.ONE * (1.0 + sin(age * 2.0) * 0.04))
	Doodle.poly(self, star, Color("ff3a8a"), false, 5.0)
	_s(String(texts.get("badge", "")), Vector2(-80, -26), 40, Color.WHITE, Ui.BOLD, HORIZONTAL_ALIGNMENT_CENTER, 160, 8)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_s(String(texts.get("fine", "")), Vector2(330, 178), 24, Ui.INK, Ui.TEXT)
	draw_rect(Rect2(0, size.y - 38, size.x, 38), Ui.INK)
	var ticker := String(texts.get("ticker", ""))
	var tw := maxf(Ui.BOLD.get_string_size(ticker, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x, 1.0)
	for i in 3:
		_s(ticker, Vector2(-fmod(age * 130.0, tw) + i * tw, size.y - 35), 26, Ui.GOLD)
	var x := Vector2(460 + 330 * sin(age * 0.9), 20 + 110 * absf(sin(age * 0.6 + 1.0)))     # the close button, going for a walk
	Doodle.box(self, Rect2(x, Vector2(34, 34)), Color.WHITE, 3.0, 3)
	draw_line(x + Vector2(8, 8), x + Vector2(26, 26), Ui.BAD, 4.0)
	draw_line(x + Vector2(26, 8), x + Vector2(8, 26), Ui.BAD, 4.0)


# ---------------------------------------------------------------- cookies: eaten while you decline them

func _cookies() -> void:
	var plate := Color("f3f0ea")
	Doodle.blob(self, Vector2(230, 140), Vector2(196, 66), plate, false, 4.0)
	var spots := [Vector2(150, 118), Vector2(228, 100), Vector2(308, 120), Vector2(184, 160), Vector2(272, 158)]
	var eaten := int(frac * 20.0)
	for i in 5:
		var bites := eaten / 5 + (1 if i < eaten % 5 else 0)
		if bites < 4:
			Doodle.cookie(self, spots[i], 34.0, bites, plate)
		else:
			for j in 4:
				draw_circle(spots[i] + Vector2(-10 + j * 7, 12 - (j % 2) * 5), 2.4, Color("d9a066"))
	var f := Vector2(650, 96)                  # Santa, eating
	var open := maxf(0.0, sin(age * 5.5))
	Doodle.ball(self, f, 50.0, Doodle.SKIN)
	Doodle.poly(self, PackedVector2Array([f + Vector2(-60, 4), f + Vector2(-44, 52), f + Vector2(0, 86), f + Vector2(44, 52), f + Vector2(60, 4), f + Vector2(34, 30), f + Vector2(-34, 30)]), Color.WHITE, false, 4.0)
	Doodle.poly(self, PackedVector2Array([f + Vector2(-54, -26), f + Vector2(54, -26), f + Vector2(30, -92), f + Vector2(-30, -78)]), Color("e0202e"), false, 4.0)
	draw_rect(Rect2(f + Vector2(-58, -34), Vector2(116, 16)), Color.WHITE)
	Doodle.ball(self, f + Vector2(32, -90), 10.0, Color.WHITE, false, 3.0)
	Doodle.blob(self, f + Vector2(0, 38), Vector2(15, 4.0 + 10.0 * open), Color("8c1f33"), false, 3.0)
	Doodle.ball(self, f + Vector2(0, 10), 9.0, Color("ef8a8a"), false, 3.0)
	for side: float in [-1.0, 1.0]:
		draw_circle(f + Vector2(side * 18, -8), 4.5, Ui.INK)
		draw_line(f + Vector2(side * 28, -20), f + Vector2(side * 10, -16), Color.WHITE, 5.0)
	var ph := fmod(age, 1.1) / 1.1                # one cookie, on its way to the mouth
	if ph < 0.9:
		var from: Vector2 = spots[int(age / 1.1) % 5]
		var at := from.lerp(f + Vector2(0, 38), ph) + Vector2(0, -50.0 * sin(PI * ph))
		Doodle.cookie(self, at, 22.0 * (1.0 - ph * 0.6), 1 + int(ph * 3.0), Color("fff1d6"))
	for i in 7:
		draw_circle(f + Vector2(-26 + (i * 17) % 52, 60 + fmod(age * 70.0 + i * 37.0, 90.0)), 3.0, Color("d9a066"))
	var b := Rect2(470, 168, 340, 54)
	Doodle.box(self, b, Ui.GOOD, 4.0, 12)
	_s(String(texts.get("accept", "")), b.position + Vector2(0, 8), 34, Color.WHITE, Ui.BOLD, HORIZONTAL_ALIGNMENT_CENTER, b.size.x, 8)


# ---------------------------------------------------------------- update: the window ages while it installs

func _update() -> void:
	var old := clampf(frac, 0.0, 1.0)
	draw_rect(Rect2(Vector2.ZERO, size), Color("e8f0ff").lerp(Color("cdb784"), old))
	var mood := 0 if old < 0.35 else (1 if old < 0.7 else 3)
	var base := Vector2(110, size.y - 8)
	Doodle.elf(self, base, 1.5, mood, false, false)
	if old > 0.4:                                  # the beard
		var len := (old - 0.4) * 130.0
		Doodle.poly(self, PackedVector2Array([base + Vector2(-22, -66), base + Vector2(22, -66), base + Vector2(26, -66 + len * 0.6), base + Vector2(0, -60 + len), base + Vector2(-26, -66 + len * 0.6)]), Color("f4f8ff"), false, 4.0)
	_s(String(texts.get("os", "")), Vector2(230, 14), 62, Color("2f6fe0").lerp(Color("7a6a40"), old), Ui.BOLD)
	_s(String(texts.get("eta_label", "")), Vector2(232, 96), 28, Ui.INK, Ui.TEXT)
	_s(String(texts.get("eta", "")), Vector2(232, 126), 34, Ui.BAD, Ui.BOLD)
	if old > 0.3:
		Doodle.web(self, Vector2(0, 0), Vector2(1, 1), 70.0 + 50.0 * old)
		Doodle.web(self, Vector2(size.x, 0), Vector2(-1, 1), 60.0 + 40.0 * old)
	if old > 0.5:                                   # a spider moves in
		var y := 20.0 + 60.0 * minf(1.0, (old - 0.5) * 3.0) + sin(age * 2.0) * 4.0
		draw_line(Vector2(700, 0), Vector2(700, y), Color(1, 1, 1, 0.8), 2.0)
		Doodle.ball(self, Vector2(700, y + 8), 8.0, Doodle.BROWN, false, 2.5)
	for i in int(old * 14.0):
		draw_circle(Vector2((i * 97) % int(size.x), 30 + (i * 53) % int(size.y - 30)), 2.5, Color(0.45, 0.35, 0.2, 0.5))


# ---------------------------------------------------------------- captcha: every square is Kevin

func _captcha() -> void:
	draw_rect(Rect2(0, 0, size.x, 60), Color("3a6fe0"))
	_s(String(texts.get("ask", "")), Vector2(0, 10), 30, Color.WHITE, Ui.BOLD, HORIZONTAL_ALIGNMENT_CENTER, size.x)
	var cell := 108.0
	var org := Vector2((size.x - cell * 3.0 - 12.0) / 2.0, 72.0)
	for i in 9:
		var r := Rect2(org + Vector2(i % 3, i / 3) * (cell + 6.0), Vector2(cell, cell))
		var on := i < mini(presses, 9)
		Doodle.box(self, r, Color("bfe0ff") if on else Color("eaf0f8"), 3.0, 3)
		var at := r.get_center() + Vector2(((i * 7) % 5 - 2) * 3.0, 18)
		Doodle.elf(self, at + Vector2(0, 16), 0.78, 2, true, false)
		if variant == 2:                              # Kevin, wrapped
			draw_rect(Rect2(at + Vector2(-22, -26), Vector2(44, 14)), Color("e0202e"))
			draw_rect(Rect2(at + Vector2(-5, -42), Vector2(10, 52)), Ui.GOLD)
			Doodle.blob(self, at + Vector2(-9, -46), Vector2(9, 6), Ui.GOLD, false, 2.5, -0.5)
			Doodle.blob(self, at + Vector2(9, -46), Vector2(9, 6), Ui.GOLD, false, 2.5, 0.5)
		elif variant == 3:
			Doodle.banana(self, at + Vector2(24, -6), 0.55, 0.3)
		if on:
			Doodle.ball(self, r.position + Vector2(18, 18), 13.0, Ui.GOOD, false, 3.0)
			draw_polyline(PackedVector2Array([r.position + Vector2(11, 18), r.position + Vector2(16, 24), r.position + Vector2(26, 11)]), Color.WHITE, 4.0, true)
	var v := Rect2(size.x - 150, size.y - 44, 138, 38)
	Doodle.box(self, v, Ui.GOOD if presses >= need - 1 else Color("9aa4b8"), 3.0, 8)
	_s(String(texts.get("verify", "")), v.position + Vector2(0, 4), 26, Color.WHITE, Ui.BOLD, HORIZONTAL_ALIGNMENT_CENTER, v.size.x)


# ---------------------------------------------------------------- wellness: a poster, and a whale that breathes

func _wellness() -> void:
	for i in 12:
		draw_rect(Rect2(0, i * size.y / 12.0, size.x, size.y / 12.0 + 1.0), Color("c5f3ea").lerp(Color("78cdbd"), i / 11.0))
	draw_circle(Vector2(size.x - 120, 78), 44.0, Color("fff3b0"))
	var breath := (sin(age * 1.6 - 1.5) + 1.0) / 2.0
	Doodle.whale(self, Vector2(size.x / 2.0 + 30.0, 150.0 - breath * 6.0), 1.0, breath)
	for layer in 2:
		var pts := PackedVector2Array()
		for i in 25:
			pts.append(Vector2(i * size.x / 24.0, size.y - 74 + layer * 22 + sin(i * 0.9 + age * 0.9 + layer * 2.0) * 8.0))
		pts.append(Vector2(size.x, size.y))
		pts.append(Vector2(0, size.y))
		draw_colored_polygon(pts, Color("5fb8d8") if layer == 0 else Color("4aa0c8"))
		draw_polyline(pts.slice(0, 25), Ui.INK, 4.0, true)
	for i in 8:
		var y := size.y - fmod(age * 26.0 + i * 43.0, size.y - 30.0)
		draw_arc(Vector2(60 + i * 90.0 + sin(age + i) * 8.0, y), 4.0 + (i % 3) * 3.0, 0.0, TAU, 12, Color(1, 1, 1, 0.85), 2.5)
	var cap := Rect2(0, size.y - 40, size.x, 40)
	draw_rect(cap, Color(1, 1, 1, 0.85))
	_s(String(texts.get("caption", "")), cap.position + Vector2(0, 6), 24, Ui.INK, Ui.TEXT, HORIZONTAL_ALIGNMENT_CENTER, size.x)
	for x: float in [24.0, size.x - 24.0]:
		draw_set_transform(Vector2(x, 8), 0.7 * signf(x - size.x / 2.0), Vector2.ONE)
		draw_rect(Rect2(-40, -14, 80, 28), Color(1.0, 0.95, 0.65, 0.8))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# ---------------------------------------------------------------- reply-all: the pile

func _reply_all() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("ffe3c4"))
	var n := mini(count, 16)
	for i in n:
		draw_set_transform(Vector2(150, size.y - 26 - i * 5.0), ((i * 37) % 11 - 5) * 0.018, Vector2.ONE)
		Doodle.box(self, Rect2(-86, -44, 172, 52), Color.WHITE if i < n - 1 else Color("fff3d0"), 3.0, 2)
		draw_line(Vector2(-70, -28), Vector2(40, -28), Color("c9d7e8"), 3.0)
		draw_line(Vector2(-70, -14), Vector2(10, -14), Color("c9d7e8"), 3.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var top := Vector2(150, size.y - 26 - n * 5.0 - 40)
	Doodle.poly(self, PackedVector2Array([top + Vector2(-60, -6), top + Vector2(60, -6), top + Vector2(0, 30)]), Color("ffd9a0"), false, 4.0)
	Doodle.ball(self, Vector2(250, 40), 30.0, Ui.BAD)
	_s(str(count), Vector2(220, 20), 34, Color.WHITE, Ui.BOLD, HORIZONTAL_ALIGNMENT_CENTER, 60)
	_s(String(texts.get("unread", "")), Vector2(300, 30), 44, Ui.BAD, Ui.BOLD)
	_s(String(texts.get("to", "")), Vector2(300, 84), 26, Ui.INK, Ui.TEXT)


# ---------------------------------------------------------------- terms: a till receipt that really scrolls

func _tos() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("d7d0e8"))
	var w := size.x - 90.0
	var x := 45.0
	var paper := Rect2(x, 24, w, size.y)
	draw_rect(Rect2(x + 8, 32, w, size.y), Color(Ui.INK, 0.3))
	draw_rect(paper, Color("fffdf5"))
	draw_line(paper.position, paper.position + Vector2(0, size.y), Ui.INK, 4.0)
	draw_line(paper.position + Vector2(w, 0), paper.position + Vector2(w, size.y), Ui.INK, 4.0)
	var first := int(floorf(scroll / BLOCK))
	for i in range(maxi(first - 1, 0), first + 5):
		var y := 40.0 + i * BLOCK - scroll
		if i == 0:
			_s(String(texts.get("receipt", "")), Vector2(x, y), 24, Ui.INK, Desk.TYPE, HORIZONTAL_ALIGNMENT_CENTER, w)
			_s(String(texts.get("total", "")), Vector2(x, y + 28), 24, Ui.INK, Desk.TYPE, HORIZONTAL_ALIGNMENT_CENTER, w)
		elif clauses.size() > 0:
			var k := (i - 1) % clauses.size()
			draw_dashed_line(Vector2(x + 12, y), Vector2(x + w - 12, y), Color(Ui.INK, 0.6), 2.0, 8.0)
			draw_multiline_string(Desk.TYPE, Vector2(x + 14, y + 26), clauses[k], HORIZONTAL_ALIGNMENT_LEFT, w - 28.0, 22, 4, Ui.INK)
			if i % 7 == 0:
				for j in 22:
					draw_rect(Rect2(x + 14 + j * (w - 28.0) / 22.0, y + BLOCK - 28.0, 2.0 + (j * 7 + i) % 4, 20), Ui.INK)
	draw_rect(Rect2(0, 0, size.x, 26), Ui.INK)                     # the slot the paper comes out of
	draw_rect(Rect2(0, 22, size.x, 6), Color("5a5260"))
	draw_rect(Rect2(x - 4, size.y - 40, w + 8, 40), Color("fffdf5"))
	draw_line(Vector2(x, size.y - 40), Vector2(x + w, size.y - 40), Ui.INK, 3.0)
	_s(String(texts.get("end", "")), Vector2(x, size.y - 34), 24, Ui.INK, Desk.TYPE, HORIZONTAL_ALIGNMENT_CENTER, w)


# ---------------------------------------------------------------- survey: the only answer is ten

func _survey() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("b8f1e8"))
	var board := Rect2(20, 14, size.x - 40, size.y - 18)
	Doodle.box(self, board, Color("b5733a"), 4.0, 14)
	var sheet := board.grow(-16)
	sheet.position.y += 14
	sheet.size.y -= 14
	draw_rect(sheet, Color("fffdf5"))
	Doodle.box(self, Rect2(size.x / 2.0 - 60, 4, 120, 30), Color("c8ccd4"), 3.0, 8)
	for i in 3:
		var at := Vector2(sheet.position.x + 120 + i * 180, sheet.position.y + 62)
		var done := i < presses
		Doodle.ball(self, at, 46.0, Ui.GOOD if done else Color.WHITE, false, 4.0)
		_s(String(texts.get("answer", "")), at - Vector2(50, 28), 56, Color.WHITE if done else Ui.INK, Ui.BOLD, HORIZONTAL_ALIGNMENT_CENTER, 100)
	for x: float in [sheet.position.x + 54.0, sheet.end.x - 54.0]:       # smiling, as instructed
		var f := Vector2(x, sheet.position.y + 62)
		Doodle.ball(self, f, 26.0, Color("ffe95c"))
		for side: float in [-1.0, 1.0]:
			draw_circle(f + Vector2(side * 9, -6), 3.5, Ui.INK)
		draw_arc(f + Vector2(0, 2), 14.0, 0.25, PI - 0.25, 10, Ui.INK, 4.0)
		draw_circle(f + Vector2(15, 5), 3.5, Color("6fc7ff"))
	draw_multiline_string(Ui.TEXT, Vector2(sheet.position.x + 12, sheet.end.y - 38), String(texts.get("fine", "")), HORIZONTAL_ALIGNMENT_CENTER, sheet.size.x - 24.0, 24, 2, Color(Ui.INK, 0.75))
