class_name Main
extends Node3D
## Builds every system, hands each one what it needs, and passes news between them. Runs the week from title to ending.

var save_path := "user://career.json":
	set(v):
		save_path = v
		if settings != null:
			settings.path = "user://settings.cfg" if save_path == "user://career.json" else save_path.get_basename() + ".settings.cfg"
static var _kept_save := ""             ## survives a scene reload, so a demo or test never falls back to the player's own save
signal went_out                    ## you are about to leave the building; anything bending your body lets go now

const IDLE := 22.0                 ## seconds without input before the Attention Retention Channel comes on
## First morning: what to do, and what counts as having done it.
const GUIDE := [[&"punched", "GOAL_PUNCH"], [&"lifted", "GOAL_LIFT"], [&"clicked", "GOAL_BUILD"], [&"alive", "GOAL_WIND"], [&"paper", "GOAL_PAPER"],
	[&"taped", "GOAL_TAPE"], [&"stamped", "GOAL_STAMP"], [&"accepted", "GOAL_SHIP"]]
## News -> chat pool, messages, how many come to watch.
## Features may add to `chatter` in their setup.
const CHATTER := {
	&"rejected": ["CHAT_BAD", 3, 900], &"bananaslip": ["CHAT_SLIP", 3, 1500], &"heist": ["CHAT_KEVIN", 3, 1200], &"stolen": ["CHAT_KEVIN", 2, 400],
	&"bonked": ["CHAT_BONK", 2, 300], &"kevin_slipped": ["CHAT_BONK", 3, 2000], &"dropped_toy": ["CHAT_BAD", 1, 120], &"bitten": ["CHAT_GOOSE", 2, 800],
	&"fizzled": ["CHAT_BAD", 1, 60], &"pressed": ["CHAT_BUTTON", 2, 500], &"memo": ["CHAT_MEMO", 2, 50], &"launched": ["CHAT_HYPE", 1, 300],
}

var data: GameData
var events: Events
var rng := RandomNumberGenerator.new()
var factory: PartFactory
var assembly: Assembly
var wind_up: WindUp
var room: Room
var conveyor: Conveyor
var wrapping: Wrapping
var elf: Elf
var magic: ElfMagic
var shift: Shift
var career: Career
var aura: Aura
var hud: Hud
var menu: Menu
var sound: Sound
var comedy: Comedy
var gretchen: Gretchen
var kevin: Kevin
var first_day: FirstDay
var chaos: Chaos
var modes: Modes                   ## Overtime, the shift of the day, week themes and clauses, customers' orders (src/modes)
var progress: Progress            ## KPIs, the break room and wallet, ranks, file and collection (src/progress)
var settings := Settings.new()
var chatter := CHATTER.duplicate()
var features: Array[Node] = []     ## each has setup(main), start(day), stop(); see design/gdd/systems-index.md
var away := false:                 ## you are out of the building: nothing in it can see, chase or catch you
	set(v):
		away = v
		wind_up.quarry = null if v else elf
		if v:
			went_out.emit()
var playing := false               ## false on the title screen; nothing is saved then
var _last_lines := {}              ## line pool -> last line used, so none repeats back to back
var _briefing: Array[String] = []
var _guide := -1                   ## step of GUIDE, or past the end
var _presses := 0
var _circus := false
var idle := 0.0
var _seen_combo := 0
var _channel: SubViewport
var _runner: Node
var _tv_vis: VisibleOnScreenNotifier3D
var _channel_on := true
var _rescue_wait := 0.0


