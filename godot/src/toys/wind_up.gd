class_name WindUp
extends Node
## Toys come alive: trains drive, jacks pop, sealed presents hop. Same build, same result. Design: design/gdd/wind-up.md

var data: GameData
var events: Events
var _t: Dictionary
var _hop := 0.0


func setup(d: GameData, ev: Events) -> void:
	data = d
	events = ev
	_t = d.tuning.wind


## Start cranking. The toy comes alive when the crank is done; cranking twice at once does nothing.
func wind(p: Part) -> void:
	if p.toy == "" or p.is_present() or p.crank_left > 0.0:
		return
	p.crank_left = _t.crank_time
	events.tell(&"wound", p.global_position, {"part": p})


func _start(p: Part) -> void:
	p.screamed = false
	if data.toys[p.toy].behaviour == "drive":
		if p.wheels.is_empty():
			_fizzle(p, "MSG_NO_WHEELS")
			return
		p.wind_left = _t.time
	else:
		if p.head == null or not p.kinds.has("spring"):
			_fizzle(p, "MSG_NO_HEAD")
			return
		p.fuse = _t.fuse if p.kinds.has("lid") else 0.0
	events.tell(&"alive", p.global_position, {"part": p})


func _fizzle(p: Part, why: String) -> void:
	events.tell(&"fizzled", p.global_position, {"part": p})
	events.say(why)


func _physics_process(delta: float) -> void:
	_hop += delta
	var hop_now := _hop >= float(_t.hop_every)
	if hop_now:
		_hop = 0.0
	for p: Part in get_tree().get_nodes_in_group(&"parts"):
		if p.crank_left > 0.0:
			p.crank_left -= delta
			if p.crank_left <= 0.0:
				_start(p)
		if not p.is_running() or p.covered:
			continue               # covered toys hold their breath
		if p.is_present():
			if hop_now:
				var ahead := Vector3(p.global_basis.x.x, 0, p.global_basis.x.z).normalized()
				p.apply_central_impulse((Vector3.UP * float(_t.hop_up) + ahead * float(_t.hop_forward)) * p.mass)
				events.tell(&"hopped", p.global_position, {"part": p})
		elif p.fuse >= 0.0:
			_tick_jack(p, delta)
		else:
			_drive(p, delta)


func _drive(p: Part, delta: float) -> void:
	p.wind_left = maxf(0.0, p.wind_left - delta)
	var strength: float = _t.torque * p.wind_left / float(_t.time)
	for w in p.wheels:
		var axis := w.joint.global_basis.z.normalized()
		# spin whichever way pushes the ground backwards, so the toy goes forwards
		var s := -1.0 if axis.cross(-p.global_basis.y).dot(-p.global_basis.x) < 0.0 else 1.0
		if w.angular_velocity.dot(axis) * s < _t.top_spin:
			w.apply_torque(axis * s * strength)
	if p.wind_left <= 0.0:
		events.tell(&"asleep", p.global_position, {"part": p})


func _tick_jack(p: Part, delta: float) -> void:
	var before := ceili(p.fuse * 2.0)
	p.fuse -= delta
	if p.fuse >= 0.0:
		if ceili(p.fuse * 2.0) < before:
			events.tell(&"tick", p.global_position, {"part": p, "step": 6 - before})
		return
	p.fuse = -1.0
	var power: float = _t.pop_speed * (_t.glued_pop if p.head_glued else 1.0)
	p.apply_central_impulse(p.head.global_basis.y.normalized() * power * p.mass)
	events.tell(&"popped", p.global_position, {"part": p})
	events.tell(&"asleep", p.global_position, {"part": p})
