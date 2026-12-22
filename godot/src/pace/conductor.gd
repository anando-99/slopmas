class_name Conductor
extends Node
## The director in front of the shift's troubles. Initiatives, visitors, Kevin, angry presents and the wheel still do their own thing, but they
## ask `Conductor.ask(kind, id)` before they begin. It keeps one tension curve per shift (calm start, build-up, peak, breather, finale), one
## headline at a time, no repeats close together, new things first, mercy when the player struggles, pressure when they cruise, and a small
## filler when nothing has happened for a while. With no conductor everything works as before. Design: design/gdd/pacing.md

signal said(id: String)

static var active: Conductor

var seen := {}                     ## id -> times met, over the whole career (own file next to the save)
var struggling := false
var cruising := false
var denied := 0                    ## counters for the report
var granted := 0
var fillers := 0
var helps := 0

var _main: Main
var _t: Dictionary
var _day := 0
var _on := false
var _recent: Array[Dictionary] = []    ## {id, family, at}
var _points: Array[Vector2] = []       ## the tension curve of this shift: progress -> 0 to 1
var _headline_end := -999.0
var _headline_on := false
var _last_news := 0.0
var _last_filler := -999.0
var _next_help := 0.0
var _mistakes := 0
var _judged := 0.0
var _last_start := -999.0
var _recent_fillers: Array[String] = []
var _path := ""


## `Conductor.ask(&"villain", "krampus")`: may this begin right now? True when nobody is conducting.
static func ask(kind: StringName, id := "") -> bool:
	return active == null or not is_instance_valid(active) or active.permit(kind, id)


## Has the player not met this yet? False when nobody is conducting.
static func unseen(id: String) -> bool:
	return active != null and is_instance_valid(active) and active._on and not active.seen.has(id)


## Which of `ids` goes next: something not met yet first, then whatever was met least. An index; random when nobody is conducting.
static func prefer(ids: Array, rng: RandomNumberGenerator) -> int:
	if active == null or not is_instance_valid(active) or not active._on or ids.size() < 2:
		return rng.randi_range(0, ids.size() - 1)
	var best: Array[int] = []
	var least := 1 << 30
	for i in ids.size():
		var n := int(active.seen.get(String(ids[i]), 0))
		if n < least:
			least = n
			best = []
		if n == least:
			best.append(i)
	return best[rng.randi_range(0, best.size() - 1)]


func setup(main: Main) -> void:
	_main = main
	_t = main.data.tuning.pace
	_path = main.save_path.get_basename() + ".pace.json"
	_load()
	main.events.happened.connect(_on_news)
	main.sound.register({}, {}, ["bell", "mail_ding", "v_wow", "aww", "rimshot", "laugh", "v_mid", "sad_fart", "v_bruh", "airhorn", "bonk", "boom", "burp",
		"cash", "yay", "dun", "aura_up", "fanfare_0", "fanfare_1", "fanfare_2", "fanfare_3", "fanfare_4", "gift_gv_a_0", "gift_gv_a_1", "gift_gv_a_2", "gift_gv_a_3"])
	active = self


func _exit_tree() -> void:
	if active == self:
		active = null


func start(day: int) -> void:
	_day = day
	_on = bool(_t.on) and not _main.shift.mine
	_recent.clear()
	_headline_end = -999.0
	_headline_on = false
	_last_news = 0.0
	_last_filler = float(_t.filler.first) - float(_t.filler.gap)
	_next_help = float(_t.mercy.help_first)
	_mistakes = 0
	_judged = 0.0
	_last_start = -999.0
	struggling = false
	cruising = false
	denied = 0
	granted = 0
	fillers = 0
	helps = 0
	_recent_fillers.clear()
	_build_curve()


func stop() -> void:
	_on = false
	_save()


func now() -> float:
	return _main.shift.elapsed


# ---------------------------------------------------------------- the curve

## Calm start, build-up to the peak, a breather, the finale in the last minute. All fractions of the shift.
func _build_curve() -> void:
	var length := _main.shift.time_left()
	var fin := clampf(1.0 - float(_t.finale) / maxf(length, 1.0), 0.5, 0.95)
	var peak := float(_t.peak_at)
	var breather := float(_t.breather_len)
	_points = [Vector2(0.0, _t.calm_cap), Vector2(_t.calm, _t.calm_cap), Vector2(peak, _t.peak_cap),
		Vector2(minf(peak + 0.05, fin - breather), _t.peak_cap), Vector2(fin - breather * 0.4, _t.breather_cap),
		Vector2(fin, _t.breather_cap), Vector2(minf(fin + 0.08, 0.98), _t.finale_cap), Vector2(1.0, _t.finale_cap)]
	_points.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)


