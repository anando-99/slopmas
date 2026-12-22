class_name Punish
extends Node
## The Wheel of Consequences, Gift-Cha, achievements and HR's small daily insults, plus the initiatives that change the room
## (those are in nuisance.gd and src/ui/popup.gd). A feature: setup(main), start(day), stop(). Design: design/gdd/punishments.md

signal inflicted(id: String)       ## a consequence has begun

var main: Main
var body := BodyMods.new()
var ui: PunishUi
var effects: Effects
var wheel: ConsequenceWheel
var gacha: GiftCha
var nuisance: Nuisance
var insults: Insults
var achievements: Achievements
var moon_stub: Node                ## tests put a stand-in for the moon trip here

var _t: Dictionary
var _rejects := 0
var _spins := 0
var _since_spin := 0.0
var _rage := false
var _checked := 0.0
var _save_seen := ""
var _ach_path := ""


func setup(m: Main) -> void:
	main = m
	_t = main.data.tuning.punish
	main.went_out.connect(_let_go)
	ui = PunishUi.new()
	add_child(ui)
	ui.setup(main.data)
	achievements = Achievements.new(_t.achievements)
	_save_seen = main.save_path
	_ach_path = "user://achievements.json" if main.save_path == "user://career.json" else main.save_path.get_basename() + ".achievements.json"
	achievements.path = _ach_path
	achievements.load_file()
	achievements.unlocked.connect(_on_unlocked)
	effects = Effects.new()
	add_child(effects)
	effects.setup(main, body, ui)
	wheel = ConsequenceWheel.new()
	add_child(wheel)
	wheel.setup(main)
	wheel.landed.connect(_landed)
	nuisance = Nuisance.new()
	add_child(nuisance)
	nuisance.setup(main, body, ui)
	main.chaos.nuisance = nuisance
	main.chaos.shift = main.shift
	main.chaos.popup_open = func() -> bool: return main.hud.popup.visible
	gacha = GiftCha.new()
	add_child(gacha)
	gacha.setup(main, self)
	insults = Insults.new()
	add_child(insults)
	insults.setup(main, self)
	main.menu.achievements = achievements
	main.events.happened.connect(_on_news)
	main.chaos.announced.connect(func(id: String) -> void: _rage = _rage or id == "wellness")
	main.hud.popup.closed.connect(_on_popup_closed)
	main.shift.state_changed.connect(_on_state)
	_register_sound()
	for k: String in ["consequence", "gacha", "wrong_font", "swore", "crash", "sticky", "roll_slap"]:
		main.chatter[StringName(k)] = ["PU_CHAT_" + k.to_upper(), 2, 500]


func _register_sound() -> void:
	main.sound.register({
		&"wheel_tick": "wheel_tick", &"wheel_roll": "wheel_roll", &"wheel_spin_start": "wheel_whoosh", &"wheel_land": "wheel_land",
		&"tiny_step": "squeak", &"clown_honk": "clown_honk", &"butterfingers": "slip", &"sparkle": "sparkle",
		&"gacha_coin": "gacha_coin", &"gacha_drop": "gacha_drop", &"drumroll": "drumroll", &"gacha_pop": "gacha_pop",
		&"gacha_broke": "nope", &"gacha_busy": "nope", &"roll_slap": "slap", &"sticky": "peel", &"swore": "coin_jar",
		&"wrong_font": "womp", &"crash": "bsod_beep", &"drill": "whistle", &"drill_done": "yay", &"drill_missed": "dun",
		&"kevin_cuts_in": "giggle", &"freeze": "freeze_chime", &"mannequin_moved": "aww", &"fake_end": "fake_horn",
		&"fake_end_over": "womp", &"rumble": "ceiling_rumble", &"ceiling_bonk": "bonk", &"mail": "mail_ding",
	}, {
		&"wrong_font": ["v_bruh", "violin"], &"crash": ["v_cooked", "glitch"], &"swore": ["aww", "rimshot"],
		&"mannequin_moved": ["v_skill_issue"], &"fake_end_over": ["boo", "laugh"],
	}, ["ach_jingle", "fanfare_0", "fanfare_1", "fanfare_2", "fanfare_3", "fanfare_4"])


# ---------------------------------------------------------------- the feature

func _sync_achievements_path() -> void:
	if main == null or achievements == null or main.save_path == _save_seen:
		return
	var was_default := achievements.path == _ach_path
	_save_seen = main.save_path
	_ach_path = "user://achievements.json" if main.save_path == "user://career.json" else main.save_path.get_basename() + ".achievements.json"
	if was_default:
		achievements.path = _ach_path
		achievements.load_file()


func start(_day: int) -> void:
	_sync_achievements_path()
	_rejects = 0
	_spins = 0
	_rage = false
	_since_spin = float(_t.wheel.cooldown) - float(_t.wheel.first_wait)
	insults.start(_day)


