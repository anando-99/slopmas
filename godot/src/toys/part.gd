class_name Part
extends RigidBody3D
## A loose part, a toy built on a base, or a sealed present. Design: toy-data.md, toy-assembly.md, wind-up.md

const LAYER := 2
const WORLD := 1

static var _shape_aabbs := {}

var id := ""                       ## the part this body started as
var toy := ""                      ## toy id once a base is in it
var kinds := {}                    ## part id -> how many, spinning wheels included
var glued := 0
var worst_tilt := 0.0
var wheels: Array[Part] = []       ## wheels spinning on this toy
var hinged_to: Part = null
var joint: HingeJoint3D = null
var visuals: Array[Node3D] = []    ## one per attached part; effects squash these, never the collision shapes
var head: Node3D = null            ## a jack jumps the way this points
var head_glued := false

var wind_left := 0.0
var crank_left := 0.0
var fuse := -1.0                   ## jack and rocket: seconds until it goes, under 0 when not ticking
var beat := 0.0                    ## seconds to the next hop or dance step
var covered := false
var sealed_facts := {}             ## facts frozen when stamped; not empty means this is a present
var touched_until := 0.0           ## parts only attach while held or shortly after
var fast := Vector3.ZERO           ## velocity before the last collision
var screamed := false
var plan := {}                     ## what a running toy is up to right now: WindUp keeps its own notes here

var events: Events
var _data: GameData
var _belt_zones := 0


func setup(data: GameData, ev: Events, part_id: String) -> void:
	_data = data
	events = ev
	id = part_id
	kinds = {part_id: 1}
	toy = data.toy_of_base(part_id)
	body_entered.connect(_on_hit)
	sleeping_state_changed.connect(_on_sleeping_changed)


func set_on_belt(inside: bool) -> void:
	if inside:
		_belt_zones += 1
		can_sleep = false
		sleeping = false
		set_physics_process(true)
	else:
		_belt_zones = maxi(0, _belt_zones - 1)
		can_sleep = (_belt_zones <= 0)


func _on_sleeping_changed() -> void:
	if sleeping:
		fast = Vector3.ZERO
		set_physics_process(false)
	else:
		set_physics_process(true)


## The toy this belongs to: a spinning wheel answers with its train.
func root() -> Part:
	return hinged_to if is_instance_valid(hinged_to) else self


func is_loose_part() -> bool:
	return hinged_to == null and toy == "" and kinds.size() == 1 and kinds[id] == 1 and sealed_facts.is_empty()


func is_present() -> bool:
	return not sealed_facts.is_empty()


func is_running() -> bool:
	return wind_left > 0.0 or fuse >= 0.0


## What Inspection wants to know. Paper facts are zero until the present is stamped.
func facts() -> Dictionary:
	if is_present():
		var f := sealed_facts.duplicate()
		f.running = int(is_running())
		f.upside_down = int(global_basis.y.y < -0.5)
		return f
	var missing := {}
	if toy != "":
		var need := _data.recipe(toy)
		for p: String in need:
			var gap: int = need[p] - int(kinds.get(p, 0))
			if gap > 0:
				missing[p] = gap
	return {
		"part": id, "toy": toy, "missing": missing, "glued": glued, "worst_tilt": worst_tilt,
		"wheels": int(kinds.get("wheel", 0)), "ducks": int(kinds.get("duck", 0)), "chimneys": int(kinds.get("chimney", 0)),
		"fish": int(kinds.get("fish", 0)), "pipes": int(kinds.get("pipe", 0)), "bananas": int(kinds.get("banana", 0)),
		"sloppiness": worst_tilt + glued * 10.0, "running": int(is_running()),
		"upside_down": int(global_basis.y.y < -0.5), "tapes": 0, "wrapped": 0.0,
	}


