class_name GiftCha
extends Node3D
## The gacha machine in the back left corner. Costs aura; a capsule rolls out, shakes through a drumroll, pops, and the rarity is announced
## whatever is in it. Mostly it is a receipt. Design: design/gdd/punishments.md

signal opened(prize: Dictionary)

enum S { IDLE, CRANK, WAIT, DRUM, SHOW }

const MODEL := "res://assets/models/punish/gacha.glb"
const CAPSULE := "res://assets/models/punish/capsule.glb"
const AT := Vector3(-6.1, 0.0, -3.5)
const SLOT := Vector3(0.0, 0.3, 0.5)
const RARITIES := ["common", "uncommon", "rare", "epic", "legendary"]
const COLORS := [Color("c9c9c9"), Color("6dff9c"), Color("5ab4ff"), Color("c47aff"), Color("ffc61a")]

var state := S.IDLE
var prize := {}                    ## the item in the capsule, {} before the first pull
var machine: Machine

var _main: Main
var _punish: Punish
var _t: Dictionary
var _items: Array
var _model: Node3D
var _knob: Node3D
var _screen: Label3D
var _capsule: RigidBody3D
var _look: Node3D
var _top: Node3D
var _bottom: Node3D
var _say: Label3D
var _age := 0.0
var _jolt := 0.0

static var _capsule_pm: PhysicsMaterial


func setup(main: Main, punish: Punish) -> void:
	_main = main
	_punish = punish
	_t = main.data.tuning.punish.gacha
	_items = _t.items
	position = AT
	rotation.y = PI / 2.0
	_model = Models.load_scene(MODEL)
	add_child(_model)
	_knob = Models.piece(_model, "knob")
	machine = Machine.new("PU_GACHA_PROMPT", Vector3(0.9, 1.9, 0.7))
	machine.position = Vector3(0, 0.95, 0)
	add_child(machine)
	machine.used.connect(_on_used)
	var title := Label3D.new()
	title.text = tr("PU_GACHA_NAME")
	title.font = Ui.BOLD
	title.font_size = 80
	title.pixel_size = 0.0035
	title.outline_size = 20
	title.modulate = Color("fff6d8")
	title.position = Vector3(0, 1.93, 0.12)
	add_child(title)
	_screen = Label3D.new()
	_screen.font = Ui.BOLD
	_screen.font_size = 40
	_screen.pixel_size = 0.003
	_screen.outline_size = 12
	_screen.modulate = Color("ffe14d")
	_screen.position = Vector3(0, 2.2, 0.12)
	add_child(_screen)
	_show_screen()


func is_busy() -> bool:
	return state != S.IDLE


func cost() -> int:
	return int(_t.cost)


func pity() -> int:
	return int(_punish.achievements.stats.pity)


func _on_used() -> void:
	if _main.playing and _main.shift.state == Shift.State.WORKING and not _main.shift.mine:
		pull()


## Put the aura in. False when the machine is busy or you are too poor, in which case it says so.
func pull() -> bool:
	if state != S.IDLE:
		_main.events.tell(&"gacha_busy", global_position)
		return false
	var solo := _main.modes != null and _main.modes.solo()
	var ledger: Variant = _main.progress.ledger if not solo and _main.get("progress") != null and _main.progress.ledger != null else null
	var money: int = ledger.wallet if ledger != null else _main.aura.total      # spend the wallet, never the rank
	if money < cost():
		_main.events.tell(&"gacha_broke", global_position)
		_main.hud.say(tr("PU_GACHA_BROKE"), 2.0)
		_main._say(_main._line("PU_GACHA_BROKE_LINE"))
		_jolt = 0.5
		return false
	if ledger != null:
		ledger.wallet -= cost()
		ledger.bump("spent", cost())
		_main.progress.flush()
	else:
		_main.aura.total -= cost()
		_main.hud.aura_changed(-cost())
	_punish.achievements.stats.pulls = int(_punish.achievements.stats.pulls) + 1
	prize = _roll()
	_main.events.tell(&"gacha_coin", global_position)
	state = S.CRANK
	_age = 0.0
	return true


## Choose the item. After `pity_at` fruitless pulls you are owed something real, and you are told so.
func _roll() -> Dictionary:
	var owed := pity() >= int(_t.pity_at) - 1
	var pool := _items.filter(func(i: Dictionary) -> bool: return i.kind == "boon") if owed else _items
	var total := 0.0
	for i: Dictionary in pool:
		total += float(i.weight)
	var r := _main.rng.randf() * total
	for i: Dictionary in pool:
		r -= float(i.weight)
		if r <= 0.0:
			return i
	return pool[0]


