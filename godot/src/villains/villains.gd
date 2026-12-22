class_name Villains
extends Node
## The director of the visitors: Krampus, Humbug, the Yule Cat and Mari Lwyd. Decides who comes when, announces them,
## and puts everything back. Design: design/gdd/villains.md

signal visit_started(id: String)

const IDS := ["krampus", "humbug", "cat", "mari"]
const PADS := {&"rhyme_1": [KEY_1, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_X], &"rhyme_2": [KEY_2, JOY_BUTTON_DPAD_UP, JOY_BUTTON_Y], &"rhyme_3": [KEY_3, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_B]}

var ui: VillainUi
var door: VillainDoor
var plug: Plug
var live := {}                         ## id -> Villain
var seen: Array[String] = []           ## who has been this shift
var _main: Main
var _t: Dictionary
var _plan: Array[Dictionary] = []      ## {at: 0 to 1, id: String or ""}
var _teaser := -1.0
var _epoch := 0                        ## bumped by stop(): late timers see it and do nothing
var _day := 0
var _rejects := 0
var _late := 0.0
var _peek_left := 0.0


func setup(main: Main) -> void:
	_main = main
	_t = main.data.tuning.villains
	_register_input()
	door = VillainDoor.new()
	add_child(door)
	door.build()
	plug = Plug.new()
	add_child(plug)
	plug.build(main.room)
	plug.replugged.connect(_replugged)
	ui = VillainUi.new()
	add_child(ui)
	ui.build(main.elf.camera, bool(main.data.tuning.fx.reduced_motion))
	main.events.happened.connect(_news)
	main.went_out.connect(_on_went_out)
	for id: String in IDS:
		var up := id.to_upper()
		main.chatter[StringName(id + "_arrive")] = ["VIL_CHAT_" + up, 4, 800]
		main.chatter[StringName(id + "_beaten")] = ["VIL_CHAT_BEATEN", 5, 4000]
		main.chatter[StringName(id + "_won")] = ["VIL_CHAT_WON", 4, 1500]
	main.chatter[&"humbug_lights"] = ["VIL_CHAT_LIGHTS", 3, 500]
	main.chatter[&"mari_good"] = ["VIL_CHAT_RHYME", 2, 300]
	main.chatter[&"mari_bad"] = ["VIL_CHAT_RHYME_BAD", 3, 600]
	var plays := {}
	var jokes := {}
	for id: String in IDS:
		plays[StringName(id + "_arrive")] = "vil_%s_theme" % id.substr(0, 1)
		jokes[StringName(id + "_beaten")] = ["airhorn", "yay", "v_sigma"]
		jokes[StringName(id + "_won")] = ["laugh", "v_cooked", "rimshot"]
	jokes[&"mari_bad"] = ["laugh"]
	jokes[&"humbug_unwrap"] = ["aww", "v_bruh"]
	main.sound.register(plays, jokes, _sounds())


## Every sound the visitors play by name.
func _sounds() -> Array:
	var out: Array = ["vil_knock", "vil_scribble", "vil_c_creak", "vil_h_pop", "vil_h_rip", "vil_h_land", "vil_h_hatch", "vil_h_unplug", "vil_h_wail", "vil_h_ow",
		"vil_k_stomp", "vil_k_bells", "vil_k_sack", "vil_k_dump", "vil_k_flop", "vil_k_flinch", "vil_k_happy",
		"vil_c_thump", "vil_c_paw", "vil_c_push", "vil_c_chomp", "vil_c_purr", "vil_c_chute", "vil_c_hiss",
		"vil_m_theme", "vil_m_clack", "vil_m_right", "vil_m_wrong", "vil_m_laugh"]
	for p in ["k", "h", "c", "m"]:
		for i in 4:
			out.append("vil_%s_%d" % [p, i])
	return out


## Keys 1, 2, 3, or the pad's d-pad or X, Y, B.
func _register_input() -> void:
	for a: StringName in PADS:
		if InputMap.has_action(a):
			continue
		InputMap.add_action(a, 0.25)
		var k := InputEventKey.new()
		k.physical_keycode = PADS[a][0]
		InputMap.action_add_event(a, k)
		for b: int in PADS[a].slice(1):
			var j := InputEventJoypadButton.new()
			j.button_index = b
			InputMap.action_add_event(a, j)


## A normal shift begins. Monday only has the teaser.
func start(day: int) -> void:
	stop()
	_day = day
	var n: int = int(_t.visits[mini(day, _t.visits.size() - 1)])
	if day > 0:
		n = mini(n + (int(_t.week_extra) if _main.career.week > 0 else 0), IDS.size())
	_plan.clear()
	if day == 0:
		_teaser = float(_t.teaser_at)
		return
	var gap := (float(_t.last) - float(_t.first)) / n
	for i in n:
		_plan.append({"at": float(_t.first) + gap * (i + _main.rng.randf_range(0.1, 0.6)), "id": ""})
	if n >= IDS.size():                  # Christmas Eve: all of them, Krampus last
		var order := ["humbug", "cat", "mari"]
		order.shuffle()
		order.append("krampus")
		for i in n:
			_plan[i].id = order[i]


