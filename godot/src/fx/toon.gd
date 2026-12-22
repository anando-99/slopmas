class_name Toon
extends RefCounted
## The look: flat cartoon shading with a bright rim, and black ink lines over everything. Design: comedy-effects.md

const INK_LAYER := 1 << 19         ## only the player's camera draws the ink


static func mat(color: Color, glow := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	m.specular_mode = BaseMaterial3D.SPECULAR_TOON
	m.roughness = 0.55
	m.rim_enabled = true
	m.rim = 0.35
	m.rim_tint = 0.6
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = glow
	return m


static func shader(code: String) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = code
	var m := ShaderMaterial.new()
	m.shader = sh
	return m


## A unit mesh, scaled, coloured and parented: how every cartoon body here is built.
static func blob(to: Node3D, mesh: PrimitiveMesh, size: Vector3, at: Vector3, color: Color, glow := 0.0) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.scale = size
	m.position = at
	m.material_override = mat(color, glow)
	to.add_child(m)
	return m


## A full-screen sheet in front of the camera that draws a line wherever depth or surface direction jumps.
static func ink(cam: Camera3D) -> void:
	var q := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	q.mesh = quad
	q.extra_cull_margin = 16384.0
	q.layers = INK_LAYER
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	q.material_override = shader("""shader_type spatial;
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
	q.material_override.render_priority = 100
	cam.add_child(q)
