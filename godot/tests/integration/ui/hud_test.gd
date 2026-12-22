extends GdUnitTestSuite
## The glass is one desk: lanes never overlap, the centre holds one message, and a new player can read what to do.
## Design: ui-style.md

const SAVE := "user://test_hud.json"
const SIZES := [Vector2(1920, 1080), Vector2(1280, 720), Vector2(1920, 1440), Vector2(2560, 1080)]
var main: Main


func before_test() -> void:
	get_window().size = Vector2i(1600, 900)
	main = auto_free(load("res://main.tscn").instantiate())
	main.save_path = SAVE
	add_child(main)
	main.rng.seed = 5
	main.conveyor.position.y = -30.0
	await frames(3)


func after_test() -> void:
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func clash(rects: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var keys := rects.keys()
	for i in keys.size():
		for j in range(i + 1, keys.size()):
			if (rects[keys[i]] as Rect2).intersects(rects[keys[j]]):
				out.append("%s x %s" % [keys[i], keys[j]])
	return out


func test_nothing_overlaps_with_a_villain_a_popup_an_achievement_gretchen_gifts_and_a_verdict() -> void:
	main.begin(true)
	main.room.punch_clock.used.emit()
	await frames(3)
	var vil: Villains = main.features.filter(func(f: Node) -> bool: return f is Villains)[0]
	vil.summon("humbug", false)
	main.hud.popup.open(main.chaos.by_id("cookies"))
	main.events.tell(&"punched")
	main.hud.subtitle("Your focus has been sold. Please enjoy this message.")
	main.hud.stamp(Inspection.REJECTED, "STRAIGHT TO COAL", "A child asked for a toy. You sent a plank.")
	main.hud.say("BONK", 2.0)
	main.aura.add("book")
	main.aura.add("compliant")
	main.shift.memo = main.data.memos[0]
	var cam := main.elf.camera
	var gifts: Array[GiftBubble] = []
	for i in 2:
		var b := GiftBubble.make("Put me down, I have a family.", Color.WHITE, Color("1a1022"), main.data.tuning.gifts.talk)
		main.add_child(b)
		b.global_position = cam.global_position - cam.global_basis.z * (0.7 + i * 0.4) + cam.global_basis.x * (0.1 * i)
		b.life = 60.0
		gifts.append(b)
	await frames(2)
	main.hud.chat.clear()          # the chat grows on its own; hold it still so the boxes can be compared
	main.hud.chat._idle = 9999.0
	main.hud.chat._pin_next = 9999.0
	await get_tree().create_timer(1.5).timeout
	var lanes := main.hud.lanes
	for size: Vector2 in SIZES:
		lanes.layout(size)
		var r := lanes.rects()
		assert_array(clash(r)).override_failure_message("%s: %s" % [size, clash(r)]).is_empty()
		assert_bool(r.has("tl:Goal")).override_failure_message("goal note hidden at %s" % size).is_true()
		assert_bool(r.has("tr:Quota")).override_failure_message("quota hidden at %s" % size).is_true()
	lanes.layout(Vector2(1920, 1080))
	var all := lanes.rects()
	var i := 0
	for g in gifts:
		assert_bool(g.screen_rect().size.y > 0.0).is_true()
		all["gift%d" % i] = g.screen_rect()
		i += 1
	for b in vil.ui.bubble_rects():
		all["villain bubble %d" % i] = b
		i += 1
	lanes.layout(Vector2(1920, 1080))
	assert_array(clash(all)).override_failure_message(str(clash(all)) + " " + str(all)).is_empty()
	for k: String in all:
		assert_bool(Rect2(0, 0, 1920, 1080).encloses(all[k])).override_failure_message(k + " leaves the screen").is_true()


func test_the_goal_note_always_has_something_to_say() -> void:
	main.begin(true)
	main.hud.goal("")
	main.room.punch_clock.used.emit()
	await frames(30)
	var read := GoalNote.read(main)
	var say := GoalNote.say(read)
	assert_str(say[1]).is_not_empty()
	var cases := [{"present": "train"}, {"taping": "bear"}, {"paper": "jack"}, {"wrap": "train"}, {"toy": "bear", "part": "wheel"}, {"held": "wheel"}, {"left": 0}, {"secs": 10.0}, {"mine": true}]
	for c: Dictionary in cases:
		var s := read.duplicate()
		s.merge(c, true)
		assert_str(GoalNote.say(s)[1]).override_failure_message(str(c)).is_not_empty()
		assert_bool("UI_GOAL" in GoalNote.say(s)[1]).override_failure_message(str(c)).is_false()
	var wrap := read.duplicate()
	wrap.present = ""
	wrap.wrap = "train"
	assert_str(GoalNote.say(wrap)[1]).contains("train")


func test_the_centre_shows_one_message_at_a_time_and_the_important_one_goes_first() -> void:
	main.begin(true)
	main.room.punch_clock.used.emit()
	await frames(2)
	main.hud.say("first", 3.0)
	await frames(3)
	assert_bool(main.hud.lanes.is_live(main.hud._msg)).is_true()
	main.hud.stamp(Inspection.BOOK, "BY THE BOOK", "Flawless.")
	await frames(3)
	assert_bool(main.hud.lanes.is_live(main.hud._verdict)).is_true()
	assert_bool(main.hud.lanes.is_live(main.hud._msg)).is_false()
	var centre := 0
	for k: String in main.hud.lanes.rects():
		centre += int(k.begins_with("centre:"))
	assert_int(centre).is_equal(1)


func test_the_aim_point_stays_clear_and_things_tuck_away_on_the_moon() -> void:
	main.begin(true)
	main.room.punch_clock.used.emit()
	await frames(3)
	main.hud.stamp(Inspection.REJECTED, "BRUH", "Because.")
	await frames(5)
	var aim := Rect2(main.hud.lanes.screen / 2.0 - Vector2(60, 60), Vector2(120, 120))
	for k: String in main.hud.lanes.rects():
		assert_bool((main.hud.lanes.rects()[k] as Rect2).intersects(aim)).override_failure_message("%s covers the aim point: %s %s" % [k, main.hud.lanes.rects()[k], main.hud.lanes.screen]).is_false()
	main.away = true
	await frames(3)
	main.hud.prompt(["MOON_HOP"] as Array[String])
	main.hud.lanes.moon = true
	main.hud.lanes.layout()
	var r := main.hud.lanes.rects()
	assert_bool(r.has("tr:Quota")).is_false()
	assert_bool(r.has("tl:Goal")).is_false()
	assert_bool(r.keys().any(func(k: String) -> bool: return k.begins_with("desk:Keys"))).is_true()
	main.away = false


func test_key_prompts_become_caps_and_the_pad_renames_them() -> void:
	main.begin(true)
	main.hud.prompt(["PROMPT_HELD"] as Array[String])
	var n := main.hud._keys.get_child_count()
	assert_int(n).is_equal(4)
	var pad := InputEventJoypadButton.new()
	main.hud._input(pad)
	assert_bool(main.hud.pad).is_true()
	main.hud.prompt(["PROMPT_HELD"] as Array[String])
	assert_str(main.hud._keys.get_child(0).find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text).reduce(func(a: String, b: String) -> String: return a + b)).contains("A")
	main.hud._input(InputEventKey.new())
	assert_bool(main.hud.pad).is_false()


