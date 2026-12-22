class_name BigSanta
extends Node
## HR has run out of warnings. Santa, who sleeps upstairs one night a year and has just lost it, snores no more, stomps down,
## goes through the wall, picks you up, carries you across the North Pole to the Naughty Wing, throws you in a cell and feeds you
## charcoal until the screen goes dark. Then a notice, and RESTART. A feature: setup(main), start(day), stop().
## `go(reason)` starts it ("shooting" or "shot_hr"). Events: santa_wakes, santa_breaks_in, santa_grabs, santa_dungeon, santa_feeds,
## game_over. About 45 seconds, skippable (hold the use action) from the second time you see it. Design: design/gdd/big-santa.md

const REASONS := ["shooting", "shot_hr"]
const KEVIN_SPOT := Vector3(1.4, 0.05, -1.1)         ## under the bench
const WALL_LOOK := Vector3(2.2, 2.0, 4.6)            ## where the ceiling is about to come from
const SPOON := 1.9                                   ## from his fist to the middle of the bowl
const MOUTH := Vector3(0.0, 1.3, 0.5)                ## your eyes in the cell at dinner time, close to the hatch
## One spoonful: [share of the gap, where the bowl is in the cell, how much the handle slopes]. Bucket, hatch, mouth, tip, out, bucket.
const SPOONFUL := [
	[0.0, Vector3(0.0, 0.5, 3.0), -0.55], [0.12, Vector3(0.0, 0.62, 3.0), -0.4], [0.28, Vector3(0.0, 1.28, 2.45), -0.04],
	[0.5, Vector3(0.0, 1.17, 1.12), 0.0], [0.6, Vector3(0.0, 1.2, 1.02), -0.12], [0.7, Vector3(0.0, 1.18, 1.2), 0.0],
	[0.86, Vector3(0.0, 1.28, 2.5), -0.04], [1.0, Vector3(0.0, 0.5, 3.0), -0.55]]
const CELL_AT := Vector3(600.0, 0.0, 0.0)            ## the Naughty Wing is a long way away, and a little to the left

var active := false:                                 ## the sequence is running; the room is not yours
	set(v):
		active = v
		if main != null:
			main.away = v
var phase := &""                                     ## wake, smash, grab, carry, cell, feed, over, or "" when idle
var reason := ""
var charcoal := 0                                    ## lumps eaten so far
var shots := 0                                       ## rounds fired this career; the guns set it, the notice reads it
var seen := false                                    ## has a player watched it all before (saved next to the career)
var main: Main

var _t: Dictionary
var _ui: SantaUi
var _audio: SantaAudio
var _rig: SantaRig
var _wreck: SantaWreck
var _world: SantaWorld
var _dungeon: SantaDungeon
var _cam: Camera3D
var _snow: CPUParticles3D
var _dust: CPUParticles3D
var _blow: CPUParticles3D
var _glow: OmniLight3D
var _lamp: OmniLight3D                               ## a light on the camera, so a face in the dark has a face
var _spoon: Node3D
var _fingers: SantaFingers
var _saved := {}
var _cues: Array[Dictionary] = []
var _pt := 0.0                                       ## seconds into this phase (scaled)
var _skip_hold := 0.0
var _shake := 0.0
var _fov := 78.0
var _sway := 0.0
var _sway_phase := 0.0
var _bulbs: Array[Array] = []
var _kevin_hiding := false
var _quiet_others := false
var _snore: AudioStreamPlayer
var _rng := RandomNumberGenerator.new()
var _aim := Vector3.ZERO                             ## what the camera is looking at
var _aim_rate := 3.0
var _walk_from := Vector3.ZERO
var _walk_to := Vector3.ZERO
var _grab := {}
var _elapsed := 0.0
var _reduced := false
var _skipped := false


func setup(m: Main) -> void:
	main = m
	_t = m.data.tuning.santa
	_rng.randomize()
	_ui = SantaUi.new()
	add_child(_ui)
	_ui.setup(main._line)
	_audio = SantaAudio.new()
	add_child(_audio)
	_load()
	main.sound.register({}, {}, ["music_dungeon"])


func start(_day: int) -> void:
	pass


## Leaving the building or the shift: whatever is happening stops and the room is as it was.
func stop() -> void:
	if _quiet_others:
		return
	if active or _wreck != null:
		_end()


# ---------------------------------------------------------------- saved flag

func _save_path() -> String:
	return main.save_path.get_basename() + ".santa.json"


func _load() -> void:
	seen = false
	var path := _save_path()
	if not FileAccess.file_exists(path):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if parsed is Dictionary and (parsed as Dictionary).get("seen") is bool:
		seen = (parsed as Dictionary).seen


func _save_flag() -> void:
	var f := FileAccess.open(_save_path(), FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"seen": seen}))


# ---------------------------------------------------------------- starting it

## Start now. False when it is already running, on the title screen or on the moon.
func go(why: String) -> bool:
	if active or main == null or not main.playing or main.away:
		return false
	reason = why if why in REASONS else "shooting"
	_reduced = bool(main.data.tuning.fx.reduced_motion)
	charcoal = 0
	_skipped = false
	_build()
	_quiet_others = true
	main._stop_shift()
	_quiet_others = false
	_keep()
	main._briefing.clear()
	main.shift.abandon()
	main.set_physics_process(false)
	main.magic.process_mode = Node.PROCESS_MODE_DISABLED
	main.wind_up.process_mode = Node.PROCESS_MODE_DISABLED
	main.elf.frozen = true
	main.hud.visible = false
	main.sound.hush()
	active = true
	_wreck.prepare(main.room)
	_cam.global_transform = main.elf.camera.global_transform
	_cam.make_current()
	_aim = _cam.global_position + (-_cam.global_basis.z) * 3.0
	_enter(&"wake")
	return true


