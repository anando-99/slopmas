class_name SantaDungeon
extends Node3D
## The Christmas dungeon under the North Pole: stone, candy-cane bars, chains with ornaments, green torches, a window the size of a
## toaster, a straw wreath for a bed, skeletons in elf hats, and a portrait of Gretchen who is watching. Origin is the middle of your
## cell's floor. Cells face +Z onto a corridor, with Gretchen on the far wall. Design: design/gdd/big-santa.md

const CELL := 2.2                  ## half width of a cell
const HIGH := 6.4                  ## the corridor is tall enough for the warden
const LOW := 3.4                   ## the cells are not
const DOOR_X := 0.95
const HATCH := Vector2(0.86, 0.72)  ## the opening dinner comes through
const HATCH_Y := 1.25              ## its middle, at the height of your mouth
const WINDOW := """shader_type spatial;
render_mode unshaded;
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void fragment() {
	vec2 u = UV * vec2(1.0, 0.8);
	vec3 c = mix(vec3(0.1, 0.14, 0.36), vec3(0.02, 0.03, 0.12), 1.0 - UV.y);
	c = mix(c, vec3(1.0, 0.96, 0.8), step(distance(UV, vec2(0.78, 0.7)), 0.11));
	for (int i = 0; i < 4; i++) {
		float k = float(i + 1);
		vec2 q = vec2(u.x * 7.0 + sin(TIME * 0.5 + k) * 0.3, u.y * 7.0 - TIME * (0.5 + 0.25 * k)) * (1.0 + 0.4 * k);
		vec2 f = fract(q) - 0.5;
		float r = h(floor(q) + k * 17.0);
		c = mix(c, vec3(1.0), step(length(f - (r - 0.5) * 0.6), 0.1) * step(0.4, r));
	}
	ALBEDO = c;
}"""

var door: Node3D                   ## the bars of your cell door; raised until it slams
var flap: Node3D                   ## the slot in the door
var guard: Node3D
var beam: SpotLight3D
var env: Environment
var _torches: Array[Dictionary] = []
var _chains: Array[Node3D] = []
var _time := 0.0
var reduced := false

static var _bar_mesh: CylinderMesh
static var _link_mesh: TorusMesh


func build() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("04060a")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("56627a")
	env.ambient_light_energy = 0.5
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.8
	env.glow_hdr_threshold = 0.9
	env.fog_enabled = true
	env.fog_light_color = Color("0a1016")
	env.fog_density = 0.035
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.15
	var st := SantaWorld.stone()
	_shell(st)
	_bars()
	_cell_bits()
	_corridor()
	_neighbours()
	_lights()


