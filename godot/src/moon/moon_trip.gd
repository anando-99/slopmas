class_name MoonTrip
extends Node
## Stand still for a minute and you become a present. You are wrapped, carried down the chute, fired from the North Pole at
## the Moon, made to run an errand there, and dropped back through the hatch above the belt. Design: design/gdd/moon-trip.md

var active := false:               ## the trip is running
	set(v):
		active = v
		if main != null:
			main.away = v
var main: Main
var phase := &""                   ## wrap, carry, flight, landing, moon, depart, ride, home, fall, or "" when idle

var _t: Dictionary
var _gen := 0                      ## bumps whenever the trip ends, so late timers do nothing
var _ui: MoonUi
var _box: MoonBox
var _flight: MoonFlight
var _stage: MoonStage
var _wrap: MoonWrap
var _sfx: Array[AudioStreamPlayer] = []
var _saved := {}
var _warned := 0
var _fines := 0
var _peek_hold := 0.0
var _clock := 0.0
var _flight_t := 0.0
var _moon_t := 0.0
var _carry: Array[Vector3] = []
var _carry_yaw := 0.0
var _carry_from_yaw := 0.0
var _bump_in := 0.5
var _giggle_in := 1.2
var _gentle := false
var _cuts := {}
var _aura_before := 0
var _elapsed_before := 0.0
var _peeks := 0
var _in_air := false
var _said_mid := false
var _ride := Vector3.ZERO
var _ride_t := 0.0
var _speed_up := false
var _want_built := false


func setup(m: Main) -> void:
	main = m
	_t = m.data.tuning.moon
	_ui = MoonUi.new()
	add_child(_ui)
	_ui.setup(m.data.tuning.fx)
	for i in 8:
		var p := AudioStreamPlayer.new()
		p.bus = &"Master"
		add_child(p)
		_sfx.append(p)
	m.chatter[&"gift_wrapped"] = ["MOON_CHAT_WRAP", 3, 2500]
	m.chatter[&"moon_launch"] = ["MOON_CHAT_LAUNCH", 3, 3000]
	m.chatter[&"moon_landing"] = ["MOON_CHAT_LAND", 3, 3500]
	m.chatter[&"moon_return"] = ["MOON_CHAT_RETURN", 3, 1500]
	m.chatter[&"peeked"] = ["MOON_CHAT_PEEK", 2, 900]
	m.sound.register({}, {}, ["m_tape_measure", "m_tape_rip", "m_label", "m_bump", "m_giggle_muffled", "m_creak", "m_slam", "m_launch", "m_thud", "m_gulp",
			"m_ticket", "m_catapult", "m_ding", "m_space", "m_fine", "music_moon"])


## A normal shift begins: keep sets built lazily until the first idle warning or launch.
func start(_day: int) -> void:
	_warned = 0
	_want_built = false


## The shift is over or you left: undo everything and park cached sets inactive.
func stop() -> void:
	_want_built = false
	if active:
		_restore(true)
	_warned = 0
	_ui.clear()
	_hide_sets()


func _exit_tree() -> void:
	_unbuild()


func _set_node_active(n: Node3D, on: bool) -> void:
	if n == null:
		return
	n.visible = on
	n.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
	if n == _stage and _stage != null:
		_stage.set_colliders_active(on)


func _hide_sets() -> void:
	_set_node_active(_box, false)
	_set_node_active(_flight, false)
	_set_node_active(_stage, false)


func _build() -> void:
	if not _want_built or _box != null or main == null:
		return
	var fx: Dictionary = main.data.tuning.fx
	_box = MoonBox.new()
	add_child(_box)
	_box.build(fx)
	_set_node_active(_box, false)
	_flight = MoonFlight.new()
	_flight.position = Vector3(float(_t.flight_x), 0, 0)
	add_child(_flight)
	_flight.build(_t)
	_set_node_active(_flight, false)
	_flight.moment.connect(_on_moment)
	_stage = MoonStage.new()
	_stage.position = Vector3(0, float(_t.stage_y), 0)
	add_child(_stage)
	_stage.build(main)
	_set_node_active(_stage, false)
	_stage.stamp_got.connect(_on_stamp)
	_stage.departing.connect(_depart.bind(false))
	_stage.said.connect(_on_stage_said)