## Off to the moon: whatever the wheel did to you stays behind, or you would come home with it for good.
func _let_go() -> void:
	effects.clear()
	nuisance.clear()
	wheel.finish()
	body.apply(main.elf)


## Everything back as it was: the body, the screen, the music, the room.
func stop() -> void:
	effects.clear()
	wheel.finish()
	gacha.clear()
	nuisance.clear()
	insults.stop()
	body.apply(main.elf)
	ui.clear()
	main.hud.say("", 0.0)
	_rejects = 0
	_rage = false


## Automatic punishments only happen at work, with someone playing.
func auto() -> bool:
	return main.playing and main.shift.state == Shift.State.WORKING and not main.shift.mine


# ---------------------------------------------------------------- the wheel

func can_spin() -> bool:
	return auto() and not wheel.busy() and _since_spin >= float(_t.wheel.cooldown) and _spins < int(_t.wheel.max_per_shift)


## Gretchen announces it, the wheel rolls in and spins, and whatever it lands on happens.
func spin(forced := "") -> void:
	if wheel.busy() or main.away:
		return
	_since_spin = 0.0
	_spins += 1
	_rejects = 0
	var id := forced if forced != "" else pick()
	main._say(main._line("PU_WHEEL_ANNOUNCE"))
	main.gretchen.glare()
	ui.big(tr("PU_WHEEL_BANNER"), Color("ffd21a"), 2.6)
	var elf := main.elf
	wheel.run(id, wheel.spot_for(elf.global_position, -elf.global_basis.z), elf.global_position)


## A slot id by weight, never the one named in `skip`.
## A slot can wait for a later day ("day" in the data): the moon is too long a trip for the short early shifts.
func pick(skip := "") -> String:
	var open := wheel.slots.filter(func(s: Dictionary) -> bool: return s.id != skip and int(s.get("day", 0)) <= main.career.day)
	var total := 0.0
	for s: Dictionary in open:
		total += float(s.weight)
	var r := main.rng.randf() * total
	for s: Dictionary in open:
		r -= float(s.weight)
		if r <= 0.0:
			return s.id
	return wheel.slots[0].id


func _landed(id: String) -> void:
	if id == "moon" and _moon() == null:
		main.events.say("PU_MOON_CLOSED", 2.4)
		main._say(main._line("PU_MOON_CLOSED_SAYS"))
		wheel.respin(pick("moon"))
		return
	inflict(id)


## Do a consequence to the player, with the words. Any slot id; also what the gacha curses use.
func inflict(id: String) -> void:
	inflicted.emit(id)
	main.events.tell(&"consequence", main.elf.global_position, {"id": id})
	ui.big(tr("PU_NAME_" + id), Color("ff5a5a"), 2.2)
	main.hud.flash(Color("ffd21a"), 0.2)
	main._say(main._line("PU_LAND_" + id))
	if id == "moon":
		var trip := _moon()
		if trip != null:
			trip.go("wheel")
		return
	effects.start(id)


## The feature that takes you to the moon, if anybody wrote one.
func _moon() -> Node:
	if moon_stub != null:
		return moon_stub
	for f in main.features:
		var sc: Script = f.get_script() if f != self else null
		if sc != null and sc.get_global_name() == &"MoonTrip" and f.has_method("go"):
			return f
	return null


# ---------------------------------------------------------------- news

func _on_news(what: StringName, _where: Vector3, info: Dictionary) -> void:
	_sync_achievements_path()
	achievements.note(what, info)
	match what:
		&"rejected":
			_rejects += 1
			if _rejects >= int(_t.wheel.after_rejects) and can_spin() and Conductor.ask(&"wheel", "wheel"):
				spin()
		&"accepted":
			_rejects = 0
		&"wrong_font":
			achievements.note(&"wrong_font", {})


func _on_popup_closed(id: String) -> void:
	achievements.note(&"popup_closed", {"id": id, "how": main.hud.popup.how})
	if id == "wellness" and _rage:
		_rage = false
		if can_spin() and Conductor.ask(&"wheel", "wheel"):
			spin()


func _on_state(state: Shift.State) -> void:
	_sync_achievements_path()
	if state == Shift.State.REVIEW and not main.shift.mine:
		achievements.note(&"shift_over", {"met": main.shift.stats.accepted >= main.shift.quota})


func _on_unlocked(id: String) -> void:
	ui.toast(tr("PU_ACH_HEAD"), tr("PU_ACH_" + id), tr("PU_ACH_%s_DESC" % id))
	main.sound.ui("ach_jingle")


func _physics_process(delta: float) -> void:
	_since_spin += delta
	_checked -= delta
	if _checked <= 0.0:
		_checked = 1.0
		if main.aura.total >= int(_t.aura_high):
			achievements.earn("aura_high")
		if main.aura.total <= int(_t.aura_low):
			achievements.earn("aura_low")
		if int(achievements.stats.days_dry) >= 3:
			achievements.earn("dry_eyes")
