class_name GiftPaper
extends RefCounted
## Ten wrapping papers, plus the ribbon cross, bow and tag a stamped present gets. Design: design/gdd/living-gifts.md

## kind, three colours, ribbon, bow. The shader draws the pattern; the data only picks colours.
const DESIGNS := [
	[0, "d1141f", "f5f5f5", "1a9a40", "1a9a40", "f2c21a"],     # candy cane panic
	[1, "2f6fe0", "ffffff", "ffd91a", "ffd91a", "ff5a8a"],     # polka party
	[2, "14214f", "e8f2ff", "7fb8ff", "c0c8d8", "ff5a6e"],     # blizzard
	[3, "1d6b3a", "c8232c", "f5e9b8", "f2c21a", "c8232c"],     # lumberjack plaid
	[4, "8e1020", "ffd23a", "ffb020", "ffd23a", "ffd23a"],     # gold star employee
	[5, "f4efe0", "2e8a4a", "6b3f1c", "c8232c", "c8232c"],     # tiny trees
	[6, "7a4a28", "f5e9d0", "c8232c", "f5e9d0", "c8232c"],     # gingerbread zigzag
	[7, "ffffff", "ff5a8a", "5ad1ff", "ffffff", "ff5a8a"],     # rainbow (corporate)
	[8, "ffd91a", "1a1a1f", "ffffff", "1a1a1f", "1a1a1f"],     # caution: gift
	[9, "f2ead0", "6b8fd0", "d0202a", "d0202a", "1f4fb0"],     # meeting minutes
]
const SHADER := """shader_type spatial;
render_mode cull_disabled;
uniform int kind;
uniform vec3 a; uniform vec3 b; uniform vec3 c;
float star(vec2 q, float r) { float t = atan(q.y, q.x); return step(length(q), r * (0.5 + 0.5 * abs(cos(t * 2.5)))); }
void fragment() {
	vec2 p = UV * vec2(2.4, 2.0);
	vec3 s = a;
	if (kind == 0) { s = mix(a, b, step(0.5, fract((p.x + p.y) * 5.0))); s = mix(s, c, step(length(fract(p * 7.0) - 0.5), 0.15)); }
	else if (kind == 1) { vec2 g = p * 8.0; g.x += floor(g.y) * 0.5; s = mix(s, b, step(length(fract(g) - 0.5), 0.3)); s = mix(s, c, step(length(fract(g + 0.5) - 0.5), 0.1)); }
	else if (kind == 2) { vec2 g = p * 6.0; g.x += floor(g.y) * 0.5; s = mix(s, mix(b, c, 0.4), star(fract(g) - 0.5, 0.45)); }
	else if (kind == 3) { s = mix(a, b, step(0.8, fract(p.x * 4.0)) * 0.9); s = mix(s, b, step(0.8, fract(p.y * 4.0)) * 0.9 * (1.0 - step(0.8, fract(p.x * 4.0)) * 0.3)); s = mix(s, c, step(0.95, fract(p.x * 12.0)) + step(0.95, fract(p.y * 12.0))); }
	else if (kind == 4) { vec2 g = p * 7.0; g.x += floor(g.y) * 0.5; s = mix(s, b, star(fract(g) - 0.5, 0.5)); s = mix(s, c, star(fract(g + 0.5) - 0.5, 0.18)); }
	else if (kind == 5) { vec2 g = p * 7.0; g.x += floor(g.y) * 0.5; vec2 f = fract(g); float tri = step(abs(f.x - 0.5) * 1.6, 1.0 - f.y); s = mix(s, b, tri * step(f.y, 0.85)); s = mix(s, c, step(abs(f.x - 0.5), 0.07) * step(0.85, f.y)); }
	else if (kind == 6) { float w = abs(fract(p.x * 6.0 + floor(p.y * 6.0) * 0.5) - 0.5) * 2.0; s = mix(a, b, step(w, 0.2) * step(0.35, fract(p.y * 6.0)) * step(fract(p.y * 6.0), 0.65)); s = mix(s, c, step(length(fract(p * 6.0) - 0.5), 0.1)); }
	else if (kind == 7) { float d = fract((p.x + p.y) * 2.5); s = 0.55 + 0.45 * cos(6.2832 * (d + vec3(0.0, 0.33, 0.67))); s = mix(s, vec3(1.0), step(0.93, fract(p.y * 9.0))); }
	else if (kind == 8) { s = mix(a, b, step(0.5, fract((p.x - p.y) * 6.0))); }
	else { s = mix(a, b, 0.25 * (step(0.94, fract(p.x * 10.0)) + step(0.94, fract(p.y * 10.0)))); s = mix(s, c, step(length(fract(p * 3.0) - vec2(0.5, 0.5)), 0.06) * step(0.5, fract(floor(p.x * 3.0) * 0.5 + floor(p.y * 3.0) * 0.37))); }
	ALBEDO = FRONT_FACING ? s : vec3(0.86, 0.82, 0.72);
	ROUGHNESS = 0.85;
}"""
const RIBBON := 0.07