func _unbuild() -> void:
	for n: Node in [_box, _flight, _stage]:
		if n != null:
			n.queue_free()
	_box = null
	_flight = null
	_stage = null


# ---------------------------------------------------------------- the minute

func _process(delta: float) -> void:
	if main == null:
		return
	if not active:
		_watch_idle()
		return
	main.idle = 0.0
	_clock += delta
	match phase:
		&"carry":
			_tick_carry(delta)
		&"flight":
			_tick_flight(delta)
		&"moon":
			_tick_moon(delta)
		&"ride":
			_tick_ride(delta)
		&"home":
			_tick_home(delta)
	if _in_box():
		_tick_box(delta)


## 35 s a price tag, 50 s a shipping label with a countdown, 60 s you are a present.
func _watch_idle() -> void:
	var s := main.shift
	if s.state != Shift.State.WORKING or s.mine or not main.playing:
		if _warned > 0:
			_ui.tag(0, "", "")
		_warned = 0
		return
	var idle := main.idle
	if idle < 5.0:
		if _warned > 0:
			_ui.tag(0, "", "")
		_warned = 0
		return
	if idle >= float(_t.warn_1) and _warned < 1:
		_warned = 1
		_want_built = true
		call_deferred(&"_build")
		_ui.tag(1, tr("MOON_TAG_1"), tr("MOON_TAG_1_SMALL"))
		main._say(main._line("MOON_G_WARN1"))
		_play("m_tape_measure")
	if idle >= float(_t.warn_2) and _warned < 2:
		_warned = 2
		_ui.tag(2, tr("MOON_TAG_2"), "")
		main._say(main._line("MOON_G_WARN2"))
		_play("m_tape_measure", 0.0, 0.85)
		var ws: WeakRef = weakref(self)
		var g := _gen
		get_tree().create_timer(0.7, false).timeout.connect(func() -> void:
			var trip := ws.get_ref() as MoonTrip
			if trip != null and trip._gen == g:
				trip._play("m_tape_measure", 0.0, 1.15))
	if _warned == 2:
		_ui.tag_text(tr("MOON_TAG_2"), tr("MOON_TAG_2_SMALL").format({"n": maxi(0, ceili(float(_t.idle_wrap) - idle))}))
	if idle >= float(_t.idle_wrap) and not main.elf.is_down():
		_ui.tag(0, "", "")
		_warned = 0
		go("idle")


## Start the trip now. False when it is already running or the shift is nearly over.
func go(reason := "idle") -> bool:
	if active or main == null:
		return false
	var s := main.shift
	if main.elf.frozen or s.state == Shift.State.REVIEW or s.time_left() < float(_t.min_left):
		return false
	_want_built = true
	_build()
	_box.reset()
	_gentle = bool(main.data.tuning.fx.reduced_motion)
	_flight.gentle = _gentle
	active = true
	_gen += 1
	_peeks = 0
	_fines = 0
	_peek_hold = 0.0
	_said_mid = false
	_cuts.clear()
	_aura_before = main.aura.total
	_elapsed_before = s.elapsed
	_ui.tag(0, "", "")
	_save()
	_run(_gen, reason)
	return true


func _alive(gen: int) -> bool:
	return gen == _gen and active


func _wait(gen: int, seconds: float) -> bool:
	await get_tree().create_timer(seconds, false).timeout
	return _alive(gen)


## Everything about you that the trip will bend, so it can be put back.
func _save() -> void:
	var elf := main.elf
	_saved = {"pos": elf.global_position, "yaw": elf.rotation.y, "pitch": elf.camera.get_parent().rotation.x, "frozen": elf.frozen, "pull": elf.pull,
			"pace": elf.pace, "track": main.sound.track(), "pop": main.hud.popup.modulate.a}
	main.magic.let_go()
	main.wrapping.let_go()
	main.magic.process_mode = Node.PROCESS_MODE_DISABLED
	main.hud.popup.modulate.a = 0.0
	elf.frozen = true


