class_name WindUp
extends Node
## Toys come alive: trains drive, jacks pop, bears dance, rockets fly, geese come for you. Same build, same result. Design: design/gdd/wind-up.md

var data: GameData
var events: Events
var quarry: Node3D                 ## who the goose wants
## Set by the Gifts feature: what the newer toys need to reach the rest of the game.
var factory: PartFactory
var magic: ElfMagic
var rival: Kevin                   ## the nutcracker bites him too
var rng := RandomNumberGenerator.new()
var _t: Dictionary
var _g: Dictionary                 ## data.tuning.gifts.toys
var _hop := 0.0
var _active: Array[Part] = []


func _track(p: Part) -> void:
	if not _active.has(p):
		_active.append(p)


func setup(d: GameData, ev: Events) -> void:
	data = d
	events = ev
	_t = d.tuning.wind
	_g = d.tuning.get("gifts", {}).get("toys", {})


## Start cranking. The toy comes alive when the crank is done; cranking twice at once does nothing.
func wind(p: Part) -> void:
	if p.toy == "" or p.is_present() or p.crank_left > 0.0:
		return
	p.crank_left = _t.crank_time
	_track(p)
	events.tell(&"wound", p.global_position, {"part": p})


func _start(p: Part) -> void:
	p.screamed = false
	p.beat = 0.0
	match String(data.toys[p.toy].behaviour):
		"drive":
			if p.wheels.is_empty():
				_fizzle(p, "MSG_NO_WHEELS")
				return
			p.wind_left = _t.time
		"pop":
			if p.head == null or not p.kinds.has("spring"):
				_fizzle(p, "MSG_NO_HEAD")
				return
			p.fuse = _t.fuse if p.kinds.has("lid") else 0.0
		"fly":
			if p.head == null:
				_fizzle(p, "MSG_NO_NOSE")
				return
			p.fuse = _t.fuse
		"dance":
			p.wind_left = _t.dance_time
		"chase":
			p.wind_left = _t.chase_time
		"clap":
			if not p.kinds.has("monkey_arm"):
				_fizzle(p, "MSG_NO_ARMS")
				return
			p.wind_left = _g.clap.time
			p.beat = _g.clap.beat
			p.plan = {"claps": 0}
		"hover":
			if not p.kinds.has("battery"):
				_fizzle(p, "MSG_NO_BATTERY")
				return
			p.wind_left = _g.hover.time
			p.plan = {}
		"march":
			p.wind_left = _g.march.time
			p.plan = {}
		"vacuum":
			p.wind_left = _g.vacuum.time
			p.plan = {"eaten": [] as Array[String]}
			p.axis_lock_angular_x = true       # a flat disc stays flat
			p.axis_lock_angular_z = true
	_track(p)
	events.tell(&"alive", p.global_position, {"part": p})


func _fizzle(p: Part, why: String) -> void:
	events.tell(&"fizzled", p.global_position, {"part": p})
	events.say(why)


func _physics_process(delta: float) -> void:
	if _active.is_empty():
		return
	_hop += delta
	var hop_now := _hop >= float(_t.hop_every)
	if hop_now:
		_hop = 0.0
	var i := _active.size() - 1
	while i >= 0:
		var p := _active[i]
		if not is_instance_valid(p) or p.is_queued_for_deletion():
			_active.remove_at(i)
			i -= 1
			continue
		if p.crank_left <= 0.0 and not p.is_running():
			_active.remove_at(i)
			i -= 1
			continue
		i -= 1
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
			_tick_fuse(p, delta)
		else:
			p.wind_left = maxf(0.0, p.wind_left - delta)
			match String(data.toys[p.toy].behaviour):
				"drive": _drive(p)
				"fly": _fly(p, delta)
				"dance": _dance(p, delta)
				"chase": _chase(p, delta)
				"clap": _clap(p, delta)
				"hover": _hover(p, delta)
				"march": _march(p, delta)
				"vacuum": _vacuum(p, delta)
			if p.wind_left <= 0.0:
				_finish(p)
				events.tell(&"asleep", p.global_position, {"part": p})


