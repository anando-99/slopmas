class_name Insults
extends Node
## HR's small daily insults: accepted presents that come back ("wrong font"), a paper roll that is empty now and then,
## Gretchen's sticky notes, the swear jar and the Days Without Crying poster. Design: design/gdd/punishments.md

const JAR_AT := Vector3(-6.0, 0.0, -1.3)
const POSTER_AT := Vector3(6.45, 2.4, -3.75)
const NOTE_SPOTS := [
	[Vector3(-6.44, 1.9, -3.0), Vector3.RIGHT], [Vector3(-3.4, 2.8, -4.52), Vector3.BACK], [Vector3(-0.6, 1.9, 4.5), Vector3.FORWARD],
	[Vector3(6.44, 2.2, 1.3), Vector3.LEFT], [Vector3(-6.44, 1.5, 2.0), Vector3.RIGHT], [Vector3(2.6, 2.9, -4.52), Vector3.BACK],
	[Vector3(-6.44, 2.2, 0.8), Vector3.RIGHT], [Vector3(1.0, 2.0, 4.5), Vector3.FORWARD],
]

var roll_empty := false
var returned := false              ## a present has come back this shift
var jar := 0                       ## coins in the jar, this shift
var notes: Array[Node3D] = []

var _main: Main
var _punish: Punish
var _t: Dictionary
var _accepted_now := false
var _pending: Array[Dictionary] = []   ## {left, facts}
var _slaps := 0
var _since_start := 0.0
var _upset := 0.0                  ## seconds left in which a throw counts as anger
var _jar_gap := 0.0
var _next_note := 0.0
var _static_left: Array[Array] = []    ## [seconds from now, spot index]
var _cried := false
var _jar_label: Label3D
var _poster: Label3D
var _jar_root: Node3D
var _working := false


func setup(main: Main, punish: Punish) -> void:
	_main = main
	_punish = punish
	_t = main.data.tuning.punish.insults
	if main.room.roll.used.is_connected(main.wrapping.pull_sheet):
		main.room.roll.used.disconnect(main.wrapping.pull_sheet)
	main.room.roll.used.connect(_roll_used)
	main.room.arrived.connect(_on_arrived)
	main.events.happened.connect(_on_news)
	main.chaos.announced.connect(func(id: String) -> void: _cried = _cried or id == "wellness")
	_build_jar()
	_build_poster()


func _auto() -> bool:
	return _working and _main.playing and _main.shift.state == Shift.State.WORKING and not _main.shift.mine


func start(_day: int) -> void:
	_working = true
	returned = false
	jar = 0
	_since_start = 0.0
	_cried = false
	_next_note = float(_t.note_first)
	_static_left.clear()
	var order := range(NOTE_SPOTS.size())
	order.shuffle()
	for i in int(_t.static_notes):
		_static_left.append([float(_t.static_first) + float(i) * float(_t.static_gap), order[i]])
	_update_jar()
	_update_poster()


## Everything undone. Counts the day for the poster when the shift was finished.
func stop() -> void:
	if _working and _main.shift.state == Shift.State.REVIEW and not (_main.modes != null and _main.modes.solo()):
		var missed: bool = _main.shift.stats.accepted < _main.shift.quota
		_punish.achievements.stats.days_dry = 0 if (_cried or missed) else int(_punish.achievements.stats.days_dry) + 1
		_punish.achievements.save()
	_working = false
	_pending.clear()
	_static_left.clear()
	set_roll_empty(false)
	for n in notes:
		if is_instance_valid(n):
			n.queue_free()
	notes.clear()
	_update_poster()


# ---------------------------------------------------------------- wrong font

func _on_news(what: StringName, _where: Vector3, info: Dictionary) -> void:
	match what:
		&"accepted":
			_accepted_now = true
		&"rejected", &"bananaslip", &"bitten", &"heist", &"dropped_toy", &"butterfingers", &"pressed", &"slipped":
			_upset = float(_t.anger_window)
		&"threw":
			_threw(info.get("part") as Part)


## Main.ship has already judged and discarded the present when this runs. It is still readable, just doomed.
func _on_arrived(b: Part) -> void:
	var ok := _accepted_now
	_accepted_now = false
	var p := b.root() if is_instance_valid(b) else null
	if not ok or p == null or not p.is_present() or not _auto() or returned:
		return
	if _main.shift.stats.accepted < 2 or _main.rng.randf() > float(_t.wrong_font_chance):
		return
	returned = true
	_pending.append({"left": float(_t.wrong_font_delay), "facts": p.sealed_facts.duplicate(), "paper": p.get_meta(&"paper", 0)})


