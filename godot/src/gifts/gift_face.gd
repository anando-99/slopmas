class_name GiftFace
extends Node3D
## What pops out of the paper when a present loses patience: eyes, a mouth, steam, and later little legs and fists.
## Child of the present. Design: design/gdd/living-gifts.md

var stage := 0                     ## 0 nothing, 2 face and steam, 3 legs and fists too
var yelling := 0.0                 ## seconds the mouth stays open
var target: Node3D                 ## the eyes follow this
var _box := AABB()
var _side := 0                     ## which side of the box has the face, in quarter turns
var _face: Node3D
var _pupils: Array[Node3D] = []
var _mouth: Node3D
var _limbs: Node3D
var _legs: Array[Node3D] = []
var _fists: Array[Node3D] = []
var _steam: CPUParticles3D
var _time := 0.0
var _moving := 0.0

static var _ball: SphereMesh
static var _cube: BoxMesh
static var _tube: CylinderMesh
static var _puff: SphereMesh
static var _steam_mat: StandardMaterial3D


## Build it for a present. The box is the present's own collision box.
static func make(p: Part) -> GiftFace:
	var f := GiftFace.new()
	f.name = "GiftFace"
	f._box = p.bounds()
	p.add_child(f)
	f._build()
	return f


func _build() -> void:
	if _ball == null:
		_ball = SphereMesh.new()
	if _cube == null:
		_cube = BoxMesh.new()
	if _tube == null:
		_tube = CylinderMesh.new()
	if _steam_mat == null:
		_steam_mat = StandardMaterial3D.new()
		_steam_mat.albedo_color = Color(1, 1, 1, 0.75)
		_steam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_steam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_steam_mat.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA      # a puff in your eye must not fill the screen
		_steam_mat.distance_fade_min_distance = 0.7
		_steam_mat.distance_fade_max_distance = 1.5
	if _puff == null:
		_puff = SphereMesh.new()
		_puff.radius = 0.03
		_puff.height = 0.06
		_puff.material = _steam_mat
	position = _box.get_center()
	_face = Node3D.new()
	add_child(_face)
	_face.visible = false
	for s: float in [-1.0, 1.0]:
		Toon.blob(_face, _ball, Vector3(0.14, 0.15, 0.06), Vector3(s * 0.12, 0.08, 0), Color.WHITE)
		var pupil := Toon.blob(_face, _ball, Vector3(0.06, 0.07, 0.05), Vector3(s * 0.12, 0.08, 0.03), Color("141414"))
		pupil.set_meta(&"rest", pupil.position)
		_pupils.append(pupil)
		var brow := Toon.blob(_face, _cube, Vector3(0.16, 0.035, 0.03), Vector3(s * 0.12, 0.2, 0.02), Color("1a1018"))
		brow.rotation.z = s * 0.45       # inner ends down: angry, not worried
	_mouth = Toon.blob(_face, _ball, Vector3(0.3, 0.1, 0.06), Vector3(0, -0.1, 0), Color("3a0a14"))
	Toon.blob(_mouth, _cube, Vector3(0.7, 0.25, 0.5), Vector3(0, 0.35, 0.5), Color("fdf6dc"))
	_limbs = Node3D.new()
	add_child(_limbs)
	_limbs.visible = false
	for s: float in [-1.0, 1.0]:
		var leg := Node3D.new()
		leg.position = Vector3(s * _box.size.x * 0.25, -_box.size.y / 2.0 + 0.02, 0)
		_limbs.add_child(leg)
		Toon.blob(leg, _tube, Vector3(0.07, 0.14, 0.07), Vector3(0, -0.06, 0), Color("fdf6dc"))
		Toon.blob(leg, _ball, Vector3(0.1, 0.06, 0.15), Vector3(0, -0.13, 0.03), Color("c8232c"))
		_legs.append(leg)
		var fist := Node3D.new()
		fist.position = Vector3(s * (_box.size.x / 2.0 + 0.02), 0, 0)
		_limbs.add_child(fist)
		Toon.blob(fist, _tube, Vector3(0.05, 0.14, 0.05), Vector3(s * 0.06, 0, 0.0), Color("fdf6dc")).rotation.z = PI / 2.0
		Toon.blob(fist, _ball, Vector3(0.11, 0.11, 0.11), Vector3(s * 0.14, 0, 0.0), Color("f2bd9c"))
		_fists.append(fist)
	_steam = CPUParticles3D.new()
	_steam.mesh = _puff
	_steam.amount = 10
	_steam.lifetime = 1.1
	_steam.direction = Vector3.UP
	_steam.spread = 25.0
	_steam.initial_velocity_min = 0.35
	_steam.initial_velocity_max = 0.7
	_steam.gravity = Vector3(0, 0.3, 0)
	_steam.scale_amount_min = 0.5
	_steam.scale_amount_max = 1.2
	_steam.emitting = false
	_steam.position = Vector3(0, _box.size.y / 2.0 + 0.15, 0)
	add_child(_steam)
	_layout()
	set_process(false)