## What the sequence will bend, so it can all be put back.
func _keep() -> void:
	var e := main.elf
	var we := _env()
	_saved = {"pos": e.global_position, "yaw": e.rotation.y, "pitch": e.camera.get_parent().rotation.x, "frozen": e.frozen, "pull": e.pull, "pace": e.pace,
		"hud": main.hud.visible, "mood": main.room._mood, "bg": we.background_mode, "sky": we.sky, "fog": we.fog_enabled, "fog_color": we.fog_light_color,
		"fog_density": we.fog_density, "kevin_pos": main.kevin.global_position, "kevin_rot": main.kevin.rotation.y, "sun": main.room._sun.light_energy,
		"sun_color": main.room._sun.light_color, "shadow_mode": main.room._sun.directional_shadow_mode,
		"shadow_dist": main.room._sun.directional_shadow_max_distance, "fov": e.camera.fov}


func _env() -> Environment:
	for c in main.room.get_children():
		if c is WorldEnvironment:
			return (c as WorldEnvironment).environment
	return null


## Things that exist only while it runs: built on the way in, freed on the way out.
func _build() -> void:
	if _wreck != null:
		return
	_wreck = SantaWreck.new()
	_wreck.cap = int(_t.debris.cap)
	_wreck.life = float(_t.debris.life)
	_wreck.reduced = _reduced
	add_child(_wreck)
	_cam = Camera3D.new()
	_cam.fov = _fov
	_cam.near = 0.05
	_cam.far = 700.0
	add_child(_cam)
	Toon.ink(_cam)
	_snow = _particles(Vector3(0, 3.0, 0), Vector3(16, 6, 16), 300, 5.0, Vector3(0.6, -1.4, 0.3), 0.05, Color("f4f8ff"), Vector2(0.06, 0.06))
	_snow.reparent(_cam, false)
	_snow.emitting = false
	_dust = _particles(Vector3.ZERO, Vector3(3.0, 0.1, 3.0), 50, 2.4, Vector3(0, -0.6, 0), 0.03, Color("d8d2c4"), Vector2(0.06, 0.06))
	_dust.emitting = false
	_dust.one_shot = true
	_blow = _particles(Vector3(WALL_LOOK.x, 1.8, 4.9), Vector3(0.2, 1.8, 2.4), 260, 2.6, Vector3(0, -0.5, -1.0), 1.0, Color("f4f8ff"), Vector2(0.07, 0.07))
	_blow.emitting = false
	_glow = OmniLight3D.new()
	_glow.position = Vector3(WALL_LOOK.x, 2.6, 2.4)
	_glow.light_color = Color("bcd0ff")
	_glow.light_energy = 0.0
	_glow.omni_range = 11.0
	add_child(_glow)
	_lamp = OmniLight3D.new()
	_lamp.light_color = Color("ffe8d0")
	_lamp.omni_range = 9.0
	_lamp.light_energy = 0.0
	_lamp.light_cull_mask = 0xFFFFFFFF & ~SantaFingers.LAYER
	_cam.add_child(_lamp)


## The night outside and the giant: the heavy part, built while the room holds its breath.
func _late() -> void:
	if _world != null:
		return
	_world = SantaWorld.new()
	add_child(_world)
	_world.build_outside(_rng)
	_rig = SantaRig.new()
	_rig.visible = false
	add_child(_rig)
	_rig.load_model()
	_rig.reduced = _reduced


## A white dot that fades out towards its edge.
func _soft_dot() -> GradientTexture2D:
	var g := Gradient.new()
	g.colors = PackedColorArray([Color.WHITE, Color.WHITE, Color(1, 1, 1, 0)])
	g.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	return t


## Soft round puffs or snow: a particle system without textures to import.
func _particles(at: Vector3, box: Vector3, amount: int, life: float, gravity: Vector3, speed: float, color: Color, size: Vector2) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.position = at
	p.amount = amount
	p.lifetime = life
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = box
	p.gravity = gravity
	p.initial_velocity_min = speed * 0.5
	p.initial_velocity_max = speed * 1.5
	p.direction = gravity.normalized() if gravity.length() > 0.01 else Vector3.UP
	p.spread = 25.0
	p.local_coords = false
	var q := QuadMesh.new()
	q.size = size
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.albedo_color = color
	m.vertex_color_use_as_albedo = true      # or the fade below does nothing
	m.albedo_texture = _soft_dot()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	q.material = m
	p.mesh = q
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.9), Color(1, 1, 1, 0.0)])
	g.offsets = PackedFloat32Array([0.0, 0.15, 1.0])
	p.color_ramp = g
	add_child(p)
	return p


# ---------------------------------------------------------------- the clock

func _enter(p: StringName) -> void:
	phase = p
	_pt = 0.0
	_cues.clear()
	call("_enter_" + String(p))


func _cue(at: float, fn: Callable) -> void:
	_cues.append({"at": at, "fn": fn, "done": false})


func _process(delta: float) -> void:
	if not active:
		return
	main.idle = 0.0
	main.hud.visible = false
	main.set_physics_process(false)
	var dt := delta * float(_t.speed)
	_pt += dt
	_elapsed += dt
	_watch_skip(delta)
	call("_tick_" + String(phase), dt)
	for c in _cues:
		if not c.done and _pt >= float(c.at):
			c.done = true
			(c.fn as Callable).call()
	_camera_fx(delta)
	_sway_lights(delta)
	_kevin_tick(dt)
	if _rig != null and _rig.visible:
		_rig.talk = (0.5 + 0.5 * sin(_elapsed * 17.0)) * 0.7 if _audio.speaking else 0.0


func _phase_over(secs: float) -> bool:
	return _pt >= secs


# ---------------------------------------------------------------- skipping

## From the second viewing: hold the use action for a second and a half and it is over.
func _watch_skip(delta: float) -> void:
	if not seen or phase == &"over" or phase == &"":
		_ui.skip(false)
		return
	if Input.is_action_pressed(&"use"):
		_skip_hold += delta
	else:
		_skip_hold = maxf(0.0, _skip_hold - delta * 2.0)
	_ui.skip(true, _skip_hold / float(_t.skip_hold), tr("SANTA_SKIP"))
	if _skip_hold >= float(_t.skip_hold):
		skip()


