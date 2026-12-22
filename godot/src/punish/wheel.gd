class_name ConsequenceWheel
extends Node3D
## The Wheel of Consequences: rolls in on its own castors, spins with a loud tick, nearly lands on something kind,
## then creeps one slot further. Everything is driven by tick(), so a test can run it in a blink.
## Design: design/gdd/punishments.md

signal landed(id: String)          ## the pointer stopped on this slot
signal gone                        ## it rolled out again

enum S { IDLE, IN, SPIN, PAUSE, CREEP, HOLD, OUT }

const MODEL := "res://assets/models/punish/wheel.glb"
const SPOTS := [Vector2(-1.2, 1.2), Vector2(-4.6, 1.4), Vector2(0.0, 3.2), Vector2(-3.0, 3.2), Vector2(0.6, 1.6), Vector2(-5.0, 3.0), Vector2(-2.0, -2.6)]

var state := S.IDLE
var slots: Array = []              ## slot dictionaries in wheel order: {id, weight}
var target := ""                   ## the id it will end on

var _main: Main
var _t: Dictionary
var _root: Node3D
var _disc: Node3D
var _pointer: Node3D
var _castors: Array[Node3D] = []
var _bulbs: Array[MeshInstance3D] = []
var _age := 0.0
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _theta := 0.0
var _theta_from := 0.0
var _theta_near := 0.0
var _theta_end := 0.0
var _last_slot := -1
var _flick := 0.0
var _tick_gap := 0.0


func setup(main: Main) -> void:
	_main = main
	_t = main.data.tuning.punish.wheel
	slots = _t.slots
	visible = false


func busy() -> bool:
	return state != S.IDLE


func slot_angle() -> float:
	return TAU / slots.size()


## Where on the wheel (counter-clockwise from its right) the middle of slot `i` sits.
func slot_middle(i: int) -> float:
	return (i + 0.5) * slot_angle()


## The slot under the pointer for a wheel turned by `theta`.
func slot_at(theta: float) -> int:
	return int(floorf(fposmod(PI / 2.0 - theta, TAU) / slot_angle())) % slots.size()


func index_of(id: String) -> int:
	for i in slots.size():
		if slots[i].id == id:
			return i
	return 0


## The floor spot nearest to straight ahead of the player, three metres away, with nothing in it.
func spot_for(at: Vector3, forward: Vector3) -> Vector3:
	var best: Vector2 = SPOTS[0]
	var best_score := -INF
	var flat := Vector2(forward.x, forward.z).normalized()
	for s: Vector2 in SPOTS:
		var d := s - Vector2(at.x, at.z)
		var score := flat.dot(d.normalized()) - 0.25 * absf(d.length() - 3.0) if d.length() > 1.5 else -9.0
		if score > best_score:
			best_score = score
			best = s
	return Vector3(best.x, 0.0, best.y)


## Roll in at `spot`, spin, land on `id` after nearly landing on its neighbour, hold, roll out. `watcher` is who it faces.
func run(id: String, spot: Vector3, watcher: Vector3) -> void:
	if busy():
		return
	_build()
	visible = true
	_to = spot
	_from = spot + Vector3(-1.0 if spot.x < 0.0 else 1.0, 0.0, 0.0) * 7.5
	_from.x = clampf(_from.x, -5.9, 5.9)
	rotation.y = atan2(watcher.x - spot.x, watcher.z - spot.z)
	position = _from
	_aim(id)
	_age = 0.0
	state = S.IN
	_main.events.tell(&"wheel_roll", _from)


## Point the spin at `id`: a few turns, a stop on the next slot along, then one more.
func _aim(id: String) -> void:
	target = id
	_theta_from = _theta
	var base := PI / 2.0 - slot_middle(index_of(id))
	_theta_end = _theta + TAU * float(_t.turns) + fposmod(base - _theta, TAU)
	_theta_near = _theta_end - slot_angle()
	_last_slot = slot_at(_theta)


## Spin again while it is still standing there: the first answer was not acceptable.
func respin(id: String) -> void:
	if state in [S.HOLD, S.CREEP, S.PAUSE]:
		_aim(id)
		_go(S.SPIN)
		_main.events.tell(&"wheel_spin_start", global_position)