func _drive(p: Part) -> void:
	var strength: float = _t.torque * p.wind_left / float(_t.time)
	for w in p.wheels:
		var axis := w.joint.global_basis.z.normalized()
		# spin whichever way pushes the ground backwards, so the toy goes forwards
		var s := -1.0 if axis.cross(-p.global_basis.y).dot(-p.global_basis.x) < 0.0 else 1.0
		if w.angular_velocity.dot(axis) * s < _t.top_spin:
			w.apply_torque(axis * s * strength)


## Straight up the way its nose points. Every missing fin adds a tumble.
func _fly(p: Part, delta: float) -> void:
	p.apply_central_force(p.head.global_basis.y.normalized() * float(_t.burn_push) * p.mass)
	p.angular_velocity += p.global_basis.x * float(_missing(p)) * 9.0 * delta
	p.beat -= delta
	if p.beat <= 0.0:
		p.beat = 0.07
		events.tell(&"smoke", p.global_position - p.global_basis.y * 0.4)


## Bounces on the beat, drifting the way its head leans. Every missing paw makes it spin faster.
func _dance(p: Part, delta: float) -> void:
	p.beat -= delta
	if p.beat > 0.0:
		return
	p.beat = _t.dance_beat
	var lean := p.head.global_basis.y.normalized() if p.head != null else -p.global_basis.z
	p.apply_central_impulse((Vector3.UP * float(_t.dance_up) + Vector3(lean.x, 0, lean.z) * float(_t.dance_lean)) * p.mass)
	p.angular_velocity = Vector3(0, 3.0 * (1 + _missing(p)), 0)
	events.tell(&"danced", p.global_position, {"part": p})


## Hops at its quarry and bites. A missing wing pulls it off course; with no neck it can't see and runs in circles.
func _chase(p: Part, delta: float) -> void:
	p.beat -= delta
	if p.beat > 0.0 or quarry == null:
		return
	p.beat = _t.chase_beat
	var to := quarry.global_position - p.global_position
	var flat := Vector3(to.x, 0, to.z)
	if p.head != null and flat.length() < float(_t.bite_reach):
		p.beat = 1.2
		p.apply_central_impulse(-flat.normalized() * p.mass * 2.0)
		events.tell(&"bitten", p.global_position, {"part": p})
		return
	var ahead := p.global_basis.x
	var dir := flat.normalized().rotated(Vector3.UP, 0.6 * (2 - int(p.kinds.get("wing", 0)))) if p.head != null else ahead.rotated(Vector3.UP, 0.7)
	p.apply_central_impulse((Vector3.UP * float(_t.chase_up) + Vector3(dir.x, 0, dir.z).normalized() * float(_t.chase_push)) * p.mass)
	p.angular_velocity = Vector3(0, Vector3(ahead.x, 0, ahead.z).signed_angle_to(dir, Vector3.UP) / float(_t.chase_beat) * 0.6, 0)
	events.tell(&"honked", p.global_position, {"part": p})


func _missing(p: Part) -> int:
	var n := 0
	for gap: int in p.facts().missing.values():
		n += gap
	return n


func _tick_fuse(p: Part, delta: float) -> void:
	var before := ceili(p.fuse * 2.0)
	p.fuse -= delta
	if p.fuse >= 0.0:
		if ceili(p.fuse * 2.0) < before:
			events.tell(&"tick", p.global_position, {"part": p, "step": 6 - before})
		return
	p.fuse = -1.0
	if data.toys[p.toy].behaviour == "fly":
		p.wind_left = _t.burn_time
		events.tell(&"launched", p.global_position, {"part": p})
		return
	var power: float = _t.pop_speed * (_t.glued_pop if p.head_glued else 1.0)
	p.apply_central_impulse(p.head.global_basis.y.normalized() * power * p.mass)
	events.tell(&"popped", p.global_position, {"part": p})
	events.tell(&"asleep", p.global_position, {"part": p})


# ---------------------------------------------------------------- the newer toys: design/gdd/wind-up.md

func _held(p: Part) -> bool:
	return magic != null and magic.held == p


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


## Something that ran its course: the vacuum burps, the drone lets go of its battery wherever it is.
func _finish(p: Part) -> void:
	match String(data.toys[p.toy].behaviour):
		"vacuum":
			_burp(p)
		"hover":
			if not p.plan.get("dropped", false):
				_drop_battery(p)


## Wake a finished toy without anyone winding it. A broken one fizzles, which is its own joke.
func wake(q: Part) -> void:
	if q.toy != "" and not q.is_present() and not q.is_running() and q.crank_left <= 0.0:
		wind(q)