## Face on the side of the box that looks most at `dir` (world), in quarter turns.
func look_at_dir(dir: Vector3) -> void:
	var p := get_parent() as Node3D
	if p == null:
		return
	var local := p.global_basis.inverse() * dir
	var side := 0
	if absf(local.x) > absf(local.z):
		side = 1 if local.x > 0.0 else 3
	elif local.z < 0.0:
		side = 2
	if side != _side:
		_side = side
		_layout()


func _layout() -> void:
	var wide := _box.size.x if _side % 2 == 0 else _box.size.z
	var deep := (_box.size.z if _side % 2 == 0 else _box.size.x) / 2.0
	_face.rotation.y = _side * PI / 2.0
	var k := clampf(wide * 1.3, 0.6, 1.6)
	_face.scale = Vector3(k, k, 1.0)
	_face.position = _face.basis * Vector3(0, 0, 1) * (deep + 0.015)
	_face.position.y = _box.size.y * 0.1


## The direction the face looks, in the present's own space.
func axis() -> Vector3:
	return _face.basis * Vector3.BACK if _face != null else Vector3.BACK


func set_stage(n: int) -> void:
	if n == stage:
		return
	stage = n
	_face.visible = n >= 2
	_limbs.visible = n >= 3
	_steam.emitting = n >= 2
	set_process(n >= 2)
	if n >= 2:
		_pop(_face)
	if n >= 3:
		_pop(_limbs)


func _pop(n: Node3D) -> void:
	n.scale = n.scale * 0.01
	var want := Vector3.ONE if n == _limbs else Vector3(clampf((_box.size.x if _side % 2 == 0 else _box.size.z) * 1.3, 0.6, 1.6), clampf((_box.size.x if _side % 2 == 0 else _box.size.z) * 1.3, 0.6, 1.6), 1.0)
	create_tween().tween_property(n, "scale", want, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func yell(secs: float) -> void:
	yelling = secs


func moving(secs: float) -> void:
	_moving = secs


## A complaint form, held up in front of a present that came back out of the chute.
func hold_form(text: String) -> void:
	if _cube == null:
		_cube = BoxMesh.new()
	var sheet := Toon.blob(self, _cube, Vector3(0.3, 0.4, 0.008), Vector3(0, _box.size.y / 2.0 + 0.3, _box.size.z / 2.0), Color("fbfbf2"))
	sheet.rotation.x = -0.15
	var l := Label3D.new()
	l.text = text
	l.font = Ui.TEXT
	l.font_size = 28
	l.pixel_size = 0.0011
	l.modulate = Color("20303a")
	l.outline_size = 0
	l.width = 250
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.position = Vector3(0, 0, 0.006)
	l.scale = Vector3(1.0 / 0.3, 1.0 / 0.4, 1.0)
	sheet.add_child(l)


func _process(delta: float) -> void:
	_time += delta
	yelling = maxf(0.0, yelling - delta)
	_moving = maxf(0.0, _moving - delta)
	if stage < 2:
		return
	var open := 1.0 + (0.9 + 0.6 * sin(_time * 22.0)) * float(yelling > 0.0) + 0.25 * sin(_time * 5.0)
	_mouth.scale.y = 0.1 * open
	if target != null and is_instance_valid(target):
		var to := _face.global_basis.inverse() * (target.global_position - _face.global_position)
		var look := Vector2(to.x, to.y).limit_length(1.0) * 0.4
		for pupil in _pupils:
			var rest: Vector3 = pupil.get_meta(&"rest")
			pupil.position = rest + Vector3(look.x * 0.07, look.y * 0.05, 0)
	if stage >= 3:
		var swing := sin(_time * 14.0) * (0.9 if _moving > 0.0 else 0.15)
		for i in 2:
			_legs[i].rotation.x = swing * (1.0 if i == 0 else -1.0)
			_fists[i].rotation.z = (swing * 0.6 + 0.3) * (1.0 if i == 0 else -1.0)
