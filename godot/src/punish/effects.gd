class_name Effects
extends Node
## Everything the wheel and the gacha can do to you or give you. Timed ones count down and are undone; instant ones just happen.
## Design: design/gdd/punishments.md

signal ended(id: String)

const TIMED := ["cone", "tiny", "ice", "lefty", "butter", "clown", "compliment", "boots", "mitten", "repellent"]
const GOLD := Color("ffc61a")
const TOY := "bear"

var active := {}                   ## id -> seconds left

var _main: Main
var _body: BodyMods
var _ui: PunishUi
var _t: Dictionary
var _floor: MeshInstance3D
var _cool := 0.0                   ## seconds to the next muffle reminder
var _walked := 0.0
var _butter := 0.0
var _trips := 0
var _trip_gap := 0.0
var _line := 0.0
var _lines_said := 0
var _gold_seen := 0
var _mitten_looks := {}
var _kevin_off := false


func setup(main: Main, body: BodyMods, ui: PunishUi) -> void:
	_main = main
	_body = body
	_ui = ui
	_t = main.data.tuning.punish.effects
	main.events.happened.connect(_on_news)


func is_on(id: String) -> bool:
	return active.has(id)


func quiet() -> bool:
	return active.is_empty()


## Begin one. Timed ones restart if they are already on.
func start(id: String) -> void:
	if active.has(id):
		_finish(id)
	var secs := float(_t.get(id, {}).get("seconds", 0.0))
	var e := _main.elf
	match id:
		"cone":
			_ui.cone(true)
			_main.sound.muffle(true)
		"tiny":
			_body.set_source(&"tiny", {"size": float(_t.tiny.size), "pace": float(_t.tiny.pace)})
			_walked = 0.0
		"ice":
			_body.set_source(&"ice", {"icy": true})
			_ice_floor(true)
			_ui.chill(true)
		"lefty":
			_body.set_source(&"lefty", {"flipped": true})
		"butter":
			_butter = float(_t.butter.max)
		"clown":
			_trips = 0
			_trip_gap = 2.0
		"compliment":
			_body.set_source(&"compliment", {"frozen": true})
			_line = 0.0
			_lines_said = 0
		"boots":
			_body.set_source(&"boots", {"pace": float(_t.boots.pace)})
		"mitten":
			_gold_seen = _main.aura.total
			_gild(true)
		"repellent":
			_kevin_off = true
			_main.kevin.stop()
		"quota":
			_main.shift.raise_quota()
		"time":
			_main.shift.elapsed = maxf(0.0, _main.shift.elapsed - float(_t.time.add))
		"interest":
			_pay(int(_t.interest.aura))
		"kevin":
			_main.kevin.hurry()
		"banana":
			var at := e.global_position + (-e.global_basis.z * 1.1).slide(Vector3.UP) + Vector3(0, 0.4, 0)
			_main.factory.make("banana", at)
		"toy":
			_instant_toy()
		"nothing":
			pass
	_body.apply(e)
	if secs > 0.0:
		active[id] = secs
	_main.events.tell(&"effect", e.global_position, {"id": id})
	_refresh()


## Aura changes hands outside the news: show it flying.
func _pay(points: int) -> void:
	_main.aura.total += points
	_main.hud.aura_changed(points)


func tick(delta: float) -> void:
	_cool -= delta
	_trip_gap -= delta
	if not active.is_empty():
		for id: String in active.keys():
			if not active.has(id):
				continue
			active[id] = float(active[id]) - delta
			_run(id, delta)
			if active.has(id) and float(active[id]) <= 0.0:
				_finish(id)
	if _cool <= 0.0:
		_cool = 0.5
		if active.has("cone") and not _main.hud.popup.visible:
			_main.sound.muffle(true)
		_refresh()


func _run(id: String, delta: float) -> void:
	var e := _main.elf
	match id:
		"tiny":
			var flat := Vector2(e.velocity.x, e.velocity.z).length()
			_walked += flat * delta
			if _walked > float(_t.tiny.step):
				_walked = 0.0
				_main.events.tell(&"tiny_step", e.global_position)
		"butter":
			_butter -= delta
			if _butter <= 0.0:
				_butter = _main.rng.randf_range(float(_t.butter.min), float(_t.butter.max))
				if _main.magic.held != null or _main.wrapping.holding():
					_main.magic.let_go()
					_main.wrapping.let_go()
					_main.events.tell(&"butterfingers", e.global_position)
					_main.events.say("PU_MSG_BUTTER", 1.2)
		"clown":
			if _trip_gap <= 0.0 and _trips < int(_t.clown.trips) and not e.is_down() and Vector2(e.velocity.x, e.velocity.z).length() > 1.0 and _tripping_over_something(e):
				_trip(e)
		"compliment":
			_line -= delta
			if _line <= 0.0 and _lines_said < int(_t.compliment.lines):
				_line = float(_t.compliment.every)
				_lines_said += 1
				_main._say(tr("PU_COMPLIMENT_%d" % _lines_said))
				_main.hud.flash(Color("ff8ad8"), 0.18)
				_main.events.tell(&"sparkle", e.global_position)
		"mitten":
			_gold_seen = mini(_gold_seen, _main.aura.total)
			if _main.aura.total > _gold_seen:
				var bonus := _main.aura.total - _gold_seen
				_main.aura.total += bonus
				_main.hud.aura_changed(bonus)
			_gold_seen = _main.aura.total