## Straight to the notice. Public so a test can do what a held button does.
func skip() -> void:
	if not active or phase == &"over":
		return
	_skipped = true
	_audio.stop_all()
	main.sound.music("")
	_ui.skip(false)
	charcoal = maxi(charcoal, int(_t.feed.lumps) if phase != &"feed" else charcoal)
	_to_over()


# ---------------------------------------------------------------- words

## Subtitle and deep voice for a line, for as long as it takes to read it.
func _speak(text: String, pitch := 0.46) -> void:
	var secs := clampf(1.6 + text.length() * 0.04, 2.5, 6.0)
	_ui.say(text, secs)
	_audio.say(text, pitch, secs)


# ---------------------------------------------------------------- the camera

## Look at a point, gently.
func _aim_at(dt: float) -> void:
	var from := _cam.global_position
	var dir := _aim - from
	if dir.length() < 0.01:
		return
	var want := Basis.looking_at(dir.normalized(), Vector3.UP)
	_cam.global_basis = _cam.global_basis.slerp(want, 1.0 - exp(-_aim_rate * dt)).orthonormalized()


func _camera_fx(delta: float) -> void:
	_shake = maxf(0.0, _shake - delta * 1.6)
	if _cam == null:
		return
	if _reduced or _shake <= 0.0:
		_cam.h_offset = 0.0
		_cam.v_offset = 0.0
		_cam.fov = lerpf(_cam.fov, _fov, 1.0 - exp(-6.0 * delta))
		return
	_cam.h_offset = _rng.randf_range(-1.0, 1.0) * _shake * 0.1
	_cam.v_offset = _rng.randf_range(-1.0, 1.0) * _shake * 0.1
	_cam.fov = lerpf(_cam.fov, _fov + _shake * 4.0, 1.0 - exp(-10.0 * delta))


func _jolt(amount: float) -> void:
	if not _reduced:
		_shake = maxf(_shake, amount)


# ---------------------------------------------------------------- the room, afraid

func _sway_lights(delta: float) -> void:
	_sway = maxf(0.0, _sway - delta * 0.35)
	_sway_phase += delta
	if _bulbs.is_empty():
		return
	for i in _bulbs.size():
		var o: Variant = _bulbs[i][0]
		if not is_instance_valid(o) or (o as Node3D).get_parent() != main.room:
			continue
		var b := o as Node3D
		var base: Vector3 = _bulbs[i][1]
		var amp := 0.0 if _reduced else _sway
		b.position = base + Vector3(sin(_sway_phase * 2.4 + i * 0.5) * 0.09 * amp, -absf(sin(_sway_phase * 2.4 + i * 0.5)) * 0.05 * amp, 0.0)


func _find_bulbs() -> void:
	_bulbs.clear()
	for c in main.room.get_children():
		if c is MeshInstance3D and (c as MeshInstance3D).mesh is SphereMesh and (c as MeshInstance3D).scale.x < 0.12 and (c as Node3D).position.y > 2.5:
			_bulbs.append([c, (c as Node3D).position])


func _kevin_tick(dt: float) -> void:
	if not _kevin_hiding:
		return
	var k := main.kevin
	var to := KEVIN_SPOT - k.global_position
	to.y = 0.0
	if to.length() > 0.08:
		k.global_position += to.normalized() * minf(to.length(), 4.5 * dt)
		k.rotation.y = lerp_angle(k.rotation.y, atan2(to.x, to.z), 0.2)
	var body: Node3D = k._body
	body.scale.y = move_toward(body.scale.y, 0.55, dt * 2.0)
	body.position.x = 0.0 if _reduced else sin(_elapsed * 38.0) * 0.012


func _hide_kevin() -> void:
	main.kevin.process_mode = Node.PROCESS_MODE_DISABLED
	_kevin_hiding = true
	_ui.caption(tr("SANTA_KEVIN"), 3.4)


# ---------------------------------------------------------------- 1. WAKE

func _enter_wake() -> void:
	var w: Dictionary = _t.wake
	_audio.prewarm()
	main.events.tell(&"santa_wakes", main.elf.global_position, {"reason": reason})
	_find_bulbs()
	_snore = _audio.play("santa_snore", -2.0, 0.9)
	_ui.caption(tr("SANTA_CAP_SNORE"), float(w.snore_cut))
	_aim_rate = 1.1
	_aim = WALL_LOOK
	_cue(float(w.snore_cut), func() -> void:
		_snore.stop()
		_ui.caption(tr("SANTA_CAP_SILENCE"), 1.8))
	_cue(float(w.creak), func() -> void:
		_late()
		_audio.play("santa_creak", -2.0)
		_ui.caption(tr("SANTA_CAP_CREAK"), 2.4)
		_dust_at(_cam.global_position))
	_cue(float(w.caps), func() -> void:
		_ui.panic(true, "SANTA_CHAT_WAKE", 10))
	_cue(float(w.kevin), func() -> void:
		_hide_kevin()
		_aim = KEVIN_SPOT + Vector3(0, 0.6, 0)          # you look, as anybody would
		_aim_rate = 2.4)
	_cue(float(w.whisper), func() -> void:
		_aim = WALL_LOOK
		_aim_rate = 1.6
		_whisper())
	var n := 0
	for at: float in w.steps:
		var k := float(n)
		_cue(at, func() -> void: _step(k))
		n += 1
	_cue(float(w.dim), func() -> void:
		main.room.mood(&"blackout")
		_audio.play("power_down", -3.0)
		_ui.caption(tr("SANTA_CAP_POWER"), 2.0))
	_cue(float(w.crack), func() -> void:
		_audio.play("santa_step", 2.0, 0.7)
		_audio.play("santa_creak", 0.0, 1.3)
		_jolt(1.4)
		_sway = 1.2
		_ui.caption(tr("SANTA_CAP_CRACK"), 1.6))


func _whisper() -> void:
	var text := main._line("SANTA_G_WHISPER")
	_ui.say(tr("SANTA_WHISPER_TAG") + text, 4.0)
	main.sound._mouth.volume_db = -14.0
	main.sound.speak(text)