func _ready() -> void:
	if _kept_save != "":
		save_path = _kept_save
		_kept_save = ""
	rng.randomize()
	if save_path != "user://career.json":      # a test or a demo: never touch the player's own settings
		settings.path = save_path.get_basename() + ".settings.cfg"
	settings.load_all()
	Controls.register()
	data = GameData.load_all()
	events = _add(Events.new())
	factory = PartFactory.new(data, events, self)
	assembly = _add(Assembly.new())
	assembly.setup(data, events)
	wind_up = _add(WindUp.new())
	wind_up.setup(data, events)
	room = _add(Room.new())
	room.build()
	conveyor = _add(Conveyor.new())
	conveyor.position = Room.BELT
	conveyor.setup(factory, events, rng)
	wrapping = _add(Wrapping.new())
	wrapping.position = Room.TABLE
	wrapping.setup(data, events, Room.TABLE.y)
	wrapping.wind_up = wind_up
	elf = _add(Elf.new())
	elf.setup(data, events)
	_place_elf()
	wind_up.quarry = elf
	room.watched = elf
	magic = _add(ElfMagic.new())
	magic.setup(data, events, elf.camera, assembly, wrapping, wind_up)
	gretchen = _add(Gretchen.new())
	gretchen.position = Vector3(-1.0, 2.35, -Room.HALF.y + 0.1)
	kevin = _add(Kevin.new())
	kevin.setup(factory, events, magic, rng)
	kevin.position = Vector3(0.4, 0.05, 0.4)
	chaos = _add(Chaos.new())
	chaos.setup(factory, events, room, conveyor, rng)
	sound = _add(Sound.new())
	sound.setup(data, events)
	comedy = _add(Comedy.new())
	comedy.setup(data, events, elf, gretchen, room)
	var channel: SubViewport = _add(Runner.make())
	_second_screen(channel)
	hud = _add(Hud.new())
	hud.main = self
	hud.setup(data, events, channel, gretchen.position)
	hud.chat.line = _line
	menu = _add(Menu.new())
	menu.setup(settings, _line)
	first_day = _add(FirstDay.new())
	first_day.setup(self)
	menu.brief = _pause_facts
	menu.antic = TitleAntics.play.bind(self)
	career = Career.new(data)
	aura = Aura.new(data)
	shift = Shift.new(data, rng)
	elf.shift = shift
	magic.shift = shift
	shift.state_changed.connect(_on_state)
	shift.memo_issued.connect(_on_memo)
	shift.quota_raised.connect(_on_quota_raised)
	shift.last_call.connect(_on_last_call)
	room.arrived.connect(ship)
	room.roll.used.connect(wrapping.pull_sheet)
	room.punch_clock.used.connect(shift.clock_in)
	room.button.used.connect(press_button)
	room.cocoa.used.connect(_drink)
	room.fish.used.connect(_sing)
	conveyor.ground.connect(func(n: int) -> void: shift.stats.wasted += n)
	events.happened.connect(_on_news)
	chaos.announced.connect(_on_chaos)
	chaos.popup.connect(_on_popup)
	hud.popup.closed.connect(_on_popup_closed)
	hud.popup.clicked.connect(sound.ui.bind("ui_click"))
	hud.noise.connect(sound.ui)
	menu.began.connect(begin)
	menu.resumed.connect(resume)
	menu.left_to_title.connect(to_title)
	menu.changed.connect(_apply)
	menu.noise.connect(sound.ui)
	for f: Node in _features():
		features.append(_add(f))
		f.setup(self)
	for k: String in settings.values:
		_apply(k, settings.values[k])
	to_title()


func _add(n: Node) -> Variant:
	add_child(n)
	return n


func _features() -> Array[Node]:
	return [MoonTrip.new(), Punish.new(), Villains.new(), Gifts.new(), Modes.new(), Progress.new(), Guns.new(), BigSanta.new(), Conductor.new(), Moments.new()]


func _place_elf() -> void:
	elf.position = Room.START
	elf.rotation.y = Room.START_YAW


## HR's second screen, on the wall next to Gretchen, so nobody has to look at their work.
func _second_screen(channel: SubViewport) -> void:
	var at := Vector3(1.35, 2.3, -Room.HALF.y + 0.1)
	var ball := BoxMesh.new()
	Toon.blob(self, ball, Vector3(0.98, 1.4, 0.08), at - Vector3(0, 0, 0.04), Color("22262b"))
	var m := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.86, 1.27)
	m.mesh = q
	m.position = at + Vector3(0, 0, 0.012)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_texture = channel.get_texture()
	m.material_override = mat
	add_child(m)
	_channel = channel
	_runner = channel.get_child(0)
	_tv_vis = VisibleOnScreenNotifier3D.new()
	_tv_vis.aabb = AABB(Vector3(-1.2, -1.5, -0.3), Vector3(2.4, 3.0, 0.6))
	_tv_vis.position = m.position
	add_child(_tv_vis)
	room.sign_text(tr("SIGN_CHANNEL"), at + Vector3(0, -0.8, 0), 0.0, 26, Color("fff6d8"))


# ---------------------------------------------------------------- title, pause, settings