# cymbal monkey: everything near it is pushed away, including you, and the other toys wake up

func _clap(p: Part, delta: float) -> void:
	var c: Dictionary = _g.clap
	p.beat -= delta
	if p.beat > float(c.warn):
		return
	if p.beat > 0.0:
		if not p.plan.get("raised", false):
			p.plan.raised = true
			_cymbals(p, 0.14, 0.3)         # the tell: hands go apart
			events.tell(&"clap_warn", p.global_position, {"part": p})
		return
	p.beat = c.beat
	p.plan.raised = false
	p.plan.claps += 1
	_cymbals(p, 0.0, 0.05)
	var power := lerpf(float(c.bare), 1.0, clampf(float(p.kinds.get("cymbal", 0)) / 2.0, 0.0, 1.0)) * (float(c.glued_boost) if p.head_glued else 1.0)
	var tilt := Basis(Vector3.UP, deg_to_rad(p.worst_tilt) * float(c.tilt_bias))
	for q: Part in get_tree().get_nodes_in_group(&"parts"):
		if q == p or q.hinged_to != null or q.covered or _held(q):
			continue
		var to := q.global_position - p.global_position
		if to.length() > float(c.radius):
			continue
		var dir := tilt * _flat(to).normalized()
		var v := (dir + Vector3.UP * float(c.up)).normalized() * float(c.push) * power * (0.35 + 0.65 * (1.0 - to.length() / float(c.radius)))
		q.apply_central_impulse(v * q.mass)
		if p.plan.claps % int(c.wake_every) == 1 and q.toy != "" and q.facts().missing.is_empty():
			wake(q)
	p.apply_central_impulse(Vector3.UP * 1.2 * p.mass)
	var hit := false
	var who := quarry as Elf
	if who != null:
		var gap := _flat(who.global_position - p.global_position)
		if gap.length() < float(c.radius):
			who.shove(tilt * gap.normalized() * float(c.elf_push) * power)
			hit = true
	events.tell(&"clapped", p.global_position, {"part": p, "elf": hit})
	if hit:
		events.tell(&"clap_hit", p.global_position, {"part": p})


## Move both cymbals apart by `off` (0 is shut) over `secs`.
func _cymbals(p: Part, off: float, secs: float) -> void:
	for v in p.visuals:
		if is_instance_valid(v) and v.get_meta(&"part", "") == "cymbal":
			if not v.has_meta(&"rest"):
				v.set_meta(&"rest", v.position)
			var rest: Vector3 = v.get_meta(&"rest")
			var out := p.global_basis.x * signf(rest.x) * off
			if v.has_meta(&"swing") and v.get_meta(&"swing").is_valid():
				v.get_meta(&"swing").kill()
			var tw := v.create_tween()
			tw.tween_property(v, "position", rest + p.global_basis.inverse() * out, secs)
			v.set_meta(&"swing", tw)


# drone: wanders at ceiling height, then makes for the worst place it can find and lets go of its battery

func _hover(p: Part, delta: float) -> void:
	var h: Dictionary = _g.hover
	if _held(p):
		return
	var want := Vector3.ZERO
	var alt: float = h.alt - (0.4 if p.head_glued else 0.0)
	if p.wind_left <= float(h.dash):
		if not p.plan.has("spot"):
			_pick_spot(p)
		var spot: Vector3 = p.plan.spot
		var to := _flat(spot - p.global_position)
		alt = spot.y
		want = to.normalized() * float(h.dash_speed) if to.length() > 0.3 else Vector3.ZERO
		if to.length() <= 0.45 and not p.plan.get("dropped", false):
			_drop_battery(p)
	else:
		p.beat -= delta
		if p.beat <= 0.0:
			p.beat = h.turn_every
			p.plan.dir = Vector3.FORWARD.rotated(Vector3.UP, rng.randf() * TAU)
		want = (p.plan.get("dir", Vector3.ZERO) as Vector3) * float(h.speed) + Vector3(1, 0, 0).rotated(Vector3.UP, p.global_rotation.y) * p.worst_tilt * 0.02
	want.y = clampf((alt - p.global_position.y) * 2.0, -1.2, 1.2)
	p.apply_central_force(((want - p.linear_velocity) * float(h.force) - p.get_gravity()) * p.mass)
	var gaps := maxi(0, 3 - int(p.kinds.get("ufo_leg", 0)))
	var wobble := Vector3(sin(p.wind_left * 7.0), 0, cos(p.wind_left * 5.0)) * float(h.wobble) * gaps
	p.angular_velocity = p.global_basis.y.cross(Vector3.UP) * 6.0 + Vector3(0, float(h.spin), 0) + wobble


