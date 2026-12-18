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
}
const SYLLABLES := 8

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
var _tooting: Part = null
var _toot := 0.0


func setup(data: GameData, ev: Events) -> void:
	_t = data.tuning.sound
	for n: String in names():
		var path := DIR + n + ".wav"
		if ResourceLoader.exists(path):
			_streams[n] = load(path)
		else:
			push_warning("Missing sound: " + path)
	for i in int(_t.voices):
		var v := AudioStreamPlayer3D.new()
		v.unit_size = 6.0
		add_child(v)
		_voices.append(v)
	_mouth = AudioStreamPlayer.new()
	add_child(_mouth)
	_music = AudioStreamPlayer.new()
	_music.volume_db = _t.music_volume_db
	add_child(_music)
	ev.happened.connect(_on_event)


## Every sound file the game uses.
static func names() -> Array[String]:
	var out: Array[String] = ["toot", "burp", "squeak", "music"]
	for k: StringName in PLAYS:
		if not out.has(PLAYS[k]):
			out.append(PLAYS[k])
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
				play("squeak", where, clampf(1.3 - 0.2 * info.mass, 0.7, 1.3), linear_to_db(clampf(loud, 0.05, 1.0)))
		&"tick":
			play("tick_%d" % (clampi(info.step, 0, 5)), where)
		&"alive":
			if (info.part as Part).fuse < 0.0:
				_tooting = info.part
				_toot = 0.0
		&"ground":
			play("chew", where)
			get_tree().create_timer(0.75).timeout.connect(play.bind("burp", where))
		_:
			if PLAYS.has(what):
				play(PLAYS[what], where)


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


func music(on: bool, hurry := false) -> void:
	_music.pitch_scale = 1.3 if hurry else 1.0
	if on and not _music.playing and _streams.has("music"):
		var s: AudioStreamWAV = _streams.music
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_end = int(s.get_length() * s.mix_rate)
		_music.stream = s
		_music.play()
	elif not on:
		_music.stop()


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