func curve(p: float) -> float:
	for i in range(1, _points.size()):
		if p <= _points[i].x:
			var a := _points[i - 1]
			var b := _points[i]
			return lerpf(a.y, b.y, (p - a.x) / maxf(b.x - a.x, 0.0001))
	return _points[-1].y if not _points.is_empty() else 1.0


## How much trouble may be going on at this moment, in cost units.
func cap() -> float:
	var c := curve(_main.shift.progress()) * float(_t.cap_scale) * float(_t.day_scale[clampi(_day, 0, 4)])
	if struggling:
		c *= float(_t.mercy.cap)
	elif cruising:
		c *= float(_t.pressure.cap)
	return c


# ---------------------------------------------------------------- permission

func _cost_of(kind: String, id: String) -> int:
	return int(_t.cost_id.get(id, _t.cost.get(kind, 2)))


func is_headline(kind: String, id: String) -> bool:
	return kind == "villain" or kind == "wheel" or _t.headline.has(id)


## What is going on now and how heavy it is.
func load_now() -> float:
	var sum := 0.0
	for n in PaceLoad.names(_main):
		var parts := n.split(":")
		match parts[0]:
			"visitor":
				sum += _cost_of("villain", parts[1])
			"wheel":
				sum += _cost_of("wheel", "")
			"chaos":
				sum += _cost_of("chaos", parts[1])
			"window":
				sum += _cost_of("window", parts[1])
			"effect":
				sum += _cost_of("effect", parts[1])
			"gifts":
				sum += _cost_of("gift", "")
			_:
				sum += _cost_of(parts[0], "")
	return sum


func headline_running() -> bool:
	for n in PaceLoad.names(_main):
		var parts := n.split(":")
		var id := parts[1] if parts.size() > 1 else ""
		if parts[0] in ["visitor", "wheel"] or _t.headline.has(id):
			return true
	return false


func _family(id: String) -> String:
	return String(_t.family.get(id, id))


func permit(kind: StringName, id: String) -> bool:
	if not _on or _main.shift.state != Shift.State.WORKING:
		return true
	var k := String(kind)
	var why := ""
	var t := now()
	var cost := _cost_of(k, id)
	var head := is_headline(k, id)
	var gap_scale := float(_t.mercy.gap) if struggling else (float(_t.pressure.gap) if cruising else 1.0)
	if _main.shift.time_left() < float(_t.no_new_under) and cost >= 2:
		why = "too late"
	elif t - _last_start < float(_t.min_gap) * gap_scale:
		why = "too soon"
	elif load_now() + cost > cap():
		why = "tension"
	elif PaceLoad.count(_main) >= int(_t.max_major[clampi(_day, 0, 4)]) and cost >= 2:
		why = "crowded"
	elif head and (headline_running() or t - _headline_end < float(_t.headline_gap[clampi(_day, 0, 4)]) * gap_scale):
		why = "one headline"
	else:
		for r in _recent:
			if (r.id == id and t - float(r.at) < float(_t.repeat_gap) * gap_scale) or (r.family == _family(id) and t - float(r.at) < float(_t.family_gap) * gap_scale):
				why = "repeat"
				break
	if why != "":
		denied += 1
		return false
	granted += 1
	_last_start = t
	_recent.append({"id": id, "family": _family(id), "at": t})
	seen[id] = int(seen.get(id, 0)) + 1
	if k == "kevin":
		_recent.pop_back()                     # he is a regular; only the load counts
	return true


# ---------------------------------------------------------------- watching

func _on_news(what: StringName, _where: Vector3, _info: Dictionary) -> void:
	if _on and _t.news.has(String(what)):
		_last_news = now()


func _physics_process(delta: float) -> void:
	if not _on or _main.shift.state != Shift.State.WORKING or not _main.playing:
		return
	_judged -= delta
	var head := headline_running()
	if _headline_on and not head:
		_headline_end = now()
	_headline_on = head
	if _judged <= 0.0:
		_judged = 1.0
		_judge()
		_maybe_help()
		_maybe_filler()