## One huge footstep, each one closer.
func _step(k: float) -> void:
	_audio.play("santa_step" if int(k) % 2 == 0 else "santa_step_2", -6.0 + k * 2.5, 1.0 - k * 0.03)
	_jolt(0.35 + k * 0.28)
	_sway = 0.4 + k * 0.3
	_dust_at(Vector3(_cam.global_position.x + _rng.randf_range(-1, 1), 0, _cam.global_position.z + _rng.randf_range(-1, 1)))
	if k < 3.0:
		_ui.caption(tr("SANTA_CAP_STEP_%d" % (int(k) + 1)), 1.4)


func _dust_at(at: Vector3) -> void:
	_dust.global_position = Vector3(at.x, 3.3, at.z)
	_dust.restart()
	_dust.emitting = true
	_audio.play("santa_dust", -8.0)


func _tick_wake(dt: float) -> void:
	_aim_at(dt)
	if _phase_over(float(_t.wake.len)):
		_enter(&"smash")


# ---------------------------------------------------------------- 2. BREAK IN

func _enter_smash() -> void:
	var s: Dictionary = _t.smash
	_late()
	_rig.visible = true
	_rig.anger = 1.0
	_rig.stride = 0.0
	_rig.crouch = 0.25
	var player := main.elf.global_position
	var dir := Vector3(WALL_LOOK.x - player.x, 0, 4.6 - player.z)
	dir = dir.normalized() if dir.length() > 0.1 else Vector3(0, 0, 1)
	_walk_from = Vector3(WALL_LOOK.x, 0.0, 14.0)
	_walk_to = player + dir * float(_t.grab.stop_at)
	_place(_walk_from, PI)
	_rig.stride = 1.0
	_cue(float(s.hit), func() -> void: _smash())
	_cue(float(s.roar), func() -> void:
		_audio.play("santa_roar", 3.0)
		_rig.open_jaw = 1.0
		_rig.look = Vector2(0, -0.45)
		_jolt(1.0)
		_speak(main._line("SANTA_BREAK_" + reason.to_upper()), 0.45))
	_cue(float(s.roar) + 1.1, func() -> void:
		_rig.open_jaw = 0.0
		_rig.look = Vector2.ZERO)
	_ui.say("", 0.0)


func _smash() -> void:
	_sway = 0.0
	for b in _bulbs:
		if is_instance_valid(b[0]) and (b[0] as Node3D).get_parent() == main.room:
			(b[0] as Node3D).position = b[1]
	var n := _wreck.smash(int(_t.debris.chunks))
	_wreck.props(int(_t.debris.props))
	_wreck.fling_toys()
	var env := _env()
	env.background_mode = Environment.BG_SKY
	env.sky = _world.sky()
	_world.outside.visible = true
	_world.roof.visible = false
	_glow.light_energy = 2.0
	main.room._sun.light_energy = 1.1
	main.room._sun.light_color = Color("b4c6ff")
	main.room._sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	main.room._sun.directional_shadow_max_distance = 80.0
	_blow.emitting = true
	_burst(Vector3(WALL_LOOK.x, 1.7, 4.7), 36, 1.1)
	_audio.play("santa_crash", 4.0)
	_audio.play("santa_creak", -2.0, 0.6)
	_jolt(3.0)
	_cam.fov = _fov + 14.0
	_ui.big(tr("SANTA_STAMP_WOKE"), Desk.STAMP_RED, 2.2)
	_ui.panic(true, "SANTA_CHAT_BREAK", 8)
	main.events.tell(&"santa_breaks_in", Vector3(WALL_LOOK.x, 1.7, 4.7), {"chunks": n, "reason": reason})
	main.hud.chat.react("SANTA_CHAT_BREAK", 3, 20000)


func _burst(at: Vector3, amount: int, size: float) -> void:
	var p := _particles(at, Vector3(1.8, 1.4, 0.4), amount, 3.5, Vector3(0, -0.2, -0.3), 3.0, Color("cfc8b8"), Vector2(size, size))
	p.one_shot = true
	p.explosiveness = 0.9
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.5
	p.emitting = true
	get_tree().create_timer(5.0).timeout.connect(p.queue_free)


func _place(at: Vector3, yaw: float) -> void:
	_rig.position = at
	_rig.rotation.y = yaw


func _tick_smash(dt: float) -> void:
	var s: Dictionary = _t.smash
	var hit := float(s.hit)
	var roar := float(s.roar)
	var u := 0.0
	if _pt < hit:
		u = 0.0
		_rig.position = _walk_from.lerp(Vector3(WALL_LOOK.x, 0, 6.0), clampf(_pt / hit, 0.0, 1.0))
	elif _pt < roar:
		u = (_pt - hit) / (roar - hit) * 0.45
	elif _pt < roar + 1.1:
		u = 0.45
	else:
		u = 0.45 + 0.55 * clampf((_pt - roar - 1.1) / maxf(0.1, float(s.len) - roar - 1.1), 0.0, 1.0)
	if _pt >= hit:
		var from := Vector3(WALL_LOOK.x, 0, 6.0)
		var pos := from.lerp(_walk_to, u)
		_rig.position = pos
		_rig.rotation.y = lerp_angle(_rig.rotation.y, atan2(_walk_to.x - from.x, _walk_to.z - from.z) + PI, 0.1)
	_rig.stride = 1.0 if (_pt < roar or _pt > roar + 1.1) else 0.0
	_rig.crouch = lerpf(0.25, 0.8, smoothstep(hit, hit + 0.8, _pt))
	_rig.lean = 0.0
	if int(_pt * 3.0) != int((_pt - dt) * 3.0) and _pt > hit:
		_wreck.knock_ceiling(_rig.position)
		_wreck.knock_ceiling(Vector3(_rig.face().x, 0, _rig.face().z))
	if _pt > hit and int(_pt * 1.6) != int((_pt - dt) * 1.6) and _rig.stride > 0.0:
		_audio.play("santa_step", 1.0, 0.8)
		_jolt(1.0)
	_aim = _rig.to_global(Vector3(0, 3.0 if _pt > hit else 2.2, 0)) if _pt > hit else Vector3(WALL_LOOK.x, 2.4, 4.6)
	_aim_rate = 4.0 if _pt > hit else 1.4
	_aim_at(dt)
	if _phase_over(float(s.len)):
		_enter(&"grab")


