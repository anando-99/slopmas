class_name TitleAntics
extends RefCounted
## Things that go on in the workshop behind the title screen when nobody presses anything. Main hands this to the menu.

const TOYS := ["train", "goose", "bear"]


## Bound with the Main last: Callable.bind appends.
static func play(id: String, text: String, main: Main) -> void:
	if main.playing:
		return
	match id:
		"say":
			main.sound.speak(text)
		"peek":
			_peek(main)
		"toy":
			_toy(main)


## Management's door opens a crack and somebody looks out.
static func _peek(main: Main) -> void:
	for f: Node in main.features:
		if f is Villains and (f as Villains).ui != null:
			var door: VillainDoor = (f as Villains).door
			if door.is_open():
				return
			door.open(0.55, 0.9)
			door.peek(true)
			main.sound.play("vil_scribble", door.OUT)
			var wm: WeakRef = weakref(main)
			var wd: WeakRef = weakref(door)
			main.get_tree().create_timer(3.5).timeout.connect(func() -> void:
				var mr := wm.get_ref() as Main
				var dr := wd.get_ref() as VillainDoor
				if mr != null and dr != null and not mr.playing:
					dr.shut(0.6))


## A toy is built, wound up, and set loose. It goes for the nearest elf, which is you.
static func _toy(main: Main) -> void:
	var id: String = TOYS[main.rng.randi_range(0, TOYS.size() - 1)]
	var base := main.factory.make(main.data.toys[id].base, Vector3(-4.0, 1.0, 1.2))
	await main.get_tree().physics_frame
	if not is_instance_valid(main) or not is_instance_valid(base) or base.is_queued_for_deletion() or main.playing:
		return
	for s: Node in base.get_children().filter(func(c: Node) -> bool: return c is Marker3D):
		var p := main.factory.make(s.get_meta(&"part"), (s as Node3D).global_position)
		p.global_basis = (s as Node3D).global_basis
		main.assembly.touch(p)
		main.assembly._try_socket(s)
	main.wind_up.wind(base)
	var wm: WeakRef = weakref(main)
	var wb: WeakRef = weakref(base)
	main.get_tree().create_timer(14.0).timeout.connect(func() -> void:
		var mr := wm.get_ref() as Main
		var br := wb.get_ref() as Part
		if mr != null and br != null and not br.is_queued_for_deletion() and not mr.playing:
			br.discard())