## The present comes back out of the chute with a note on it, and the quota loses one.
func send_back(facts: Dictionary, paper := 0) -> Part:
	var at := Room.CHUTE + Vector3(-0.9, 0.5, 0.0)
	var p := _main.factory.make("cab", at)
	p.sealed_facts = facts
	for v in p.visuals:
		for m in v.get_children():
			if m is MeshInstance3D:
				(m as MeshInstance3D).material_override = GiftPaper.material(paper)
	p.linear_velocity = Vector3(-5.5, 2.4, _main.rng.randf_range(-1.0, 1.0))
	p.angular_velocity = Vector3(_main.rng.randf_range(-6, 6), 0, _main.rng.randf_range(-6, 6))
	var tag := Label3D.new()
	tag.text = tr("PU_RETURNED_TAG")
	tag.font = Ui.BOLD
	tag.font_size = 54
	tag.pixel_size = 0.0035
	tag.outline_size = 14
	tag.modulate = Color("ff3b4a")
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.position = Vector3(0, 0.45, 0)
	p.add_child(tag)
	_main.shift.stats.accepted = maxi(0, _main.shift.stats.accepted - 1)
	_main.events.tell(&"wrong_font", at)
	_main.events.say("PU_RETURNED_MSG", 2.4)
	_main._say(_main._line("PU_RETURNED_SAYS"))
	return p


# ---------------------------------------------------------------- the paper roll

func _roll_used() -> void:
	if roll_empty:
		_slaps += 1
		_main.events.tell(&"roll_slap", _main.room.roll.global_position)
		if _slaps >= int(_t.roll_slaps):
			set_roll_empty(false)
			_main.events.say("PU_ROLL_FIXED", 1.6)
			_main.wrapping.pull_sheet()
		else:
			_main.events.say("PU_ROLL_AGAIN", 1.2)
		return
	var toy_there := _main.wrapping.toy != null or _main.wrapping._toy_on_table() != null
	if toy_there and _auto() and _since_start > float(_t.roll_first) and _main.rng.randf() < float(_t.roll_empty_chance):
		set_roll_empty(true)
		_main.events.say("PU_ROLL_EMPTY", 2.0)
		_main._say(_main._line("PU_ROLL_SAYS"))
		return
	_main.wrapping.pull_sheet()


## The roll is empty until it has been slapped.
func set_roll_empty(on: bool) -> void:
	roll_empty = on
	_slaps = 0
	_main.room.roll.prompt = "PU_ROLL_EMPTY_PROMPT" if on else "PROMPT_ROLL"


# ---------------------------------------------------------------- the swear jar

func _threw(p: Part) -> void:
	if p == null or _upset <= 0.0 or _jar_gap > 0.0 or not _auto():
		return
	var way := p.linear_velocity.normalized()
	var to_kevin := (_main.kevin.global_position + Vector3.UP - p.global_position).normalized()
	var to_chute := (Room.CHUTE - p.global_position).normalized()
	if way.dot(to_kevin) > 0.85 or (p.is_present() and way.dot(to_chute) > 0.5):
		return                     # that is aim, not anger
	swear()


## A coin in the jar, aura out of the player.
func swear() -> void:
	jar += 1
	_jar_gap = float(_t.jar_gap)
	_update_jar()
	_main.events.tell(&"swore", JAR_AT + Vector3(0, 0.6, 0))
	_main.hud.say(tr("PU_JAR_MSG"), 1.6)
	_main._say(_main._line("PU_JAR_SAYS"))


func _build_jar() -> void:
	_jar_root = Node3D.new()
	_jar_root.position = JAR_AT
	_main.room.add_child(_jar_root)
	Toon.blob(_jar_root, CylinderMesh.new(), Vector3(0.5, 0.06, 0.5), Vector3(0, 0.03, 0), Color("6e6a63"))
	var glass := Toon.blob(_jar_root, CylinderMesh.new(), Vector3(0.36, 0.5, 0.36), Vector3(0, 0.34, 0), Color(0.8, 0.95, 1.0))
	var g := StandardMaterial3D.new()
	g.albedo_color = Color(0.8, 0.95, 1.0, 0.35)
	g.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.material_override = g
	Toon.blob(_jar_root, CylinderMesh.new(), Vector3(0.38, 0.06, 0.38), Vector3(0, 0.61, 0), Color("d0202a"))
	for i in 5:
		Toon.blob(_jar_root, CylinderMesh.new(), Vector3(0.1, 0.012, 0.1), Vector3(sin(i * 2.4) * 0.09, 0.1 + 0.015 * i, cos(i * 2.4) * 0.09), Color("ffc61a"))
	_jar_label = Label3D.new()
	_jar_label.font = Ui.BOLD
	_jar_label.font_size = 44
	_jar_label.pixel_size = 0.0026
	_jar_label.outline_size = 14
	_jar_label.modulate = Color("fff6d8")
	_jar_label.position = Vector3(0, 0.95, 0)
	_jar_label.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_jar_root.add_child(_jar_label)
	_update_jar()