# ---------------------------------------------------------------- 3. GRAB

## Where the camera is while he holds you, measured from his feet: at his side, low, in his fist.
const SIDE := Vector3(-2.1, 1.5, -0.3)
## In front of his face, for the moment he looks at you.
const FACE_VIEW := Vector3(0.1, 4.75, 3.4)


## The camera at a point fixed to him, bobbing as he does.
func _held(local: Vector3) -> Vector3:
	return _rig.to_global(local + _rig.bob())


func _enter_grab() -> void:
	var g: Dictionary = _t.grab
	var eye := _cam.global_position
	var from := _rig.position
	var yaw := atan2(eye.x - from.x, eye.z - from.z)
	var basis := Basis(Vector3.UP, yaw)
	var palm: Array = g.reach_palm
	_grab = {"from": from, "yaw": _rig.rotation.y, "face": yaw, "eye": eye,
		"spot": Vector3(eye.x, 0.0, eye.z) - basis * Vector3(float(palm[0]), 0.0, float(palm[1]))}
	_fingers = SantaFingers.new()
	_cam.add_child(_fingers)
	_lamp.light_energy = 1.0
	_cue(float(g.line_at), func() -> void:
		_speak(main._line("SANTA_GRAB_" + reason.to_upper()), 0.44)
		_audio.play("santa_grunt", 0.0, 0.8))
	_cue(float(g.close_at), func() -> void:
		_audio.play("santa_grunt", -2.0, 1.1)
		_audio.play("santa_lift", -2.0)
		_ui.caption(tr("SANTA_CAP_LIFT"), 2.0)
		_jolt(1.0)
		main.events.tell(&"santa_grabs", _cam.global_position, {"reason": reason}))


func _tick_grab(dt: float) -> void:
	var g: Dictionary = _t.grab
	var reach := float(g.reach_at)
	var close := float(g.close_at)
	var lift := float(g.lift_at)
	var arm: Dictionary = _rig.arms.r
	var walk := smoothstep(0.0, reach, _pt)
	_rig.position = (_grab.from as Vector3).lerp(_grab.spot, walk)
	_rig.rotation.y = lerp_angle(float(_grab.yaw), float(_grab.face), smoothstep(0.0, 0.7, walk))
	_rig.stride = 1.0 - smoothstep(reach - 1.0, reach, _pt)
	_rig.crouch = lerpf(0.8, float(g.crouch), smoothstep(0.0, reach, _pt))
	_rig.lean = 0.0
	var raise := smoothstep(reach - 1.1, reach, _pt)
	arm.sh = Vector3(float(g.reach_sh) * raise, 0.0, 0.1 * raise)
	arm.el = float(g.reach_el) * raise
	arm.roll = Vector3(0.0, float(g.roll) * raise, 0.0)
	arm.fist = lerpf(0.1, 0.9, smoothstep(close, close + 0.5, _pt))
	arm.swing = 1.0 - raise
	(_rig.arms.l as Dictionary).swing = 1.0 - raise
	_fingers.closed = smoothstep(close, close + 0.7, _pt)
	_fingers.tremble = 1.0 if _pt > close + 0.7 and not _reduced else 0.0
	var u := smoothstep(lift, lift + 1.4, _pt)
	var face_at := _held(FACE_VIEW)
	if _pt < lift:
		_aim = _rig.to_global(Vector3(0, 2.4 if _pt > reach else 3.0, 0))
	else:
		_cam.global_position = (_grab.eye as Vector3).lerp(face_at, u) + Vector3(0, sin(u * PI) * 0.4, 0)
		_aim = _rig.face()
	_aim_rate = 3.5 if _pt < lift else 6.0
	_aim_at(dt)
	_rig.look = Vector2(0.0, 0.25 * u)
	if int(_pt * 2.0) != int((_pt - dt) * 2.0) and _rig.stride > 0.5:
		_audio.play("santa_step", 0.0, 0.85)
		_jolt(0.8)
	if _phase_over(float(g.len)):
		_enter(&"carry")


# ---------------------------------------------------------------- 4a. CARRY

func _enter_carry() -> void:
	var c: Dictionary = _t.carry
	_grab = {"at": _rig.position, "yaw": _rig.rotation.y, "from": _cam.global_position, "look": _cam.global_basis}
	_world.roof.visible = true
	_lamp.light_energy = 0.0
	main.room.mood(&"normal")
	main.sound.music("")
	_audio.loop("music_santa_wind", -7.0)
	_snow.emitting = true
	_ui.panic(false, "")
	_ui.say("", 0.0)
	_audio.play("santa_whoosh", -4.0)
	_cue(float(c.line_at), func() -> void: _speak(main._line("SANTA_CARRY")))
	_cue(float(c.gate_at), func() -> void:
		_ui.big(tr("SANTA_STAMP_GATE"), Desk.STAMP_RED, 2.0)
		_audio.play("santa_hohoho", -2.0)
		_ui.say(tr("SANTA_HO"), 3.0))
	_cue(float(c.len) - 0.9, func() -> void: _ui.black(1.0, 0.8))


