class_name Gifts
extends Node
## Presents and finished toys talk, lose their patience and attack. Design: design/gdd/living-gifts.md

const GRINDER := Vector3(Room.BELT.x + Conveyor.LENGTH / 2.0 + 0.3, 1.0, Room.BELT.z)
const BITER := Vector3(0.24, -0.16, -0.5)      ## where the biting present hangs, in the camera's space
const VOICES := ["a", "b", "c", "d"]
const SYLLABLES := 4
const TOY_HR := {"monkey": "GIFTG_MONKEY", "drone": "GIFTG_DRONE", "nutcracker": "GIFTG_NUT", "vacuum": "GIFTG_VAC"}
const SOUNDS := {
	&"clap_warn": "gift_clack", &"clapped": "gift_cymbal", &"drone_low": "gift_lowbat", &"battery_drop": "gift_whistle", &"nut_bite": "gift_nutcrack",
	&"marched": "gift_clomp", &"swallowed": "gift_suck", &"burped": "burp", &"gift_attack": "gift_thwack", &"gift_hop": "gift_hop",
	&"gift_chomp": "gift_chomp", &"gift_rise": "gift_pop", &"gift_pile": "gift_pile", &"gift_steam": "gift_hiss", &"gift_crawl": "gift_rip",
	&"gift_mutter": "gift_mutter", &"angry_shipped": "yay", &"gift_calmed": "aura_up", &"gift_chew": "gift_chomp",
}
const JOKES := {
	&"gift_attack": ["v_no", "dun", "bonk"], &"angry_shipped": ["airhorn", "v_nice"], &"gift_pile": ["boom", "v_bruh"], &"clap_hit": ["v_bruh", "rimshot"],
	&"nut_bite": ["v_no", "scream"], &"burped": ["sad_fart", "laugh"], &"battery_drop": ["violin"], &"gift_chomp": ["scream", "v_no"],
}

var active := false
var latched: GiftSoul              ## the present hanging off your mitten, or null
var main: Main
var _g: Dictionary                 ## tuning.gifts
var _rng: RandomNumberGenerator
var _souls := {}                   ## Part -> GiftSoul
var _bubbles: Array[GiftBubble] = []
var _last_lines := {}
var _clock := 0.0
var _last_say := -99.0
var _last_hr := -99.0
var _idle := 5.0
var _still := 0.0
var _still_cd := 0.0
var _argued := {}                  ## pair key -> clock when they last argued
var _seen_toys := {}
var _day := 0
var _pile: Array[GiftSoul] = []
var _huddle := 0.0
var _leap := 0.0
var _pile_cd := 0.0
var _crawlers: Array[Part] = []
var _biter: Node3D
var _meter := 0.0
var _shake_px := 0.0
var _last_dir := 0.0
var _latch_t := 0.0
var _chew := 0.0
var _personality_keys: Array = []

static var _pool_counts := {}


func setup(m: Main) -> void:
	main = m
	_g = m.data.tuning.gifts
	_personality_keys = _g.personalities.keys()
	_rng = m.rng
	var w := m.wind_up
	w.factory = m.factory
	w.magic = m.magic
	w.rival = m.kevin
	w.rng = m.rng
	m.events.happened.connect(_on_event)
	m.room.arrived.connect(_on_arrived)
	m.went_out.connect(_on_went_out)
	var loose: Array = ["gift_clang", "gift_clack"]
	for v in VOICES:
		for i in SYLLABLES:
			loose.append("gift_gv_%s_%d" % [v, i])
	m.sound.register(SOUNDS, JOKES, loose)
	m.chatter[&"gift_attack"] = ["GIFT_CHAT_ATTACK", 3, 1500]
	m.chatter[&"gift_pile"] = ["GIFT_CHAT_PILE", 4, 3000]
	m.chatter[&"gift_chomp"] = ["GIFT_CHAT_BITE", 3, 2500]
	m.chatter[&"gift_calmed"] = ["GIFT_CHAT_CALM", 3, 1200]
	m.chatter[&"angry_shipped"] = ["GIFT_CHAT_SHIP", 3, 2000]
	m.chatter[&"clap_hit"] = ["GIFT_CHAT_CLAP", 2, 800]
	m.chatter[&"drone_low"] = ["GIFT_CHAT_DRONE", 2, 900]
	m.chatter[&"nut_bite"] = ["GIFT_CHAT_NUT", 2, 900]
	m.chatter[&"burped"] = ["GIFT_CHAT_VAC", 2, 700]


