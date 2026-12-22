class_name Chaos
extends Node
## HR's initiatives: ads, cookie banners, gravity cuts. Each one is announced, then inflicted, then undone.
## Design: design/gdd/chaos.md

signal popup(event: Dictionary)
signal announced(id: String)

## Set by the Punish feature: who carries out the initiatives that change the room or the player, and how to tell if a window is open.
var nuisance: Nuisance
var shift: Shift
var popup_open: Callable

var _t: Dictionary
var _events: Events
var _room: Room
var _conveyor: Conveyor
var _factory: PartFactory
var _rng: RandomNumberGenerator
var _plan: Array[Dictionary] = []  ## {at: 0 to 1, event}
var _coming: Array[Dictionary] = []    ## announced, not started: {event, left}
var _active := {}                  ## id -> seconds left
var _anger: Array[float] = []      ## when the player threw or lost something
var _clock := 0.0
var _rested := -999.0
var _last_start := -999.0          ## when the last scheduled one began
var _ask_after := 0.0              ## the conductor was asked; do not ask again before this
var _ducks := 0.0
var _gravity := 9.8


func setup(factory: PartFactory, ev: Events, room: Room, conveyor: Conveyor, rng: RandomNumberGenerator) -> void:
	_t = factory.data.tuning.chaos
	_factory = factory
	_events = ev
	_room = room
	_conveyor = conveyor
	_rng = rng
	_gravity = ProjectSettings.get_setting("physics/3d/default_gravity")
	ev.happened.connect(_on_event)


## Spread a few different events over the shift, at least `min_gap` seconds apart. The worse ones unlock later in the week.
## `length` is the shift in seconds.
static func schedule(t: Dictionary, day: int, rng: RandomNumberGenerator, length := 300.0) -> Array[Dictionary]:
	var pool: Array = t.events.filter(func(e: Dictionary) -> bool: return int(e.day) <= day)
	var span := (float(t.last) - float(t.first)) * length
	var gap := float(t.get("min_gap", 20.0))
	var n := mini(mini(mini(int(t.base_count) + day, int(t.max_count)), pool.size()), 1 + int(span / gap))
	var ids: Array = pool.map(func(e: Dictionary) -> String: return String(e.id))
	var slack := span - gap * (n - 1)
	var out: Array[Dictionary] = []
	for i in n:
		var which := Conductor.prefer(ids, rng)
		ids.pop_at(which)
		var pick: Dictionary = pool.pop_at(which)
		var secs := float(t.first) * length + slack * (i + rng.randf()) / n + gap * i
		out.append({"at": secs / length, "event": pick})
	return out


func start(day: int) -> void:
	stop()
	_last_start = -999.0
	_plan = schedule(_t, day, _rng, shift.time_left() if shift != null else 300.0)


## Everything back to normal.
func stop() -> void:
	_plan.clear()
	_coming.clear()
	_anger.clear()
	for id: String in _active.keys():
		_end(id)
	_active.clear()
	if nuisance != null:
		nuisance.clear()


## Cut a running initiative short; it is undone on the next tick.
func end_now(id: String) -> void:
	if _active.has(id):
		_active[id] = 0.0


func is_on(id: String) -> bool:
	return _active.has(id)


func progress(p: float) -> void:
	while not _plan.is_empty() and p >= float(_plan[0].at):
		var e: Dictionary = _plan[0].event
		if _clock - _last_start < float(_t.get("min_gap", 20.0)) or (e.has("presses") and _window_busy()):
			return                 # breathing room, and never two windows at once
		if _clock < _ask_after:
			return
		if not Conductor.ask(&"window" if e.has("presses") else &"chaos", String(e.id)):
			_ask_after = _clock + 1.0
			return                 # the conductor says not now
		_plan.pop_front()
		_last_start = _clock
		trigger(e)


func _window_busy() -> bool:
	return (popup_open.is_valid() and popup_open.call()) or _coming.any(func(c: Dictionary) -> bool: return c.event.has("presses"))


func trigger(event: Dictionary) -> void:
	announced.emit(event.id)
	_coming.append({"event": event, "left": _t.warning})


func by_id(id: String) -> Dictionary:
	return _t.events.filter(func(e: Dictionary) -> bool: return e.id == id)[0]


func _physics_process(delta: float) -> void:
	_clock += delta
	for i in range(_coming.size() - 1, -1, -1):
		var c: Dictionary = _coming[i]
		c.left = float(c.left) - delta
		if float(c.left) <= 0.0:
			_coming.remove_at(i)
			_begin(c.event)
	if not _active.is_empty():
		for id: String in _active.keys():
			_active[id] = float(_active[id]) - delta
			if float(_active[id]) <= 0.0:
				_active.erase(id)
				_end(id)
	if is_on("ducks"):
		_ducks -= delta
		if _ducks <= 0.0 and _conveyor.loose_parts() < 60:
			_ducks = 0.28
			_factory.make("duck", Vector3(_rng.randf_range(-4.5, 4.5), 3.1, _rng.randf_range(-0.2, 3.6)))


func _begin(e: Dictionary) -> void:
	if e.has("presses"):
		popup.emit(e)
		return
	_active[e.id] = float(e.seconds)
	match e.id:
		"disco":
			_room.mood(&"disco")
		"blackout":
			_room.mood(&"blackout")
			_events.tell(&"blackout")
		"lunch":
			_room.shut(true)
			_events.tell(&"lunch", Room.CHUTE)
		"gravity":
			_pull(_gravity * 0.12)
			_events.tell(&"gravity")
			for p: Part in get_tree().get_nodes_in_group(&"parts"):
				if not p.covered:
					p.linear_velocity += Vector3(0, 0.8, 0)
		"turbo":
			_conveyor.turbo = true
			_events.tell(&"turbo", Room.BELT)
		_:
			if nuisance != null:
				nuisance.begin(e.id, e)


func _end(id: String) -> void:
	match id:
		"disco", "blackout":
			if not is_on("disco") and not is_on("blackout"):
				_room.mood(&"normal")
		"lunch":
			_room.shut(false)
			_events.tell(&"lunch_over", Room.CHUTE)
		"gravity":
			_pull(_gravity)
		"turbo":
			_conveyor.turbo = false
		_:
			if nuisance != null:
				nuisance.end(id)


func _pull(g: float) -> void:
	PhysicsServer3D.area_set_param(_room.get_world_3d().space, PhysicsServer3D.AREA_PARAM_GRAVITY, g)


func _exit_tree() -> void:
	_pull(_gravity)


## Getting angry is noticed. HR has a programme for that.
func _on_event(what: StringName, _where: Vector3, _info: Dictionary) -> void:
	if not what in [&"threw", &"rejected", &"refused", &"pressed"]:
		return
	_anger.append(_clock)
	_anger = _anger.filter(func(at: float) -> bool: return _clock - at < float(_t.rage_window))
	if _anger.size() >= int(_t.rage_count) and _clock - _rested > float(_t.rage_rest) and _conveyor.running and not _conveyor.mine:
		_rested = _clock
		_anger.clear()
		trigger(_t.wellness)