func test_a_full_lane_shrinks_then_tucks_the_least_important() -> void:
	var lanes := Lanes.new()
	add_child(lanes)
	var root := Control.new()
	add_child(root)
	var made: Array[Control] = []
	for p in [9, 5, 1]:
		var c := ColorRect.new()
		c.custom_minimum_size = Vector2(200, 200)
		c.name = "r%d" % p
		root.add_child(c)
		lanes.add(c, &"tl", root, p)
		made.append(c)
	lanes.layout(Vector2(1920, 1080))
	assert_int(lanes.rects().size()).is_equal(3)
	lanes.layout(Vector2(1280, 720))
	var r := lanes.rects()
	assert_bool(r.has("tl:r9")).is_true()
	assert_bool(r.has("tl:r1")).is_false()
	assert_array(clash(r)).is_empty()
	lanes.queue_free()
	root.queue_free()


func test_floating_things_keep_off_the_hud_and_each_other() -> void:
	main.begin(true)
	main.room.punch_clock.used.emit()
	await frames(5)
	var lanes := main.hud.lanes
	lanes.layout(Vector2(1920, 1080))
	var a := lanes.place("a", Rect2(30, 30, 300, 120))
	var b := lanes.place("b", Rect2(40, 40, 300, 120))
	assert_bool(a.intersects(b)).is_false()
	for k: String in lanes.rects():
		assert_bool(a.intersects(lanes.rects()[k])).override_failure_message("a on " + k).is_false()
		assert_bool(b.intersects(lanes.rects()[k])).override_failure_message("b on " + k).is_false()
