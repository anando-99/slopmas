class_name Nuisance
extends Node
## The five HR initiatives that change the workshop or you (the three that are windows live in popup.gd): Blue Screen of Elf,
## Fire Drill, Mannequin Monday, Fake Shift End and Low Ceiling Day. Chaos calls begin(id) and end(id); end undoes everything.
## Design: design/gdd/chaos.md

const SPOTS := [Vector3(-0.8, 0.0, 2.2), Vector3(0.6, 0.0, 0.9), Vector3(-2.6, 0.0, 0.8)]

var _main: Main
var _body: BodyMods
var _ui: PunishUi
var _t: Dictionary
var _on := {}                      ## id -> true while running
var _spot: MeshInstance3D
var _spot_at := Vector3.ZERO
var _stand := 0.0                  ## seconds spent on the marked spot
var _taken := 0.0                  ## seconds Kevin still has your place
var _drill_done := false
var _drill_last_sec := -1
var _freeze := false
var _phase := 0.0
var _moved := false
var _ceiling: MeshInstance3D
var _ceiling_goal := 3.4
var _fake := 0.0
var _kevin_held := false
var _kevin_used := false           ## he only cuts in once per drill
var _fake_over := false
var _music := ""


func setup(main: Main, body: BodyMods, ui: PunishUi) -> void:
	_main = main
	_body = body
	_ui = ui
	_t = main.data.tuning.punish.nuisance


func is_on(id: String) -> bool:
	return _on.has(id)


func begin(id: String, event: Dictionary) -> void:
	match id:
		"bsod":
			_on[id] = true
			_body.set_source(&"bsod", {"frozen": true})
			_body.apply(_main.elf)
			_ui.crash(true, tr("PU_BSOD_BODY"))
			_main.events.tell(&"crash", _main.elf.global_position)
		"fire_drill":
			_on[id] = true
			_stand = 0.0
			_taken = 0.0
			_drill_done = false
			_drill_last_sec = -1
			_kevin_used = false
			_mark_spot()
			_main.events.tell(&"drill", _spot_at)
		"mannequin":
			_on[id] = true
			_freeze = false
			_phase = float(_t.mannequin.first)
			_moved = false
		"fake_end":
			_on[id] = true
			_fake = 0.0
			_fake_over = false
			_music = _main.sound.track()
			_main.sound.music("")
			_ui.big(tr("PU_FAKE_END_1"), Color("6dff9c"), float(_t.fake_end.joy))
			_main.events.tell(&"fake_end", _main.elf.global_position)
		"low_ceiling":
			_on[id] = true
			_lower_ceiling()
			_main.events.tell(&"rumble", _main.elf.global_position)


func end(id: String) -> void:
	if not _on.has(id):
		return
	_on.erase(id)
	match id:
		"bsod":
			_body.clear_source(&"bsod")
			_body.apply(_main.elf)
			_ui.crash(false)
		"fire_drill":
			_clear_spot()
			_release_kevin()
			if not _drill_done:
				_main.events.tell(&"drill_missed", _main.elf.global_position)
				_main._say(_main._line("PU_DRILL_MISSED"))
		"mannequin":
			_freeze = false
			if not _body.has_source(&"ice"):
				_ui.chill(false)
		"fake_end":
			_ui.unbig()
			_resume_music()
		"low_ceiling":
			_body.clear_source(&"ceiling")
			_body.apply(_main.elf)
			if _ceiling != null:
				_ceiling.queue_free()
				_ceiling = null


## All off. Chaos calls this when the shift ends.
func clear() -> void:
	_drill_done = true
	for id: String in _on.keys():
		end(id)
	_on.clear()
	_clear_spot()
	_release_kevin()
	if _ceiling != null:
		_ceiling.queue_free()
		_ceiling = null
	_drill_last_sec = -1
	_ui.crash(false)
	_ui.chill(false)


func tick(delta: float) -> void:
	if _on.is_empty():
		return
	var e := _main.elf
	if _on.has("fire_drill"):
		_drill(delta, e)
	if _on.has("mannequin"):
		_mannequin(delta, e)
	if _on.has("fake_end"):
		_fake += delta
		if _fake >= float(_t.fake_end.joy) and not _fake_over:
			_fake_over = true
			_ui.big(tr("PU_FAKE_END_2"), Color("ff5a5a"), 2.4)
			_main.events.tell(&"fake_end_over", e.global_position)
			_main.hud.flash(Color("ff2030"), 0.2)
	if _on.has("low_ceiling"):
		_ceiling_step(delta, e)


# ---------------------------------------------------------------- fire drill

func _mark_spot() -> void:
	var far := -1.0
	for s: Vector3 in SPOTS:
		var d := s.distance_to(_main.elf.global_position)
		if d > far:
			far = d
			_spot_at = s
	_spot = MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = float(_t.fire_drill.radius)
	disc.bottom_radius = float(_t.fire_drill.radius)
	disc.height = 0.02
	_spot.mesh = disc
	_spot.material_override = Toon.shader("shader_type spatial; render_mode unshaded; void fragment() { vec2 p = UV - 0.5; float r = length(p) * 2.0; float ring = step(0.82, r) + step(0.38, r) * step(r, 0.5); float stripe = step(0.5, fract((p.x + p.y) * 9.0)); vec3 c = mix(vec3(1.0, 0.85, 0.05), vec3(0.05, 0.05, 0.08), stripe); ALBEDO = mix(vec3(0.1, 0.8, 0.35), c, ring); EMISSION = ALBEDO * 0.6; }")
	_spot.position = _spot_at + Vector3(0, 0.02, 0)
	_spot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_main.room.add_child(_spot)
	var sign3 := Label3D.new()
	sign3.text = tr("PU_DRILL_SIGN")
	sign3.font = Ui.BOLD
	sign3.font_size = 60
	sign3.pixel_size = 0.004
	sign3.outline_size = 16
	sign3.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign3.position = Vector3(0, 1.6, 0)
	_spot.add_child(sign3)