func to_title() -> void:
	get_tree().paused = false
	playing = false
	hud.visible = false
	_stop_shift()
	_tidy()
	elf.position = Vector3(-2.2, 0.05, 2.7)
	elf.rotation.y = -0.62
	elf.camera.get_parent().rotation.x = -0.06
	kevin.position = Vector3(0.6, 0.05, 0.6)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	sound.hush()
	sound.music("title")
	room.mood(&"normal")
	hud.close_review()
	shift.abandon()
	modes.leave()
	career = Career.new(data)
	var saved := career.load_from(save_path)
	var kept := aura.total
	aura.total = career.aura
	var rank := aura.rank()
	aura.total = kept
	menu.title(saved, career, rank)


## The game is over: no career, no wallet, no tools. Back to the job ad. What was seen and achieved stays on file.
func start_over() -> void:
	career = Career.new(data)
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))
	aura.total = 0
	progress.start_over()
	to_title()


## `fresh` starts a new career; otherwise carry on with the one that is loaded.
func begin(fresh: bool) -> void:
	get_tree().paused = false
	if fresh:
		career = Career.new(data)
	playing = true
	aura.total = career.aura
	aura.combo = 0
	_guide = 0 if career.shipped == 0 and not career.mine else GUIDE.size()
	menu.close()
	hud.visible = true
	_place_elf()
	elf.camera.get_parent().rotation.x = 0.0
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	career.save(save_path)
	if fresh:
		sound.ui("v_welcome")
	start_day()


func start_day() -> void:
	_tidy()
	shift.plan(career.day, career.week, career.mine)
	if shift.state == Shift.State.REVIEW:
		shift.next_day()
	room.mood(&"mine" if career.mine else &"normal")
	_brief()


func pause() -> void:
	if not playing or away or menu.screen != "":
		return
	get_tree().paused = true
	if _channel != null:
		_channel_on = false
		_channel.render_target_update_mode = SubViewport.UPDATE_DISABLED
		_runner.set_process(false)
	hud.visible = false            # the slip says everything the corners did
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	sound.ui("scratch")
	menu.pause()


## What the out-of-office slip says about today.
func _pause_facts() -> Dictionary:
	var s := shift.stats
	var goal := modes.goal(tr(GUIDE[_guide][1]) if _guide >= 0 and _guide < GUIDE.size() else tr("PAUSE_GOAL_QUOTA").format({"n": shift.quota}))
	return {"day": career.day, "week": career.week + 1, "goal": goal, "accepted": s.accepted, "quota": shift.quota, "rejected": s.rejected,
		"wasted": s.wasted, "falls": s.falls, "stolen": s.stolen, "aura": aura.total}


func resume() -> void:
	get_tree().paused = false
	hud.visible = true
	menu.close()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _apply(key: String, value: Variant) -> void:
	match key:
		"volume", "music":
			sound.volume(key, value)
		"reduced_motion":
			data.tuning.fx.reduced_motion = value
		"brainrot":
			hud.chat.on = value
		"fov":
			elf.fov = value
		"invert_y":
			elf.invert_y = value
		"fullscreen":
			if DisplayServer.get_name() != "headless":
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if value else DisplayServer.WINDOW_MODE_WINDOWED)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready() and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		pause()


## Before anything else gets to see it: an open popup eats the F key.
func _input(event: InputEvent) -> void:
	idle = 0.0 if event.is_pressed() else idle
	if event.is_action_pressed(&"stamp") and menu.screen == "" and hud.popup.press():
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if menu.screen != "":
		return
	if event.is_action_pressed(&"free_mouse"):
		pause()
	elif Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		if event is InputEventMouseButton and event.pressed:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			get_viewport().set_input_as_handled()
	elif shift.state == Shift.State.REVIEW:
		if event.is_action_pressed(&"use"):
			get_viewport().set_input_as_handled()
			advance_review()
	elif event is InputEventMouseMotion and not elf.is_down() and not elf.frozen and not (magic.held != null and Input.is_action_pressed(&"turn")):
		elf.look(event.relative * float(data.tuning.elf.mouse_sensitivity) * float(settings.values.mouse))


func _physics_process(delta: float) -> void:
	shift.tick(delta)
	aura.tick(delta)
	conveyor.progress = shift.progress()
	if shift.state == Shift.State.WORKING and not shift.mine and not away:
		chaos.progress(shift.progress())
	_rescue_wait -= delta
	if _rescue_wait <= 0.0:
		_rescue_wait = 0.25
		_rescue()


