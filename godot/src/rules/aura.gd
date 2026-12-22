class_name Aura
extends RefCounted
## HR now measures aura. Good things in a row multiply; one bad thing ends the streak. No nodes. Design: design/gdd/aura.md

var total := 0
var combo := 0
var left := 0.0                    ## seconds until the combo runs out
var _t: Dictionary


func _init(data: GameData) -> void:
	_t = data.tuning.aura


## Score something that happened. Returns the change, 0 when nobody cares.
func add(what: String) -> int:
	var points := int(_t.points.get(what, 0))
	if points > 0:
		combo = mini(combo + 1, int(_t.max_combo))
		left = _t.window
		points *= combo
	elif points < 0:
		combo = 0
		left = 0.0
	total += points
	return points


func tick(delta: float) -> void:
	left = maxf(0.0, left - delta)
	if left == 0.0:
		combo = 0


## 0 is the worst rank.
func rank() -> int:
	var r := 0
	for limit: float in _t.ranks:
		r += int(total >= limit)
	return r