func _update_jar() -> void:
	if _jar_label != null:
		_jar_label.text = tr("PU_JAR_SIGN").format({"n": jar})


func _build_poster() -> void:
	var back := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = Vector3(1.3, 0.9, 0.03)
	back.mesh = b
	back.material_override = Toon.mat(Color("ffe14d"))
	var wall := Node3D.new()       # on the right wall, facing into the room
	wall.position = POSTER_AT
	wall.rotation.y = -PI / 2.0
	_main.room.add_child(wall)
	wall.add_child(back)
	_poster = Label3D.new()
	_poster.font = Ui.BOLD
	_poster.font_size = 56
	_poster.pixel_size = 0.0035
	_poster.modulate = Color("1a1a1a")
	_poster.width = 330
	_poster.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_poster.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_poster.position = Vector3(0, 0, 0.02)
	wall.add_child(_poster)
	_update_poster()


func _update_poster() -> void:
	if _poster != null:
		var n := int(_punish.achievements.stats.days_dry)
		_poster.text = tr("PU_DAYS_DRY").format({"n": n}) + "\n" + (tr("PU_DAYS_DRY_ZERO") if n == 0 else tr("PU_DAYS_DRY_MORE"))


# ---------------------------------------------------------------- sticky notes

## Stick a note on a surface. `normal` points out of the wall.
func stick(at: Vector3, normal: Vector3, text: String) -> Node3D:
	while notes.size() >= int(_t.max_notes):
		var old: Node3D = notes.pop_front()
		if is_instance_valid(old):
			old.queue_free()
	var n := Node3D.new()
	var q := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.34, 0.34)
	q.mesh = quad
	var m := Toon.mat(Color("fff27a"), 0.0, true)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	q.material_override = m
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(q)
	var l := Label3D.new()
	l.text = text
	l.font = Ui.TEXT
	l.font_size = 30
	l.pixel_size = 0.0021
	l.width = 140
	l.modulate = Color("2a2a55")
	l.outline_size = 0
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.position.z = 0.004
	n.add_child(l)
	_main.room.add_child(n)
	var up := Vector3.FORWARD if absf(normal.y) > 0.9 else Vector3.UP
	n.look_at_from_position(at + normal * 0.012, at - normal, up)
	n.rotate_object_local(Vector3.BACK, _main.rng.randf_range(-0.12, 0.12))
	notes.append(n)
	_main.events.tell(&"sticky", at)
	return n


## A note where the player is looking right now. False if they are looking at nothing.
func stick_where_looking() -> bool:
	var cam := _main.elf.camera
	var q := PhysicsRayQueryParameters3D.create(cam.global_position, cam.global_position - cam.global_basis.z * 5.0, Part.WORLD)
	var hit := _main.elf.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return false
	stick(hit.position, hit.normal, _main._line("PU_NOTE"))
	return true


func tick(delta: float) -> void:
	_upset = maxf(0.0, _upset - delta)
	_jar_gap = maxf(0.0, _jar_gap - delta)
	if not _pending.is_empty():
		for i in range(_pending.size() - 1, -1, -1):
			var p: Dictionary = _pending[i]
			p.left = float(p.left) - delta
			if float(p.left) <= 0.0:
				_pending.remove_at(i)
				if _auto():
					send_back(p.facts, int(p.get("paper", 0)))
	if not _auto():
		return
	_since_start += delta
	if not _static_left.is_empty():
		for i in range(_static_left.size() - 1, -1, -1):
			var s: Array = _static_left[i]
			s[0] = float(s[0]) - delta
			if float(s[0]) <= 0.0:
				_static_left.remove_at(i)
				var spot: Array = NOTE_SPOTS[int(s[1])]
				stick(spot[0], spot[1], _main._line("PU_NOTE"))
	_next_note -= delta
	if _next_note <= 0.0:
		_next_note = _main.rng.randf_range(float(_t.note_every_min), float(_t.note_every_max))
		stick_where_looking()


func _physics_process(delta: float) -> void:
	tick(delta)