func start(day: int) -> void:
	_reset()
	active = true
	_day = day


func stop() -> void:
	active = false
	_reset()


func _on_went_out() -> void:
	if latched != null:
		_unlatch(latched, 0.0, false)


func _reset() -> void:
	if latched != null:
		_unlatch(latched, 0.0, false)
	latched = null
	for s: GiftSoul in _souls.values():
		if s.valid():
			_calm(s)
	_souls.clear()
	for b in _bubbles:
		if is_instance_valid(b):
			b.queue_free()
	_bubbles.clear()
	for q in _crawlers:
		if is_instance_valid(q):
			q.discard()
	_crawlers.clear()
	_pile.clear()
	_huddle = 0.0
	_leap = 0.0
	_pile_cd = 0.0
	_seen_toys.clear()
	_argued.clear()
	_still = 0.0
	_idle = 5.0
	_meter = 0.0
	_shake_px = 0.0
	if is_instance_valid(_biter):
		_biter.queue_free()
	_biter = null


func _working() -> bool:
	return active and main.shift.state == Shift.State.WORKING and not main.shift.mine


func _tuning(key: String) -> float:
	return float(_g.anger[key][clampi(_day, 0, 4)])


# ---------------------------------------------------------------- who talks

## The soul of a present, a finished toy, or now and then a piece of junk. Null for anything else.
func soul_of(p: Part) -> GiftSoul:
	if not is_instance_valid(p) or p.is_queued_for_deletion():
		return null
	p = p.root()
	if _souls.has(p):
		return _souls[p]
	var talks: bool = p.is_present() or (p.toy != "" and p.facts().missing.is_empty())
	if not talks and p.hinged_to == null and bool(main.data.parts[p.id].get("junk", false)) and p.is_loose_part():
		if not p.has_meta(&"junk_voice"):
			p.set_meta(&"junk_voice", _rng.randf() < float(_g.talk.junk_chance))
		talks = p.get_meta(&"junk_voice")
	if not talks:
		return null
	return _make(p)


func _make(p: Part) -> GiftSoul:
	var s := GiftSoul.new(p, _personality_keys[_rng.randi_range(0, _personality_keys.size() - 1)])
	s.bites = _rng.randf() < float(_g.personalities[s.kind].bites)
	_souls[p] = s
	return s


## Say a line of this kind ("LIFT", "THROW"...) in a bubble. False when it is too soon, too crowded, or it has nothing to say.
func speak(p: Part, what: String, force := false) -> bool:
	var s := soul_of(p)
	if s == null:
		return false
	return _speak(s, what, force)


func _speak(s: GiftSoul, what: String, force := false) -> bool:
	var t: Dictionary = _g.talk
	if not force and (_clock - s.last_say < float(t.gap) or _clock - _last_say < float(t.global_gap)):
		return false
	_bubbles.assign(_bubbles.filter(func(b: Variant) -> bool: return is_instance_valid(b)))
	if _bubbles.size() >= int(t.max_bubbles):
		if not force:
			return false
		_bubbles.pop_front().queue_free()
	var line := _line(s.kind, what)
	if line == "":
		return false
	var top := s.part.bounds().end.y + (0.32 if s.part.is_present() else 0.18)
	_bubble(line, s.kind, s.part, Vector3(0, top, 0))
	_voice(line, s)
	s.last_say = _clock
	_last_say = _clock
	return true


func _bubble(line: String, kind: String, who: Node3D, offset: Vector3) -> GiftBubble:
	var look: Dictionary = _g.personalities[kind]
	var b := GiftBubble.make(line, Color(look.bg), Color(look.ink), _g.talk)
	b.follow = who
	b.offset = offset
	add_child(b)
	b.global_position = who.global_position + offset
	_bubbles.append(b)
	return b