func _slab(size: Vector3, at: Vector3, mat: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	m.mesh = b
	m.material_override = mat
	m.position = at
	add_child(m)
	return m


## Walls, floor and ceilings: the corridor is tall, the cells are not.
func _shell(st: Material) -> void:
	var x := 14.0
	_slab(Vector3(2 * x, 0.4, 2 * CELL + 3.0 + 0.4), Vector3(0, -0.2, (3.0 - 0.0) / 2.0), st)           # floor
	_slab(Vector3(0.4, LOW, 2 * CELL), Vector3(-3 * CELL - 0.2, LOW / 2.0, 0), st)                        # outer sides of the cell block
	_slab(Vector3(0.4, LOW, 2 * CELL), Vector3(3 * CELL + 0.2, LOW / 2.0, 0), st)
	_slab(Vector3(6.0 * CELL + 0.4, LOW, 0.4), Vector3(0, LOW / 2.0, -CELL - 0.2), st)                   # back wall of the cells
	_slab(Vector3(6.0 * CELL + 0.4, 0.4, 2 * CELL), Vector3(0, LOW + 0.2, 0), st)                         # cell ceilings
	_slab(Vector3(2 * x, HIGH - LOW, 0.4), Vector3(0, (HIGH + LOW) / 2.0, CELL + 0.2), st)                # the wall above the bars
	_slab(Vector3(2 * x, HIGH, 0.4), Vector3(0, HIGH / 2.0, CELL + 3.2), st)                              # far wall
	_slab(Vector3(2 * x, 0.4, 3.4), Vector3(0, HIGH + 0.2, CELL + 1.5), st)                               # corridor ceiling
	for s in [-1.0, 1.0]:                                                                                  # corridor ends, with a dark mouth
		_slab(Vector3(0.4, HIGH, 3.4), Vector3(s * (x + 0.2), HIGH / 2.0, CELL + 1.5), st)
	for sx in [-3.0, -1.0, 1.0, 3.0]:                                                                      # pillars between the cells
		_slab(Vector3(0.4, LOW, 0.4), Vector3(sx * CELL, LOW / 2.0, CELL), st)


## Candy-cane bars across the front of all three cells and between them, and your door.
func _bars() -> void:
	var iron := Toon.mat(Color("2d2f38"))
	for zrail in [0.05, LOW - 0.05]:
		_slab(Vector3(6.0 * CELL, 0.1, 0.1), Vector3(0, zrail, CELL), iron)
	for i in range(-21, 22):
		var x := i * 0.31
		if absf(x) < DOOR_X + 0.15:
			continue
		if absf(x) > 3.0 * CELL - 0.1:
			continue
		_bar(self, Vector3(x, LOW / 2.0, CELL), LOW)
	for s in [-1.0, 1.0]:          # between the cells
		for k in range(-6, 7):
			_bar(self, Vector3(s * CELL, LOW / 2.0, k * 0.33), LOW)
	# the door hangs from the ceiling: its parts are where they are when it is shut, and slam() lifts the whole of it
	door = Node3D.new()
	add_child(door)
	for y: float in [0.05, LOW - 0.05]:
		_slab_in(door, Vector3(2 * DOOR_X + 0.2, 0.1, 0.12), Vector3(0, y, CELL), iron)
	for i in range(-3, 4):
		var x := i * 0.31
		if absf(x) > HATCH.x / 2.0:
			_bar(door, Vector3(x, LOW / 2.0, CELL), LOW)
			continue
		var top := HATCH_Y + HATCH.y / 2.0        # the bars stop above and below the hatch
		var low := HATCH_Y - HATCH.y / 2.0
		_bar(door, Vector3(x, (LOW + top) / 2.0, CELL), LOW - top)
		_bar(door, Vector3(x, low / 2.0, CELL), low)
	for s: float in [-1.0, 1.0]:                   # the hatch's frame
		_slab_in(door, Vector3(HATCH.x + 0.16, 0.08, 0.14), Vector3(0, HATCH_Y + s * HATCH.y / 2.0, CELL), iron)
		_slab_in(door, Vector3(0.08, HATCH.y, 0.14), Vector3(s * (HATCH.x / 2.0 + 0.04), HATCH_Y, CELL), iron)
	flap = Node3D.new()                            # hinged at the bottom, falls open into the corridor
	flap.position = Vector3(0, HATCH_Y - HATCH.y / 2.0 + 0.04, CELL + 0.1)
	door.add_child(flap)
	_slab_in(flap, Vector3(HATCH.x, HATCH.y - 0.08, 0.05), Vector3(0, HATCH.y / 2.0 - 0.04, 0), Color("565a66"))
	slam(0.0)


func _slab_in(parent: Node3D, size: Vector3, at: Vector3, what: Variant) -> void:
	var m := MeshInstance3D.new()
	m.mesh = SantaWorld._get_unit_box()
	m.scale = size
	m.material_override = what if what is Material else Toon.mat(what as Color)
	m.position = at
	parent.add_child(m)


func _bar(parent: Node3D, at: Vector3, h: float) -> void:
	if _bar_mesh == null:
		_bar_mesh = CylinderMesh.new()
		_bar_mesh.top_radius = 0.045
		_bar_mesh.bottom_radius = 0.045
		_bar_mesh.height = 1.0
		_bar_mesh.radial_segments = 8
	var m := MeshInstance3D.new()
	m.mesh = _bar_mesh
	m.scale = Vector3(1.0, h, 1.0)
	m.material_override = SantaWorld.candy(Color(0.82, 0.08, 0.12), 9.0)
	m.position = at
	parent.add_child(m)


## The bed, the bucket, the chains, the window, the portrait of the one who did the rotas.
func _cell_bits() -> void:
	var straw := Color("d9b45a")
	var wreath := Node3D.new()
	wreath.position = Vector3(-1.15, 0.0, -1.2)
	add_child(wreath)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.42
	tm.outer_radius = 0.78
	ring.mesh = tm
	ring.material_override = Toon.mat(Color("2f7d3f"))
	ring.position.y = 0.17
	wreath.add_child(ring)
	var mat := SantaWorld.cyl(wreath, 0.46, 0.1, Vector3(0, 0.06, 0), straw)
	mat.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 16:
		var a := TAU * i / 16.0
		SantaWorld.ball(wreath, Vector3.ONE * 0.07, Vector3(cos(a) * 0.6, 0.3, sin(a) * 0.6), Color("d0202a"))
	for i in 26:
		var s := SantaWorld.box_scaled(wreath, Vector3(0.5, 0.012, 0.02), Vector3(rng.randf_range(-0.3, 0.3), 0.12 + rng.randf() * 0.02, rng.randf_range(-0.3, 0.3)), straw)
		s.rotation.y = rng.randf() * PI
	var bow := SantaWorld.ball(wreath, Vector3(0.22, 0.08, 0.14), Vector3(0.0, 0.36, 0.78), Color("d0202a"))
	bow.rotation.y = 0.5
	SantaWorld.cyl(self, 0.22, 0.34, Vector3(1.6, 0.17, -1.7), Color("3a3d46"))          # a bucket, and that is all it is
	# the window: toaster-sized, barred, snowing
	var win := _slab(Vector3(0.9, 0.6, 0.1), Vector3(0, 2.5, -CELL + 0.05), Toon.mat(Color("22252b")))
	var glass := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.78, 0.48)
	glass.mesh = q
	glass.material_override = Toon.shader(WINDOW)
	glass.position = Vector3(0, 0, 0.06)
	win.add_child(glass)
	for x in [-0.26, 0.0, 0.26]:
		_bar(win, Vector3(x, 0, 0.08), 0.5)
	beam = SpotLight3D.new()
	beam.position = Vector3(0, 2.5, -CELL + 0.25)
	beam.look_at_from_position(beam.position, Vector3(-0.7, 0.0, -0.3), Vector3.UP)
	beam.light_color = Color("a8c0ff")
	beam.light_energy = 6.0
	beam.spot_range = 9.0
	beam.spot_angle = 32.0
	beam.shadow_enabled = true
	add_child(beam)
	# the portrait is across the corridor, so it is the first thing and the last thing you see
	_portrait()
	# chains on the back wall: iron links, ornaments where the prisoner would be
	for x in [-1.9, 1.9]:
		_chain(Vector3(x, 2.9, -CELL + 0.1), 6, Color("c9c9d4"))
	_sign(Vector3(0, LOW + 0.35, CELL + 0.44), tr("SANTA_SIGN_CELL_YOU"), 0.0, 34)


