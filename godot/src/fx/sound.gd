class_name Sound
extends Node3D
## Every action gets a silly sound, and Gretchen speaks gibberish. Listens only. Design: design/gdd/funny-sound.md

const DIR := "res://assets/audio/"
## What happened -> which sound. "landed", "tick" and "alive" are handled in code.
const PLAYS := {
	&"lifted": "lift", &"let_go": "drop", &"threw": "throw", &"slipped": "slip", &"clicked": "click", &"glued": "glue",
	&"glue_empty": "glue_empty", &"wound": "wind", &"popped": "boing", &"fizzled": "fart", &"falling": "scream", &"hopped": "squeak",
	&"paper": "paper", &"taped": "tape", &"stamped": "stamp", &"accepted": "accepted", &"rejected": "rejected", &"ground": "chew",
	&"memo": "memo", &"last_call": "alarm", &"punched": "punch", &"step": "step", &"refused": "glue_empty",
	&"launched": "rocket", &"danced": "squeak", &"honked": "quack", &"bitten": "honk", &"bananaslip": "bananaslip", &"kevin_slipped": "bananaslip",
	&"sneaking": "giggle", &"stolen": "evil_giggle", &"heist": "evil_giggle", &"snatched": "gasp", &"bonked": "bonk", &"littered": "squeak",
	&"pressed": "explosion", &"cocoa": "slurp", &"fish": "fish_song", &"lunch": "bell", &"lunch_over": "bell", &"blackout": "power_down",
	&"gravity": "gravity", &"turbo": "alarm",
}
## Somebody in the sound department has a soundboard. One pick from the list, on top of the normal sound.
const MEMES := {
	&"rejected": ["boom", "v_bruh", "violin", "laugh", "boo", "sad_fart", "v_skill_issue", "v_ratio", "v_minus_aura", "v_cooked"],
	&"dropped_toy": ["aww", "violin", "pipe", "v_bruh"],
	&"bananaslip": ["laugh", "v_skill_issue", "v_cooked"],
	&"heist": ["v_kevin", "dun", "v_no"],
	&"stolen": ["v_kevin", "scratch"],
	&"bonked": ["cry", "rimshot", "v_nice"],
	&"kevin_slipped": ["airhorn", "laugh", "v_wow"],
	&"snatched": ["v_nice", "cash"],
	&"bitten": ["v_no", "scream"],
	&"fizzled": ["aww", "v_mid", "rimshot"],
	&"pressed": ["v_bruh", "v_no", "boom"],
	&"popped": ["yay", "v_wow"],
	&"ground": ["v_sus"],
}
const BOOK := ["airhorn", "v_sigma", "v_cook", "aura_up", "yay"]
const FINE := ["cash", "v_mid", "v_nice", "v_six_seven", "v_plus_aura"]
const LOOSE := ["toot", "burp", "squeak", "pipe", "chicken", "quack", "flush", "pickaxe", "v_welcome", "v_slopmas", "v_fired", "v_get_out", "v_sponsor",
	"v_combo", "v_six_seven", "aura_up", "aura_down", "dun", "whale", "glitch", "error", "nope", "cash", "ui_tick", "ui_click", "type", "explosion", "yay", "boom"]
const TRACKS := ["title", "0", "1", "2", "3", "4", "wellness", "coal", "end"]
const SYLLABLES := 8

## Features add their own: event -> sound, event -> joke pool, and sounds they play by name.
static var more_plays := {}
static var more_memes := {}
static var more_loose: Array = []

var speaking := false
var _t: Dictionary
var _streams := {}
var _voices: Array[AudioStreamPlayer3D] = []
var _next_voice := 0
var _last_played := {}
var _clock := 0.0
var _mouth: AudioStreamPlayer
var _music: AudioStreamPlayer
var _queue := 0
var _until_syllable := 0.0
var _spoken := 0
var _rng := RandomNumberGenerator.new()   # sound only; never touches the game
var _desk: AudioStreamPlayer          ## menus and other sounds that come from nowhere
var _joke: AudioStreamPlayer
var _joke_at := -9.0
var _track := ""
var _muffle: AudioEffectLowPassFilter
var _parts: Dictionary
var _tooting: Part = null
var _toot := 0.0


func setup(data: GameData, ev: Events) -> void:
	_t = data.tuning.sound
	_parts = data.parts
	_make_buses()
	for n: String in names():
		var path := DIR + n + ".wav"
		if ResourceLoader.exists(path):
			_streams[n] = load(path)
		else:
			push_warning("Missing sound: " + path)
	for i in int(_t.voices):
		var v := AudioStreamPlayer3D.new()
		v.unit_size = 6.0
		v.bus = &"Toys"
		add_child(v)
		_voices.append(v)
	_mouth = _player(&"Master")
	_music = _player(&"Music")
	_music.volume_db = _t.music_volume_db
	_desk = _player(&"Master")
	_desk.process_mode = Node.PROCESS_MODE_ALWAYS
	_joke = _player(&"Master")
	_joke.volume_db = -3.0
	ev.happened.connect(_on_event)


func _player(bus: StringName) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus
	add_child(p)
	return p


## Toys echo a little in the workshop; music can be muffled; nothing can blow the speakers.
func _make_buses() -> void:
	if AudioServer.get_bus_index(&"Music") >= 0:
		_muffle = AudioServer.get_bus_effect(AudioServer.get_bus_index(&"Music"), 0)
		return
	AudioServer.add_bus_effect(0, AudioEffectHardLimiter.new())
	for n: StringName in [&"Music", &"Toys"]:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, n)
	_muffle = AudioEffectLowPassFilter.new()
	_muffle.cutoff_hz = 20500.0
	AudioServer.add_bus_effect(AudioServer.get_bus_index(&"Music"), _muffle)
	var room := AudioEffectReverb.new()
	room.room_size = 0.35
	room.wet = 0.12
	AudioServer.add_bus_effect(AudioServer.get_bus_index(&"Toys"), room)


