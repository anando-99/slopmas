class_name SantaAudio
extends Node
## The sounds of the Big Santa sequence: one-shots through a small pool, a few 3D ones, looping ambience, and Santa's deep
## voice, which is the workshop's gibberish syllables played slow. Plays only. Design: design/gdd/big-santa.md

const DIR := "res://assets/audio/"
const SYLLABLES := 8
const POOL := 10

var speaking := false              ## the deep voice is talking: Santa's jaw follows this
var voice_pitch := 0.5
var _pool: Array[AudioStreamPlayer] = []
var _near: Array[AudioStreamPlayer3D] = []
var _next := 0
var _next_near := 0
var _loops := {}
var _cache := {}
var _mouth: AudioStreamPlayer
var _queue := 0
var _until := 0.0
var _spoken := 0
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	_rng.randomize()
	for i in POOL:
		var p := AudioStreamPlayer.new()
		p.bus = &"Master"
		add_child(p)
		_pool.append(p)
	for i in 4:
		var p3 := AudioStreamPlayer3D.new()
		p3.bus = &"Master"
		p3.unit_size = 8.0
		p3.max_distance = 80.0
		add_child(p3)
		_near.append(p3)
	_mouth = AudioStreamPlayer.new()
	_mouth.bus = &"Master"
	add_child(_mouth)


const PREWARM := [
	"santa_snore", "santa_creak", "power_down", "santa_step", "santa_step_2", "santa_dust",
	"santa_roar", "santa_crash", "santa_grunt", "santa_lift", "music_santa_wind", "santa_whoosh",
	"santa_hohoho", "music_santa_cell", "santa_bars", "santa_keys", "santa_drip", "santa_chains",
	"santa_thud", "santa_slot", "santa_crunch_0", "santa_crunch_1", "santa_crunch_2",
]


func prewarm() -> void:
	for n: String in PREWARM:
		stream(n)
	for i in SYLLABLES:
		stream("gib_%d" % i)


func stream(n: String) -> AudioStream:
	if not _cache.has(n):
		var path := DIR + n + ".wav"
		_cache[n] = load(path) if ResourceLoader.exists(path) else null
		if _cache[n] == null:
			push_warning("Missing sound: " + path)
	return _cache[n]


## A sound from nowhere. Returns the player so a caller can stop it.
func play(n: String, db := 0.0, pitch := 1.0) -> AudioStreamPlayer:
	var s := stream(n)
	var p := _pool[_next]
	_next = (_next + 1) % POOL
	if s == null:
		return p
	p.stream = s
	p.volume_db = db
	p.pitch_scale = pitch
	p.play()
	return p


## A sound from a place in the world.
func play_at(n: String, at: Vector3, db := 0.0, pitch := 1.0) -> void:
	var s := stream(n)
	var p := _near[_next_near]
	_next_near = (_next_near + 1) % _near.size()
	if s == null:
		return
	p.stream = s
	p.global_position = at
	p.volume_db = db
	p.pitch_scale = pitch
	p.play()


## A loop that runs until `quiet(n)` or `stop_all()`.
func loop(n: String, db := 0.0) -> void:
	if _loops.has(n):
		return
	var s := stream(n)
	if s == null:
		return
	var w := s as AudioStreamWAV
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_end = int(w.get_length() * w.mix_rate)
	var p := AudioStreamPlayer.new()
	p.bus = &"Master"
	p.stream = w
	p.volume_db = db
	add_child(p)
	p.play()
	_loops[n] = p


func quiet(n: String, secs := 0.6) -> void:
	if not _loops.has(n):
		return
	var p: AudioStreamPlayer = _loops[n]
	_loops.erase(n)
	var tw := p.create_tween()
	tw.tween_property(p, "volume_db", -60.0, secs)
	tw.tween_callback(p.queue_free)


## Santa's voice. `deep` 1 is the full cellar; the guard is higher.
func say(text: String, pitch := 0.5, secs := 0.0) -> void:
	voice_pitch = pitch
	_queue = clampi(text.length() / 2, 3, 60) if secs <= 0.0 else clampi(int(secs / (0.1 / pitch * 1.3)), 2, 60)
	_spoken = 0
	_until = 0.0
	speaking = true


func hush() -> void:
	_queue = 0
	speaking = false
	_mouth.stop()


func stop_all() -> void:
	hush()
	for p in _pool:
		p.stop()
	for p in _near:
		p.stop()
	for n: String in _loops.keys():
		(_loops[n] as AudioStreamPlayer).queue_free()
	_loops.clear()


func _process(delta: float) -> void:
	if not speaking:
		return
	_until -= delta
	if _until > 0.0:
		return
	if _queue <= 0:
		speaking = false
		return
	_queue -= 1
	_spoken += 1
	var s := stream("gib_%d" % _rng.randi_range(0, SYLLABLES - 1))
	if s != null:
		_mouth.stream = s
		_mouth.pitch_scale = voice_pitch * _rng.randf_range(0.92, 1.06) * (0.85 if _queue < 3 else 1.0)
		_mouth.volume_db = 2.0
		_mouth.play()
	_until = 0.1 / voice_pitch * (2.4 if _spoken % 6 == 0 else 1.05)