## Box around everything attached, in this body's own space.
func bounds() -> AABB:
	var box := AABB()
	var first := true
	var inv := global_transform.affine_inverse()
	for body: Part in [self] + wheels:
		for c in body.get_children():
			if c is CollisionShape3D and not c.disabled:
				var cs := c as CollisionShape3D
				var b: AABB = inv * cs.global_transform * _shape_aabb(cs.shape)
				box = b if first else box.merge(b)
				first = false
	return box


static func _shape_aabb(shape: Shape3D) -> AABB:
	if shape is BoxShape3D:
		var sz := (shape as BoxShape3D).size
		return AABB(-sz * 0.5, sz)
	if shape is SphereShape3D:
		var r := (shape as SphereShape3D).radius
		return AABB(Vector3(-r, -r, -r), Vector3(r * 2.0, r * 2.0, r * 2.0))
	if shape is CylinderShape3D:
		var cs := shape as CylinderShape3D
		var r := cs.radius
		var h := cs.height
		return AABB(Vector3(-r, -h * 0.5, -r), Vector3(r * 2.0, h, r * 2.0))
	if shape is CapsuleShape3D:
		var cp := shape as CapsuleShape3D
		var r := cp.radius
		var h := cp.height
		return AABB(Vector3(-r, -h * 0.5, -r), Vector3(r * 2.0, h, r * 2.0))
	var key := shape.get_instance_id()
	if _shape_aabbs.has(key):
		return _shape_aabbs[key] as AABB
	var aabb := shape.get_debug_mesh().get_aabb()
	_shape_aabbs[key] = aabb
	return aabb


## Take one attached part back out of a toy. It becomes a loose part and its socket outline comes back.
## Returns the new part, or null when the toy has none of those or is a present.
func eject(part_id: String, f: PartFactory) -> Part:
	if is_present() or int(kinds.get(part_id, 0)) < 1 or part_id == id:
		return null
	var look: Node3D = null
	for v in visuals:
		if is_instance_valid(v) and v != visuals[0] and v.get_meta(&"part", "") == part_id:
			look = v
			break
	if look == null:
		return null
	for c in get_children():
		if c is CollisionShape3D and c.get_meta(&"part", "") == part_id:
			c.queue_free()
			break
	var out := f.make(part_id, look.global_position)
	out.global_basis = look.global_basis
	out.linear_velocity = linear_velocity
	var socket: Dictionary = look.get_meta(&"socket", {})
	if not socket.is_empty():
		f.reopen(self, socket)
	var left := int(kinds[part_id]) - 1
	if left <= 0:
		kinds.erase(part_id)
	else:
		kinds[part_id] = left
	mass -= float(_data.parts[part_id].mass)
	visuals.erase(look)
	if head == look:
		head = null
		head_glued = false
	look.queue_free()
	return out


## Become a copy of another present: its looks, shape and facts move over. For a present that comes back out of the chute.
func adopt(from: Part) -> void:
	for c in get_children():
		if c is Marker3D:
			c.remove_from_group(&"free_sockets")
		c.queue_free()
	for c in from.get_children():
		if c is CollisionShape3D or from.visuals.has(c):
			c.reparent(self, false)
	visuals = from.visuals.duplicate()
	toy = from.toy
	kinds = from.kinds.duplicate()
	glued = from.glued
	worst_tilt = from.worst_tilt
	mass = from.mass
	sealed_facts = from.sealed_facts.duplicate()
	head = from.head
	from.visuals = []


## Remove this body with its wheels and axles.
func discard() -> void:
	for w in wheels:
		w.joint.queue_free()
		w.remove_from_group(&"parts")
		w.queue_free()
	remove_from_group(&"parts")
	queue_free()


func _physics_process(_delta: float) -> void:
	fast = linear_velocity
	if not screamed and is_running() and not covered and linear_velocity.y < -2.6:
		screamed = true
		events.tell(&"falling", global_position)


func _on_hit(other: Node) -> void:
	events.tell(&"landed", global_position, {"speed": (fast - linear_velocity).length(), "mass": mass, "part": self, "other": other})
	if screamed and global_position.y < 0.6:
		screamed = false
		events.tell(&"dropped_toy", global_position)