func _chain(at: Vector3, links: int, color: Color) -> void:
	if _link_mesh == null:
		_link_mesh = TorusMesh.new()
		_link_mesh.inner_radius = 0.045
		_link_mesh.outer_radius = 0.085
	var c := Node3D.new()
	c.position = at
	add_child(c)
	var link_mat := Toon.mat(color)
	for i in links:
		var m := MeshInstance3D.new()
		m.mesh = _link_mesh
		m.material_override = link_mat
		m.position = Vector3(0, -i * 0.15, 0)
		m.rotation = Vector3(PI / 2.0, 0.0, 0.0) if i % 2 == 0 else Vector3(PI / 2.0, 0.0, PI / 2.0)
		m.scale = Vector3(1, 1.5, 1)
		c.add_child(m)
	var orn := SantaWorld.ball(c, Vector3.ONE * 0.2, Vector3(0, -links * 0.15 - 0.12, 0), Color("ff3b4a"), 0.6)
	orn.name = "Ornament"
	SantaWorld.cyl(c, 0.04, 0.06, Vector3(0, -links * 0.15 + 0.02, 0), Color("ffd91a"))
	_chains.append(c)


func _portrait() -> void:
	var frame := Node3D.new()
	frame.position = Vector3(0, 2.6, CELL + 3.0)
	frame.rotation.y = PI
	add_child(frame)
	SantaWorld.box_scaled(frame, Vector3(2.8, 2.2, 0.12), Vector3(0, 0, -0.04), Color("c9962e"))
	SantaWorld.box_scaled(frame, Vector3(2.5, 1.9, 0.06), Vector3(0, 0, 0.0), Color("3b1f2b"))
	var g := Gretchen.new()
	g.scale = Vector3(1.05, 1.05, 1.0)
	g.position = Vector3(0, 0, 0.02)
	frame.add_child(g)
	SantaWorld.label(frame, tr("SANTA_SIGN_PORTRAIT"), Vector3(0, -1.3, 0.05), 42, Color("ffe9a8"))


func _sign(at: Vector3, text: String, yaw: float, size := 40) -> void:
	var b := SantaWorld.box(self, Vector3(1.9, 0.5, 0.06), at, Color("5a3b22"))
	b.rotation.y = yaw
	SantaWorld.label(b, text, Vector3(0, 0, 0.04), size, Color("ffe9a8"))