## Chute, Grinder, or your head, and it says so out loud.
func _pick_spot(p: Part) -> void:
	var h: Dictionary = _g.hover
	var roll := rng.randf() * (float(h.grinder) + float(h.elf) + float(h.chute))
	var place := "grinder"
	if roll > float(h.grinder):
		place = "elf" if roll < float(h.grinder) + float(h.elf) else "chute"
	match place:
		"grinder":
			p.plan.spot = Room.BELT + Vector3(Conveyor.LENGTH / 2.0 + 0.3, 2.0, 0)
		"chute":
			p.plan.spot = Vector3(Room.CHUTE.x + 0.1, 1.4, Room.CHUTE.z)
		_:
			var at: Vector3 = quarry.global_position if quarry != null else p.global_position
			p.plan.spot = at + Vector3(0, 2.1, 0)
	p.plan.place = place
	events.tell(&"drone_low", p.global_position, {"part": p, "place": place})
	events.say("MSG_DRONE_" + place.to_upper(), 2.4)


func _drop_battery(p: Part) -> void:
	p.plan.dropped = true
	p.wind_left = minf(p.wind_left, float(_g.hover.release))
	if factory == null:
		return
	var b := p.eject("battery", factory)
	if b == null:
		return
	b.linear_velocity = p.linear_velocity + Vector3.DOWN
	var who := quarry as Elf
	events.tell(&"battery_drop", b.global_position, {"part": p, "battery": b, "place": p.plan.get("place", "")})
	if who != null and _flat(who.global_position - b.global_position).length() < 0.6:
		who.shove(Vector3.DOWN * 0.5)
		events.tell(&"drone_drop", b.global_position, {"part": p})


# nutcracker: marches at whoever is closest, you or Kevin, and bites

func _march(p: Part, delta: float) -> void:
	var m: Dictionary = _g.march
	if _held(p):
		return
	p.beat -= delta
	if p.beat > 0.0:
		return
	p.beat = m.beat
	var prey := _prey(p, float(m.sight)) if p.head != null else null
	var ahead := _flat(p.global_basis.z).normalized()
	var dir := ahead.rotated(Vector3.UP, 0.7) if p.head == null else ahead
	var gap := INF
	if prey != null:
		var to := _flat(prey.global_position - p.global_position)
		gap = to.length()
		dir = to.normalized().rotated(Vector3.UP, deg_to_rad(p.worst_tilt) * 0.5 + 0.5 * (2 - int(p.kinds.get("nut_arm", 0))) * 0.3)
		if gap < float(m.reach):
			_bite(p, prey, dir)
			return
	p.apply_central_impulse((Vector3.UP * float(m.up) + dir * float(m.push)) * p.mass)
	p.angular_velocity = Vector3(0, ahead.signed_angle_to(dir, Vector3.UP) / float(m.beat) * float(m.turn), 0)
	events.tell(&"marched", p.global_position, {"part": p})


func _prey(p: Part, sight: float) -> Node3D:
	var best: Node3D = null
	var best_d := sight
	for n: Node3D in [quarry, rival]:
		if n == null or (n == rival and rival.mood == Kevin.Mood.BONKED):
			continue
		var d := _flat(n.global_position - p.global_position).length()
		if d < best_d:
			best = n
			best_d = d
	return best


func _bite(p: Part, prey: Node3D, dir: Vector3) -> void:
	var m: Dictionary = _g.march
	p.beat = m.rest
	p.angular_velocity = Vector3.ZERO
	var power := float(m.hungry) if not p.kinds.has("walnut") else 1.0
	for v in p.visuals:
		if is_instance_valid(v) and v.has_node(^"jaw"):
			var jaw: Node3D = v.get_node(^"jaw")
			jaw.rotation.x = 0.0
			var tw := jaw.create_tween()
			tw.tween_property(jaw, "rotation:x", -0.8, 0.08)
			tw.tween_property(jaw, "rotation:x", 0.0, 0.25)
	if prey == quarry:
		(quarry as Elf).shove(dir * float(m.shove) * power)
		if magic != null:
			magic.let_go()
		p.apply_central_impulse(-dir * p.mass * 1.5)
		events.tell(&"nut_bite", p.global_position, {"part": p, "victim": &"elf"})
	else:
		p.apply_central_impulse((dir * float(m.lunge) + Vector3.UP * 1.2) * p.mass)    # Kevin feels a thrown toy
		events.tell(&"nut_bite", p.global_position, {"part": p, "victim": &"kevin"})


