class_name Orders
extends RefCounted
## Special customers: now and then an order slip asks for one exact odd present ("A train with no wheels. She will understand.").
## It is judged from the same facts Inspection uses; filling it pays a big reward and brings a thank-you letter at the review.
## Data: tuning.modes.orders, text OR_<ID>_FROM / _ASK / _THANKS. Design: design/gdd/modes.md

var main: Main
var ui: ModesUi
var current := {}                  ## the order on the wall, {} when none
var filled: Array[Dictionary] = [] ## this shift's orders that were filled
var missed := ""                   ## id of an order that was on the wall at the end, unfilled
var _t: Dictionary
var _recent: Array[String] = []
var _plan := {}                    ## the order that will arrive
var _when := 2.0                   ## shift progress it arrives at


func setup(m: Main, u: ModesUi) -> void:
	main = m
	ui = u
	_t = m.data.tuning.modes.orders


func by_id(id: String) -> Dictionary:
	for o: Dictionary in _t.list:
		if o.id == id:
			return o
	return {}


## At the start of a normal shift (not the first morning): maybe a customer writes in.
func start(day: int, week: int) -> void:
	stop()
	filled.clear()
	missed = ""
	if (day < int(_t.from_day) and week == 0) or main.shift.mine or main.rng.randf() > float(_t.chance):
		return
	var pool: Array = _t.list.filter(func(o: Dictionary) -> bool: return o.id not in _recent)
	var allowed: Array = pool.filter(func(o: Dictionary) -> bool:
		var toy := _order_toy(o)
		if toy == "":
			return true
		if main.data.toys.has(toy) and int(main.data.toys[toy].day) > day:
			return false
		if not main.conveyor.pool.is_empty() and not main.conveyor.pool.has(toy):
			return false
		return true)
	if not allowed.is_empty():
		pool = allowed
	elif pool.is_empty():
		pool = _t.list
	_plan = pool[main.rng.randi_range(0, pool.size() - 1)]
	_when = main.rng.randf_range(float(_t.at[0]), float(_t.at[1]))


func stop() -> void:
	if not current.is_empty():
		missed = current.id
	current = {}
	_plan = {}
	ui.order(null)


func tick(_delta: float) -> void:
	if not _plan.is_empty() and main.shift.progress() >= _when and not main.away:
		current = _plan
		_plan = {}
		_recent.append(current.id)
		if _recent.size() > 12:
			_recent.pop_front()
		ui.order(current)
		main.sound.ui("memo")
		main._say(main._line("OR_ARRIVES"))


static func _order_toy(o: Dictionary) -> String:
	for c: Array in o.get("checks", []):
		if c.size() >= 3 and c[0] == "toy" and c[1] == "eq":
			return String(c[2])
	return ""


## The facts of a present plus how many of each part are missing: "missing_wheel", "missing_total".
static func extend(facts: Dictionary) -> Dictionary:
	var f := facts.duplicate()
	var total := 0
	for part: String in facts.get("missing", {}):
		f["missing_" + part] = int(facts.missing[part])
		total += int(facts.missing[part])
	f["missing_total"] = total
	return f


## Does an object with these facts fill the order? Checks are [fact, "eq" | "min" | "max", value]; a fact nobody reported is 0.
static func fills(order: Dictionary, facts: Dictionary) -> bool:
	var f := extend(facts)
	for c: Array in order.checks:
		var v: Variant = f.get(c[0], 0 if c[2] is float or c[2] is int else "")
		match c[1]:
			"eq":
				if str(v) != str(c[2]) and not (v is float and c[2] is float and is_equal_approx(v, c[2])) and not (typeof(v) != TYPE_STRING and float(v) == float(c[2])):
					return false
			"min":
				if float(v) < float(c[2]):
					return false
			"max":
				if float(v) > float(c[2]):
					return false
	return true


## Main's verdict goes through here. An order that is filled counts, whatever Inspection thinks of it.
func judge(facts: Dictionary, result: Dictionary) -> Dictionary:
	if current.is_empty() or not fills(current, facts):
		return result
	var done := current
	current = {}
	filled.append(done)
	if main.modes != null:
		main.modes.save.orders += 1
		if main.playing and not main.modes.solo():
			main.modes.save.save(main.modes._path())
	ui.order(null)
	main.events.tell(&"order_done", main.room.chute_mouth, {"aura": int(main.data.tuning.aura.points.order_done), "order": done.id})
	main._say(main._line("OR_DONE"))
	var out := result.duplicate()
	out.reason = "ORDER"
	if result.verdict == Inspection.REJECTED:
		out.verdict = Inspection.COMPLIANT
		out.score = maxi(int(result.score), 60)
	return out
