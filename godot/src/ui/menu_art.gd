class_name MenuArt
extends RefCounted
## Little drawings for the menus: faces, medals, a cake, a cardboard box. All plain shapes, so nothing to import.

const SKIN := Color("f2c9a0")
const HAT := Color("1f9d4a")
const RED := Color("d3182b")


static func canvas(size: Vector2, paint: Callable) -> Control:
	var c := Control.new()
	c.custom_minimum_size = size
	c.size = size
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func() -> void: paint.call(c))
	return c


static func _ink_circle(c: Control, at: Vector2, r: float, fill: Color) -> void:
	c.draw_circle(at, r + 3.0, Ui.INK)
	c.draw_circle(at, r, fill)


static func _tri(c: Control, a: Vector2, b: Vector2, d: Vector2, fill: Color) -> void:
	c.draw_colored_polygon(PackedVector2Array([a, b, d]), fill)
	c.draw_polyline(PackedVector2Array([a, b, d, a]), Ui.INK, 3.0)


## A head with a hat: `mood` -1 sad, 0 flat, 1 happy. `gap` draws a dotted empty outline instead.
static func elf_head(size: float, hat := HAT, mood := 0, gap := false) -> Control:
	return canvas(Vector2(size, size * 1.15), func(c: Control) -> void:
		var m := Vector2(size / 2.0, size * 0.72)
		var r := size * 0.3
		if gap:
			for i in 24:
				c.draw_arc(m, r, i * TAU / 24.0, i * TAU / 24.0 + 0.14, 4, Color(Ui.INK, 0.55), 3.0)
			c.draw_string(Ui.BOLD, m + Vector2(-r * 0.4, r * 0.45), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, int(size * 0.7), Color(Ui.INK, 0.45))
			return
		for s: float in [-1.0, 1.0]:
			_tri(c, m + Vector2(s * r * 0.9, -r * 0.3), m + Vector2(s * r * 1.55, -r * 0.6), m + Vector2(s * r * 0.95, r * 0.3), SKIN)
		_ink_circle(c, m, r, SKIN)
		_tri(c, m + Vector2(-r * 1.05, -r * 0.35), m + Vector2(r * 1.05, -r * 0.35), m + Vector2(r * 0.5, -r * 2.3), hat)
		c.draw_line(m + Vector2(-r * 1.05, -r * 0.35), m + Vector2(r * 1.05, -r * 0.35), Color.WHITE, r * 0.35)
		_ink_circle(c, m + Vector2(r * 0.5, -r * 2.3), r * 0.2, Color.WHITE)
		for s: float in [-1.0, 1.0]:
			c.draw_circle(m + Vector2(s * r * 0.38, -r * 0.05), r * 0.14, Ui.INK)
		var y := m.y + r * 0.5
		if mood > 0:
			c.draw_arc(Vector2(m.x, y - r * 0.15), r * 0.4, 0.2, PI - 0.2, 10, Ui.INK, 3.0)
		elif mood < 0:
			c.draw_arc(Vector2(m.x, y + r * 0.35), r * 0.3, PI + 0.3, TAU - 0.3, 10, Ui.INK, 3.0)
		else:
			c.draw_line(Vector2(m.x - r * 0.25, y), Vector2(m.x + r * 0.25, y), Ui.INK, 3.0))


## The little person beside the height question. Whatever size you pick, so is the person.
static func elf_figure() -> Control:
	return canvas(Vector2(90, 220), func(c: Control) -> void:
		var base := Vector2(45, 214)
		c.draw_rect(Rect2(base + Vector2(-22, -90), Vector2(44, 70)), Ui.INK)
		c.draw_rect(Rect2(base + Vector2(-17, -85), Vector2(34, 60)), HAT)
		c.draw_rect(Rect2(base + Vector2(-20, -24), Vector2(15, 24)), Ui.INK)
		c.draw_rect(Rect2(base + Vector2(5, -24), Vector2(15, 24)), Ui.INK)
		_ink_circle(c, base + Vector2(0, -122), 28.0, SKIN)
		_tri(c, base + Vector2(-30, -138), base + Vector2(30, -138), base + Vector2(14, -202), RED)
		for s: float in [-1.0, 1.0]:
			c.draw_circle(base + Vector2(s * 10, -122), 4.0, Ui.INK))


## A round sticker with a ribbon. Locked ones are a black silhouette with a question mark.
static func medal(size: float, color: Color, got: bool, seed_n := 0) -> Control:
	return canvas(Vector2(size, size * 1.2), func(c: Control) -> void:
		var m := Vector2(size / 2.0, size * 0.5)
		var shade := color if got else Color(Ui.INK, 0.85)
		if got:
			_tri(c, m + Vector2(-size * 0.25, size * 0.3), m + Vector2(-size * 0.05, size * 0.3), m + Vector2(-size * 0.2, size * 0.68), RED)
			_tri(c, m + Vector2(size * 0.25, size * 0.3), m + Vector2(size * 0.05, size * 0.3), m + Vector2(size * 0.2, size * 0.68), RED)
		var points := 8 + seed_n % 5
		var rim := PackedVector2Array()
		for i in points * 2:
			rim.append(m + Vector2.from_angle(i * PI / points) * size * (0.5 if i % 2 == 0 else 0.43))
		c.draw_colored_polygon(rim, Ui.INK)
		c.draw_circle(m, size * 0.38, shade)
		if got:
			c.draw_circle(m, size * 0.28, color.lightened(0.45))
			var star := PackedVector2Array()
			for i in 10:
				star.append(m + Vector2.from_angle(-PI / 2.0 + i * PI / 5.0) * size * (0.2 if i % 2 == 0 else 0.09))
			c.draw_colored_polygon(star, Ui.INK)
		else:
			c.draw_string(Ui.BOLD, m + Vector2(-size * 0.14, size * 0.17), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, int(size * 0.5), Color("5a5266")))