func _tick_carry(dt: float) -> void:
	var c: Dictionary = _t.carry
	var turn := smoothstep(0.0, 1.3, _pt)
	_rig.rotation.y = lerp_angle(float(_grab.yaw), 0.0, turn)
	var from: Vector3 = _grab.at
	var hole := Vector3(WALL_LOOK.x, 0.0, 4.4)
	var along := maxf(0.0, _pt - 1.1) * float(c.speed)
	_rig.position = from.lerp(hole, smoothstep(0.0, 1.5, _pt)) if _pt < 1.5 else hole + Vector3(0, 0, along)
	_rig.stride = smoothstep(0.8, 1.6, _pt)
	_rig.crouch = lerpf(float(_t.grab.crouch), 0.5 if _rig.position.z < 6.5 else 0.0, smoothstep(0.0, 1.5, _pt))
	var arm: Dictionary = _rig.arms.r
	var drop := smoothstep(0.0, 1.0, _pt)
	arm.sh = Vector3(lerpf(float(_t.grab.reach_sh), 0.2, drop), 0.0, lerpf(0.1, -0.05, drop))
	arm.el = lerpf(float(_t.grab.reach_el), -0.2, drop)
	arm.swing = 0.0
	_fingers.tremble = 1.0 if not _reduced else 0.0
	# dragged along at his side, looking back at the workshop as it shrinks, then turned round for the gate
	var side := _held(SIDE)
	var carried := smoothstep(0.0, 1.4, _pt)
	_cam.global_position = (_grab.from as Vector3).lerp(side, carried)
	var ahead := smoothstep(float(c.gate_at) - 1.5, float(c.gate_at), _pt)
	var back := Vector3(WALL_LOOK.x, 2.2, -6.0)
	var gate := _rig.position + Vector3(0, 6.0, 30.0)
	var look_at := back.lerp(gate, ahead)
	_aim = look_at if _pt > 0.6 else _rig.face()
	_aim_rate = 4.0 if _pt > 0.6 else 6.0
	_aim_at(dt)
	if int(_pt * 1.9) != int((_pt - dt) * 1.9) and _rig.stride > 0.5:
		_audio.play_at("santa_step", Vector3(_rig.position.x, 0, _rig.position.z), -4.0, 0.9)
		_jolt(0.45)
	if _phase_over(float(c.len)):
		_enter(&"cell")


# ---------------------------------------------------------------- 4b. THE CHRISTMAS DUNGEON

func _enter_cell() -> void:
	var c: Dictionary = _t.cell
	main.events.tell(&"santa_dungeon", CELL_AT, {"reason": reason})
	_audio.quiet("music_santa_wind", 0.3)
	_snow.emitting = false
	_blow.emitting = false
	_world.outside.visible = false
	if _dungeon == null:
		_dungeon = SantaDungeon.new()
		_dungeon.reduced = _reduced
		_dungeon.position = CELL_AT
		add_child(_dungeon)
		_dungeon.build()
	main.room._sun.visible = false
	_cam.environment = _dungeon.env
	_lamp.light_energy = 0.15
	_dungeon.slam(0.0)
	_dungeon.slot(0.0)
	_audio.loop("music_santa_cell", -8.0)
	main.sound.music("dungeon")
	_rig.visible = true
	_rig.crouch = 0.0
	_rig.lean = 0.0
	_rig.stride = 1.0
	_rig.look = Vector2.ZERO
	_rig.open_jaw = 0.0
	_thrown = false
	_leaving = false
	_place(CELL_AT + Vector3(-13.0, 0.0, 3.7), PI / 2.0)
	var arm: Dictionary = _rig.arms.r
	arm.sh = Vector3(0.2, 0.0, -0.05)
	arm.el = -0.2
	arm.swing = 0.0
	_cam.global_position = _held(Vector3(-1.4, 2.4, 0.4))
	_ui.black(0.0, 0.9)
	_ui.big(tr("SANTA_STAMP_WING"), Desk.STAMP_RED, 2.2)
	_cue(0.5, func() -> void: _speak(main._line("SANTA_THROW")))
	_cue(float(c.throw_at), func() -> void: _throw())
	_cue(float(c.slam_at), func() -> void:
		_audio.play("santa_bars", 2.0)
		_jolt(1.4)
		_ui.caption(tr("SANTA_CAP_BARS"), 2.0))
	_cue(float(c.keys_at), func() -> void:
		_audio.play("santa_keys", -2.0)
		_ui.caption(tr("SANTA_CAP_KEYS"), 2.6)
		_leaving = true)
	_cue(float(c.line_at), func() -> void: _speak(main._line("SANTA_SLAM")))
	_cue(float(c.drip_at), func() -> void:
		_audio.play("santa_drip", -6.0)
		_audio.play("santa_chains", -10.0))
	_cue(float(c.len) - 1.0, func() -> void: _ui.black(1.0, 0.9))


var _thrown := false
var _leaving := false
var _throw_t := 0.0
var _throw_from := Vector3.ZERO
var _rest_pos := Vector3.ZERO
var _tumble := Vector3.ZERO


func _throw() -> void:
	_thrown = true
	_throw_t = 0.0
	_throw_from = _cam.global_position
	_rest_pos = CELL_AT + Vector3(-0.2, 0.42, -0.9)
	_tumble = Vector3(_rng.randf_range(-3, 3), _rng.randf_range(-2, 2), _rng.randf_range(-6, 6))
	_audio.play("santa_grunt", 1.0, 0.7)
	_audio.play("santa_whoosh", -2.0, 1.3)
	_rig.arms.r.fist = 0.0