func _run(gen: int, reason: String) -> void:
	var elf := main.elf
	# --- wrapped
	phase = &"wrap"
	main.events.tell(&"gift_wrapped", elf.global_position, {"reason": reason})
	main.events.say("MOON_MSG_WRAP", 2.2)
	main._say(main._line("MOON_G_WRAP"))
	_wrap = MoonWrap.new()
	_wrap.build(elf.camera, _gentle)
	_wrap.slapped.connect(_on_slap)
	_wrap.close(float(_t.wrap_time))
	if not await _wait(gen, float(_t.wrap_time)):
		return
	_play("m_slam")
	_ui.black(1.0, 0.2)
	if not await _wait(gen, 0.3):
		return
	_wrap.queue_free()
	_wrap = null
	# --- carried
	_set_node_active(_box, true)
	_set_camera(_box.camera, null)
	main.sound.muffle(true)
	phase = &"carry"
	_clock = 0.0
	_begin_carry()
	_ui.black(0.0, 0.8)
	main._say(main._line("MOON_G_CARRY"))


func _begin_carry() -> void:
	var p := main.elf.global_position
	var y := 0.5
	_carry = [Vector3(p.x, y, p.z), Vector3(p.x + 1.8, y, p.z - 0.2), Vector3(4.2, y, 0.9), Vector3(Room.CHUTE.x + 0.75, y, Room.CHUTE.z)]
	_carry_from_yaw = main.elf.rotation.y
	_carry_yaw = PI * 1.5
	_bump_in = 0.6
	_giggle_in = 1.0
	_box.look = Vector2.ZERO
	_play("m_creak")


func _tick_carry(delta: float) -> void:
	var u := clampf(_clock / float(_t.carry_time), 0.0, 1.0)
	var k := u * u * (3.0 - 2.0 * u) * 0.6 + u * 0.4
	var a := _carry[0].lerp(_carry[1], k)
	var b := _carry[1].lerp(_carry[2], k)
	var c := _carry[2].lerp(_carry[3], k)
	var at := a.lerp(b, k).lerp(b.lerp(c, k), k)
	var ahead := Vector3(1, 0, 0)
	var yaw := lerp_angle(_carry_from_yaw, -PI / 2.0, smoothstep(0.0, 1.4, _clock))
	var bob := Vector3(0, sin(_clock * 9.0) * 0.035 * (0.0 if _gentle else 1.0), 0)
	_box.place(Transform3D(Basis(Vector3.UP, yaw), at + bob))
	_bump_in -= delta
	if _bump_in <= 0.0:
		_bump_in = randf_range(0.6, 1.1)
		_box.bump(0.7)
		_play("m_bump", -3.0)
	_giggle_in -= delta
	if _giggle_in <= 0.0:
		_giggle_in = randf_range(1.6, 2.4)
		_play("m_giggle_muffled")
	if _clock >= float(_t.carry_time):
		_start_flight(_gen)
	var _unused := ahead


func _start_flight(gen: int) -> void:
	phase = &"flight"      # the fade is under way; this keeps the carry from starting it twice
	_ui.black(1.0, 0.35)
	if not await _wait(gen, 0.4):
		return
	main.events.tell(&"moon_launch", main.elf.global_position)
	_set_node_active(_flight, true)
	_flight.reset()
	_flight_t = 0.0
	_cuts.clear()
	_set_camera(_box.camera, _flight.env)
	main.sound.music("")
	_ui.black(0.0, 0.7)
	_box.place(_flight.global_transform * _flight.pose(0.0))
	_play("m_creak")


func _tick_flight(delta: float) -> void:
	if not _flight.visible:
		return
	_flight_t += delta
	var ft := minf(_flight_t, _flight.duration)
	_box.place(_flight.global_transform * _flight.pose(ft))
	_flight.update(ft)
	if _gentle:
		for c in _flight.cut_points():
			if ft >= c - 0.35 and not _cuts.has(c):
				_cuts[c] = true
				_ui.black(1.0, 0.3)
				var ws: WeakRef = weakref(self)
				var g := _gen
				get_tree().create_timer(0.55, false).timeout.connect(func() -> void:
					var s := ws.get_ref() as MoonTrip
					if s != null and s._alive(g):
						s._ui.black(0.0, 0.35))
	if ft > float(_t.count_time) and ft < float(_t.count_time) + float(_t.tube_time) + 1.0:
		_box.bump(0.5)
	if _flight_t >= _flight.duration:
		_land(_gen)