## Is this player behind, or running ahead?
func _judge() -> void:
	var sh := _main.shift
	var p := sh.progress()
	var m: Dictionary = _t.mercy
	var span := 0.75
	var expected := float(sh.quota) * clampf((p - float(m.first_p)) / span, 0.0, 1.0)
	var accepted := float(sh.stats.accepted)
	struggling = p > 0.3 and accepted < float(sh.quota) and (expected - accepted >= float(m.behind) or int(sh.stats.rejected) >= int(m.rejects) + int(accepted))
	cruising = not struggling and (accepted - expected >= float(_t.pressure.ahead) or (accepted >= float(sh.quota) and p < 0.8))


# ---------------------------------------------------------------- mercy

func _maybe_help() -> void:
	if not struggling or now() < _next_help or _main.first_day.calm() or _main.magic.held != null:
		return
	var sh := _main.shift
	if _mistakes < int(_t.mercy.mistakes) and sh.progress() >= float(_t.mercy.mistake_after) and sh.stats.accepted + 1 >= sh.quota:
		_mistakes += 1
		_next_help = now() + float(_t.mercy.help_every)
		_kind_mistake()
		return
	_next_help = now() + float(_t.mercy.help_every)
	_free_part()


## The part the toy on the bench is missing, dropped in front of the player.
func _free_part() -> void:
	var need := ""
	for p: Part in get_tree().get_nodes_in_group(&"parts"):
		if p.toy != "" and not p.is_present() and not p.covered and p.global_position.y > 0.7 and p.global_position.z > -2.3 and p.global_position.z < 0.2:
			var missing: Dictionary = p.facts().missing
			if not missing.is_empty():
				need = String(missing.keys()[0])
				break
	if need == "":
		return
	var e := _main.elf
	var at := e.global_position - e.global_basis.z * 1.1 + Vector3(0, 1.6, 0)
	var part := _main.factory.make(need, at)
	part.linear_velocity = Vector3(0, 1.0, 0)
	_main.comedy.burst(at, 24, Comedy._party(), 2.0)
	_main.events.say("PACE_MERCY_PART", 2.4)
	_main._say(_main._line("PACE_MERCY_PART_SAYS"))
	_main.sound.ui("cash")
	helps += 1
	_main.events.tell(&"pace_help", at, {"kind": "part", "id": need})


## One rejected present becomes accepted, or one present is counted twice.
func _kind_mistake() -> void:
	var sh := _main.shift
	if int(sh.stats.rejected) > 0:
		sh.stats.rejected -= 1
	sh.record(Inspection.COMPLIANT)
	_main.events.say("PACE_MERCY_MISTAKE", 2.6)
	_main._say(_main._line("PACE_MERCY_MISTAKE_SAYS"))
	_main.sound.ui("aura_up")
	_main.hud.flash(Ui.GOLD, 0.2)
	helps += 1
	_main.events.tell(&"pace_help", _main.elf.global_position, {"kind": "mistake"})


# ---------------------------------------------------------------- fillers

func _maybe_filler() -> void:
	var f: Dictionary = _t.filler
	var t := now()
	if t - _last_news < float(f.quiet) or t - _last_filler < float(f.gap) or load_now() > float(f.load_max):
		return
	if _main.hud.popup.visible or _main.away or _main.elf.frozen:
		return
	var options: Array = []
	for e: Dictionary in _t.fillers:
		if not _recent_fillers.has(e.id) and _possible(e):
			options.append(e)
	if options.is_empty():
		_recent_fillers.clear()
		return
	var pick: Dictionary = options[prefer(options.map(func(e: Dictionary) -> String: return "filler_" + e.id), _main.rng)]
	seen["filler_" + pick.id] = int(seen.get("filler_" + pick.id, 0)) + 1
	_recent_fillers.append(pick.id)
	if _recent_fillers.size() > 12:
		_recent_fillers.pop_front()
	_last_filler = t
	_last_news = t
	fillers += 1
	play_filler(pick)


func _possible(e: Dictionary) -> bool:
	match String(e.kind):
		"toy":
			return _loose_part() != null
		"dance":
			return _main.kevin.working and _main.kevin.mood == Kevin.Mood.LOITER
	return true