func _build() -> void:
	if _root != null:
		return
	_root = Models.load_scene(MODEL)
	add_child(_root)
	_disc = Models.piece(_root, "disc")
	_pointer = Models.piece(_root, "pointer")
	for c in _root.find_children("castor*", "Node3D", true, false):
		_castors.append(c as Node3D)
	for b in _root.find_children("bulb*", "MeshInstance3D", true, false):
		_bulbs.append(b as MeshInstance3D)
	if _disc == null:
		_disc = Node3D.new()
		_disc.position.y = 1.55
		_root.add_child(_disc)
	for i in slots.size():
		var l := Label3D.new()
		l.text = tr("PU_SLOT_" + String(slots[i].id))
		l.font = Ui.BOLD
		l.font_size = 40
		l.pixel_size = 0.0036
		l.modulate = Color.WHITE
		l.outline_modulate = Color("1a1022")
		l.outline_size = 14
		l.width = 330
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var phi := slot_middle(i)
		l.position = Vector3(cos(phi), sin(phi), 0.0) * 0.56 + Vector3(0, 0, 0.09)
		l.rotation.z = phi
		l.no_depth_test = false
		_disc.add_child(l)


func tick(delta: float) -> void:
	if state == S.IDLE:
		return
	_age += delta
	_tick_gap -= delta
	_flick = maxf(0.0, _flick - delta * 6.0)
	match state:
		S.IN:
			var k := clampf(_age / float(_t.roll_in), 0.0, 1.0)
			position = _from.lerp(_to, 1.0 - pow(1.0 - k, 3.0))
			position.y = absf(sin(_age * 9.0)) * 0.06 * (1.0 - k)
			scale = Vector3.ONE * smoothstep(0.0, 0.25, k)
			_roll_castors(delta * (1.0 - k) * 14.0)
			if k >= 1.0:
				_go(S.SPIN)
				_main.events.tell(&"wheel_spin_start", global_position)
		S.SPIN:
			var k := clampf(_age / float(_t.spin), 0.0, 1.0)
			_set_theta(lerpf(_theta_from, _theta_near, 1.0 - pow(1.0 - k, 3.4)))
			if k >= 1.0:
				_go(S.PAUSE)
		S.PAUSE:               # it has stopped on something harmless. look at it. enjoy it.
			if _age >= float(_t.pause):
				_go(S.CREEP)
		S.CREEP:
			var k := clampf(_age / float(_t.creep), 0.0, 1.0)
			_set_theta(lerpf(_theta_near, _theta_end, k * k * (3.0 - 2.0 * k)))
			if k >= 1.0:
				_go(S.HOLD)
				_main.events.tell(&"wheel_land", global_position)
				landed.emit(target)
		S.HOLD:
			if _age >= float(_t.hold):
				_go(S.OUT)
				_from = position
				_to = position + Vector3(-1.0 if position.x < 0.0 else 1.0, 0.0, 0.0) * 8.0
				_to.x = clampf(_to.x, -5.9, 5.9)
		S.OUT:
			var k := clampf(_age / float(_t.roll_out), 0.0, 1.0)
			position = _from.lerp(_to, k * k)
			position.y = absf(sin(_age * 11.0)) * 0.05 * k
			scale = Vector3.ONE * (1.0 - smoothstep(0.75, 1.0, k))
			_roll_castors(delta * k * 16.0)
			if k >= 1.0:
				finish()
	_pointer_flick()
	for i in _bulbs.size():     # slow chase: nothing blinks faster than about once a second
		_bulbs[i].visible = (int(_age * 1.6) + i) % 3 != 0 or state == S.HOLD


## Stop everything now and put it away. Safe at any time.
func finish() -> void:
	var was := state != S.IDLE
	state = S.IDLE
	visible = false
	scale = Vector3.ONE
	if was:
		gone.emit()


func _go(to: S) -> void:
	state = to
	_age = 0.0


func _set_theta(v: float) -> void:
	_theta = v
	if _disc != null:
		_disc.rotation.z = v
	var now := slot_at(v)
	if now != _last_slot:
		_last_slot = now
		_flick = 1.0
		if _tick_gap <= 0.0:
			_tick_gap = 0.035
			_main.events.tell(&"wheel_tick", global_position)


func _pointer_flick() -> void:
	if _pointer != null:
		_pointer.rotation.z = -0.5 * _flick if not _main.data.tuning.fx.reduced_motion else 0.0


func _roll_castors(by: float) -> void:
	for c in _castors:
		c.rotation.x += by


func _physics_process(delta: float) -> void:
	if state != S.IDLE:
		tick(delta)