func _clear_spot() -> void:
	if _spot != null:
		_spot.queue_free()
		_spot = null


func _drill(delta: float, e: Elf) -> void:
	if _drill_done:
		return
	var here := Vector2(e.global_position.x - _spot_at.x, e.global_position.z - _spot_at.z).length() < float(_t.fire_drill.radius)
	if _taken > 0.0:
		_taken -= delta
		_stand = 0.0
		if _taken <= 0.0:
			_release_kevin()
		return
	if here:
		_stand += delta
		var k := _main.kevin
		if _stand >= float(_t.fire_drill.kevin_at) and not _kevin_used and k.mood == Kevin.Mood.LOITER:
			_kevin_takes_place(e)
		elif _stand >= float(_t.fire_drill.stand):
			_drill_done = true
			_main.events.tell(&"drill_done", e.global_position)
			_main.events.say("PU_DRILL_DONE", 2.0)
			_main.chaos.end_now("fire_drill")
	var sec := ceili(maxf(0.0, float(_t.fire_drill.stand) - _stand))
	if sec != _drill_last_sec:
		_drill_last_sec = sec
		_main.hud.say(tr("PU_DRILL_STAND").format({"n": sec}), 1.2)


## Kevin gets there first, in a manner of speaking: he is dropped on the spot and you are asked to step aside.
func _kevin_takes_place(e: Elf) -> void:
	_kevin_held = true
	_kevin_used = true
	_taken = float(_t.fire_drill.kevin_stays)
	_main.kevin.set_physics_process(false)
	_main.kevin.global_position = _spot_at + Vector3(0.0, 0.05, 0.0)
	var out := (e.global_position - _spot_at)
	out.y = 0.0
	e.shove(out.normalized() * 4.5 if out.length() > 0.01 else Vector3(2, 0, 2))
	_main.events.say("PU_DRILL_KEVIN", 2.2)
	_main._say(_main._line("PU_DRILL_KEVIN_SAYS"))
	_main.events.tell(&"kevin_cuts_in", _spot_at)


func _release_kevin() -> void:
	if _kevin_held and is_instance_valid(_main.kevin):
		_main.kevin.set_physics_process(true)
	_kevin_held = false
	_taken = 0.0


# ---------------------------------------------------------------- mannequin monday

func _mannequin(delta: float, e: Elf) -> void:
	_phase -= delta
	if _phase <= 0.0:
		_freeze = not _freeze
		_phase = float(_t.mannequin.freeze) if _freeze else float(_t.mannequin.thaw)
		_moved = false
		_ui.chill(_freeze)
		if _freeze:
			_ui.big(tr("PU_FREEZE"), Color("bfe8ff"), float(_t.mannequin.freeze))
			_main.events.tell(&"freeze", e.global_position)
		else:
			_ui.big(tr("PU_THAW"), Color("ffffff"), 1.0)
	if _freeze and not _moved and _phase < float(_t.mannequin.freeze) - float(_t.mannequin.grace):
		if Vector2(e.velocity.x, e.velocity.z).length() > float(_t.mannequin.moved_speed) and not e.is_down():
			_moved = true
			_main.events.tell(&"mannequin_moved", e.global_position)
			_main.events.say("PU_MANNEQUIN_CAUGHT", 1.6)


# ---------------------------------------------------------------- low ceiling

func _lower_ceiling() -> void:
	_ceiling = MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = Vector3(Room.HALF.x * 2.0, 0.08, Room.HALF.y * 2.0)
	_ceiling.mesh = b
	_ceiling.material_override = Toon.mat(Color("b9b5a6"))
	_ceiling.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ceiling.position.y = 3.37
	_main.room.add_child(_ceiling)
	_ceiling_goal = _main.data.tuning.elf.eye_height * float(_t.low_ceiling.crouch) + float(_t.low_ceiling.above)
	_body.set_source(&"ceiling", {"size": float(_t.low_ceiling.crouch), "pace": float(_t.low_ceiling.pace)})
	_body.apply(_main.elf)


func _ceiling_step(delta: float, _e: Elf) -> void:
	if _ceiling == null:
		return
	var speed := float(_t.low_ceiling.speed)
	_ceiling.position.y = move_toward(_ceiling.position.y, _ceiling_goal, speed * delta)
	if is_equal_approx(_ceiling.position.y, _ceiling_goal) and not _ceiling.has_meta(&"bonked"):
		_ceiling.set_meta(&"bonked", true)
		_main.events.tell(&"ceiling_bonk", _main.elf.global_position)
		_main.elf.shake()


# ---------------------------------------------------------------- shared

func _resume_music() -> void:
	if _main.shift.state == Shift.State.WORKING and not _main.hud.popup.visible:
		_main.sound.music(_music if _music != "" else ("coal" if _main.shift.mine else str(mini(_main.career.day, 4))), _main.shift.time_left() <= float(_main.data.tuning.shift.last_call))
	_music = ""


func _physics_process(delta: float) -> void:
	if not _on.is_empty():
		tick(delta)