func tick(delta: float) -> void:
	_age += delta
	_jolt = maxf(0.0, _jolt - delta)
	if _model != null and not _main.data.tuning.fx.reduced_motion:
		_model.rotation.z = sin(_age * 60.0) * 0.02 * _jolt
	match state:
		S.CRANK:
			if _knob != null:
				_knob.rotation.z = _age / float(_t.crank) * TAU
			if _age >= float(_t.crank):
				_drop()
		S.WAIT:
			var landed := _capsule == null or (_capsule.global_position.y < 0.2 and _capsule.linear_velocity.length() < 0.5)
			if landed or _age >= float(_t.drop_time):
				_go(S.DRUM)
				if _capsule != null:
					_capsule.freeze = true
				_main.events.tell(&"drumroll", global_position)
		S.DRUM:
			if _look != null and not _main.data.tuning.fx.reduced_motion:
				_look.position = Vector3(sin(_age * 70.0), 0.0, cos(_age * 83.0)) * 0.012 * (0.4 + _age / float(_t.drum))
			if _age >= float(_t.drum):
				_pop()
		S.SHOW:
			if _top != null:
				_top.position = _top.position.lerp(Vector3(0.0, 0.5, 0.0), 1.0 - exp(-5.0 * delta))
				_bottom.position = _bottom.position.lerp(Vector3(0.0, -0.02, 0.0), 1.0 - exp(-5.0 * delta))
			if _say != null:
				_say.position.y += delta * 0.12
			if _age >= float(_t.show):
				clear()


func _go(to: S) -> void:
	state = to
	_age = 0.0


func _drop() -> void:
	_capsule = RigidBody3D.new()
	_capsule.collision_layer = 0
	_capsule.collision_mask = Part.WORLD
	_capsule.mass = 0.3
	if _capsule_pm == null:
		_capsule_pm = PhysicsMaterial.new()
		_capsule_pm.bounce = 0.55
		_capsule_pm.friction = 0.4
	_capsule.physics_material_override = _capsule_pm
	var cs := CollisionShape3D.new()
	var ball := SphereShape3D.new()
	ball.radius = 0.1
	cs.shape = ball
	_capsule.add_child(cs)
	_look = Models.load_scene(CAPSULE)
	_capsule.add_child(_look)
	_top = Models.piece(_look, "cap_top")
	_bottom = Models.piece(_look, "cap_bottom")
	_tint(_top, COLORS[int(prize.rarity)])
	_main.add_child(_capsule)
	_capsule.global_position = to_global(SLOT)
	_capsule.linear_velocity = global_basis * Vector3(0.0, 0.8, 1.6)
	_main.events.tell(&"gacha_drop", global_position)
	_go(S.WAIT)


func _tint(piece: Node3D, c: Color) -> void:
	if piece is MeshInstance3D:
		(piece as MeshInstance3D).set_surface_override_material(0, Toon.mat(c, 0.25))


func _pop() -> void:
	var where := _capsule.global_position if _capsule != null else to_global(SLOT)
	var rarity := int(prize.rarity)
	_main.events.tell(&"gacha_pop", where, {"rarity": rarity})
	_main.comedy.burst(where, 20 + rarity * 14, [COLORS[rarity], Color.WHITE, Color("ffd91a")], 2.0 + rarity * 0.8)
	_say = Label3D.new()
	_say.text = "%s: %s" % [tr("PU_RARITY_%d" % rarity), tr("PU_ITEM_" + String(prize.id))]
	_say.font = Ui.BOLD
	_say.font_size = 70
	_say.pixel_size = 0.0028
	_say.outline_size = 24
	_say.modulate = COLORS[rarity]
	_say.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_say.no_depth_test = true
	_say.position = where + Vector3(0, 0.5, 0)
	_main.add_child(_say)
	_main.hud.say(_say.text, float(_t.show))
	_punish.achievements.stats.pity = 0 if prize.kind == "boon" else pity() + 1
	_main._say(_pity_line() if prize.kind == "trash" and pity() > 1 else _main._line("PU_RARITY_LINE_%d" % rarity))
	_apply(prize)
	opened.emit(prize)
	_main.events.tell(&"gacha", where, {"rarity": rarity, "id": String(prize.id), "kind": String(prize.kind)})
	_go(S.SHOW)
	_punish.achievements.save()
	_show_screen()


## The item does what it says, or nothing.
func _apply(item: Dictionary) -> void:
	var fx := String(item.get("effect", ""))
	if fx == "spin":
		_punish.spin()
	elif fx != "":
		_punish.effects.start(fx)


func _pity_line() -> String:
	var n := mini(pity(), int(_t.pity_at))
	return tr("PU_PITY_%d" % n) if tr("PU_PITY_%d" % n) != "PU_PITY_%d" % n else _main._line("PU_PITY_MORE")


func _show_screen() -> void:
	if _screen != null:
		_screen.text = tr("PU_GACHA_SCREEN").format({"cost": cost(), "n": pity(), "of": int(_t.pity_at)})


## Capsule, words and state: all gone.
func clear() -> void:
	state = S.IDLE
	if _capsule != null:
		_capsule.queue_free()
		_capsule = null
	if _say != null:
		_say.queue_free()
		_say = null
	_look = null
	_top = null
	_bottom = null
	_jolt = 0.0
	if _knob != null:
		_knob.rotation.z = 0.0
	_show_screen()


func _physics_process(delta: float) -> void:
	if state != S.IDLE or _jolt > 0.0:
		tick(delta)