func _process(delta: float) -> void:
	hud.show_shift(shift, aura, career)
	hud.combo_left(aura.left / float(data.tuning.aura.window))
	hud.prompt([] as Array[String] if elf.is_down() else magic.prompts())
	idle = 0.0 if elf.velocity.length() > 0.5 or shift.state != Shift.State.WORKING else idle + delta
	hud.bored(idle > IDLE and bool(settings.values.brainrot))
	if _channel != null:
		var want_channel := not get_tree().paused and not progress.room.is_open and ((not away and _tv_vis.is_on_screen()) or hud._bored.is_visible_in_tree())
		if want_channel != _channel_on:
			_channel_on = want_channel
			_channel.render_target_update_mode = SubViewport.UPDATE_ALWAYS if want_channel else SubViewport.UPDATE_DISABLED
			_runner.set_process(want_channel)
	elf.reaching = magic.held != null or wrapping.holding()
	gretchen.talking = sound.speaking
	if playing and not _briefing.is_empty() and not sound.speaking and shift.state == Shift.State.BRIEFING:
		_say(_briefing.pop_front())


## Anything that leaves the building is gone. Nothing may fall forever.
func _rescue() -> void:
	for p: Part in get_tree().get_nodes_in_group(&"parts"):
		var at := p.global_position
		if p.hinged_to == null and not p.covered and (at.y < -60.0 or at.y > 5.0 or absf(at.x) > 12.0 or absf(at.z) > 9.0):
			p.discard()


# ---------------------------------------------------------------- the shift

func _brief() -> void:
	_briefing.clear()
	var day := {"quota": shift.quota, "week": career.week + 1}
	if career.mine:
		_briefing.append(_line("G_MINE").format(day))
	elif career.day == 0 and career.week == 0:
		for i in 3:
			_briefing.append(tr("G_BRIEF_%d" % (i + 1)).format(day))
	else:
		_briefing.append(tr("G_DAY_%d" % career.day).format(day))
		_briefing.append(_line("G_AGAIN").format(day))
	modes.brief(_briefing)
	hud.goal(tr(GUIDE[0][1]) if _guide == 0 else "")


func _on_state(state: Shift.State) -> void:
	match state:
		Shift.State.WORKING:
			_briefing.clear()
			_presses = 0
			events.tell(&"punched", room.punch_clock.global_position)
			conveyor.start(2 if modes.solo() else career.day, shift.mine)
			sound.music(_day_track())
			if not shift.mine:
				first_day.start(playing and career.shipped == 0 and not modes.solo())
				if not first_day.calm():
					let_the_circus_in()
		Shift.State.REVIEW:
			_stop_shift()
			if not modes.review():
				_review()


## Kevin, HR's initiatives and everything else that is not your job.
func let_the_circus_in() -> void:
	if _circus or shift.state != Shift.State.WORKING or shift.mine:
		return
	_circus = true
	var d := 2 if modes.solo() else career.day
	var w := 0 if modes.solo() else career.week
	if modes.run != Modes.Run.OVERTIME:
		chaos.start(d)
	kevin.start(d + w)
	for f in features:
		f.start(d)


func _day_track() -> String:
	return modes.track("coal" if shift.mine else str(mini(career.day, 4)))


func _stop_shift() -> void:
	_circus = false
	first_day.stop()
	magic.let_go()
	wrapping.let_go()
	conveyor.stop()
	chaos.stop()
	kevin.stop()
	for f in features:
		f.stop()
	elf.reset_body()
	hud.popup.clear()
	hud.goal("")
	sound.muffle(false)
	sound.music("")


func _on_memo(memo: Dictionary) -> void:
	events.tell(&"memo", elf.global_position)
	hud.memo(memo.id)
	sound.speak(tr("MEMO_%s_TEXT" % memo.id))
	if memo.has("request"):
		conveyor.request(memo.request)


func _on_quota_raised(_quota: int) -> void:
	events.say("MSG_QUOTA", 4.0)
	sound.ui("dun")
	_say(_line("G_RAISE"))


func _on_last_call() -> void:
	events.tell(&"last_call", elf.global_position)
	events.say("MSG_LAST_CALL", 3.0)
	sound.music(_day_track(), true)