func _loose_part() -> Part:
	var best: Part = null
	var best_d := INF
	for p: Part in get_tree().get_nodes_in_group(&"parts"):
		if p.is_loose_part() and not p.covered and p.global_position.y > 0.3 and p.global_position.x < 4.5:
			var d := p.global_position.distance_to(_main.elf.global_position)
			if d < best_d and d > 1.0:
				best_d = d
				best = p
	return best


## One small thing. Also called by tests for every entry.
func play_filler(e: Dictionary) -> void:
	var m := _main
	var text := tr(String(e.text))
	var at := m.elf.global_position
	match String(e.kind):
		"say":
			m.events.say(String(e.text), float(e.secs))
			m.sound.ui(String(e.sound))
		"gretchen":
			m._say(text)
			m.gretchen.glare()
		"toy":
			var p := _loose_part()
			if p != null:
				_toy_says(p, text, String(e.who), true)
		"dance":
			m.kevin.dance(float(e.secs))
			m.events.say(String(e.text), 3.0)
			m.sound.ui("v_wow")
		"shelf":
			_shelf(int(e.count))
			m.events.say(String(e.text), 2.8)
			m.sound.ui(String(e.sound))
			m.elf.shake()
		"cough":
			_santa_coughs()
			m.events.say(String(e.text), 2.6)
			m.sound.ui(String(e.sound))
		"package":
			var spot := Vector3(-5.2, 1.6, -3.9)
			m.factory.make(String(e.part), spot)
			m.events.say(String(e.text), 3.2)
			m.sound.ui("mail_ding")
		"chat":
			m.hud.chat.react(String(e.pool), int(e.n), 0)
			m.events.say(String(e.text), 2.0)
		"fish":
			m._sing()
			m.events.say(String(e.text), 2.4)
		"cocoa":
			m.sound.ui(String(e.sound))
			m.events.say(String(e.text), 2.4)
	m.events.tell(&"pace_filler", at, {"id": e.id})
	said.emit(String(e.id))


func _toy_says(p: Part, text: String, who: String, voice: bool) -> void:
	for f in _main.features:
		if f is Gifts:
			var g := f as Gifts
			var kinds: Array = g._g.personalities.keys()
			var kind := who if kinds.has(who) else String(kinds[0])
			g._bubble(text, kind, p, Vector3(0, p.bounds().end.y + 0.25, 0))
			if voice:
				_main.sound.play("gift_gv_a_%d" % _main.rng.randi_range(0, 3), p.global_position, _main.rng.randf_range(0.9, 1.3), -3.0)
			return


## A few ducks off the top of the wall, with a crash.
func _shelf(count: int) -> void:
	var at := Vector3(_main.rng.randf_range(-5.0, -2.0), 3.0, 3.9)
	for i in count:
		var part := _main.factory.make("duck", at + Vector3(i * 0.3, i * 0.2, 0))
		part.linear_velocity = Vector3(_main.rng.randf_range(-0.5, 0.5), 0, -1.0)
	_main.comedy.burst(at, 20, [Color("e0d6ad"), Color("a8693a")], 2.0)


func _santa_coughs() -> void:
	var s: Node3D = _main.room._santa
	if s == null or not is_instance_valid(s) or bool(_main.data.tuning.fx.reduced_motion):
		return
	var tw := create_tween()
	for i in 3:
		tw.tween_property(s, "scale", Vector3(1.06, 0.94, 1.0), 0.09)
		tw.tween_property(s, "scale", Vector3.ONE, 0.09)


# ---------------------------------------------------------------- the career's memory of what it has met

func _pace_path() -> String:
	return _main.save_path.get_basename() + ".pace.json"


func _load() -> void:
	seen = {}
	_path = _pace_path()
	if not FileAccess.file_exists(_path):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(_path))
	if not parsed is Dictionary or not (parsed as Dictionary).get("seen") is Dictionary:
		return
	for k: Variant in (parsed as Dictionary).seen:
		var v: Variant = (parsed as Dictionary).seen[k]
		if k is String and (v is float or v is int):
			seen[k] = clampi(int(v), 0, 9999)


func _save() -> void:
	if not _main.playing:
		return
	_path = _pace_path()
	var f := FileAccess.open(_path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"seen": seen}))
