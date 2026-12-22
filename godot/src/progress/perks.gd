class_name Perks
extends Node
## What the tools do. Numbers a tool changes are added to the game's own tuning (and recomputed from the base, so nothing piles up);
## the rest are small helpers: slippers, the bell on Kevin, the lucky pen, the parts tray, the intern. Design: design/gdd/progression.md

var left := {"slippers": 0, "pen": 0}      ## uses left this shift
var tray: Tray
var intern: Intern
var params := {}                           ## non-tuning effects of what is owned: slipper_uses, pen_uses, bell, tray_cap, ...
var _main: Main
var _ledger: Ledger
var _cat: Catalog
var _base := {}
var _bell: Node3D
var _kevin_mood := -1
var _pen_reasons := ["MISSING", "GLUED", "CROOKED", "PAPER", "NAKED", "MEMO"]


func setup(main: Main, ledger: Ledger, cat: Catalog) -> void:
	_main = main
	_ledger = ledger
	_cat = cat
	for k in cat.tuned_keys():
		var p := k.split(".")
		_base[k] = float(main.data.tuning[p[0]][p[1]])
	tray = Tray.new()
	add_child(tray)
	tray.setup(main)
	intern = Intern.new()
	add_child(intern)
	intern.setup(main)
	main.events.happened.connect(_on_news)


## Work out everything from what is owned. Safe to call any time.
func apply() -> void:
	var delta := {}
	params = {}
	for id in _cat.order:
		var lv := _ledger.level(id)
		if lv < 1 or _cat.kind(id) != "tool":
			continue
		for k: String in _cat.effect(id, lv):
			if "." in k:
				delta[k] = float(delta.get(k, 0.0)) + float(_cat.effect(id, lv)[k])
			else:
				params[k] = _cat.effect(id, lv)[k]
	for k: String in _base:
		var p := k.split(".")
		_main.data.tuning[p[0]][p[1]] = float(_base[k]) + float(delta.get(k, 0.0))
	_dress_kevin()


func param(key: String) -> int:
	return int(params.get(key, 0))


## A shift begins.
func begin_shift(day: int) -> void:
	left.slippers = param("slipper_uses")
	left.pen = param("pen_uses")
	_kevin_mood = -1
	tray.begin_shift(day, param("tray_cap"), float(params.get("tray_every", 50.0)))
	intern.begin_shift(param("intern_max"), float(params.get("intern_every", 60.0)))


func end_shift() -> void:
	intern.stop()
	tray.begin_shift(0, 0, 50.0)


func _dress_kevin() -> void:
	if param("bell") < 1:
		if is_instance_valid(_bell):
			_bell.queue_free()
		_bell = null
		return
	if _bell != null:
		return
	_bell = Node3D.new()
	_bell.position = Vector3(0.23, 0.02, 0.0)
	var ball := SphereMesh.new()
	Toon.blob(_bell, ball, Vector3(0.13, 0.13, 0.13), Vector3.ZERO, Color("ffd21a"), 0.3)
	Toon.blob(_bell, ball, Vector3(0.03, 0.03, 0.03), Vector3(0, -0.06, 0.05), Color("3a2a0a"))
	(_main.kevin._hat as Node3D).add_child(_bell)


## The lucky pen: one real rejection becomes "technically compliant". `result` is what Inspection said.
func judge(result: Dictionary) -> Dictionary:
	if int(left.pen) < 1 or result.verdict != Inspection.REJECTED or not _pen_reasons.has(String(result.reason)):
		return result
	left.pen = int(left.pen) - 1
	_main.events.tell(&"pen_used", _main.room.chute_mouth)
	_main.events.say("PG_PK_PEN", 1.6)
	_main.sound.ui("stamp")
	return {"verdict": Inspection.COMPLIANT, "score": maxi(int(result.get("score", 0)), 30), "reason": "PEN"}


func _on_news(what: StringName, _at: Vector3, info: Dictionary) -> void:
	if what == &"lifted" and info.get("part") is Part:
		if tray.taken(info.part as Part):
			_main.events.tell(&"tray_taken", tray.global_position)


func _physics_process(delta: float) -> void:
	if not _main.playing or _main.shift.state != Shift.State.WORKING or _main.shift.mine or _main.away:
		return
	tray.tick(delta)
	_slippers()
	_bell_check()


## A banana about to be stepped on is picked off the floor by the slippers instead of by your feet.
func _slippers() -> void:
	if int(left.slippers) < 1 or _main.elf.is_down():
		return
	var e := _main.elf
	if Vector2(e.velocity.x, e.velocity.z).length() < 1.0:
		return
	for p: Part in get_tree().get_nodes_in_group(&"slippery"):
		var to := p.global_position - e.global_position
		if to.y < 0.3 and Vector2(to.x, to.z).length() < 0.62 and p.is_loose_part():
			left.slippers = int(left.slippers) - 1
			p.linear_velocity = Vector3(e.velocity.x, 3.0, e.velocity.z) * 1.2
			_main.events.tell(&"slipper_saved", p.global_position)
			_main.events.message.emit(tr("PG_PK_SLIPPER").format({"n": int(left.slippers)}), 1.6)
			_main.sound.ui("boing")
			return


func _bell_check() -> void:
	var m: int = _main.kevin.mood
	if m != _kevin_mood:
		if m == Kevin.Mood.SNEAK and param("bell") > 0:
			_main.events.tell(&"bell_rung", _main.kevin.global_position)
			_main.events.message.emit(tr("PG_PK_BELL"), 1.0)
			_main.sound.ui("bell")
		_kevin_mood = m