## A random line from GIFT_<KIND>_<WHAT>_1.. that isn't the one it said last.
func _line(kind: String, what: String) -> String:
	var pool := "GIFT_%s_%s" % [kind.to_upper(), what]
	var count: int = _pool_counts.get(pool, -1)
	if count < 0:
		count = 0
		while tr("%s_%d" % [pool, count + 1]) != "%s_%d" % [pool, count + 1]:
			count += 1
		_pool_counts[pool] = count
	if count <= 0:
		return ""
	var last: String = _last_lines.get(pool, "")
	var pick_idx := _rng.randi_range(1, count)
	if count > 1 and "%s_%d" % [pool, pick_idx] == last:
		pick_idx = (pick_idx % count) + 1
	var pick := "%s_%d" % [pool, pick_idx]
	_last_lines[pool] = pick
	return tr(pick)


## Squeaky gibberish, one syllable per three letters, pitched by who is talking.
func _voice(line: String, s: GiftSoul, at := Vector3.INF) -> void:
	var look: Dictionary = _g.personalities[s.kind]
	var n := clampi(line.length() / 3, 2, 10)
	var up := line.ends_with("?")
	var ws: WeakRef = weakref(self)
	for i in n:
		get_tree().create_timer(0.085 * i, false).timeout.connect(func() -> void:
			var g := ws.get_ref() as Gifts
			if g == null or not is_instance_valid(g.main):
				return
			var part_ok := is_instance_valid(s.part) and not s.part.is_queued_for_deletion()
			if not part_ok and at == Vector3.INF:
				return
			var pos := s.part.global_position if part_ok else at
			var clip := "gift_gv_%s_%d" % [VOICES[int(look.voice)], g._rng.randi_range(0, SYLLABLES - 1)]
			var pitch := float(look.pitch) * g._rng.randf_range(0.92, 1.1) * (1.0 + (0.25 * i / n if up else -0.15 * i / n))
			g.main.sound.play(clip, pos, pitch, -3.0)
			if part_ok and s.face != null and is_instance_valid(s.face) and s.face.stage >= 2:
				s.face.yell(0.12))


# ---------------------------------------------------------------- news

func _on_event(what: StringName, _where: Vector3, info: Dictionary) -> void:
	if not active:
		return
	var p := info.get("part") as Part
	match what:
		&"lifted":
			if _rng.randf() < float(_g.talk.lift_chance):
				speak(p, "LIFT")
			var s: GiftSoul = _souls.get(p.root()) if p != null else null
			if s != null:
				if s.mood == GiftSoul.Mood.ATTACK:
					_set_mood(s, GiftSoul.Mood.SHAKE)      # it can't attack from your hands
					s.grace = float(_g.anger.grace)
				s.told.clear()
		&"threw":
			speak(p, "THROW", true)
		&"let_go":
			if _rng.randf() < float(_g.talk.drop_chance):
				speak(p, "DROP")
		&"taped":
			if main.wrapping.toy != null:
				speak(main.wrapping.toy, "TAPE")
		&"stamped":
			speak(p, "STAMP", true)
		&"stolen":
			speak(p, "STOLEN", true)
		&"landed":
			_landed(p, info)
		&"alive":
			if p != null and TOY_HR.has(p.toy) and not _seen_toys.has(p.toy):
				_seen_toys[p.toy] = true
				_hr(TOY_HR[p.toy])


## A hard landing is worth a word; a thrown thing hitting an angry present stuns it.
func _landed(p: Part, info: Dictionary) -> void:
	if p == null or not _souls.has(p):
		return
	var s: GiftSoul = _souls[p]
	var other := info.get("other") as Part
	if s.angry() and other != null and other != p and other.fast.length() >= float(_g.attack.stun_speed):
		_stun(s)
	elif float(info.speed) > 5.0 and s.mood < GiftSoul.Mood.ATTACK:
		_speak(s, "DROP")


func _hr(pool: String) -> void:
	if not main.playing or main.sound.speaking or _clock - _last_hr < float(_g.talk.hr_gap):
		return
	_last_hr = _clock
	main._say(main._line(pool))


# ---------------------------------------------------------------- every tick

func _physics_process(delta: float) -> void:
	_clock += delta
	if not _working():
		return
	if not _souls.is_empty():
		for p: Variant in _souls.keys():
			var s: GiftSoul = _souls[p]
			if not s.valid():
				if latched != s:
					_souls.erase(p)
				continue
			_tick_soul(s, delta)
	_chatter(delta)
	_gang(delta)
	if latched != null:
		_tick_latch(latched, delta)