func _corridor() -> void:
	var board := SantaWorld.box(self, Vector3(5.4, 1.5, 0.3), Vector3(-6.0, 5.0, CELL + 1.5), Color("5a3b22"))
	board.rotation.y = PI / 2.0
	var l := SantaWorld.label(board, tr("SANTA_SIGN_WING"), Vector3(0, 0.15, 0.17), 120, Color("ffe9a8"))
	l.pixel_size = 0.0075
	SantaWorld.label(board, tr("SANTA_SIGN_WING_SMALL"), Vector3(0, -0.5, 0.17), 44, Color("f5f0e0")).pixel_size = 0.0045
	for dz in [-1.8, 1.8]:
		_chain(Vector3(-6.0, HIGH, CELL + 1.5 + dz), 4, Color("8d8f9a"))
	# dinner: a bucket of charcoal under your hatch
	SantaWorld.cyl(self, 0.36, 0.5, Vector3(0, 0.25, CELL + 0.8), Color("565a66"))
	for i in 9:
		var a := i * 2.4
		var lump := SantaWorld.ball(self, Vector3(0.12, 0.09, 0.11), Vector3(cos(a) * 0.028 * i, 0.52, CELL + 0.8 + sin(a) * 0.028 * i), Color("17161a") if i % 2 else Color("2a2a32"))
		lump.rotation = Vector3(i, i * 1.7, 0)
	# the warden: a small elf with a very large job
	guard = Node3D.new()
	guard.position = Vector3(2.6, 0.0, CELL + 2.2)
	guard.rotation.y = PI + 0.35
	add_child(guard)
	SantaWorld.cyl(guard, 0.26, 0.8, Vector3(0, 0.55, 0), Color("2e8b57"), 0.2)
	SantaWorld.cyl(guard, 0.28, 0.1, Vector3(0, 0.62, 0), Color("1c1a1e"))
	SantaWorld.ball(guard, Vector3(0.22, 0.22, 0.2), Vector3(0, 1.1, 0), Color("f6c9a0"))
	SantaWorld.cyl(guard, 0.2, 0.42, Vector3(0, 1.4, 0), Color("c8232c"), 0.0)
	SantaWorld.ball(guard, Vector3.ONE * 0.08, Vector3(0, 1.64, 0), Color("fafafa"))
	for s in [-1.0, 1.0]:
		SantaWorld.ball(guard, Vector3.ONE * 0.04, Vector3(s * 0.08, 1.13, 0.18), Color("101010"))
	var spear := SantaWorld.cyl(guard, 0.03, 1.9, Vector3(0.4, 0.95, 0.1), Color("ffffff"))
	spear.material_override = SantaWorld.candy(Color(0.1, 0.5, 0.2), 8.0)
	SantaWorld.ball(guard, Vector3(0.07, 0.14, 0.07), Vector3(0.4, 1.95, 0.1), Color("c9c9d4"))


## Skeletons in elf hats in the cells either side.
func _neighbours() -> void:
	_skeleton(Vector3(-4.4, 0.0, -1.7), 0.5, true)
	_skeleton(Vector3(4.0, 0.0, -0.6), -1.6, false)
	_sign(Vector3(-3 * CELL + 0.02, 2.7, 0.3), tr("SANTA_SIGN_CELL_L"), PI / 2.0, 30)
	_sign(Vector3(3 * CELL - 0.02, 2.7, 0.3), tr("SANTA_SIGN_CELL_R"), -PI / 2.0, 30)