func _on_moment(id: StringName) -> void:
	match id:
		&"count":
			_ui.big("3")
			_play("tick_0")
			main._say(main._line("MOON_G_COUNT"))
		&"count_2":
			_ui.big("2")
			_play("tick_2")
		&"count_1":
			_ui.big("1")
			_play("tick_4")
		&"count_0":
			_ui.big(tr("MOON_LIFTOFF"), 1.4, Color("ff5a3a"))
		&"launch":
			_play("m_launch")
			_box.bump(1.4)
			main.hud.flash(Color("ffb050"), 0.3)
			main._say(main._line("MOON_G_LAUNCH"))
		&"exit_tube":
			_play("m_space")
			_play("evil_giggle", -8.0)
		&"sleigh":
			main._say(main._line("MOON_G_SLEIGH"))
			_play("squeak", -4.0, 0.7)
		&"satellite":
			_play("cash", -6.0)
		&"kevin":
			_play("giggle", -2.0, 1.3)
			main.events.say("MOON_MSG_KEVIN", 2.0)
		&"gifts":
			_play("gasp", -3.0)
			main._say(main._line("MOON_G_GIFTS"))
		&"moon":
			_play("m_space")
		&"gulp":
			_play("m_gulp")


func _on_slap(what: StringName) -> void:
	match what:
		&"fold":
			_play("paper", -2.0)
			_play("tape", -6.0, randf_range(0.9, 1.15))
		&"ribbon":
			_play("m_tape_rip")
		&"label":
			_play("m_label")
		&"bow":
			_play("boing", -4.0, 1.4)


# ---------------------------------------------------------------- the box: looking, peeking, fines

func _in_box() -> bool:
	return phase in [&"carry", &"flight", &"landing", &"ride", &"home"] and _box != null and _box.visible


func _unhandled_input(event: InputEvent) -> void:
	if not active or not _in_box() or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	if event is InputEventMouseMotion:
		var by: Vector2 = (event as InputEventMouseMotion).relative * float(main.data.tuning.elf.mouse_sensitivity) * float(main.settings.values.mouse)
		_turn_head(by)


func _turn_head(by: Vector2) -> void:
	_box.look.x = clampf(_box.look.x - by.x, -deg_to_rad(float(_t.look_yaw)), deg_to_rad(float(_t.look_yaw)))
	_box.look.y = clampf(_box.look.y - by.y, -deg_to_rad(float(_t.look_pitch)), deg_to_rad(float(_t.look_pitch)))


func _tick_box(delta: float) -> void:
	_turn_head(Input.get_vector(&"look_left", &"look_right", &"look_up", &"look_down") * float(main.data.tuning.elf.stick_speed) * delta)
	var pressing := Input.is_action_pressed(&"use") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and phase != &"landing"
	_box.want = pressing
	main.hud.prompt([("MOON_TAPED" if _box.shut_for > 0.0 else "MOON_PEEK")] as Array[String])
	if _box.peek > 0.55 and phase in [&"carry", &"flight", &"home"]:
		_peek_hold += delta
	else:
		_peek_hold = maxf(0.0, _peek_hold - delta * 1.5)
	if _peek_hold >= float(_t.peek_fine_after) and _fines < int(_t.peek_fines) and _box.shut_for <= 0.0:
		_fine()