## Everything that happens goes through here once: statistics, aura, chat, and the first-day checklist.
func _on_news(what: StringName, _where: Vector3, info: Dictionary) -> void:
	match what:
		&"glued":
			shift.stats.glue += 1
		&"dropped_toy":
			shift.stats.dropped += 1
		&"heist":
			shift.stats.stolen += 1
			_say(_line("G_KEVIN"))
		&"bananaslip":
			shift.stats.falls += 1
			magic.let_go()
			wrapping.let_go()
			events.say("MSG_SLIP", 1.8)
		&"bitten":
			magic.let_go()
			events.say("MSG_BITTEN", 1.5)
		&"stolen":
			events.say("MSG_STOLEN", 1.8)
		&"snatched":
			events.say("MSG_SNATCHED", 1.5)
		&"bonked", &"kevin_slipped":
			events.say("MSG_BONK", 1.5)
	if shift.state != Shift.State.WORKING:
		return
	_score("book" if info.get("book", false) else ("compliant" if what == &"accepted" else String(what)))
	if chatter.has(what):
		hud.chat.react(chatter[what][0], chatter[what][1], chatter[what][2])
	if _guide >= 0 and _guide < GUIDE.size():
		for i in range(GUIDE.size() - 1, _guide - 1, -1):     # doing a later step ticks off the earlier ones
			if GUIDE[i][0] == what:
				_guide = i + 1
				sound.ui("combo_%d" % i)
				hud.goal(tr(GUIDE[_guide][1]) if _guide < GUIDE.size() else "")
				break


func _score(what: String) -> void:
	var points := aura.add(what)
	if points == 0 or not playing:
		return
	if absi(points) >= 50:
		hud.aura_changed(points)
	if points > 0 and aura.combo > 1 and aura.combo != _seen_combo:
		sound.ui("combo_%d" % mini(aura.combo - 2, 7))
	if aura.combo == int(data.tuning.aura.sigma_at) and _seen_combo < aura.combo:
		_seen_combo = aura.combo
		events.say("MSG_SIGMA", 2.5)
		events.tell(&"sigma", elf.global_position)
		hud.flash(Ui.GOLD)
		sound.meme(["v_sigma", "airhorn"])
		gretchen.cool()
		hud.chat.react("CHAT_HYPE", 3, 4000)
	_seen_combo = aura.combo


## Something went down the chute: judge it, show the verdict, remove it.
func ship(p: Part) -> void:
	if p.is_queued_for_deletion() or shift.state != Shift.State.WORKING:
		return
	if magic.held == p:
		magic.held = null
	if first_day.spit_back(p):
		return
	var facts := p.facts()
	var result := Inspection.judge_coal(facts) if shift.mine else modes.judged(facts, Inspection.judge(facts, shift.rule_in_force(), data.tuning.inspection))
	result = progress.judge(result)
	p.set_meta(&"final_verdict", result.verdict)
	p.discard()
	var ok: bool = result.verdict != Inspection.REJECTED
	if shift.mine and ok:          # ten of these in a minute: keep it short
		events.tell(&"clicked", room.chute_mouth, {"part": null})
		shift.record(result.verdict)
		return
	events.tell(&"accepted" if ok else &"rejected", room.chute_mouth, {"book": result.verdict == Inspection.BOOK, "toy": facts.toy, "part_id": facts.part,
		"glued": facts.glued, "wrapped": facts.wrapped, "tapes": facts.tapes})
	hud.stamp(result.verdict, _line("STAMP_" + result.verdict), _line("REASON_" + result.reason).format({"part": tr("PART_" + facts.part)}))
	hud.flash(Color("30ff80") if ok else Color("ff2030"), 0.22)
	if ok:
		hud.chat.react("CHAT_GOOD", 2, -200)
	shift.record(result.verdict)
	if ok:
		first_day.shipped()
	if not sound.speaking:
		_say(_line("G_OK" if ok else "G_BAD"))


func _review() -> void:
	var s := shift.stats
	var grade := Review.grade(s, shift.quota)
	var lines: Array[String] = []
	var extra := ""
	if shift.mine:
		lines.append(_line("G_MINE_OK" if s.accepted >= shift.quota else "G_MINE_BAD"))
	else:
		lines.append(_line("G_NOTHING") if s.accepted + s.rejected == 0 else _line("G_GRADE_" + grade))
		var worst := Review.most_embarrassing(s, data.tuning.review.normal)
		lines.append(_line("G_WEATHER") if worst == "" else _line("G_WORST_" + worst).format({"n": s[worst]}))
		if s.accepted < shift.quota:
			extra = tr("REVIEW_WRITEUP").format({"n": career.writeups + 1, "of": int(data.tuning.career.max_writeups)})
	hud.review_context({"career": career, "aura": aura.total, "before": career.aura, "save": save_path})
	hud.review(s, shift.quota, grade, lines, tr("REVIEW_MINE" if shift.mine else "REVIEW_TITLE"), extra)
	modes.after_review()
	sound.ui("yay" if grade in ["S", "A"] else "dun")
	sound.speak(" ".join(lines))