func _skeleton(at: Vector3, yaw: float, sitting: bool) -> void:
	var bone := Color("ece1c4")
	var s := Node3D.new()
	s.position = at
	s.rotation.y = yaw
	add_child(s)
	var lift := 0.0 if sitting else 0.1
	SantaWorld.ball(s, Vector3.ONE * 0.15, Vector3(0, 0.95 - (0.0 if sitting else 0.65), 0.0 if sitting else 0.5), bone)       # skull
	var jaw := SantaWorld.ball(s, Vector3(0.1, 0.05, 0.1), Vector3(0, 0.84 - (0.0 if sitting else 0.65), 0.07 + (0.0 if sitting else 0.5)), bone)
	jaw.rotation.x = 0.3
	for e in [-1.0, 1.0]:
		SantaWorld.ball(s, Vector3.ONE * 0.035, Vector3(e * 0.05, 0.97 - (0.0 if sitting else 0.65), 0.12 + (0.0 if sitting else 0.5)), Color("0a0a0c"))
	var hat_y := 1.14 - (0.0 if sitting else 0.65)
	var hat_z := 0.0 if sitting else 0.5
	SantaWorld.cyl(s, 0.14, 0.3, Vector3(0, hat_y + 0.12, hat_z), Color("2e8b57"), 0.0).rotation.z = 0.5
	SantaWorld.cyl(s, 0.16, 0.04, Vector3(0, hat_y - 0.02, hat_z), Color("fafafa"))
	SantaWorld.ball(s, Vector3.ONE * 0.05, Vector3(-0.11, hat_y + 0.2, hat_z), Color("fafafa"))
	var body_y := 0.65 - (0.0 if sitting else 0.55)
	var body_z := 0.0 if sitting else 0.1
	SantaWorld.cyl(s, 0.025, 0.5, Vector3(0, body_y, body_z - 0.05), bone)
	for i in 4:
		var rib := SantaWorld.cyl(s, 0.012, 0.3, Vector3(0, body_y + 0.18 - i * 0.07, body_z + 0.03), bone)
		rib.rotation.z = PI / 2.0
	for e in [-1.0, 1.0]:
		var arm := SantaWorld.cyl(s, 0.018, 0.4, Vector3(e * 0.18, body_y - 0.02, body_z + 0.12), bone)
		arm.rotation = Vector3(0.8, 0, e * 0.15)
		var leg := SantaWorld.cyl(s, 0.025, 0.5, Vector3(e * 0.08, 0.22 + lift, 0.28), bone)
		leg.rotation.x = 1.1 if sitting else 1.5
	SantaWorld.ball(s, Vector3(0.2, 0.06, 0.14), Vector3(0, 0.25, 0.0), Color("d8c9a0"))      # the hat's former friend: a pile of paperwork


func _lights() -> void:
	for x in [-9.0, -4.6, 4.6, 9.0]:
		_torch(Vector3(x, 2.5, CELL + 3.0 - 0.15))
	for x in [-4.4, 4.4]:
		_torch(Vector3(x, 2.4, CELL + 3.0 - 0.15))
	_torch(Vector3(-CELL * 3.0 + 0.3, 2.2, 0.0), 0.5)
	var fill := OmniLight3D.new()
	fill.position = Vector3(0, 4.5, 4.0)
	fill.light_color = Color("6a88a8")
	fill.light_energy = 0.7
	fill.omni_range = 14.0
	add_child(fill)


func _torch(at: Vector3, yaw := 0.0) -> void:
	var t := Node3D.new()
	t.position = at
	t.rotation.y = yaw
	add_child(t)
	SantaWorld.box_scaled(t, Vector3(0.1, 0.1, 0.22), Vector3(0, -0.1, 0.1), Color("2d2f38"))
	SantaWorld.cyl(t, 0.05, 0.55, Vector3(0, 0.12, 0.2), Color("6b4a2b")).rotation.x = -0.2
	var flame := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.0
	cm.bottom_radius = 0.1
	cm.height = 0.34
	cm.radial_segments = 8
	flame.mesh = cm
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.albedo_color = Color("5dff8c")
	fm.emission_enabled = true
	fm.emission = Color("3dff7a")
	fm.emission_energy_multiplier = 2.0
	flame.material_override = fm
	flame.position = Vector3(0, 0.55, 0.15)
	t.add_child(flame)
	var l := OmniLight3D.new()
	l.position = Vector3(0, 0.6, 0.3)
	l.light_color = Color("5dff8c")
	l.light_energy = 0.8
	l.omni_range = 6.0
	t.add_child(l)
	_torches.append({"light": l, "flame": flame, "seed": at.x * 0.37 + at.y})


## The door of your cell: `down` 0 is raised, 1 is shut.
func slam(down: float) -> void:
	door.position.y = LOW * (1.0 - down)


## The slot in the door: 0 shut, 1 open.
func slot(open: float) -> void:
	flap.rotation.x = open * 2.6


func _process(delta: float) -> void:
	_time += delta
	for t: Dictionary in _torches:       # slow, never a strobe
		var k := 0.5 + 0.5 * sin(_time * 1.1 + float(t.seed))
		(t.light as OmniLight3D).light_energy = 1.2 + k * (0.25 if reduced else 0.5)
		(t.flame as Node3D).scale = Vector3(1.0, 1.0 + 0.12 * k * (0.0 if reduced else 1.0), 1.0)
	for c in _chains:
		c.rotation.z = 0.0 if reduced else sin(_time * 0.7 + c.position.x) * 0.05