## You looked. It is on your record.
func _fine() -> void:
	var n := _fines
	_fines += 1
	_peeks += 1
	_peek_hold = -3.0
	var where := _box.global_position
	main.events.tell(&"peeked", where, {"n": _fines})
	var ws: WeakRef = weakref(self)
	var gen := _gen
	var who: String = ["kevin" if phase == &"carry" else "goose", "gifts", "gretchen"][n % 3]
	match who:
		"kevin":
			_box.visitor("kevin_bits", Vector3(0, 1.9, -1.3), 1.2, 1.5)
			_play("giggle", -2.0, 0.8)
		"goose":
			var g := _box.visitor("goose", Vector3(0, 1.7, -1.9), 1.6, 1.6)
			_play("honk", 0.0, 0.8)
			get_tree().create_timer(0.5, false).timeout.connect(func() -> void:
				var s := ws.get_ref() as MoonTrip
				if s != null and s._alive(gen):
					s._play("honk", 0.0, 1.0))
			var head := MoonKit.part(g, "head")
			if head != null:
				head.create_tween().tween_property(head, "rotation:x", -0.6, 0.35).set_trans(Tween.TRANS_BACK)
		"gifts":
			for i in 3:
				var tint := {"paper": [Color("3d8bff"), Color("ff7ad1"), Color("2a8b57")][i]}
				var g := _box.visitor("giftie", Vector3((i - 1) * 1.0, 1.5 + (0.25 if i == 1 else 0.0), -2.0 - 0.2 * absi(i - 1)), 1.0, 1.8, tint)
				MoonKit.look_eyes(g, _box.global_position + Vector3(0, 1.0, 0), 0.04)
			_play("gasp", -3.0)
		"gretchen":
			var g := Gretchen.new()
			_box.add_child(g)
			g.position = Vector3(0, 1.9, -1.8)
			g.rotation.y = 0.0
			g.talking = true
			g.glare()
			var wg: WeakRef = weakref(g)
			get_tree().create_timer(1.8, false).timeout.connect(func() -> void:
				var gn := wg.get_ref() as Node
				if gn != null:
					gn.queue_free())
	get_tree().create_timer(1.1, false).timeout.connect(func() -> void:
		var s := ws.get_ref() as MoonTrip
		if s != null:
			s._slam(n, gen))


## The lid comes down on whoever is looking.
func _slam(n: int, gen: int) -> void:
	if not _alive(gen) or _box == null:
		return
	_box.slam(float(_t.peek_lock))
	_play("m_slam")
	_play("m_fine")
	_box.bump(0.8)
	_ui.fine(tr("MOON_FINE"), tr("MOON_FINE_WHY_%d" % (1 + n % 3)))
	main.hud.flash(Color("ff3a48"), 0.18)
	main._say(main._line("MOON_G_PEEK"))


# ---------------------------------------------------------------- the Moon

func _land(gen: int) -> void:
	phase = &"landing"
	_ui.black(1.0, 0.25)
	if not await _wait(gen, 0.35):
		return
	_set_node_active(_flight, false)
	_set_node_active(_stage, true)
	_stage.reset()
	var spawn := _stage.to_global(_stage.spawn)
	_set_node_active(_box, true)
	_box.global_transform = Transform3D(Basis.IDENTITY, spawn)
	_box.look = Vector2.ZERO
	_set_camera(_box.camera, _stage.env)
	main.sound.muffle(false)
	if ResourceLoader.exists(Sound.DIR + "music_moon.wav"):
		main.sound.music("moon")
	main.events.tell(&"moon_landing", spawn)
	_play("m_thud")
	main.comedy.burst(spawn + Vector3(0, 0.2, 0), 40, [Color("cfc9e0"), Color("8a85a0")], 3.0)
	_box.forced = true
	_ui.black(0.0, 0.3)
	main.events.say("MOON_MSG_LAND", 2.4)
	main._say(main._line("MOON_G_LAND").format({"time": main.shift.clock_text()}))
	if not await _wait(gen, float(_t.landing_time)):
		return
	# the box falls open and you are standing on the Moon
	_play("boing", -2.0, 1.3)
	_box.forced = false
	var elf := main.elf
	elf.global_position = spawn
	elf.velocity = Vector3.ZERO
	elf.rotation.y = 0.0
	elf.camera.get_parent().rotation.x = 0.0
	elf.pull = float(_t.gravity)
	elf.pace = float(_t.pace)
	elf.frozen = false
	_set_camera(elf.camera, _stage.env)
	_set_node_active(_box, false)
	phase = &"moon"
	_moon_t = 0.0
	_ui.objective(_stage.visible_hint(), 0, int(_t.stamps))
	main.hud.prompt(["MOON_HOP"] as Array[String])
	_in_air = false


func _physics_process(_d: float) -> void:
	if active and phase == &"moon" and _stage != null:
		var elf := main.elf
		var on := elf.is_on_floor()
		if Input.is_action_just_pressed(&"use") and on and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			elf.velocity.y = float(_t.hop)
			_play("squeak", -10.0, 1.6)
		if _in_air and on:
			main.comedy.burst(elf.global_position + Vector3(0, 0.1, 0), 8, [Color("cfc9e0"), Color("8a85a0")], 1.2)
		_in_air = not on


