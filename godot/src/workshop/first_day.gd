class_name FirstDay
extends Node3D
## Makes sure a new elf ships something. The last Kevin left a train on the stand with one piece missing, an arrow shows
## where to go next, and HR holds its fire until the first present is out. Design: design/gdd/first-day.md

const ARROW := Color("ffd21a")

var teaching := false              ## true until the first accepted present ever
var _main: Main
var _t: Dictionary
var _arrow: Node3D
var _time := 0.0
var _calm_left := 0.0
var _starting := false             ## the calm is over and the circus still has to be let in
var _spat := 0.0


func setup(main: Main) -> void:
	_main = main
	_t = main.data.tuning.first_day
	_arrow = Node3D.new()
	add_child(_arrow)
	var head := CylinderMesh.new()
	head.top_radius = 0.0
	var tip := Toon.blob(_arrow, head, Vector3(0.3, 0.16, 0.3), Vector3(0, 0.08, 0), ARROW, 0.7)
	tip.rotation.x = PI
	Toon.blob(_arrow, CylinderMesh.new(), Vector3(0.12, 0.14, 0.12), Vector3(0, 0.36, 0), ARROW, 0.7)
	_arrow.visible = false


## Called when you punch in. `new_here`: nothing was ever shipped in this career.
func start(new_here: bool) -> void:
	teaching = new_here
	_calm_left = float(_t.calm) if new_here else 0.0
	_starting = true
	_main.assembly.help = float(_t.help) if new_here else 1.0
	if new_here:
		_leave_a_train()


func stop() -> void:
	teaching = false
	_starting = false
	_arrow.visible = false
	_main.assembly.help = 1.0


## First present out, or enough peace for one morning.
func calm() -> bool:
	return _calm_left > 0.0


func shipped() -> void:
	teaching = false
	_calm_left = minf(_calm_left, 4.0)         # one moment to enjoy it
	_main.assembly.help = 1.0


## Throwing a loose part down the chute is a fair guess on your first morning. It comes back, and it costs nothing.
func spit_back(p: Part) -> bool:
	if not teaching or p.root().toy != "":
		return false
	if _spat <= 0.0:
		_spat = 2.0
		_main.events.say("FD_SPIT", 2.4)
		_main._say(_main._line("G_FD_SPIT"))
		_main.sound.play("burp", _main.room.chute_mouth)
	p.global_position = _main.room.chute_mouth + Vector3(-0.5, 0.1, 0)
	p.linear_velocity = Vector3(-4.0, 2.2, 0)
	return true


## A whole train except one big obvious piece, which lies right beside it.
func _leave_a_train() -> void:
	var toy: String = _t.toy
	var missing: String = _t.missing
	var base := _main.factory.make(_main.data.toys[toy].base, Room.STAND + Vector3(0, 0.22, 0))
	await get_tree().physics_frame
	if not is_instance_valid(base):
		return
	for s: Node in base.get_children():
		if s is Marker3D and s.get_meta(&"part") != missing:
			var p := _main.factory.make(s.get_meta(&"part"), (s as Marker3D).global_position)
			p.global_basis = (s as Marker3D).global_basis
			_main.assembly.attach_quietly(base, p, s)
	_main.factory.make(missing, Room.STAND + Vector3(1.25, 0.3, 0.1))


func _process(delta: float) -> void:
	_time += delta
	_spat -= delta
	if _main == null:
		return
	var working := _main.shift.state == Shift.State.WORKING
	if working:
		_calm_left = maxf(0.0, _calm_left - delta)
		if _starting and not calm():
			_starting = false
			_main.let_the_circus_in()
	var show := _main.playing and not _main.shift.mine and not _main.away and _main.shift.state != Shift.State.REVIEW \
			and _main.career.shipped + int(_main.shift.stats.accepted) < int(_t.arrow_until)
	var at := next_target() if show else Vector3.INF
	_arrow.visible = at != Vector3.INF
	if _arrow.visible:
		var bob := 0.0 if bool(_main.data.tuning.fx.reduced_motion) else 0.09 * absf(sin(_time * 4.5))
		_arrow.global_position = at + Vector3(0, 0.12 + bob, 0)
		_arrow.rotation.y = _time * 2.0
		var d := _arrow.global_position.distance_to(_main.elf.camera.global_position)
		_arrow.scale = Vector3.ONE * clampf(d * 0.28, 0.6, 1.8)


## The spot for the next useful thing to do, read from the workshop itself, so it is right whatever order you work in.
func next_target() -> Vector3:
	if _main.shift.state == Shift.State.BRIEFING:
		return _main.room.punch_clock.global_position + Vector3(0.2, 0.45, 0)
	var held := _main.magic.held
	if _main.wrapping.toy != null:
		return _top(_main.wrapping.toy)
	var present := _best(func(p: Part) -> bool: return p.is_present())
	if present != null:
		return _main.room.chute_mouth + Vector3(0, 0.75, 0) if held == present else _top(present)
	var done := _best(func(p: Part) -> bool: return p.toy != "" and not p.is_present() and (p.facts().missing as Dictionary).is_empty())
	if done != null:
		if held == done:
			return Room.TABLE + Vector3(0, 0.5, 0)
		var off := done.global_position - Room.TABLE
		if absf(off.x) < Room.TABLE_SIZE.x / 2.0 and absf(off.z) < Room.TABLE_SIZE.y / 2.0:
			return _main.room.roll.global_position + Vector3(0, 0.25, 0)
		return _top(done)
	var started := _best(func(p: Part) -> bool: return p.toy != "" and not p.is_present() and p.global_position.z > -2.4)
	if started == null:
		var base := _best(func(p: Part) -> bool: return p.toy != "")
		if base == null:
			return Vector3.INF
		return Room.STAND + Vector3(0, 0.45, 0) if held == base else _top(base)
	if held != null and held != started:
		for s: Node in started.get_children():
			if s is Marker3D and s.is_in_group(&"free_sockets") and s.get_meta(&"part") == held.id:
				return (s as Marker3D).global_position + Vector3(0, 0.15, 0)
	var need: Dictionary = started.facts().missing
	var part := _best(func(p: Part) -> bool: return p.is_loose_part() and need.has(p.id))
	return _top(part) if part != null and held != part else Vector3.INF


## The nearest part that fits, the one in your hands first.
func _best(fits: Callable) -> Part:
	var best: Part = null
	var best_d := INF
	for p: Part in get_tree().get_nodes_in_group(&"parts"):
		if p.hinged_to != null or p.is_queued_for_deletion() or not fits.call(p):
			continue
		var d := -1.0 if p == _main.magic.held else p.global_position.distance_to(_main.elf.global_position)
		if d < best_d:
			best = p
			best_d = d
	return best


func _top(p: Part) -> Vector3:
	var box := p.global_transform * p.bounds()
	return Vector3(box.get_center().x, box.end.y + 0.05, box.get_center().z)
