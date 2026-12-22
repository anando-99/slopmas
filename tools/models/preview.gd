extends SceneTree
## Contact sheets of part models in the game's own look. godot --path godot --resolution 1600x900 -s tools/models/preview.gd -- <out dir> <view: front|back|top> <ids...>
var out := ""


func _initialize() -> void:
	run()


func run() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0]
	var view := args[1]
	var ids: Array = args.slice(2)
	await process_frame
	var data := GameData.load_all()
	var home := Node3D.new()
	root.add_child(home)
	var factory := PartFactory.new(data, Events.new(), home)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("5b6580")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("dfe4f5")
	env.ambient_light_energy = 0.55
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 35, 0)
	sun.light_energy = 0.9
	sun.shadow_enabled = true
	root.add_child(sun)
	var floor_m := MeshInstance3D.new()
	var pl := PlaneMesh.new()
	pl.size = Vector2(30, 30)
	floor_m.mesh = pl
	floor_m.position.y = -0.4
	floor_m.material_override = Toon.mat(Color("8a8f9c"))
	root.add_child(floor_m)
	var cam := Camera3D.new()
	cam.fov = 32
	root.add_child(cam)
	Toon.ink(cam)
	cam.make_current()
	var cols := 4
	var per := cols * 2
	var batch := 0
	while batch * per < ids.size():
		var nodes: Array[Node3D] = []
		var chunk := ids.slice(batch * per, (batch + 1) * per)
		for i in chunk.size():
			var look := factory.looks(chunk[i])
			look.position = Vector3((i % cols - (cols - 1) / 2.0) * 1.3, 0, (i / cols - 0.5) * 1.5)
			if view == "back":
				look.rotation.y = PI
			root.add_child(look)
			nodes.append(look)
			var lab := Label3D.new()
			lab.text = chunk[i]
			lab.font_size = 26
			lab.pixel_size = 0.004
			lab.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			lab.no_depth_test = true
			lab.position = look.position + Vector3(0, -0.38, 0.62)
			root.add_child(lab)
			nodes.append(lab)
		if view == "top":
			cam.position = Vector3(0, 5.2, 0.4)
			cam.look_at(Vector3(0, 0, 0.0))
		else:
			cam.position = Vector3(0.0, 2.3, 4.9)
			cam.look_at(Vector3(0, 0.1, 0.0))
		await create_timer(0.4).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s_%d.png" % [out, view, batch])
		print("shot ", batch)
		for n in nodes:
			n.queue_free()
		await process_frame
		batch += 1
	quit()
