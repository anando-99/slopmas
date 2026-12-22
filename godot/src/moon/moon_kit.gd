class_name MoonKit
extends RefCounted
## Small tools the moon trip shares: models dressed in the game's flat look, 3D text, sounds, and the paper pattern.

const DIR := "res://assets/models/moon/"
const SOUNDS := "res://assets/audio/"
const GRAVITY_FALL := 9.8

static var _wavs := {}
static var _scenes := {}


## A model from assets/models/moon with every surface remade in the toon look. `tint` recolours materials by name.
## Nodes called glow_* shine. Nodes called inside*/tube* show their back faces.
static func model(file: String, tint := {}, shine := 2.4) -> Node3D:
	if not _scenes.has(file):
		_scenes[file] = load(DIR + file + ".glb") as PackedScene
	var root := (_scenes[file] as PackedScene).instantiate() as Node3D
	_dress(root, tint, shine)
	return root


static func _dress(n: Node, tint: Dictionary, shine: float) -> void:
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		var glow := String(mi.name).begins_with("glow_")
		var both := String(mi.name).begins_with("inside") or String(mi.name).begins_with("tube")
		for i in mi.mesh.get_surface_count():
			var old := mi.mesh.surface_get_material(i) as BaseMaterial3D
			var c := old.albedo_color if old != null else Color.WHITE
			if old != null and tint.has(old.resource_name):
				c = tint[old.resource_name]
			var m := Toon.mat(c, shine if glow else 0.0, glow or both)
			if glow:
				m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				m.albedo_color = c.lightened(0.2)
			if both:
				m.cull_mode = BaseMaterial3D.CULL_DISABLED
			mi.set_surface_override_material(i, m)
		if glow:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in n.get_children():
		_dress(c, tint, shine)


static func part(root: Node, node_name: String) -> Node3D:
	return root.find_child(node_name, true, false) as Node3D


## Solid copies of every mesh in `root`, on the world layer, so an elf can stand on them.
static func solid(root: Node, only := "") -> void:
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if only == "" or String(mi.name).begins_with(only):
			mi.create_trimesh_collision()
			for b in mi.get_children():
				if b is StaticBody3D:
					(b as StaticBody3D).collision_layer = Part.WORLD
					(b as StaticBody3D).collision_mask = 0


## A cartoon sign: outlined text in space.
static func text3d(to: Node3D, text: String, at: Vector3, size := 48, color := Color.WHITE, pixel := 0.004, bold := true) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = Ui.BOLD if bold else Ui.TEXT
	l.font_size = size
	l.pixel_size = pixel
	l.modulate = color
	l.outline_size = 14
	l.outline_modulate = Ui.INK
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	l.width = 640
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.position = at
	l.shaded = false
	to.add_child(l)
	return l


static func wav(name: String) -> AudioStream:
	if not _wavs.has(name):
		var path := SOUNDS + name + ".wav"
		_wavs[name] = load(path) if ResourceLoader.exists(path) else null
	return _wavs[name]


## Every wrapping-paper surface: candy stripes, shaded by how much it faces you.
static func paper(red := Color("d0202a")) -> ShaderMaterial:
	var m := Toon.shader("""shader_type spatial;
render_mode unshaded, cull_disabled;
uniform vec3 red = vec3(0.82, 0.12, 0.16);
varying vec2 p;
void vertex() { p = VERTEX.xy; }
void fragment() {
	float s = step(0.5, fract((p.x + p.y) * 9.0));
	vec3 c = mix(red, vec3(0.97, 0.94, 0.86), s);
	c *= 0.62 + 0.38 * abs(dot(NORMAL, VIEW));
	ALBEDO = c;
}""")
	m.set_shader_parameter(&"red", Vector3(red.r, red.g, red.b))
	return m


## A flat unshaded colour that ignores the room's lights.
static func flat(c: Color, alpha := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(c, alpha)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


## Where the pupils look: both move toward `at` (world), inside a small circle, on a model made by giftie() or moon_ball().
static func look_eyes(root: Node3D, at: Vector3, reach := 0.04) -> void:
	var eyes: Array
	if root.has_meta(&"_eyes"):
		eyes = root.get_meta(&"_eyes") as Array
	else:
		eyes = [part(root, "pupil_l"), part(root, "pupil_r")]
		root.set_meta(&"_eyes", eyes)
	var to := root.to_local(at).normalized()
	var off := Vector3(to.x, to.y, 0.0).limit_length(1.0) * reach
	for entry: Variant in eyes:
		var pupil := entry as Node3D
		if pupil == null or not is_instance_valid(pupil):
			continue
		if not pupil.has_meta(&"rest"):
			pupil.set_meta(&"rest", pupil.position)
		var rest: Vector3 = pupil.get_meta(&"rest")
		pupil.position = rest + off


## A smooth number from 0 to 1 between two times.
static func ramp(t: float, a: float, b: float) -> float:
	return smoothstep(a, b, t)


static func confetti() -> Array:
	return [Color("ff3b4a"), Color("33cc66"), Color("ffd91a"), Color("3d8bff"), Color("f5f0e0")]