func _tick_soul(s: GiftSoul, delta: float) -> void:
	var p := s.part
	s.hit_cd = maxf(0.0, s.hit_cd - delta)
	s.grace = maxf(0.0, s.grace - delta)
	if not p.is_present() or p.covered:
		return
	var held := main.magic.held == p
	if s.mood == GiftSoul.Mood.DAZED:
		s.rest -= delta
		if s.rest <= 0.0:
			s.anger = _tuning("mutter")
			_set_mood(s, GiftSoul.Mood.MUTTER)
		return
	if not held and not _on_belt(p) and main.kevin.loot != p:
		s.anger += delta
	if held:
		_rattle(s, delta, 1.5)
		if s.mood >= GiftSoul.Mood.SHAKE and _rng.randf() < delta * 0.5:
			_speak(s, "HELD")
		return
	if s.mood < GiftSoul.Mood.ATTACK:
		_climb(s)
	match s.mood:
		GiftSoul.Mood.MUTTER:
			if _rng.randf() < delta * 0.12:
				_speak(s, "MUTTER")
		GiftSoul.Mood.SHAKE:
			_rattle(s, delta, 1.0)
			_upright(s, false)
		GiftSoul.Mood.ATTACK:
			_attack(s, delta)


func _on_belt(p: Part) -> bool:
	return p.global_position.z < -2.6 and p.global_position.y > 0.7


## Impatience makes it grumble, then shake and steam, then (sometimes) fight.
func _climb(s: GiftSoul) -> void:
	if s.mood == GiftSoul.Mood.CALM and s.anger >= _tuning("mutter"):
		_set_mood(s, GiftSoul.Mood.MUTTER)
		_speak(s, "MUTTER", true)
	elif s.mood == GiftSoul.Mood.MUTTER and s.anger >= _tuning("shake"):
		_set_mood(s, GiftSoul.Mood.SHAKE)
		_speak(s, "MUTTER", true)
	elif s.mood == GiftSoul.Mood.SHAKE and s.anger >= _tuning("attack") and s.grace <= 0.0:
		if _attackers() < int(_g.anger.max_attackers[clampi(_day, 0, 4)]) and (s.returned or _rng.randf() < float(_g.anger.chance[clampi(_day, 0, 4)])) and Conductor.ask(&"gift", "attack"):
			_set_mood(s, GiftSoul.Mood.ATTACK)
			_speak(s, "ATTACK", true)
			_hr("GIFTG_ATTACK")
		else:
			s.anger = _tuning("attack") - float(_g.anger.reroll)       # it will think about it again


func _attackers() -> int:
	var n := 0
	for s: GiftSoul in _souls.values():
		if s.valid() and s.mood == GiftSoul.Mood.ATTACK:
			n += 1
	return n


func _set_mood(s: GiftSoul, m: GiftSoul.Mood) -> void:
	if s.mood == m:
		return
	s.mood = m
	if m >= GiftSoul.Mood.SHAKE and m != GiftSoul.Mood.DAZED and s.face == null and s.part.is_present():
		s.face = GiftFace.make(s.part)
		s.face.target = main.elf
	if s.face != null:
		s.face.set_stage(3 if m == GiftSoul.Mood.ATTACK else (2 if m >= GiftSoul.Mood.SHAKE else 0))
	if m == GiftSoul.Mood.MUTTER:
		main.events.tell(&"gift_mutter", s.part.global_position, {"part": s.part})
	elif m >= GiftSoul.Mood.SHAKE:
		main.events.tell(&"gift_rise", s.part.global_position, {"part": s.part, "mood": m})
		if m == GiftSoul.Mood.SHAKE:
			main.events.tell(&"gift_steam", s.part.global_position, {"part": s.part})
	if m == GiftSoul.Mood.ATTACK:
		s.beat = 0.4
		s.hit_cd = 0.8


## Back to a quiet present: no face, no anger.
func _calm(s: GiftSoul) -> void:
	s.mood = GiftSoul.Mood.CALM
	s.anger = 0.0
	if s.face != null and is_instance_valid(s.face):
		s.face.queue_free()
	s.face = null


func _rattle(s: GiftSoul, delta: float, k: float) -> void:
	var p := s.part
	s.rattle -= delta
	if s.rattle > 0.0 or s.mood < GiftSoul.Mood.SHAKE:
		return
	s.rattle = 0.07
	var amp := 0.3 if main.data.tuning.fx.reduced_motion else 1.0
	p.apply_torque_impulse(Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1)) * 0.12 * k * amp * p.mass)
	if _rng.randf() < 0.3:
		p.apply_central_impulse(Vector3.UP * 0.5 * p.mass * amp)


