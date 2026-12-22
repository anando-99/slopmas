class_name Toon
extends RefCounted
## The look: flat cartoon shading with a bright rim, and black ink lines over everything. Design: comedy-effects.md

const INK_LAYER := 1 << 19         ## only the player's camera draws the ink

static var _mats := {}
static var _shaders := {}
static var _unit_box: BoxMesh
static var _unit_sphere: SphereMesh
static var _unit_cyl: CylinderMesh
static var _unit_cone: CylinderMesh
static var _ink_mesh: ArrayMesh
static var _ink_mat: ShaderMaterial


static func mat(color: Color, glow := 0.0, unique := false, unshaded := false, two_sided := false) -> StandardMaterial3D:
	var key := "%x_%d_%d_%d" % [color.to_rgba32(), int(roundf(glow * 100.0)), int(unshaded), int(two_sided)]
	if not unique and _mats.has(key):
		return _mats[key] as StandardMaterial3D
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	else:
		m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
		m.specular_mode = BaseMaterial3D.SPECULAR_TOON
		m.roughness = 0.55
		m.rim_enabled = true
		m.rim = 0.35
		m.rim_tint = 0.6
	if color.a < 0.999:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if two_sided:
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = glow
	if not unique:
		_mats[key] = m
	return m


static func shader(code: String) -> ShaderMaterial:
	var sh: Shader
	if _shaders.has(code):
		sh = _shaders[code] as Shader
	else:
		sh = Shader.new()
		sh.code = code
		_shaders[code] = sh
	var m := ShaderMaterial.new()
	m.shader = sh
	return m


static func unit_box() -> BoxMesh:
	if _unit_box == null:
		_unit_box = BoxMesh.new()
		_unit_box.size = Vector3.ONE
	return _unit_box


static func unit_sphere() -> SphereMesh:
	if _unit_sphere == null:
		_unit_sphere = SphereMesh.new()
	return _unit_sphere


static func unit_cyl() -> CylinderMesh:
	if _unit_cyl == null:
		_unit_cyl = CylinderMesh.new()
	return _unit_cyl


static func unit_cone() -> CylinderMesh:
	if _unit_cone == null:
		_unit_cone = CylinderMesh.new()
		_unit_cone.top_radius = 0.0
	return _unit_cone


static func _canonical(mesh: PrimitiveMesh) -> Mesh:
	if mesh is BoxMesh:
		var bm := mesh as BoxMesh
		if bm.size == Vector3.ONE and bm.subdivide_width == 0 and bm.subdivide_height == 0 and bm.subdivide_depth == 0:
			return unit_box()
	elif mesh is SphereMesh:
		var sm := mesh as SphereMesh
		if sm.radius == 0.5 and sm.height == 1.0 and sm.radial_segments == 64 and sm.rings == 32 and not sm.is_hemisphere:
			return unit_sphere()
	elif mesh is CylinderMesh:
		var cm := mesh as CylinderMesh
		if cm.bottom_radius == 0.5 and cm.height == 2.0 and cm.radial_segments == 64 and cm.rings == 4 and cm.cap_top and cm.cap_bottom:
			if cm.top_radius == 0.5:
				return unit_cyl()
			elif cm.top_radius == 0.0:
				return unit_cone()
	return mesh


## A unit mesh, scaled, coloured and parented: how every cartoon body here is built.
static func blob(to: Node3D, mesh: PrimitiveMesh, size: Vector3, at: Vector3, color: Color, glow := 0.0) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = _canonical(mesh)
	m.scale = size
	m.position = at
	m.material_override = mat(color, glow)
	to.add_child(m)
	return m


## A full-screen sheet in front of the camera that draws a line wherever depth or surface direction jumps.
static func ink(cam: Camera3D) -> void:
	if _ink_mesh == null:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-1, -1, 0), Vector3(3, -1, 0), Vector3(-1, 3, 0)])
		_ink_mesh = ArrayMesh.new()
		_ink_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	if _ink_mat == null:
		_ink_mat = shader("""shader_type spatial;
render_mode unshaded, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled, fog_disabled;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D normal_tex : hint_normal_roughness_texture, filter_nearest, repeat_disable;
void vertex() { POSITION = vec4(VERTEX.xy, 1.0, 1.0); }
void fragment() {
	vec2 px = 2.0 * VIEWPORT_SIZE.y / 1080.0 / VIEWPORT_SIZE;
	// depth is stored as 1/distance, which is flat across a flat surface: only real edges bend it
	float c = texture(depth_tex, SCREEN_UV).r;
	float bend = 0.0;
	vec3 n = texture(normal_tex, SCREEN_UV).rgb;
	float turn = 0.0;
	for (int i = 0; i < 2; i++) {
		vec2 o = i == 0 ? vec2(px.x, 0.0) : vec2(0.0, px.y);
		bend += abs(texture(depth_tex, SCREEN_UV + o).r + texture(depth_tex, SCREEN_UV - o).r - 2.0 * c);
		turn = max(turn, distance(n, texture(normal_tex, SCREEN_UV + o).rgb));
	}
	float line = max(smoothstep(0.03, 0.09, bend / max(c, 0.00001)), smoothstep(0.35, 0.6, turn) * 0.7);
	ALBEDO = vec3(0.07, 0.04, 0.1);
	ALPHA = line * 0.85;
}""")
		_ink_mat.render_priority = 100
	var q := MeshInstance3D.new()
	q.mesh = _ink_mesh
	q.extra_cull_margin = 16384.0
	q.layers = INK_LAYER
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	q.material_override = _ink_mat
	cam.add_child(q)
