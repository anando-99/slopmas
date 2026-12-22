class_name ItemIcon
extends RefCounted
## A catalogue picture from a few shapes in the data: boxes, circles, lines and triangles on a 96 pixel square, with ink outlines.


static func make(prims: Array, size: float, grey := false) -> Control:
	return MenuArt.canvas(Vector2(size, size), _paint.bind(prims, size, grey))


static func _paint(c: Control, prims: Array, size: float, grey: bool) -> void:
	var k := size / 96.0
	for p: Array in prims:
		var shape := String(p[0])
		var col := Props.color(String(p[5] if shape == "l" else p[-1]))
		if grey:
			col = Color(Ui.INK, 0.75)
		if shape == "b":
			Doodle.box(c, Rect2(float(p[1]) * k, float(p[2]) * k, float(p[3]) * k, float(p[4]) * k), col, 3.0, 4)
		elif shape == "c":
			Doodle.ball(c, Vector2(float(p[1]), float(p[2])) * k, float(p[3]) * k, col, false, 3.0)
		elif shape == "l":
			Doodle.line(c, Vector2(float(p[1]), float(p[2])) * k, Vector2(float(p[3]), float(p[4])) * k, false, float(p[6]) * k, col)
		elif shape == "t":
			Doodle.poly(c, PackedVector2Array([Vector2(float(p[1]), float(p[2])) * k, Vector2(float(p[3]), float(p[4])) * k, Vector2(float(p[5]), float(p[6])) * k]), col, false, 3.0)