func _tick_cell(dt: float) -> void:
	var c: Dictionary = _t.cell
	var arm: Dictionary = _rig.arms.r
	if not _thrown:
		var walk := smoothstep(0.0, float(c.turn_at), _pt)
		_rig.position = CELL_AT + Vector3(lerpf(-13.0, 0.0, walk), 0.0, 3.7)
		var face := lerp_angle(PI / 2.0, PI, smoothstep(float(c.turn_at), float(c.throw_at), _pt))
		_rig.rotation.y = face
		_rig.stride = 1.0 - smoothstep(float(c.turn_at) - 0.4, float(c.turn_at) + 0.3, _pt)
		_cam.global_position = _held(Vector3(-1.4, 2.4, 0.4))
		# carried past the cells: you look about, then at the door
		var fwd := Vector3(sin(face), 0, cos(face))
		var left := Vector3(fwd.z, 0, -fwd.x)
		var glance := sin(clampf(_pt / float(c.turn_at), 0.0, 1.0) * PI) * 1.1
		_aim = _cam.global_position + (fwd + left * glance + Vector3(0, 0.12, 0)).normalized() * 6.0
		_aim_rate = 3.0
		_aim_at(dt)
		_fingers.tremble = 1.0 if not _reduced else 0.0
	else:
		_throw_t += dt
		var flight := float(c.fall_time)
		var u := clampf(_throw_t / flight, 0.0, 1.0)
		var pos := _throw_from.lerp(_rest_pos, u)
		pos.y += sin(u * PI) * float(c.arc)
		_cam.global_position = pos
		_fingers.closed = 1.0 - smoothstep(0.0, 0.45, _throw_t)
		# the arm swings in with the throw and is out again before the door comes down
		arm.sh = Vector3(lerpf(0.2, -1.4, smoothstep(0.0, 0.3, _throw_t) - smoothstep(0.8, 1.6, _throw_t)), 0, 0)
		if u < 1.0:
			if not _reduced:
				_cam.rotation += _tumble * dt * (1.0 - u)
			_cam.global_basis = _cam.global_basis.orthonormalized()
		else:
			if _throw_t - flight < dt * 1.5 and not _grab.has("landed"):
				_grab.landed = true
				_audio.play("santa_thud", 3.0)
				_jolt(2.2)
				_dust_at(CELL_AT + Vector3(-0.2, 0, -0.9))
				_ui.caption(tr("SANTA_CAP_THUD"), 1.6)
			var stand := smoothstep(0.6, 0.6 + float(c.stand_at), _throw_t - flight)
			_cam.global_position = _rest_pos.lerp(CELL_AT + Vector3(-0.2, 1.3, -0.9), stand)
			_aim = CELL_AT + Vector3(0, lerpf(2.0, 2.3, stand), 3.2)
			_aim_rate = 2.5
			_aim_at(dt)
		_rig.stride = 0.0
		_rig.rotation.y = lerp_angle(_rig.rotation.y, PI, 0.1)
		_rig.crouch = lerpf(_rig.crouch, 0.5, 0.05)
	var fall := clampf((_pt - float(c.slam_at)) / 0.16 + 1.0, 0.0, 1.0)       # the door drops, and lands on the clang
	_dungeon.slam(fall * fall)
	if _leaving:
		var k := smoothstep(0.0, 1.0, _pt - float(c.keys_at))
		_rig.rotation.y = lerp_angle(_rig.rotation.y, -PI / 2.0, 0.08)
		_rig.position += Vector3(-1.0, 0, 0) * 2.8 * dt * k
		_rig.stride = k
	if _phase_over(float(c.len)):
		_enter(&"feed")


# ---------------------------------------------------------------- 5. CHARCOAL

func _enter_feed() -> void:
	var f: Dictionary = _t.feed
	_ui.black(0.0, 0.9)
	_audio.play("santa_slot", 0.0)
	_dungeon.slam(1.0)
	_dungeon.slot(0.0)
	_fingers.closed = 0.0
	_rig.visible = true
	_rig.stride = 0.0
	# he squats down beside the hatch to look at you through the bars, spoon in his fist
	_rig.crouch = 1.5
	_rig.lean = 0.45
	_rig.look = Vector2.ZERO
	var at := CELL_AT + Vector3(-1.1, 0.0, 5.35)
	_place(at, atan2(CELL_AT.x + MOUTH.x - at.x, CELL_AT.z + MOUTH.z - at.z))
	_cam.global_position = CELL_AT + MOUTH
	_aim = CELL_AT + Vector3(-0.3, 1.65, 3.0)
	_aim_rate = 2.0
	_cam.look_at(_aim)
	_lamp.light_energy = 0.5
	_spoon = _make_spoon()
	_rig.give(_spoon)
	_offer_t = 0.0
	_spoonful(0.0)
	_ui.tally(true, tr("SANTA_TALLY_HEAD"), 0, tr("SANTA_TALLY").format({"n": 0}))
	_ui.big(tr("SANTA_STAMP_DINNER"), Desk.STAMP_RED, 2.0)
	_ui.caption(tr("SANTA_CAP_SLOT"), 2.0)
	_cue(float(f.slot_at), func() -> void:
		_dungeon.slot(1.0)
		_audio.play("santa_slot", 0.0, 0.9))
	for i in int(f.lumps):
		var k := i
		_cue(float(f.first) + float(f.gap) * k, func() -> void: _offer(k))
		_cue(float(f.first) + float(f.gap) * k + float(f.crunch), func() -> void: _chew(k))
	_cue(float(f.len) - 1.0, func() -> void: _ui.black(1.0, 0.9))


var _offer_t := -1.0


func _offer(k: int) -> void:
	_offer_t = 0.0
	(_spoon.get_node("Lump") as Node3D).visible = true          # fresh out of the bucket
	var text := tr("SANTA_FEED_%d" % (k + 1))
	_ui.say(text, float(_t.feed.gap) + 0.4)
	_audio.say(text, 0.46 if k != 2 else 0.9, float(_t.feed.gap) - 0.2)
	_audio.play("santa_lift", -12.0, 1.4)
	if k == 0:
		main.events.tell(&"santa_feeds", CELL_AT, {"reason": reason})


func _chew(k: int) -> void:
	charcoal = k + 1
	var lump := _spoon.get_node("Lump") as Node3D
	lump.visible = false
	main.comedy.burst(lump.get_child(0).global_position, 14, [Color("040405"), Color("0b0b0e")], 1.3)
	_audio.play("santa_crunch_%d" % (k % 3), 2.0, _rng.randf_range(0.9, 1.1))
	_jolt(1.2)
	_ui.soot(float(charcoal) / float(_t.feed.lumps), 0.5)
	_ui.tally(true, tr("SANTA_TALLY_HEAD"), charcoal, tr("SANTA_TALLY").format({"n": charcoal}))