## Stay on its feet, and with `turn` look at you.
func _upright(s: GiftSoul, turn: bool) -> void:
	var p := s.part
	var spin := p.global_basis.y.cross(Vector3.UP) * float(_g.attack.upright)
	if turn and s.face != null:
		var to := main.elf.global_position - p.global_position
		to.y = 0.0
		var face := p.global_basis * s.face.axis()
		face.y = 0.0
		if to.length() > 0.01 and face.length() > 0.01:
			spin.y = clampf(face.signed_angle_to(to, Vector3.UP) * 5.0, -4.0, 4.0)
		s.face.look_at_dir(to)
	p.angular_velocity = p.angular_velocity.lerp(spin, 0.25)


# ---------------------------------------------------------------- the fight

func _attack(s: GiftSoul, delta: float) -> void:
	var a: Dictionary = _g.attack
	var p := s.part
	_upright(s, true)
	s.beat -= delta
	s.rest = maxf(0.0, s.rest - delta)
	var to := main.elf.global_position - p.global_position
	var flat := Vector3(to.x, 0, to.z)
	if _huddle > 0.0 or _leap > 0.0 or latched == s:
		return
	if s.beat <= 0.0 and p.global_position.y < 1.2:
		s.beat = float(a.hop_every)
		p.apply_central_impulse((flat.normalized() * float(a.hop_forward) + Vector3.UP * float(a.hop_up)) * p.mass)
		s.face.moving(0.6)
		main.events.tell(&"gift_hop", p.global_position, {"part": p})
	if flat.length() < float(a.reach) and s.hit_cd <= 0.0 and absf(to.y) < 1.4:
		if s.bites and latched == null and _rng.randf() < float(a.bite_chance):
			_latch(s)
		else:
			_headbutt(s, flat.normalized())


func _headbutt(s: GiftSoul, dir: Vector3) -> void:
	var a: Dictionary = _g.attack
	var p := s.part
	s.hit_cd = float(a.hit_gap)
	main.elf.shove(dir * float(a.shove) + Vector3.UP * 0.5)
	main.magic.let_go()
	p.apply_central_impulse((-dir * float(a.recoil) + Vector3.UP * 1.5) * p.mass)
	s.face.yell(0.5)
	main.events.tell(&"gift_attack", p.global_position, {"part": p})
	main.events.say("MSG_GIFT_HIT", 1.3)
	main.comedy.burst(p.global_position + Vector3.UP * 0.4, 14, [Color.WHITE, Color("ffd91a")], 2.0)
	_speak(s, "ATTACK", true)


## Teeth in the mitten. It hangs on until you shake it off, or gets bored.
func _latch(s: GiftSoul) -> void:
	var p := s.part
	latched = s
	s.latched = true
	_latch_t = 0.0
	_meter = 0.0
	_shake_px = 0.0
	_chew = 0.0
	main.magic.let_go()
	p.covered = true               # hidden and held: nothing else treats it as a thing in the room
	p.freeze = true
	p.collision_layer = 0
	p.visible = false
	_biter = _make_biter(s)
	main.events.tell(&"gift_chomp", main.elf.global_position, {"part": p})
	main.events.say("MSG_GIFT_BITE", 3.0)
	main.elf.throw_arms_up()
	_speak(s, "ATTACK", true)
	_hr("GIFTG_BITE")