func volume(key: String, v: float) -> void:
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(&"Music") if key == "music" else 0, linear_to_db(maxf(v, 0.0001)))


func muffle(on: bool) -> void:
	_muffle.cutoff_hz = 500.0 if on else 20500.0


## For features: call before or after setup, as often as you like.
func register(plays: Dictionary, memes: Dictionary, loose: Array) -> void:
	more_plays.merge(plays, true)
	more_memes.merge(memes, true)
	for n: String in loose:
		if not more_loose.has(n):
			more_loose.append(n)
	for n: String in names():
		if not _streams.has(n) and ResourceLoader.exists(DIR + n + ".wav"):
			_streams[n] = load(DIR + n + ".wav")


## Every sound file the game uses.
static func names() -> Array[String]:
	var out: Array[String] = []
	var seen := {}
	for list: Array in [LOOSE, BOOK, FINE, PLAYS.values(), more_plays.values(), more_loose] + MEMES.values() + more_memes.values():
		for n: String in list:
			if not seen.has(n):
				seen[n] = true
				out.append(n)
	for t: String in TRACKS:
		out.append("music_" + t)
	for i in 8:
		out.append("combo_%d" % i)
	for i in 6:
		out.append("tick_%d" % i)
	for i in SYLLABLES:
		out.append("gib_%d" % i)
	return out


func _on_event(what: StringName, where: Vector3, info: Dictionary) -> void:
	match what:
		&"landed":
			var loud := inverse_lerp(_t.land_quiet, _t.land_loud, info.speed)
			if loud > 0.0:
				var own: String = _parts[(info.part as Part).id].get("land", "squeak")
				play(own, where, clampf(1.3 - 0.2 * info.mass, 0.7, 1.3), linear_to_db(clampf(loud, 0.05, 1.0)))
		&"tick":
			play("tick_%d" % (clampi(info.step, 0, 5)), where)
		&"alive":
			if (info.part as Part).fuse < 0.0:
				_tooting = info.part
				_toot = 0.0
		&"ground":
			play("chew", where)
			var ws: WeakRef = weakref(self)
			get_tree().create_timer(0.75).timeout.connect(func() -> void:
				var s := ws.get_ref() as Sound
				if s != null:
					s.play("burp", where))
			if info.parts > 2:
				meme(MEMES[&"ground"])
		_:
			if PLAYS.has(what):
				play(PLAYS[what], where)
			elif more_plays.has(what):
				play(more_plays[what], where)
			if what == &"accepted":
				play("flush", where)
				meme(BOOK if info.get("book", false) else FINE)
			elif MEMES.has(what):
				meme(MEMES[what])
			elif more_memes.has(what):
				meme(more_memes[what])


## One joke at a time, or it is just noise.
func meme(pool: Array) -> void:
	if _clock - _joke_at < float(_t.meme_gap):
		return
	_joke_at = _clock
	_say_on(_joke, pool[_rng.randi_range(0, pool.size() - 1)])


## A sound with no place in the room: menus, combos, popups.
func ui(sound: String) -> void:
	_say_on(_desk, sound)


func _say_on(p: AudioStreamPlayer, sound: String) -> void:
	if _streams.has(sound):
		p.stream = _streams[sound]
		p.play()


func play(sound: String, where: Vector3, pitch := 1.0, db := 0.0) -> void:
	if not _streams.has(sound) or _clock - float(_last_played.get(sound, -9.0)) < _t.min_gap:
		return
	_last_played[sound] = _clock
	var v := _voices[_next_voice]
	_next_voice = (_next_voice + 1) % _voices.size()
	v.stream = _streams[sound]
	v.global_position = where
	v.pitch_scale = pitch * _rng.randf_range(1.0 - _t.pitch_spread, 1.0 + _t.pitch_spread)
	v.volume_db = db
	v.play()


## Say a line in gibberish: about one syllable per two letters.
func speak(text: String) -> void:
	_queue = clampi(text.length() / 2, 2, 45)
	_spoken = 0
	_until_syllable = 0.0
	speaking = true


func hush() -> void:
	_queue = 0
	speaking = false
	_mouth.stop()


## Play a track from the start, or keep going if it is already on. "" stops.
func music(track: String, hurry := false) -> void:
	_music.pitch_scale = 1.3 if hurry else 1.0
	if track == _track and _music.playing:
		return
	_track = track
	_music.stop()
	if _streams.has("music_" + track):
		var s: AudioStreamWAV = _streams["music_" + track]
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_end = int(s.get_length() * s.mix_rate)
		_music.stream = s
		_music.play()


func track() -> String:
	return _track


func _process(delta: float) -> void:
	_clock += delta
	if speaking:
		_until_syllable -= delta
		if _until_syllable <= 0.0:
			if _queue <= 0:
				speaking = false
			else:
				_queue -= 1
				_spoken += 1
				if _streams.has("gib_0"):
					_mouth.stream = _streams["gib_%d" % _rng.randi_range(0, SYLLABLES - 1)]
					# flat and bored, sagging towards the end of the line
					_mouth.pitch_scale = _rng.randf_range(0.94, 1.06) * (0.86 if _queue < 3 else 1.0)
					_mouth.play()
				_until_syllable = float(_t.syllable_time) * (3.0 if _spoken % 7 == 0 else 1.15)
	if is_instance_valid(_tooting) and _tooting.is_running() and not _tooting.covered:
		_toot -= delta
		if _toot <= 0.0:
			_toot = 0.9
			play("toot", _tooting.global_position)