## First click finishes the typing, the second books the day and moves on.
func advance_review() -> void:
	if shift.state != Shift.State.REVIEW or modes.solo() or progress.room.is_open:      # a second press must not book the next day too; a mode has its own card
		return
	if hud.typing:
		hud.finish_typing()
		sound.hush()
		return
	hud.close_review()
	sound.hush()
	career.aura = aura.total
	var next := career.finish(shift.stats, shift.quota)
	if next == Career.Next.ENDING and playing:
		if not progress.visit(_ending):
			_ending()
	else:
		if next == Career.Next.ENDING:
			career.new_week()
		if playing:
			career.save(save_path)
			if next == Career.Next.MINE:
				sound.ui("v_get_out")
			if progress.visit(start_day):          # the break room; it starts the day when you leave
				return
		start_day()


func _ending() -> void:
	var kind := career.ending()
	_tidy()
	room.mood(&"normal")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	hud.visible = false
	sound.music("end")
	sound.ui({"PROMOTED": "airhorn", "SURVIVED": "yay"}.get(kind, "v_fired"))
	menu.ending(kind, career, aura.rank(), {"quota": int(data.tuning.shift.quotas[0]) + career.week + 1})
	for i in 8:                    # the confetti budget, all at once
		get_tree().create_timer(0.4 * i).timeout.connect(comedy.burst.bind(elf.global_position + Vector3(rng.randf_range(-2, 2), 2.4, rng.randf_range(-3, -1)), 50, Comedy._party(), 3.0))
	playing = false
	career.new_week()
	career.save(save_path)
	if shift.state == Shift.State.REVIEW:
		shift.plan(career.day, career.week)
		shift.next_day()


func _tidy() -> void:
	wrapping.reset()
	magic.held = null
	hud.chat.clear()
	for p: Part in get_tree().get_nodes_in_group(&"parts"):
		p.discard()


# ---------------------------------------------------------------- nonsense

func _on_chaos(id: String) -> void:
	sound.ui("v_sponsor" if id == "ad" else "dun")
	events.say("CHAOS_" + id, 2.6)
	_say(_line("G_CHAOS_" + id))
	hud.chat.react("CHAT_CHAOS", 2, 200)


func _on_popup(event: Dictionary) -> void:
	hud.popup.open(event)
	sound.ui("glitch" if event.id in ["update", "captcha"] else ("whale" if event.id == "wellness" else "error"))
	if event.id == "wellness":
		sound.music("wellness")
	else:
		sound.muffle(true)


func _on_popup_closed(_id: String) -> void:
	sound.muffle(false)
	if shift.state == Shift.State.WORKING:
		sound.ui("cash")
		sound.music(_day_track(), shift.time_left() <= float(data.tuning.shift.last_call))


## It says not to.
func press_button() -> void:
	room.press()
	_presses += 1
	events.tell(&"pressed", room.button.global_position)
	if shift.state != Shift.State.WORKING or shift.mine:
		_say(_line("G_BUTTON_IDLE"))
		return
	_say(tr("G_BUTTON_%d" % (1 + (_presses - 1) % 5)))
	match (_presses - 1) % 5:
		1:
			chaos.trigger(chaos.by_id("ducks"))
		2:
			chaos.trigger(chaos.by_id("ad"))
		3:
			kevin.hurry()
		4:
			shift.raise_quota()


func _drink() -> void:
	elf.drink()
	events.tell(&"cocoa", room.cocoa.global_position)
	events.say("MSG_COCOA", 2.0)


func _sing() -> void:
	room.sing()
	events.tell(&"fish", room.fish.global_position)


# ---------------------------------------------------------------- words

func _say(text: String) -> void:
	hud.subtitle(text)
	sound.speak(text)


## A random line from a numbered pool in strings.csv (KEY_1, KEY_2, ...), never the same one twice in a row.
func _line(pool: String) -> String:
	var options: Array[String] = []
	var i := 1
	while tr("%s_%d" % [pool, i]) != "%s_%d" % [pool, i]:
		options.append("%s_%d" % [pool, i])
		i += 1
	assert(not options.is_empty(), "No lines for " + pool)
	if options.size() > 1:
		options.erase(_last_lines.get(pool, ""))
	var pick := options[rng.randi_range(0, options.size() - 1)]
	_last_lines[pool] = pick
	return tr(pick)
