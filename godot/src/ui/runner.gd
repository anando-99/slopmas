class_name Runner
extends Control
## The Attention Retention Channel: an endless runner nobody plays, shown so that you keep looking. Design: design/gdd/aura.md

const SIZE := Vector2(270, 400)

var _time := 0.0
var _lane := 0.0
var _want := 0
var _coins := 0
var _things: Array[Dictionary] = []    ## {lane, z from 1 (far) to 0 (here), kind}
var _next := 0.0
var _rng := RandomNumberGenerator.new()
var _road_poly := PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
var _hat_poly := PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])


## The picture is drawn once and shown on the wall and in the corner.
static func make() -> SubViewport:
	var v := SubViewport.new()
	v.size = SIZE
	v.disable_3d = true
	v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var r := Runner.new()
	r.size = SIZE
	v.add_child(r)
	return v


func _process(delta: float) -> void:
	_time += delta
	_next -= delta
	if _next <= 0.0:
		_next = 0.5
		var gap := _rng.randi_range(-1, 1)
		for lane in [-1, 0, 1]:
			_things.append({"lane": lane, "z": 1.0, "kind": "coin" if lane == gap else ("box" if _rng.randf() < 0.7 else "train")})
	for i in range(_things.size() - 1, -1, -1):
		var t: Dictionary = _things[i]
		var z := float(t.z) - delta * 0.62
		t.z = z
		if t.kind == "coin" and z < 0.34:
			_want = int(t.lane)
		if z <= 0.04:
			_coins += int(t.kind == "coin")
			_things.remove_at(i)
	_lane = move_toward(_lane, _want, delta * 7.0)
	queue_redraw()


func _at(lane: float, z: float) -> Vector2:
	var near := 1.0 / (1.0 + z * 5.0)
	return Vector2(SIZE.x / 2.0 + lane * 95.0 * near, 120.0 + 235.0 * near)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, SIZE), Color("6fc7ff"))
	draw_circle(Vector2(215, 50), 26, Color("fff3a0"))
	for i in 4:
		draw_circle(Vector2(30 + i * 75, 165), 46, Color("eaf6ff"))
	_road_poly[0] = _at(-1.6, 1)
	_road_poly[1] = _at(1.6, 1)
	_road_poly[2] = _at(1.9, -0.1)
	_road_poly[3] = _at(-1.9, -0.1)
	draw_colored_polygon(_road_poly, Color("b98a5a"))
	draw_rect(Rect2(0, 350, SIZE.x, 50), Color("b98a5a"))
	for i in 9:
		var z := fmod(i / 9.0 - _time * 0.62 / 1.0 + 100.0, 1.0)
		draw_line(_at(-1.6, z), _at(1.6, z), Color("8f6437"), 6.0 / (1.0 + z * 5.0))
	for l: float in [-0.5, 0.5]:
		draw_line(_at(l, 1), _at(l, -0.1), Color("f5f0e0"), 3)
	for i in range(_things.size() - 1, -1, -1):
		var t := _things[i]
		var p := _at(t.lane, t.z)
		var s := 62.0 / (1.0 + float(t.z) * 5.0)
		match t.kind:
			"coin":
				draw_circle(p - Vector2(0, s * 0.5), s * 0.3, Color("ffd21a"))
				draw_circle(p - Vector2(0, s * 0.5), s * 0.17, Color("f08a00"))
			"box":
				draw_rect(Rect2(p - Vector2(s * 0.5, s * 0.8), Vector2(s, s * 0.8)), Color("e0202e"))
				draw_rect(Rect2(p - Vector2(s * 0.1, s * 0.8), Vector2(s * 0.2, s * 0.8)), Color("ffd21a"))
			"train":
				draw_rect(Rect2(p - Vector2(s * 0.55, s * 1.7), Vector2(s * 1.1, s * 1.7)), Color("2f6fe0"))
				draw_rect(Rect2(p - Vector2(s * 0.4, s * 1.5), Vector2(s * 0.8, s * 0.5)), Color("cfeaff"))
	var me := _at(_lane, 0.02) + Vector2(0, -absf(sin(_time * 11.0)) * 12.0)
	for side: float in [-1.0, 1.0]:
		draw_circle(me + Vector2(side * 9, -2 + sin(_time * 22.0) * 6.0 * side), 7, Color("3a2415"))
	draw_circle(me - Vector2(0, 26), 19, Color("3fae49"))
	draw_circle(me - Vector2(0, 52), 14, Color("f6c9a0"))
	_hat_poly[0] = me + Vector2(-15, -58)
	_hat_poly[1] = me + Vector2(15, -58)
	_hat_poly[2] = me + Vector2(8 * sin(_time * 9.0), -92)
	draw_colored_polygon(_hat_poly, Color("e0202e"))
	draw_string(Ui.BOLD, Vector2(12, 34), "%06d" % int(_time * 670.0), HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color.WHITE)
	draw_string(Ui.BOLD, Vector2(12, 62), "x%d" % _coins, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color("ffd21a"))