## A long wooden spoon. Its origin is where he grips it; the bowl is SPOON further on, along +Z.
func _make_spoon() -> Node3D:
	var s := Node3D.new()
	var handle := SantaWorld.cyl(s, 0.05, SPOON + 0.6, Vector3(0, 0, SPOON / 2.0 - 0.3), Color("a8693a"))
	handle.rotation.x = PI / 2.0
	var bowl := SantaWorld.ball(s, Vector3(0.2, 0.07, 0.28), Vector3(0, 0.0, SPOON), Color("a8693a"))
	bowl.name = "Bowl"
	# charcoal: a few chunky black lumps, never round
	var lump := Node3D.new()
	lump.name = "Lump"
	s.add_child(lump)
	for k in 4:
		var m := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radial_segments = 6
		sm.rings = 3
		m.mesh = sm
		m.scale = Vector3(0.12 - k * 0.012, 0.09, 0.13 - k * 0.012)
		m.position = Vector3((k - 1.5) * 0.07, 0.08 + 0.02 * (k % 2), SPOON + (k % 2) * 0.05)
		m.rotation = Vector3(k * 0.7, k * 1.3, k * 0.4)
		m.material_override = Toon.mat(Color("17161a") if k % 2 == 0 else Color("2a2a32"))
		lump.add_child(m)
	return s


func _tick_feed(dt: float) -> void:
	var f: Dictionary = _t.feed
	if _pt >= float(f.first):
		_offer_t += dt
	_spoonful(clampf(_offer_t / float(f.gap), 0.0, 1.0))
	_cam.global_position = _cam.global_position.lerp(CELL_AT + MOUTH, 1.0 - exp(-6.0 * dt))
	_aim_at(dt)
	if _phase_over(float(f.len)):
		_to_over()


## Move his fist so that the bowl is where it belongs at this share of a spoonful.
func _spoonful(share: float) -> void:
	var i := 1
	while i < SPOONFUL.size() - 1 and share > float(SPOONFUL[i][0]):
		i += 1
	var a: Array = SPOONFUL[i - 1]
	var b: Array = SPOONFUL[i]
	var u := smoothstep(float(a[0]), float(b[0]), share)
	var along := Vector3(0.0, lerpf(float(a[2]), float(b[2]), u), -1.0).normalized()
	_rig.hold_at(CELL_AT + (a[1] as Vector3).lerp(b[1], u) - along * SPOON, along)


# ---------------------------------------------------------------- 6. GAME OVER

func _tick_over(_dt: float) -> void:
	pass



func _to_over() -> void:
	_cues.clear()
	phase = &"over"
	_ui.skip(false)
	_ui.say("", 0.0)
	_ui.caption("", 0.0)
	_ui.tally(false)
	_ui.panic(false, "")
	_ui.black(1.0, 0.0)
	if _rig != null:
		_rig.visible = false
	seen = true
	_save_flag()
	var facts := {"reason": reason, "shipped": main.career.shipped, "aura": main.aura.total, "rank": main.aura.rank(), "week": main.career.week, "day": main.career.day,
		"writeups": main.career.writeups, "wallet": _wallet(), "charcoal": charcoal, "shots": shots, "skipped": _skipped}
	main.events.tell(&"game_over", Vector3.ZERO, facts)
	_audio.stop_all()
	main.sound.music("")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	SantaOver.build(main.menu, main.menu.open_screen("santa_over", 0.0), facts, restart)


func _wallet() -> int:
	if main.progress != null and "ledger" in main.progress and main.progress.ledger != null:
		return int(main.progress.ledger.wallet)
	return 0


## The one button. The career, the wallet and the tools are gone; the building is put back by the time the title is up.
func restart() -> void:
	if main.modes != null and main.modes.solo():
		stop()
		main.to_title()
		return
	var fresh := main == get_tree().current_scene
	main.start_over()
	if fresh:
		Main._kept_save = main.save_path
		get_tree().reload_current_scene.call_deferred()


# ---------------------------------------------------------------- the way out

## Put everything back: the room, the camera, the body, the sound.
func _end() -> void:
	_gen_clear()
	var e := main.elf
	var was_active := active
	if _snore != null:
		_snore.stop()
	_audio.stop_all()
	_ui.clear()
	if main.menu.screen == "santa_over":
		main.menu.close()
	if _wreck != null:
		_wreck.restore()
	var we := _env()
	if we != null and not _saved.is_empty():
		we.background_mode = _saved.bg
		we.sky = _saved.sky
		we.fog_enabled = _saved.fog
		we.fog_light_color = _saved.fog_color
		we.fog_density = _saved.fog_density
	if not _saved.is_empty():
		main.room._sun.light_energy = _saved.sun
		main.room._sun.light_color = _saved.sun_color
		main.room._sun.directional_shadow_mode = int(_saved.shadow_mode) as DirectionalLight3D.ShadowMode
		main.room._sun.directional_shadow_max_distance = float(_saved.shadow_dist)
		main.room.mood(_saved.mood)
		e.frozen = _saved.frozen
		e.pull = _saved.pull
		e.pace = _saved.pace
		main.kevin.global_position = _saved.kevin_pos
		main.kevin.rotation.y = _saved.kevin_rot
	main.room._sun.visible = true
	if _kevin_hiding:
		var body: Node3D = main.kevin._body
		body.scale = Vector3.ONE
		body.position = Vector3.ZERO
	_kevin_hiding = false
	main.kevin.process_mode = Node.PROCESS_MODE_INHERIT
	main.magic.process_mode = Node.PROCESS_MODE_INHERIT
	main.wind_up.process_mode = Node.PROCESS_MODE_INHERIT
	main.set_physics_process(true)
	main.sound._mouth.volume_db = 0.0
	main.sound.music("")
	e.camera.make_current()
	e.camera.environment = null
	if _cam != null:
		_cam.queue_free()
	_cam = null
	_fingers = null
	for n: Node in [_wreck, _world, _rig, _dungeon, _spoon, _snow, _dust, _blow, _glow]:
		if n != null and is_instance_valid(n):
			n.queue_free()
	_wreck = null
	_world = null
	_rig = null
	_dungeon = null
	_spoon = null
	_snow = null
	_dust = null
	_blow = null
	_glow = null
	_bulbs.clear()
	_thrown = false
	_offer_t = -1.0
	_cues.clear()
	phase = &""
	_skip_hold = 0.0
	_shake = 0.0
	main.hud.visible = bool(_saved.get("hud", false)) and main.playing
	_saved = {}
	if was_active:
		active = false


func _gen_clear() -> void:
	_cues.clear()