static var _shader: Shader
static var _mats := {}
static var _pool_counts := {}
static var _bow_ring: TorusMesh


static func count() -> int:
	return DESIGNS.size()


## The paper itself, shared by every sheet of that design.
static func material(design: int) -> ShaderMaterial:
	var i := posmod(design, DESIGNS.size())
	if not _mats.has(i):
		if _shader == null:
			_shader = Shader.new()
			_shader.code = SHADER
		var d: Array = DESIGNS[i]
		var m := ShaderMaterial.new()
		m.shader = _shader
		m.set_shader_parameter(&"kind", d[0])
		for k in 3:
			m.set_shader_parameter([&"a", &"b", &"c"][k], Vector3(Color(d[1 + k]).r, Color(d[1 + k]).g, Color(d[1 + k]).b))
		_mats[i] = m
	return _mats[i]


## "To: Gary / From: Not Santa", from the numbered pools in gifts.csv.
static func tag_text(rng: RandomNumberGenerator) -> String:
	return "%s\n%s" % [_pick("TAG_TO", rng), _pick("TAG_FROM", rng)]


static func _pick(pool: String, rng: RandomNumberGenerator) -> String:
	var key := "%s_%s" % [TranslationServer.get_locale(), pool]
	var n: int
	if _pool_counts.has(key):
		n = int(_pool_counts[key])
	else:
		n = 0
		while TranslationServer.translate("%s_%d" % [pool, n + 1]) != "%s_%d" % [pool, n + 1]:
			n += 1
		_pool_counts[key] = n
	return TranslationServer.translate("%s_%d" % [pool, rng.randi_range(1, maxi(n, 1))]) if n > 0 else ""


## Ribbon cross, bow and tag on top of the sloppy paper. Everything is a child of `look`, so squashing and the gold highlight reach it.
static func dress(look: Node3D, box: AABB, design: int, tag: String) -> void:
	var d: Array = DESIGNS[posmod(design, DESIGNS.size())]
	var ribbon := Color(d[4])
	var c := box.get_center()
	var h := box.size / 2.0
	var w := clampf(minf(box.size.x, box.size.z) * 0.16, 0.05, 0.1)
	var cube := Toon.unit_box()
	var up := 0.024
	Toon.blob(look, cube, Vector3(box.size.x + 0.05, 0.016, w), c + Vector3(0, h.y + up, 0), ribbon)
	Toon.blob(look, cube, Vector3(w, 0.02, box.size.z + 0.05), c + Vector3(0, h.y + up + 0.004, 0), ribbon)
	for s: float in [-1.0, 1.0]:
		Toon.blob(look, cube, Vector3(0.016, box.size.y + 0.04, w), c + Vector3(s * (h.x + up), 0, 0), ribbon)
		Toon.blob(look, cube, Vector3(w, box.size.y + 0.04, 0.016), c + Vector3(0, 0, s * (h.z + up)), ribbon)
	var k := clampf(minf(box.size.x, box.size.z) * 1.1, 0.45, 1.3)
	var at := c + Vector3(0, h.y + up + 0.015, 0)      # the bow's pieces are direct children of the look, so the gold highlight finds them
	var bow_color := Color(d[5])
	if _bow_ring == null:
		_bow_ring = TorusMesh.new()
		_bow_ring.inner_radius = 0.03
		_bow_ring.outer_radius = 0.07
	var ring := _bow_ring
	var ball := Toon.unit_sphere()
	for s: float in [-1.0, 1.0]:
		var loop := Toon.blob(look, ring, Vector3(k, k, k * 0.55), at + Vector3(s * 0.085 * k, 0.05 * k, 0), bow_color)
		loop.rotation = Vector3(PI / 2.0, 0, s * 0.45)
		var tail := Toon.blob(look, cube, Vector3(0.04 * k, 0.008, 0.2 * k), at + Vector3(s * 0.045 * k, -0.005, 0.1 * k), bow_color)
		tail.rotation.y = s * 0.35
	Toon.blob(look, ball, Vector3(0.1, 0.08, 0.1) * k, at + Vector3(0, 0.035 * k, 0), bow_color.lightened(0.15))
	var card := Toon.blob(look, cube, Vector3(0.17, 0.007, 0.11), c + Vector3(h.x * 0.35, h.y + 0.012, h.z * 0.45), Color("f7efd6"))
	card.rotation.y = 0.35 + 0.1 * design
	var l := Label3D.new()
	l.text = tag
	l.font = Ui.TEXT
	l.font_size = 30
	l.pixel_size = 0.0014
	l.modulate = Color("2a1a10")
	l.outline_size = 0
	l.width = 110
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	look.add_child(l)
	l.rotation = Vector3(-PI / 2.0, card.rotation.y, 0)
	l.position = card.position + Vector3(0, 0.006, 0)