func _tick_moon(delta: float) -> void:
	_moon_t += delta
	_stage.tick(delta, main.elf)
	if phase != &"moon":
		return
	main.hud.prompt(["MOON_HOP"] as Array[String])
	_ui.ticket(tr("MOON_YOUR_NUMBER").format({"n": _stage.ticket}) if _stage.ticket > 0 and _stage.stamps < 1 else "")
	_ui.objective(_stage.visible_hint(), _stage.stamps, int(_t.stamps))
	if not _said_mid and _moon_t > float(_t.moon_limit) * 0.4:
		_said_mid = true
		main._say(main._line("MOON_G_CLOCK").format({"time": main.shift.clock_text()}))
	if _moon_t >= float(_t.moon_limit) or main.shift.time_left() < float(_t.min_left) - 2.0:
		_depart(true)


func _on_stamp(n: int) -> void:
	_ui.big("%d / %d" % [n, int(_t.stamps)], 1.2, Color("6dff9c"))


func _on_stage_said(key: String) -> void:
	match key:
		"ticket":
			_play("m_ticket")
			main._say(main._line("MOON_G_TICKET"))
		"served":
			_play("m_ding")
		"goose_warn":
			_play("honk")
		"goose_moved":
			_play("m_catapult", -6.0, 0.7)


## The catapult. Or, when time is up, the goose decides for you.
func _depart(forced: bool) -> void:
	if not active or phase != &"moon":
		return
	var gen := _gen
	phase = &"depart"
	var elf := main.elf
	elf.frozen = true
	_ui.objective("", 0, 0)
	_ui.ticket("")
	if forced:
		main.events.say("MOON_MSG_TIMEUP", 2.2)
		main._say(main._line("MOON_G_TIMEUP"))
	else:
		main._say(main._line("MOON_G_DEPART"))
	_wrap = MoonWrap.new()
	_wrap.build(elf.camera, _gentle)
	_wrap.slapped.connect(_on_slap)
	_wrap.close(float(_t.depart_wrap))
	if not await _wait(gen, float(_t.depart_wrap)):
		return
	_ui.black(1.0, 0.15)
	if not await _wait(gen, 0.2):
		return
	_wrap.queue_free()
	_wrap = null
	_set_node_active(_box, true)
	var seat := _stage.seat_position()
	_ride = (Vector3(-0.6, 1.1, -0.8)).normalized() * float(_t.ride_speed)
	_ride_t = 0.0
	_box.place(Transform3D(Basis.looking_at(_ride, Vector3.UP), seat + Vector3(0, 0.4, 0)))
	_set_camera(_box.camera, _stage.env)
	phase = &"ride"
	_ui.black(0.0, 0.2)
	_play("m_catapult")
	_stage.fire()
	_box.bump(1.2)
	main.sound.muffle(true)


func _tick_ride(delta: float) -> void:
	_ride_t += delta
	var seat := _stage.seat_position()
	var pos := seat + Vector3(0, 0.4, 0) + _ride * _ride_t + Vector3(0, -2.5 * _ride_t * _ride_t, 0)
	_box.place(Transform3D(Basis.looking_at(_ride + Vector3(0, -5.0 * _ride_t, 0), Vector3.UP), pos))
	if _ride_t > float(_t.ride_time):
		_go_home(_gen)


func _go_home(gen: int) -> void:
	phase = &"home"
	_ui.black(1.0, 0.3)
	if not await _wait(gen, 0.35):
		return
	_set_node_active(_stage, false)
	_set_node_active(_flight, true)
	_clock = 0.0
	_flight.reset(true)
	_set_camera(_box.camera, _flight.env)
	main.sound.music("")
	_box.look = Vector2.ZERO
	_ui.black(0.0, 0.5)
	_play("m_space")


func _tick_home(_delta: float) -> void:
	if not _flight.visible:
		return
	var u := clampf(_clock / float(_t.home_time), 0.0, 1.0)
	_box.place(_flight.global_transform * _flight.home_pose(u))
	_flight.update_home(u)
	if u >= 1.0 and _clock < float(_t.home_time) + 5.0:
		_clock = float(_t.home_time) + 10.0
		_fall(_gen)


