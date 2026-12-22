class_name Humbug
extends Villain
## Our own present-hater: tall, thin, mothball-grey and purple, in a suit that has given up. Unwraps finished presents and pulls
## the plug on the string lights. Cannot stand music: Gary the fish, the cocoa machine's hiss, or a thrown hit sends him out. Design: design/gdd/villains.md

enum S { DROP, DECIDE, SNEAK, UNWRAP, PLUG, LURK, FLEE }

const LURK_SPOTS: Array[Vector3] = [Vector3(-3.2, 0, 0.4), Vector3(-1.0, 0, 0.5), Vector3(1.2, 0, 0.3), Vector3(2.4, 0, 0.6), Vector3(-2.0, 0, 2.6)]

var state := S.DROP
var unwraps := 0
var _target: Part
var _work := 0.0                   ## seconds into the current job
var _next := 0.0                   ## seconds until he looks for the next present
var _wait := 0.0
var _spot := Vector3.ZERO
var _rope: MeshInstance3D
var _replug_rest := 0.0


func _build() -> void:
	title = tr("VIL_NAME_HUMBUG")
	tint = Color("a58be0")
	voice = ["vil_h_0", "vil_h_1", "vil_h_2", "vil_h_3"]
	head_height = float(_t.scale) * 3.6
	_rope = Toon.blob(self, CylinderMesh.new(), Vector3(0.015, 2.0, 0.015), Vector3(0, 4.4, 0), Color("c8c8d0"))
	_rope.visible = false


func begin() -> void:
	super.begin()
	_ghost = false                 # he does not use the door to come in
	collision_mask = Part.WORLD
	door.shut(0.01)
	global_position = Vector3(-5.6, 3.0, -2.7)
	rotation.y = 0.0
	state = S.DROP
	_work = 0.0
	_rope.visible = true
	main.events.happened.connect(_heard)
	main.sound.play("vil_h_hatch", global_position + Vector3(0, 0.5, 0))
	main.comedy.burst(Vector3(-5.6, 3.2, -2.7), 16, [Color("ece6d8"), Color("b9b3a4")], 1.5)
	say("VIL_H_ARRIVE")


func _step(delta: float) -> void:
	_next -= delta
	_replug_rest = maxf(0.0, _replug_rest - delta)
	match state:
		S.DROP:
			_work += delta
			velocity = Vector3.ZERO
			var t := clampf(_work / float(_t.drop_time), 0.0, 1.0)
			position.y = lerpf(3.0, 0.05, t * t)
			if t >= 1.0:
				_rope.visible = false
				main.sound.play("vil_h_land", global_position)
				main.elf.shake()
				state = S.DECIDE
		S.DECIDE:
			_decide()
		S.SNEAK:
			if not _valid(_target):
				state = S.DECIDE
			elif not walk(_target.global_position, float(_t.speed)) or flat_to(_target.global_position) < float(_t.reach):
				state = S.UNWRAP
				_work = 0.0
				main.comedy.wobble(_target)
				main.sound.play("vil_h_rip", global_position)
				say("VIL_H_UNWRAP")
		S.UNWRAP:
			velocity.x = 0.0
			velocity.z = 0.0
			if not _valid(_target):
				state = S.DECIDE
				return
			turn_to(_target.global_position)
			_work += delta
			if fmod(_work, 0.7) < delta:
				main.comedy.burst(_target.global_position + Vector3(0, 0.2, 0), 12, [Color("d0202a"), Color.WHITE, Color("1a9a4a")], 2.0)
				main.sound.play("paper", _target.global_position)
			if _work >= float(_t.unwrap_time):
				_unwrap(_target)
				_next = float(_t.unwrap_every)
				state = S.LURK
				_wait = 0.0
		S.PLUG:
			if not walk(plug.stand(), float(_t.speed)) or flat_to(plug.stand()) < 0.5 or _stuck > 3.0:
				velocity.x = 0.0
				velocity.z = 0.0
				turn_to(Plug.AT)
				_work += delta
				if _work > 1.0 and plug.lit:
					plug.set_lit(false)
					main.sound.play("vil_h_unplug", Plug.AT)
					main.comedy.burst(Plug.AT + Vector3(0, 0.1, -0.1), 24, [Color("ffd91a"), Color.WHITE], 2.5)
					tell(&"lights")
					say("VIL_H_LIGHTS")
					_replug_rest = float(_t.replug_rest)
				if _work > 2.0:
					state = S.LURK
					_wait = 0.0
		S.LURK:
			_wait -= delta
			if _wait <= 0.0:
				_wait = 3.5
				_spot = LURK_SPOTS[main.rng.randi_range(0, LURK_SPOTS.size() - 1)]
				if main.rng.randf() < 0.25:
					say("VIL_H_LURK")
			walk(_spot, float(_t.speed) * 0.6)
			if _next <= 0.0 or (plug.lit and _replug_rest <= 0.0):
				state = S.DECIDE
		S.FLEE:
			pass


func _valid(p: Part) -> bool:
	return is_instance_valid(p) and not p.is_queued_for_deletion() and p.is_present() and not p.covered and p != main.magic.held and p.global_position.y < 2.3


