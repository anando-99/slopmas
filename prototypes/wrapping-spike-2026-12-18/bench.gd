# PROTOTYPE - NOT FOR PRODUCTION
# Question: (measurements) how much does the paper cost per tick, and does it pass through, stretch or jitter?
# Date: 2026-12-18
# Run: godot --headless --fixed-fps 60 --path . -s res://bench.gd
extends SceneTree

const CASES := [[12, 5, false], [20, 5, false], [30, 5, false], [40, 5, false], [20, 15, false], [30, 15, false], [20, 5, true], [30, 5, true], [30, 15, true]]
var main: Node3D
var case := -1
var f := 0
var t0 := 0
var worst := 0
var last := 0
var prev := PackedVector3Array()


func _initialize() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)


func _inside() -> int:
	var n := 0
	for i in main.point_count():
		var p: Vector3 = main.train.global_transform.affine_inverse() * main.point(i)
		for b in [[Vector3(0, 0.215, 0), Vector3(1.2, 0.25, 0.6)], [Vector3(-0.3, 0.59, 0), Vector3(0.45, 0.5, 0.5)]]:
			var q: Vector3 = ((p - b[0]).abs() - b[1] / 2.0)
			if maxf(q.x, maxf(q.y, q.z)) < -0.015:
				n += 1
				break
	return n


func _stretch() -> float:
	var n: int = main.points_per_side
	var rest: float = main.SHEET.x / (n - 1)
	var m := 0.0
	for z in n:
		for x in n - 1:
			m = maxf(m, main.point(z * n + x).distance_to(main.point(z * n + x + 1)) / rest)
	return m


func _physics_process(_d: float) -> bool:
	var now := Time.get_ticks_usec()
	if f > 5:
		worst = maxi(worst, now - last)
	last = now
	f += 1
	if case < 0 or f == 400:
		case += 1
		if case == CASES.size():
			quit()
			return false
		main.points_per_side = CASES[case][0]
		main.precision = CASES[case][1]
		main.box_collider = CASES[case][2]
		main._apply_collider()
		main.new_sheet()
		f = 0
		worst = 0
		main.set_process(false)   # time the paper, not the aiming
	if f == 5:
		t0 = now
	if f == 239:
		prev.clear()
		for i in main.point_count():
			prev.append(main.point(i))
	if f == 240:
		var jit := 0.0
		for i in main.point_count():
			jit = maxf(jit, prev[i].distance_to(main.point(i)) * 60.0)
		print("[bench]   draped: %.2f ms/tick avg, %.2f worst, %d points inside the train, max stretch %.2fx, fastest point %.2f m/s, covered %d%%" % [
				(now - t0) / 235000.0, worst / 1000.0, _inside(), _stretch(), jit, int(main.measure_coverage() * 100)])
		main.held = 0   # then yank a corner right across the train
		main.held_pos = main.point(0)
		main._pin(0, true)
		main.camera.look_at(main.train.global_position + Vector3(0.9, 0.6, 0.6))
		main.hold_dist = main.camera.global_position.distance_to(main.train.global_position + Vector3(0.9, 0.6, 0.6))
	if f == 330:
		print("[bench]   corner yanked over: %d inside, max stretch %.2fx, held point off by %.3f m" % [_inside(), _stretch(), main.point(0).distance_to(main.held_pos)])
		main.lifting = true
	if f == 399:
		print("[bench]   lifted + turned: %d inside, max stretch %.2fx" % [_inside(), _stretch()])
		main.lifting = false
		main.train.position.y = 0.405
		main.train.rotation.y = 0.0
	return false