# robot vacuum: drives about eating loose parts, burps them out in a heap when it stops

func _vacuum(p: Part, delta: float) -> void:
	var v: Dictionary = _g.vacuum
	if _held(p):
		return
	var eaten: Array = p.plan.eaten
	var bin := p.kinds.has("vac_bin")
	var ahead := _flat(p.global_basis.z).normalized()
	var flat_v := _flat(p.linear_velocity)
	p.beat -= delta
	p.plan.stall = float(p.plan.get("stall", 0.0)) + delta if flat_v.length() < 0.15 else 0.0
	if p.beat <= 0.0 or p.plan.stall > 0.5:
		var turn := 3.0 if not p.kinds.has("vac_lidar") else 1.0       # no lidar, no idea where the wall is
		p.beat = float(v.turn_every) * turn
		var dirt := _dirt(p, float(v.seek)) if bin else null
		if p.plan.stall > 0.5:
			p.plan.dir = ahead.rotated(Vector3.UP, rng.randf_range(1.6, 2.6) * (1.0 if rng.randf() < 0.5 else -1.0))
		elif dirt != null:
			p.plan.dir = _flat(dirt.global_position - p.global_position).normalized()
		else:
			p.plan.dir = Vector3.FORWARD.rotated(Vector3.UP, rng.randf() * TAU)
		p.plan.stall = 0.0
	var want: Vector3 = p.plan.get("dir", ahead)
	var circle := float(v.circle) * float(maxi(0, 2 - int(p.kinds.get("vac_brush", 0))))
	p.angular_velocity = Vector3(0, clampf(ahead.signed_angle_to(want, Vector3.UP) * 4.0, -3.0, 3.0) + circle, 0)
	p.apply_central_force((ahead * float(v.speed) - flat_v) * float(v.force) * p.mass)
	for q: Part in get_tree().get_nodes_in_group(&"parts"):
		if q == p or q.hinged_to != null or q.covered or not q.is_loose_part() or _held(q):
			continue
		var to := q.global_position - p.global_position
		if _flat(to).length() > float(v.swallow) or absf(to.y) > 0.4:
			continue
		if bin and eaten.size() < int(v.cap):
			eaten.append(q.id)
			events.tell(&"swallowed", q.global_position, {"part": p, "what": q.id})
			q.discard()
		elif not bin and q.global_position.y < p.global_position.y + 0.3:
			q.apply_central_impulse((_flat(to).normalized() * 3.0 + Vector3.UP * 2.0) * q.mass)     # no bin: it just spits


func _dirt(p: Part, reach: float) -> Part:
	var best: Part = null
	var best_d := reach
	for q: Part in get_tree().get_nodes_in_group(&"parts"):
		if q == p or q.hinged_to != null or q.covered or not q.is_loose_part() or _held(q) or absf(q.global_position.y - p.global_position.y) > 0.5:
			continue
		var d := _flat(q.global_position - p.global_position).length()
		if d < best_d:
			best = q
			best_d = d
	return best


func _burp(p: Part) -> void:
	p.axis_lock_angular_x = false
	p.axis_lock_angular_z = false
	var eaten: Array = p.plan.get("eaten", [])
	if factory != null:
		var spread: float = _g.vacuum.spread
		for i in eaten.size():
			var q := factory.make(eaten[i], p.global_position + Vector3(rng.randf_range(-spread, spread), 0.35 + 0.18 * i, rng.randf_range(-spread, spread)))
			q.rotation = Vector3(rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU)
			q.linear_velocity = Vector3(rng.randf_range(-1.0, 1.0), float(_g.vacuum.burp_up), rng.randf_range(-1.0, 1.0))
	if not eaten.is_empty():
		events.tell(&"burped", p.global_position, {"part": p, "count": eaten.size()})
	eaten.clear()