func _tripping_over_something(e: Elf) -> bool:
	var ahead := -e.global_basis.z
	for p: Part in get_tree().get_nodes_in_group(&"parts"):
		var to := p.global_position - e.global_position
		if to.y < 0.35 and p.is_loose_part() and Vector2(to.x, to.z).length() < 0.6 and Vector2(to.x, to.z).normalized().dot(Vector2(ahead.x, ahead.z).normalized()) > 0.4:
			return true
	return false


func _trip(e: Elf) -> void:
	_trips += 1
	_trip_gap = float(_t.clown.trip_gap)
	e.slip()


func _on_news(what: StringName, where: Vector3, _info: Dictionary) -> void:
	if what == &"step" and active.has("clown"):
		_main.events.tell(&"clown_honk", where)
		if _trips < int(_t.clown.trips) and _trip_gap <= 0.0 and not _main.elf.is_down() and _main.rng.randf() < float(_t.clown.trip_chance):
			_trip(_main.elf)


func _finish(id: String) -> void:
	active.erase(id)
	_undo(id)
	_body.apply(_main.elf)
	_refresh()
	ended.emit(id)


func _undo(id: String) -> void:
	match id:
		"cone":
			_ui.cone(false)
			if not _main.hud.popup.visible:
				_main.sound.muffle(false)
		"tiny", "lefty", "compliment", "boots":
			_body.clear_source(StringName(id))
		"ice":
			_body.clear_source(&"ice")
			_ice_floor(false)
			_ui.chill(false)
		"mitten":
			_gild(false)
		"repellent":
			if _kevin_off and _main.shift.state == Shift.State.WORKING and not _main.shift.mine and not _main.first_day.calm():
				var day := 2 if _main.modes != null and _main.modes.solo() else _main.career.day + _main.career.week
				_main.kevin.start(day)
			_kevin_off = false


## Put everything back, whatever is running.
func clear() -> void:
	for id: String in active.keys():
		_finish(id)
	active.clear()
	_ice_floor(false)
	_gild(false)
	_ui.chill(false)
	_refresh()


func _refresh() -> void:
	var lines: Array[String] = []
	for id: String in active:
		lines.append("%s  %d" % [tr("PU_NAME_" + id), ceili(active[id])])
	_ui.status(lines)


## A sheet of ice laid just over the tiles.
func _ice_floor(on: bool) -> void:
	if on and _floor == null:
		_floor = MeshInstance3D.new()
		var q := PlaneMesh.new()
		q.size = Vector2(Room.HALF.x * 2.0, Room.HALF.y * 2.0)
		_floor.mesh = q
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.7, 0.9, 1.0, 0.45)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.roughness = 0.03
		m.metallic = 0.25
		m.metallic_specular = 1.0
		_floor.material_override = m
		_floor.position.y = 0.012
		_floor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_main.room.add_child(_floor)
	elif not on and _floor != null:
		_floor.queue_free()
		_floor = null


## Gold mittens, while the golden mitten lasts.
func _gild(on: bool) -> void:
	var arms: Array = _main.elf._arms
	if on and _mitten_looks.is_empty():
		for a: Dictionary in arms:
			var m: StandardMaterial3D = a.mitten.material_override
			var mid := m.get_instance_id()
			if _mitten_looks.has(mid):
				continue
			_mitten_looks[mid] = {
				"mat": m,
				"albedo_color": m.albedo_color,
				"emission_enabled": m.emission_enabled,
				"emission": m.emission,
				"emission_energy_multiplier": m.emission_energy_multiplier,
			}
			m.albedo_color = GOLD
			m.emission_enabled = true
			m.emission = GOLD
			m.emission_energy_multiplier = 0.8
	elif not on and not _mitten_looks.is_empty():
		for saved: Dictionary in _mitten_looks.values():
			var m: StandardMaterial3D = saved.mat
			if is_instance_valid(m):
				m.albedo_color = saved.albedo_color
				m.emission_enabled = saved.emission_enabled
				m.emission = saved.emission
				m.emission_energy_multiplier = saved.emission_energy_multiplier
		_mitten_looks.clear()


## A toy that is finished, delivered to the bench. Does the assembling itself.
func _instant_toy() -> void:
	var base := _main.factory.make(_main.data.toys[TOY].base, Room.BENCH + Vector3(1.2, 0.4, 0.0))
	await get_tree().physics_frame
	if not is_instance_valid(base):
		return
	for s in base.get_children().filter(func(c: Node) -> bool: return c is Marker3D):
		var m := s as Marker3D
		var p := _main.factory.make(m.get_meta(&"part"), m.global_position)
		p.global_basis = m.global_basis
		_main.assembly.touch(p)
		_main.assembly._try_socket(m)


func _physics_process(delta: float) -> void:
	tick(delta)