func _make_biter(s: GiftSoul) -> Node3D:
	var d: Array = GiftPaper.DESIGNS[int(s.part.get_meta(&"paper", 0)) % GiftPaper.count()]
	var n := Node3D.new()
	n.position = BITER
	main.elf.camera.add_child(n)
	var cube := BoxMesh.new()
	var ball := SphereMesh.new()
	Toon.blob(n, cube, Vector3.ONE * 0.17, Vector3.ZERO, Color(d[1]))
	Toon.blob(n, cube, Vector3(0.04, 0.172, 0.172), Vector3.ZERO, Color(d[4]))
	Toon.blob(n, cube, Vector3(0.172, 0.04, 0.172), Vector3(0, 0.0, 0), Color(d[4]))
	for x: float in [-1.0, 1.0]:
		Toon.blob(n, ball, Vector3(0.05, 0.055, 0.03), Vector3(x * 0.045, 0.03, 0.088), Color.WHITE)
		Toon.blob(n, ball, Vector3(0.022, 0.026, 0.02), Vector3(x * 0.045, 0.03, 0.104), Color("141414"))
	var mouth := Toon.blob(n, ball, Vector3(0.1, 0.04, 0.03), Vector3(0, -0.04, 0.092), Color("3a0a14"))
	mouth.name = "Mouth"
	for c in n.get_children():
		if c is MeshInstance3D:
			(c as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.rotation = Vector3(0.25, 0.5, 0.0)
	return n


func _input(event: InputEvent) -> void:
	if latched != null and event is InputEventMouseMotion:
		_shake_px += (event as InputEventMouseMotion).relative.length()


## Wiggle it off: fast mouse, or a jumpy dance. Public so a test can do it.
func shake_off(amount: float) -> void:
	_meter = minf(_meter + amount, float(_g.attack.shake_need))


func _tick_latch(s: GiftSoul, delta: float) -> void:
	var a: Dictionary = _g.attack
	_latch_t += delta
	_chew += delta
	main.magic.let_go()
	if is_instance_valid(_biter):
		_biter.position = BITER + Vector3(sin(_latch_t * 23.0), cos(_latch_t * 29.0), 0) * 0.012 * (1.0 + _meter * 3.0)
		var mouth := _biter.get_node_or_null(^"Mouth") as Node3D
		if mouth != null:
			mouth.scale.y = 0.04 * (1.0 + 1.2 * absf(sin(_latch_t * 10.0)))
	if _chew >= float(a.latch_hit):
		_chew = 0.0
		main.events.tell(&"gift_chew", main.elf.global_position, {"part": s.part})
		main.elf.shake()
	var speed := _shake_px / maxf(delta, 0.001)
	_shake_px = 0.0
	if speed > float(a.shake_px):
		_meter += delta * speed / float(a.shake_px) * 0.8
	var dir := Input.get_axis(&"left", &"right") if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED else 0.0
	if dir != 0.0:
		if _last_dir != 0.0 and signf(dir) != _last_dir:
			_meter += 1.0 / float(a.shake_flips)
		_last_dir = signf(dir)
	if _meter >= float(a.shake_need):
		_unlatch(s, float(a.fling), true)
	elif _latch_t >= float(a.latch_max):
		_unlatch(s, 2.0, false)
	else:
		_meter = maxf(0.0, _meter - delta * 0.35)


## It comes off. `fling` is how hard it is thrown away from you; `beaten` means you did it, so you score.
func _unlatch(s: GiftSoul, fling: float, beaten: bool) -> void:
	latched = null
	s.latched = false
	if is_instance_valid(_biter):
		_biter.queue_free()
	_biter = null
	var p := s.part
	if not s.valid():
		return
	var cam := main.elf.camera
	p.global_position = cam.global_position + cam.global_basis * BITER
	p.freeze = false
	p.collision_layer = Part.LAYER
	p.visible = true
	p.covered = false
	p.linear_velocity = -cam.global_basis.z * fling + Vector3(0, 2.0 if fling > 0.0 else 0.0, 0) + cam.global_basis.x * _rng.randf_range(-2.0, 2.0)
	s.rest = float(_g.attack.stun)
	s.hit_cd = float(_g.attack.hit_gap)
	_set_mood(s, GiftSoul.Mood.DAZED)
	s.anger = _tuning("mutter")
	if beaten:
		main.events.say("MSG_GIFT_SHAKEOFF", 1.6)
		main.events.tell(&"gift_calmed", p.global_position, {"part": p})
		_speak(s, "STUN", true)


func _stun(s: GiftSoul) -> void:
	if s.mood == GiftSoul.Mood.DAZED:
		return
	s.rest = float(_g.attack.stun)
	_set_mood(s, GiftSoul.Mood.DAZED)
	s.anger = _tuning("mutter")
	s.part.apply_torque_impulse(Vector3(1.0, 0.0, 0.6) * s.part.mass)
	_speak(s, "STUN", true)
	main.events.tell(&"gift_calmed", s.part.global_position, {"part": s.part})


# several at once: huddle, shout, leap

func _gang(delta: float) -> void:
	_pile_cd = maxf(0.0, _pile_cd - delta)
	var a: Dictionary = _g.attack
	if _leap > 0.0:
		_leap -= delta
		for s in _pile:
			if s.valid() and (s.part.global_position - main.elf.global_position).length() < 1.1:
				_pile_hit()
				return
		if _leap <= 0.0:
			_pile.clear()
			_pile_cd = float(a.pile_gap) * 0.5            # missed: you stepped aside
		return
	if _huddle > 0.0:
		_huddle -= delta
		for s in _pile:
			if s.valid():
				_rattle(s, delta, 2.5)
				s.beat = 1.0
		if _huddle <= 0.0:
			_leap_now()
		return
	if _pile_cd > 0.0:
		return
	var near: Array[GiftSoul] = []
	for s: GiftSoul in _souls.values():
		if s.valid() and s.mood == GiftSoul.Mood.ATTACK and s != latched and (s.part.global_position - main.elf.global_position).length() < float(a.pile_range):
			near.append(s)
	if near.size() >= int(a.pile_size):
		_pile = near
		_huddle = float(a.pile_huddle)
		main.events.say("MSG_PILE", 1.5)
		for s in near:
			s.face.yell(1.0)
		_speak(near[0], "ATTACK", true)
		_hr("GIFTG_PILE")


func _leap_now() -> void:
	var a: Dictionary = _g.attack
	_leap = 0.9
	for s in _pile:
		if s.valid():
			var dir := (main.elf.global_position + Vector3.UP * 1.2 - s.part.global_position).normalized()
			s.part.apply_central_impulse((dir * float(a.pile_leap) + Vector3.UP * 2.0) * s.part.mass)
			s.face.moving(1.0)


func _pile_hit() -> void:
	var a: Dictionary = _g.attack
	var at := main.elf.global_position
	var away := Vector3.ZERO
	for s in _pile:
		if s.valid():
			away += at - s.part.global_position
			s.rest = float(a.rest)
			_set_mood(s, GiftSoul.Mood.DAZED)
	away.y = 0.0
	main.elf.shove(away.normalized() * float(a.pile_shove))
	main.magic.let_go()
	main.events.tell(&"gift_pile", at, {})
	main.events.say("MSG_PILE_HIT", 2.0)
	_leap = 0.0
	_pile.clear()
	_pile_cd = float(a.pile_gap)


# ---------------------------------------------------------------- idle chatter, arguments, carrying

func _chatter(delta: float) -> void:
	var t: Dictionary = _g.talk
	var elf := main.elf
	_idle -= delta
	if _idle <= 0.0:
		_idle = float(t.idle_every) * _rng.randf_range(0.7, 1.3)
		var cand := _talkers(float(t.range))
		if not cand.is_empty():
			_speak(cand[_rng.randi_range(0, cand.size() - 1)], "IDLE")
	_still_cd = maxf(0.0, _still_cd - delta)
	_still = _still + delta if elf.velocity.length() < 0.2 else 0.0
	if _still > float(t.still_after) and _still_cd <= 0.0:
		_still_cd = float(t.still_every)
		var near := _talkers(7.0)
		if not near.is_empty():
			near.sort_custom(func(a: GiftSoul, b: GiftSoul) -> bool: return a.part.global_position.distance_to(elf.global_position) < b.part.global_position.distance_to(elf.global_position))
			_speak(near[0], "STILL")
	var held := main.magic.held
	if held != null:
		var s := soul_of(held)
		if s != null:
			if not s.told.has("grinder") and held.global_position.distance_to(GRINDER) < float(t.grinder_near):
				s.told["grinder"] = true
				_speak(s, "GRINDER", true)
			elif not s.told.has("chute") and held.global_position.distance_to(main.room.chute_mouth) < float(t.chute_near):
				s.told["chute"] = true
				_speak(s, "CHUTE", true)
	if _souls.size() < 2:
		return
	var souls: Array[GiftSoul] = []
	for s: GiftSoul in _souls.values():
		if s.valid() and s.mood != GiftSoul.Mood.ATTACK and not s.part.covered:
			souls.append(s)
	var near_sq := float(t.near) * float(t.near)
	var argue_gap := float(t.argue_gap)
	for i in souls.size():
		var a := souls[i]
		var pa := a.part.global_position
		var id_a := a.part.get_instance_id()
		for j in range(i + 1, souls.size()):
			var b := souls[j]
			if pa.distance_squared_to(b.part.global_position) >= near_sq:
				continue
			var key: int = (id_a << 32) ^ b.part.get_instance_id()
			if _clock - float(_argued.get(key, -99.0)) > argue_gap:
				_argued[key] = _clock
				if _speak(a, "NEAR", true):
					var ws: WeakRef = weakref(self)
					get_tree().create_timer(1.4, false).timeout.connect(func() -> void:
						var g := ws.get_ref() as Gifts
						if g != null and b.valid() and g.active:
							g._speak(b, "REPLY", true))
				return


func _talkers(reach: float) -> Array[GiftSoul]:
	var out: Array[GiftSoul] = []
	for p: Part in get_tree().get_nodes_in_group(&"parts"):
		if p.covered or p.global_position.distance_to(main.elf.global_position) > reach:
			continue
		var s := soul_of(p)
		if s != null and s.part == p and not out.has(s):
			out.append(s)
	return out


# ---------------------------------------------------------------- the chute

## Something went down the chute. If it was angry it gets the last word; if it was turned down it may come back.
func _on_arrived(p: Part) -> void:
	if not _working() or not p.is_queued_for_deletion() or not p.is_present():
		return
	var s: GiftSoul = _souls.get(p, null)
	if s == null:
		s = _make(p)
	var mouth := main.room.chute_mouth
	if s.angry():
		main.events.tell(&"angry_shipped", mouth, {"part": null})
		main.events.say("MSG_ANGRY_SHIP", 2.0)
		var b := _bubble(_line(s.kind, "FAREWELL"), s.kind, main, Vector3.ZERO)
		b.follow = null
		b.global_position = mouth + Vector3(-0.4, 0.5, 0) + Vector3(0, 0.3, 0)
		b.life = float(_g.talk.life) + 1.0
		_voice(b.text(), s, b.global_position)
		_hr("GIFTG_ANGRY")
	var verdict: StringName
	if p.has_meta(&"final_verdict"):
		verdict = StringName(p.get_meta(&"final_verdict"))
	else:
		verdict = Inspection.judge(p.facts(), main.shift.rule_in_force(), main.data.tuning.inspection).verdict
	if verdict == Inspection.REJECTED and _crawlers.size() < int(_g.crawl.max) and _rng.randf() < float(_g.crawl.chance[clampi(_day, 0, 4)]):
		_crawl_back(p, s)


## The same present, copied out of the one being thrown away, waits a few seconds and crawls out of the chute with a complaint.
func _crawl_back(p: Part, old: GiftSoul) -> void:
	var q := main.factory.make(p.id, Room.CHUTE + Vector3(-0.6, -0.5, 0))
	q.adopt(p)
	q.covered = true
	q.freeze = true
	q.collision_layer = 0
	q.visible = false
	_crawlers.append(q)
	var s := GiftSoul.new(q, old.kind)
	s.returned = true
	s.bites = old.bites
	_souls[q] = s
	var ws: WeakRef = weakref(self)
	var wq: WeakRef = weakref(q)
	get_tree().create_timer(float(_g.crawl.delay), false).timeout.connect(func() -> void:
		var g := ws.get_ref() as Gifts
		var part := wq.get_ref() as Part
		if g != null and part != null:
			g._emerge(part, s))


func _emerge(q: Part, s: GiftSoul) -> void:
	_crawlers.erase(q)
	if not is_instance_valid(q) or q.is_queued_for_deletion() or not _working():
		return
	q.global_position = Vector3(Room.CHUTE.x - 0.45, 0.8, Room.CHUTE.z)
	q.freeze = false
	q.collision_layer = Part.LAYER
	q.visible = true
	q.covered = false
	q.linear_velocity = Vector3(-float(_g.crawl.speed), 2.4, _rng.randf_range(-0.5, 0.5))
	s.anger = _tuning("shake")
	_set_mood(s, GiftSoul.Mood.SHAKE)
	s.face.hold_form(tr("GIFT_FORM_TEXT"))
	main.events.tell(&"gift_crawl", q.global_position, {"part": q})
	main.events.say("MSG_CRAWL", 2.0)
	_speak(s, "BACK", true)
	_hr("GIFTG_CRAWL")
