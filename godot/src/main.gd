class_name Main
extends Node3D
## First Shift: builds every system, hands each one what it needs, and passes news between them.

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
var hud: Hud
var sound: Sound
var comedy: Comedy
var gretchen: Gretchen
var _last_lines := {}              ## line pool -> last line used, so none repeats back to back
var _briefing: Array[String] = []


func _ready() -> void:
	rng.randomize()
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
	elf = _add(Elf.new())
	elf.setup(data, events)
	elf.position = Room.START
	elf.rotation.y = Room.START_YAW
	magic = _add(ElfMagic.new())
	magic.setup(data, events, elf.camera, assembly, wrapping, wind_up)
	gretchen = _add(Gretchen.new())
	gretchen.position = Vector3(-1.0, 2.35, -Room.HALF.y + 0.1)
	sound = _add(Sound.new())
	sound.setup(data, events)
	comedy = _add(Comedy.new())
	comedy.setup(data, events, elf, gretchen)
	hud = _add(Hud.new())
	hud.setup(data, events)
	shift = Shift.new(data, rng)
	shift.state_changed.connect(_on_state)
	shift.memo_issued.connect(_on_memo)
	shift.quota_raised.connect(_on_quota_raised)
	shift.last_call.connect(_on_last_call)
	room.arrived.connect(ship)
	room.roll.used.connect(wrapping.pull_sheet)
	room.punch_clock.used.connect(shift.clock_in)
	conveyor.ground.connect(func(n: int) -> void: shift.stats.wasted += n)
	events.happened.connect(_count)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_brief()


func _add(n: Node) -> Variant:
	add_child(n)
	return n


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"free_mouse"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		if event is InputEventMouseButton and event.pressed:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			get_viewport().set_input_as_handled()
	elif shift.state == Shift.State.REVIEW:
		if event.is_action_pressed(&"use"):
			get_viewport().set_input_as_handled()
			advance_review()
	elif event is InputEventMouseMotion and not (magic.held != null and Input.is_action_pressed(&"turn")):
		elf.look(event.relative * float(data.tuning.elf.mouse_sensitivity))


func _physics_process(delta: float) -> void:
	shift.tick(delta)
	conveyor.progress = shift.progress()


func _process(_delta: float) -> void:
	hud.show_shift(shift)
	hud.prompt(magic.prompts())
	elf.reaching = magic.held != null or wrapping.holding()
	gretchen.talking = sound.speaking
	if not _briefing.is_empty() and not sound.speaking and shift.state == Shift.State.BRIEFING:
		_say(_briefing.pop_front())


# ---------------------------------------------------------------- the shift

func _brief() -> void:
	var day := {"quota": shift.quota}
	if shift.number == 0:
		for i in 3:
			_briefing.append(tr("G_BRIEF_%d" % (i + 1)).format(day))
	else:
		_briefing.append(_line("G_AGAIN").format(day))


func _on_state(state: Shift.State) -> void:
	match state:
		Shift.State.WORKING:
			_briefing.clear()
			events.tell(&"punched", room.punch_clock.global_position)
			conveyor.start()
			sound.music(true)
		Shift.State.REVIEW:
			magic.let_go()
			wrapping.let_go()
			conveyor.stop()
			sound.music(false)
			_review()
		Shift.State.BRIEFING:
			_tidy()
			_brief()


func _on_memo(memo: Dictionary) -> void:
	events.tell(&"memo", elf.global_position)
	hud.memo(memo.id)
	sound.speak(tr("MEMO_%s_TEXT" % memo.id))
	if memo.has("request"):
		conveyor.request(memo.request)


func _on_quota_raised(_quota: int) -> void:
	events.say("MSG_QUOTA", 4.0)
	_say(tr("G_RAISE"))


func _on_last_call() -> void:
	events.tell(&"last_call", elf.global_position)
	events.say("MSG_LAST_CALL", 3.0)
	sound.music(true, true)


func _count(what: StringName, _where: Vector3, _info: Dictionary) -> void:
	if what == &"glued":
		shift.stats.glue += 1
	elif what == &"dropped_toy":
		shift.stats.dropped += 1


## Something went down the chute: judge it, show the verdict, remove it.
func ship(p: Part) -> void:
	if p.is_queued_for_deletion() or shift.state != Shift.State.WORKING:
		return
	if magic.held == p:
		magic.held = null
	var facts := p.facts()
	var result := Inspection.judge(facts, shift.rule_in_force(), data.tuning.inspection)
	p.discard()
	var ok: bool = result.verdict != Inspection.REJECTED
	events.tell(&"accepted" if ok else &"rejected", room.chute_mouth)
	hud.stamp(result.verdict, _line("REASON_" + result.reason).format({"part": tr("PART_" + facts.part)}))
	shift.record(result.verdict)
	if not sound.speaking:
		_say(_line("G_OK" if ok else "G_BAD"))


func _review() -> void:
	var s := shift.stats
	var grade := Review.grade(s, shift.quota)
	var lines: Array[String] = [_line("G_NOTHING") if s.accepted + s.rejected == 0 else _line("G_GRADE_" + grade)]
	var worst := Review.most_embarrassing(s, data.tuning.review.normal)
	lines.append(_line("G_WEATHER") if worst == "" else _line("G_WORST_" + worst).format({"n": s[worst]}))
	hud.review(s, shift.quota, grade, lines)
	sound.speak(" ".join(lines))


## First click finishes the typing, the second starts the next day.
func advance_review() -> void:
	if hud.typing:
		hud.finish_typing()
		sound.hush()
	else:
		hud.close_review()
		sound.hush()
		shift.next_day()


func _tidy() -> void:
	wrapping.reset()
	magic.held = null
	for p: Part in get_tree().get_nodes_in_group(&"parts"):
		p.discard()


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