## Shift over, or back to the title: nobody stays, nothing is left changed.
func stop() -> void:
	_epoch += 1
	_plan.clear()
	_teaser = -1.0
	_peek_left = 0.0
	_late = 0.0
	_rejects = 0
	seen.clear()
	if ui == null:
		return
	_clear_live()


## The player left the workshop (Moon trip or Big Santa): active visitors let go without wiping the shift plan.
func _on_went_out() -> void:
	_epoch += 1
	_peek_left = 0.0
	if ui == null:
		return
	_clear_live()


func _clear_live() -> void:
	for v: Villain in live.values():
		if is_instance_valid(v):
			v.finish()
	live.clear()
	for n in get_tree().get_nodes_in_group(&"villains"):
		if n is Villain and is_instance_valid(n):
			(n as Villain).finish()
	plug.set_lit(true)
	door.shut(0.01)
	ui.clear()


func _physics_process(delta: float) -> void:
	if ui == null or _main.shift.state != Shift.State.WORKING or _main.shift.mine or not _main.playing or _main.away:
		return
	var p := _main.shift.progress()
	if _teaser >= 0.0 and p >= _teaser:
		_teaser = -1.0
		peek()
	_late = maxf(0.0, _late - delta)
	if not _plan.is_empty() and p >= float(_plan[0].at) and _late <= 0.0:
		if live.size() >= (2 if _day >= int(_t.overlap_day) else 1):
			_late = float(_t.retry)
			return
		var entry: Dictionary = _plan.pop_front()
		var id: String = entry.id if entry.id != "" else _choose()
		if live.has(id) or not Conductor.ask(&"villain", id):
			_late = float(_t.retry)
			_plan.push_front(entry)
			return
		summon(id)
	if _peek_left > 0.0:
		_peek_left -= delta
		if _peek_left <= 0.0:
			door.shut(0.6)


func _news(what: StringName, _where: Vector3, _info: Dictionary) -> void:
	if what == &"rejected":
		_rejects += 1


## Krampus likes the naughty list; Humbug likes presents to ruin; the others turn up when they please.
func _choose() -> String:
	var weights := {}
	var naughty := _rejects > 0 or _main.aura.total < float(_t.naughty_aura)
	var presents := 0
	for p: Part in get_tree().get_nodes_in_group(&"parts"):
		if p.is_present():
			presents += 1
	for id in IDS:
		if not seen.has(id) and not live.has(id):
			weights[id] = 1.0
	if weights.is_empty():
		return IDS[_main.rng.randi_range(0, IDS.size() - 1)]
	for id: String in weights:
		weights[id] *= 3.0 if Conductor.unseen(id) else 1.0      # whoever has not been yet comes first
	if weights.has("krampus"):
		weights.krampus = 4.0 if naughty else 0.3
	if weights.has("humbug"):
		weights.humbug = 2.5 if presents > 0 else 0.6
	var sum := 0.0
	for w: float in weights.values():
		sum += w
	var r := _main.rng.randf() * sum
	for id: String in weights:
		r -= weights[id]
		if r <= 0.0:
			return id
	return weights.keys()[0]


## Bring a visitor in: Gretchen announces, two seconds later they step out. Returns the visitor, or null if one is already here.
func summon(id: String, announce := true) -> Villain:
	if ui == null or live.has(id) or not IDS.has(id):
		return null
	var v := _make(id)
	_main.add_child(v)
	v.setup(_main, id, ui, door)
	v.plug = plug
	live[id] = v
	if not seen.has(id):
		seen.append(id)
	v.gone.connect(_gone)
	visit_started.emit(id)
	_arrive(v, announce)
	return v


static func _make(id: String) -> Villain:
	match id:
		"krampus":
			return Krampus.new()
		"humbug":
			return Humbug.new()
		"cat":
			return YuleCat.new()
	return MariLwyd.new()


## Gretchen says so, two seconds pass, the door opens.
func _arrive(v: Villain, announce: bool) -> void:
	var epoch := _epoch
	if announce:
		var up := v.id.to_upper()
		_main._say(_main._line("VIL_G_ANNOUNCE_" + up))
		_main.events.say("VIL_ANN_" + up, float(_t.warn) + 0.6)
		_main.events.tell(&"knocked", door.OUT, {"id": v.id})
		await get_tree().create_timer(float(_t.warn), false).timeout
	if _main != null and epoch == _epoch and is_instance_valid(v):
		v.begin()


func _gone(v: Villain) -> void:
	if live.get(v.id) == v:
		live.erase(v.id)


func _replugged() -> void:
	_main.events.tell(&"humbug_plugged", Plug.AT)
	_main.sound.ui("cash")
	_main.comedy.burst(Plug.AT + Vector3(0, 0.1, -0.2), 30, Comedy._party(), 2.5)
	_main.events.say("VIL_REPLUGGED", 1.8)
	_main.hud.chat.react("VIL_CHAT_PLUGGED", 2, 300)


## Monday: Krampus looks through the door, writes something down, and is gone. Harmless.
func peek() -> void:
	if ui == null or door.is_open():
		return
	_main._say(_main._line("VIL_G_TEASER"))
	door.open(0.55, 0.9)
	door.peek(true)
	_main.sound.play("vil_scribble", door.OUT)
	_main.events.say("VIL_TEASER", float(_t.teaser_time))
	_main.events.tell(&"krampus_peek", door.OUT)
	_peek_left = float(_t.teaser_time)
