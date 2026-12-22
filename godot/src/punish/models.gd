class_name Models
extends RefCounted
## Loads the Blender models of Punish and gives them the game's toon look: flat colours from the file, ink lines from the camera.


## A model scene, toon-shaded. An empty node (and a warning) when the file is missing, so nothing crashes over a prop.
static func load_scene(path: String) -> Node3D:
	var scene := load(path) as PackedScene
	if scene == null:
		push_warning("Missing model: " + path)
		return Node3D.new()
	var n := scene.instantiate() as Node3D
	toonify(n)
	return n


## Every surface gets Toon.mat in the colour it has. Materials called glass_* stay see-through.
static func toonify(root: Node) -> void:
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var m := node as MeshInstance3D
		for i in m.mesh.get_surface_count():
			var src := m.mesh.surface_get_material(i) as BaseMaterial3D
			if src == null:
				continue
			if src.resource_name.begins_with("glass"):
				var g := StandardMaterial3D.new()
				g.albedo_color = Color(0.85, 0.95, 1.0, 0.28)
				g.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				g.roughness = 0.05
				m.set_surface_override_material(i, g)
				m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			else:
				m.set_surface_override_material(i, Toon.mat(src.albedo_color, 1.4 if src.emission_enabled else 0.0))


## A named piece of a model, or null.
static func piece(root: Node, piece_name: String) -> Node3D:
	return root.find_child(piece_name, true, false) as Node3D