## A cake with three candles. `bitten` removes a slice, because somebody has been at it.
static func cake(size: float, bitten := false) -> Control:
	return canvas(Vector2(size, size * 0.8), func(c: Control) -> void:
		var w := size
		var top := size * 0.3
		c.draw_rect(Rect2(0, top, w, size * 0.45), Ui.INK)
		c.draw_rect(Rect2(5, top + 5, w - 10, size * 0.45 - 10), Color("f4b8d2"))
		c.draw_rect(Rect2(5, top + 5, w - 10, size * 0.12), Color.WHITE)
		for i in 7:
			c.draw_circle(Vector2(5 + (i + 0.5) * (w - 10) / 7.0, top + 5 + size * 0.12), size * 0.035, Color.WHITE)
		for i in 3:
			var x := w * (0.28 + i * 0.22)
			c.draw_rect(Rect2(x - 5, top - size * 0.2, 10, size * 0.2), Ui.INK)
			c.draw_rect(Rect2(x - 2, top - size * 0.2, 4, size * 0.2), [Color("ffe95c"), Color("9fe8ff"), Color("b6f29a")][i])
			_tri(c, Vector2(x - 6, top - size * 0.2), Vector2(x + 6, top - size * 0.2), Vector2(x, top - size * 0.34), Color("ff9a1a"))
		if bitten:
			c.draw_circle(Vector2(w * 0.95, top + size * 0.1), size * 0.2, Color(0, 0, 0, 0.0))
			_ink_circle(c, Vector2(w * 0.98, top + size * 0.02), size * 0.12, Color("8cc7d4")))


## A cardboard box with your things sticking out of it.
static func box_of_things(size: float) -> Control:
	return canvas(Vector2(size, size * 0.95), func(c: Control) -> void:
		var card := Color("c8935a")
		var top := size * 0.35
		c.draw_rect(Rect2(size * 0.66, size * 0.05, size * 0.04, top + 5), Ui.INK)   # a plant
		for s: float in [-1.0, 1.0]:
			_tri(c, Vector2(size * 0.68, size * 0.12), Vector2(size * 0.68 + s * size * 0.26, size * 0.04), Vector2(size * 0.68, size * 0.26), HAT)
			_tri(c, Vector2(size * 0.68, size * 0.02), Vector2(size * 0.68 + s * size * 0.18, size * -0.04), Vector2(size * 0.68, size * 0.14), HAT.lightened(0.2))
		c.draw_rect(Rect2(size * 0.12, size * 0.12, size * 0.26, top), Ui.INK)       # a picture frame, of a goose
		c.draw_rect(Rect2(size * 0.15, size * 0.15, size * 0.2, top - size * 0.06), Color("fbf4e0"))
		c.draw_circle(Vector2(size * 0.25, size * 0.3), size * 0.05, Color("ffffff"))
		c.draw_line(Vector2(size * 0.27, size * 0.3), Vector2(size * 0.3, size * 0.4), Ui.INK, 4.0)
		c.draw_rect(Rect2(size * 0.42, size * 0.18, size * 0.14, size * 0.18), Ui.INK)  # the mug
		c.draw_rect(Rect2(size * 0.44, size * 0.2, size * 0.1, size * 0.14), RED)
		c.draw_rect(Rect2(0, top + 10, size, size * 0.55), Ui.INK)
		c.draw_rect(Rect2(6, top + 16, size - 12, size * 0.55 - 12), card)
		c.draw_rect(Rect2(size * 0.35, top + 16, size * 0.3, size * 0.12), card.lightened(0.3))
		c.draw_string(Ui.BOLD, Vector2(size * 0.08, top + size * 0.46), "FRAGILE (YOU)", HORIZONTAL_ALIGNMENT_LEFT, -1, int(size * 0.11), Ui.INK))


## A gold seal with a ribbon, for certificates.
static func seal(size: float) -> Control:
	return canvas(Vector2(size, size * 1.3), func(c: Control) -> void:
		var m := Vector2(size / 2.0, size / 2.0)
		_tri(c, m + Vector2(-size * 0.3, 0), m + Vector2(0, size * 0.1), m + Vector2(-size * 0.2, size * 0.8), RED)
		_tri(c, m + Vector2(size * 0.3, 0), m + Vector2(0, size * 0.1), m + Vector2(size * 0.2, size * 0.8), RED)
		var rim := PackedVector2Array()
		for i in 32:
			rim.append(m + Vector2.from_angle(i * PI / 16.0) * size * (0.5 if i % 2 == 0 else 0.44))
		c.draw_colored_polygon(rim, Ui.INK)
		c.draw_circle(m, size * 0.41, Ui.GOLD)
		c.draw_arc(m, size * 0.3, 0, TAU, 32, Ui.INK, 3.0)
		c.draw_string(Ui.BOLD, m + Vector2(-size * 0.2, size * 0.1), "OK", HORIZONTAL_ALIGNMENT_LEFT, -1, int(size * 0.36), Ui.INK))
