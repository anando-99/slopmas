class_name Tray
extends Node3D
## The parts tray by the bench: starts each shift with spare parts of the kind today's toys need most, and gets one more now and then.
## Design: design/gdd/progression.md

const AT := Vector3(-2.9, 0.8, -0.8)
const SIZE := Vector2(0.9, 0.5)

var cap := 0
var every := 50.0
var _main: Main
var _since := 0.0
var _mine: Array[int] = []              ## instance ids of what was put out and not yet taken
var _built := false


func setup(main: Main) -> void:
	_main = main
	position = AT


func build() -> void:
	if _built:
		return
	_built = true
	var steel := Color("9aa4b0")
	Props.solid(self, Vector3(SIZE.x, 0.04, SIZE.y), Vector3(0, 0.02, 0), steel)
	for z: float in [-1.0, 1.0]:
		Props.solid(self, Vector3(SIZE.x, 0.07, 0.03), Vector3(0, 0.05, z * (SIZE.y / 2.0 - 0.015)), steel.darkened(0.15))
	for x: float in [-1.0, 1.0]:
		Props.solid(self, Vector3(0.03, 0.07, SIZE.y), Vector3(x * (SIZE.x / 2.0 - 0.015), 0.05, 0), steel.darkened(0.15))
	Props.label(self, "PARTS", Vector3(0, 0.005, SIZE.y / 2.0 + 0.04), 40, Color("fff6d8")).rotation_degrees.x = -90.0


## A new shift: out with the old, in with half a trayful.
func begin_shift(day: int, size: int, secs: float) -> void:
	cap = size
	every = secs
	_since = 0.0
	_mine.clear()
	visible = cap > 0
	if cap > 0:
		build()
		for i in maxi(1, cap / 2):
			put()


## Parts needed in twos or more by toys already in the mix: wheels, paws, fins, wings.
func pool(day: int) -> Array[String]:
	var out: Array[String] = []
	var d := _main.data
	for toy: String in d.toys:
		if int(d.toys[toy].day) > day:
			continue
		var need := d.recipe(toy)
		for p: String in need:
			if int(need[p]) >= 2 and p != d.toys[toy].base and not out.has(p):
				out.append(p)
	return out


func on_tray() -> Array[Part]:
	var out: Array[Part] = []
	for id in _mine.duplicate():
		var p := instance_from_id(id) as Part
		if p == null or p.is_queued_for_deletion() or not _above(p):
			_mine.erase(id)
		else:
			out.append(p)
	return out


func _above(p: Part) -> bool:
	var d := p.global_position - global_position
	return absf(d.x) < SIZE.x * 0.7 and absf(d.z) < SIZE.y * 0.7 and d.y > -0.05 and d.y < 0.6


## One more spare part, if there is room.
func put() -> Part:
	var ids := pool(_main.career.day)
	if ids.is_empty() or on_tray().size() >= cap:
		return null
	var id: String = ids[_main.rng.randi_range(0, ids.size() - 1)]
	var p := _main.factory.make(id, global_position + Vector3(_main.rng.randf_range(-0.25, 0.25), 0.45, _main.rng.randf_range(-0.12, 0.12)))
	_mine.append(p.get_instance_id())
	return p


## True when this part came off the tray (it was lifted).
func taken(p: Part) -> bool:
	var i := _mine.find(p.get_instance_id())
	if i < 0:
		return false
	_mine.remove_at(i)
	return true


func tick(delta: float) -> void:
	if cap <= 0:
		return
	_since += delta
	if _since >= every:
		_since = 0.0
		put()