## Back in the workshop: through the hatch above the belt, onto the belt.
func _fall(gen: int) -> void:
	phase = &"fall"
	_ui.black(1.0, 0.25)
	if not await _wait(gen, 0.3):
		return
	_set_node_active(_flight, false)
	_set_node_active(_box, false)
	var elf := main.elf
	var hatch := Room.BELT + Vector3(-Conveyor.LENGTH / 2.0 + 0.2, 2.5, 0)
	elf.global_position = hatch
	elf.velocity = Vector3.ZERO
	elf.rotation.y = -PI / 2.0
	elf.camera.get_parent().rotation.x = -0.25
	elf.pull = float(_saved.pull)
	elf.pace = float(_saved.pace)
	_set_camera(elf.camera, null)
	_wrap = MoonWrap.new()
	_wrap.build(elf.camera, _gentle)
	_wrap.shut()
	_play("m_tape_measure", -4.0, 1.3)
	_ui.black(0.0, 0.3)
	for i in 90:
		if not await _wait(gen, 0.02):
			return
		if elf.is_on_floor() and i > 5:
			break
	_play("m_thud")
	elf.shake()
	main.comedy.burst(elf.global_position + Vector3(0, 0.3, 0), 30, [Color("cfc9e0"), Color("f5f0e0")], 2.5)
	if not await _wait(gen, 0.5):
		return
	_play("m_tape_rip")
	main.sound.muffle(false)
	_wrap.tear(float(_t.unwrap_time))
	main.comedy.burst(elf.camera.global_position + elf.camera.global_basis * Vector3(0, 0, -1.2), 90, MoonKit.confetti(), 4.0)
	main.hud.flash(Color.WHITE, 0.25)
	if not await _wait(gen, float(_t.unwrap_time) + 0.05):
		return
	_finish()


## The trip is over: stat line and aura loss (the aura itself was taken by the events), then put everything back.
func _finish() -> void:
	var away := main.shift.elapsed - _elapsed_before
	var lost := main.aura.total - _aura_before
	var stamps := _stage.stamps if _stage != null else 0
	_restore(false)
	main.events.tell(&"moon_return", main.elf.global_position, {"seconds": away})
	var minutes := int(away) / 60
	var line := tr("MOON_REPORT").format({"m": minutes, "s": "%02d" % (int(away) % 60), "peeks": _peeks, "stamps": stamps, "of": int(_t.stamps),
			"aura": Hud._commas(main.aura.total - _aura_before if lost != 0 else 0)})
	_ui.card(tr("MOON_REPORT_TITLE") + "\n" + line, 6.0)
	main._say(main._line("MOON_G_RETURN").format({"time": main.shift.clock_text()}))
	main.idle = 0.0


## `at_home` also puts you back where you were standing (the shift ended, or you left).
func _restore(at_home: bool) -> void:
	_gen += 1
	var elf := main.elf
	if _wrap != null and is_instance_valid(_wrap):
		_wrap.queue_free()
	_wrap = null
	elf.camera.environment = null
	elf.camera.make_current()
	if at_home and not _saved.is_empty():
		elf.global_position = _saved.pos
		elf.rotation.y = _saved.yaw
		elf.camera.get_parent().rotation.x = _saved.pitch
	elf.velocity = Vector3.ZERO
	if not _saved.is_empty():
		elf.frozen = _saved.frozen
		elf.pull = _saved.pull
		elf.pace = _saved.pace
		main.hud.popup.modulate.a = _saved.pop
		if main.sound.track() == "" or main.sound.track() == "moon":
			main.sound.music(_saved.track)
	main.magic.process_mode = Node.PROCESS_MODE_INHERIT
	main.sound.muffle(main.hud.popup.visible and main.hud.popup.event.get("id", "") != "wellness")
	_ui.clear()
	_hide_sets()
	if _box != null:
		_box.reset()
	phase = &""
	active = false
	_saved = {}


func _set_camera(cam: Camera3D, environment: Environment) -> void:
	cam.environment = environment
	cam.make_current()


## A sound with no place in the room: plays at full whatever happens to the 3D listener.
func _play(sound: String, db := 0.0, pitch := 1.0) -> void:
	var stream := MoonKit.wav(sound)
	if stream == null:
		return
	for p in _sfx:
		if not p.playing:
			p.stream = stream
			p.volume_db = db
			p.pitch_scale = pitch
			p.play()
			return