## Presents first, then the lights, then he just stands about being disappointed.
func _decide() -> void:
	_target = null
	var best := INF
	for p: Part in get_tree().get_nodes_in_group(&"parts"):
		if p.hinged_to == null and _valid(p) and flat_to(p.global_position) < best:
			best = flat_to(p.global_position)
			_target = p
	if _target != null and _next <= 0.0:
		state = S.SNEAK
	elif plug.lit and _replug_rest <= 0.0:
		state = S.PLUG
		_work = 0.0
	else:
		state = S.LURK
		_wait = 0.0
		_next = maxf(_next, 2.0)


## Back to a naked toy, a fresh one of the same kind: the work is not lost, only undone.
func _unwrap(p: Part) -> void:
	var toy := p.toy
	var at := p.global_position
	p.discard()
	if toy == "" or not main.data.toys.has(toy):
		return
	var base := main.factory.make(main.data.toys[toy].base, at + Vector3(0, 0.12, 0))
	for s in base.get_children():
		if s is Marker3D:
			var part := main.factory.make(s.get_meta(&"part"), s.global_position)
			part.global_basis = s.global_basis
			main.assembly.touch(part)
	unwraps += 1
	main.comedy.burst(at + Vector3(0, 0.2, 0), 60, [Color("d0202a"), Color.WHITE, Color("1a9a4a")], 4.0)
	main.sound.play("vil_h_pop", at)
	tell(&"unwrap", {"part": base})
	if unwraps == 1:
		tell(&"won")
	say("VIL_H_DONE")


# ---------------------------------------------------------------- music and hits

func _heard(what: StringName, _where: Vector3, _info: Dictionary) -> void:
	if what == &"fish" or what == &"cocoa":
		_flee()


func _struck(_p: Part, v: Vector3) -> void:
	if state != S.DROP and thrown(v):
		tell(&"hit")
		main.sound.play("vil_h_ow", global_position)
		_flee()


func _flee() -> void:
	if state == S.FLEE or state == S.DROP or leaving or _done:
		return
	state = S.FLEE
	exit_pace = 2.6
	velocity.x = 0.0
	velocity.z = 0.0
	say("VIL_H_EARS")
	main.sound.play("vil_h_wail", global_position)
	beaten(0.7)


func _on_leave() -> void:
	if not beaten_by_player:
		say("VIL_H_GIVEUP")


func _undo() -> void:
	if main.events.happened.is_connected(_heard):
		main.events.happened.disconnect(_heard)
	if not plug.lit:
		plug.set_lit(true)
		main.comedy.burst(Plug.AT + Vector3(0, 0.1, -0.1), 20, [Color("ff3b4a"), Color("33e06a"), Color("ffd91a"), Color("3d9bff")], 2.5)


# ---------------------------------------------------------------- body

func _animate(delta: float) -> void:
	var pace := Vector2(velocity.x, velocity.z).length()
	var step := sin(_time * (5.0 + pace * 2.0))
	var walking := pace > 0.2
	var ears := state == S.FLEE
	var arm_l := Vector3(-0.9, 0, -0.1)             # the clipboard
	var arm_r := Vector3(0.1, 0, 0)
	var lean := 0.0
	match state:
		S.SNEAK:
			lean = 0.25
			arm_r = Vector3(-1.2, 0, 0.1)
		S.UNWRAP:
			lean = 0.35
			arm_l = Vector3(-1.2, 0, -0.1)
			arm_r = Vector3(-1.45 + sin(_time * 22.0) * 0.18, 0, 0.1)
		S.PLUG:
			arm_r = Vector3(-1.5, 0, 0.1)
		S.LURK:
			arm_l = Vector3(-0.9 + sin(_time * 1.5) * 0.08, 0, -0.1)
		S.FLEE:
			arm_l = Vector3(-2.9, 0, 0.55)
			arm_r = Vector3(-2.9, 0, -0.55)
			lean = 0.15
	pose("body", Vector3(lean, 0, sin(_time * 1.3) * 0.04), 8.0, delta)
	put("body", Vector3(0, absf(step) * 0.04 if walking else 0.0, 0), 16.0, delta)
	pose("arm_l", Vector3(arm_l.x - (step * 0.2 if walking and not ears else 0.0), 0, arm_l.z), 12.0, delta)
	pose("arm_r", Vector3(arm_r.x + (step * 0.35 if walking and not ears else 0.0), 0, arm_r.z), 12.0, delta)
	pose("leg_l", Vector3(step * 0.45 if walking else 0.0, 0, 0), 16.0, delta)
	pose("leg_r", Vector3(-step * 0.45 if walking else 0.0, 0, 0), 16.0, delta)
	if ears:
		pose("head", Vector3(0.15, sin(_time * 30.0) * 0.12, sin(_time * 24.0) * 0.1), 20.0, delta)
	else:
		pose("head", Vector3(0.12 + 0.06 * sin(_time * 1.2), 0, 0.05 * sin(_time * 0.9)), 8.0, delta)
		look_at_player("head", 0.7, delta)
	pose("hat", Vector3(0, 0, sin(_time * 3.0) * 0.06), 8.0, delta)
	for s in ["l", "r"]:
		pose("moth_wing_" + s, Vector3(0, 0, (1.0 if s == "l" else -1.0) * (0.5 + 0.5 * sin(_time * 9.0))), 30.0, delta)
	put("moth", Vector3(sin(_time * 1.5) * 0.05, cos(_time * 2.0) * 0.04, 0.03 * sin(_time * 3.0)), 6.0, delta)
