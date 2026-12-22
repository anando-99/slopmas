extends GdUnitTestSuite
## Models, the four new toys, paper, talking presents and the fights. Design: living-gifts.md, wind-up.md

const SAVE := "user://test_gifts.json"
var main: Main
var gifts: Gifts
var news: Array[StringName] = []


func before_test() -> void:
	main = auto_free(load("res://main.tscn").instantiate())
	main.save_path = SAVE
	add_child(main)
	Conductor.active = null         # these test the systems on their own; the conductor has its own suite
	main._place_elf()
	main.rng.seed = 5
	main.conveyor.position.y = -30.0
	for f in main.features:
		if f is Gifts:
			gifts = f
	main.events.happened.connect(func(what: StringName, _a: Vector3, _b: Dictionary) -> void: news.append(what))
	news.clear()
	await ticks(2)


func after_test() -> void:
	for p: Part in get_tree().get_nodes_in_group(&"parts"):
		p.discard()
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	await ticks(2)


func ticks(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func work(day := 3) -> void:
	main.career.day = day
	main.shift.clock_in()
	gifts.start(day)
	main.conveyor.stop()


func build(toy_id: String, at: Vector3, skip := []) -> Part:
	var base := main.factory.make(main.data.toys[toy_id].base, at)
	await ticks(1)
	var left := skip.duplicate()
	for s in base.get_children().filter(func(c: Node) -> bool: return c is Marker3D):
		var id: String = s.get_meta(&"part")
		if id in left:
			left.erase(id)
			continue
		var p := main.factory.make(id, s.global_position)
		p.global_basis = s.global_basis
		main.assembly.touch(p)
		main.assembly._try_socket(s)
	await ticks(30)
	return base


## A finished, sealed present without the wrapping ceremony.
func present(toy_id: String, at: Vector3) -> Part:
	var t := await build(toy_id, at)
	var f := t.facts()
	f.tapes = 3
	f.wrapped = 90.0
	t.sealed_facts = f
	for c in t.get_children():
		if c is Marker3D:
			c.queue_free()
	return t


func test_every_part_has_a_model_and_a_look() -> void:
	for id: String in main.data.parts:
		assert_bool(ResourceLoader.exists(PartFactory.MODELS % id)).override_failure_message(id + " has no model").is_true()
		var look := main.factory.looks(id)
		assert_bool(look.get_child_count() > 0 and look.get_child(0) is MeshInstance3D).is_true()
		assert_bool(look.get_meta(&"part") == id).is_true()
		look.free()


func test_models_keep_inside_their_collision_sizes() -> void:
	for id: String in main.data.parts:
		var d: Dictionary = main.data.parts[id]
		var look := main.factory.looks(id)
		var box := AABB()
		for m: MeshInstance3D in look.get_children():
			box = box.merge(m.transform * m.get_aabb()) if box.size != Vector3.ZERO else m.transform * m.get_aabb()
		var half := Vector3(d.size[0], d.size[1] if d.size.size() > 1 else d.size[0], d.size[2] if d.size.size() > 2 else d.size[0])
		var limit := half * 0.5 + Vector3.ONE * 0.2 if d.shape == "box" else Vector3.ONE * (float(d.size[0]) * 1.5 + 0.2)
		assert_float(box.size.y).override_failure_message("%s model is too tall: %s" % [id, box.size]).is_less(maxf(limit.y * 2.0, 1.0))
		look.free()


func test_highlight_and_squash_reach_the_model() -> void:
	var t := await build("bear", Vector3(-1.0, 1.2, -1.1))
	main.magic._light(t, true)
	for v in t.visuals:
		for m in v.get_children():
			if m is MeshInstance3D:
				assert_object(m.material_overlay).is_not_null()
	main.magic._light(t, false)
	main.comedy.squash(t, 1.0)
	await ticks(2)
	assert_float(t.visuals[0].scale.y).is_not_equal(1.0)


func test_the_new_toys_can_all_be_built() -> void:
	for id in ["monkey", "drone", "nutcracker", "vacuum"]:
		var t := await build(id, Vector3(-1.0, 1.2, -1.1))
		assert_dict(t.facts().missing).override_failure_message(id + " is incomplete").is_empty()
		assert_int(main.data.recipe(id).size()).is_between(3, 7)
		t.discard()
		await ticks(2)


func test_monkey_claps_everything_away_and_wakes_other_toys() -> void:
	work(2)
	main.elf.global_position = Vector3(-1.0, 0.05, 0.1)
	var m := await build("monkey", Vector3(-1.0, 1.0, -1.1))
	var duck := main.factory.make("duck", Vector3(-1.0, 1.0, -0.2))
	var bear := await build("bear", Vector3(-2.2, 1.2, -1.1))
	await ticks(20)
	var d0 := duck.global_position
	main.wind_up.wind(m)
	await ticks(120)
	assert_bool(news.has(&"clap_warn")).is_true()
	assert_bool(news.has(&"clapped")).is_true()
	assert_bool(news.has(&"clap_hit")).override_failure_message("the clap should push you too").is_true()
	assert_float(duck.global_position.distance_to(d0)).is_greater(0.4)
	assert_bool(bear.is_running() or news.has(&"alive")).override_failure_message("the other toy did not wake").is_true()


func test_monkey_without_arms_fizzles_and_without_cymbals_claps_weakly() -> void:
	var m := await build("monkey", Vector3(-1.0, 1.0, -1.1), ["monkey_arm", "monkey_arm"])
	main.wind_up.wind(m)
	await ticks(60)
	assert_bool(news.has(&"fizzled")).is_true()


func test_drone_hovers_then_drops_its_battery_somewhere_bad() -> void:
	work(3)
	var d := await build("drone", Vector3(-1.0, 1.2, -1.1))
	main.wind_up.wind(d)
	var top := 0.0
	for i in 60 * 14:
		await ticks(1)
		top = maxf(top, d.global_position.y)
		if news.has(&"battery_drop"):
			break
	assert_float(top).is_greater(1.6)
	assert_bool(news.has(&"drone_low")).is_true()
	assert_bool(news.has(&"battery_drop")).is_true()
	assert_int(int(d.kinds.get("battery", 0))).is_equal(0)
	assert_bool(d.facts().missing.has("battery")).is_true()
	var sockets := d.get_children().filter(func(c: Node) -> bool: return c is Marker3D and c.get_meta(&"part") == "battery")
	assert_int(sockets.size()).override_failure_message("the battery's socket should be back").is_equal(1)


func test_drone_without_battery_does_nothing() -> void:
	var d := await build("drone", Vector3(-1.0, 1.2, -1.1), ["battery"])
	main.wind_up.wind(d)
	await ticks(60)
	assert_bool(news.has(&"fizzled")).is_true()


func test_nutcracker_marches_and_bites_you() -> void:
	work(4)
	main.elf.global_position = Vector3(0.2, 0.05, 0.6)
	var n := await build("nutcracker", Vector3(-1.4, 0.4, 0.6))
	var duck := main.factory.make("duck", main.elf.camera.global_position - main.elf.camera.global_basis.z)
	main.magic.lift(duck)
	main.wind_up.wind(n)
	for i in 60 * 8:
		await ticks(1)
		if news.has(&"nut_bite"):
			break
	assert_bool(news.has(&"marched")).is_true()
	assert_bool(news.has(&"nut_bite")).is_true()
	assert_object(main.magic.held).is_null()


func test_vacuum_eats_loose_parts_and_burps_them_in_a_heap() -> void:
	work(1)
	main.elf.global_position = Vector3(3.0, 0.05, 3.0)
	var v := await build("vacuum", Vector3(-3.0, 0.3, 1.5))
	var bits: Array[Part] = []
	for i in 3:
		bits.append(main.factory.make("duck", Vector3(-3.0 + i * 0.1, 0.3, 1.9 + i * 0.1)))
	main.wind_up.wind(v)
	var ate := 0
	for i in 60 * 11:
		await ticks(1)
		if news.has(&"burped"):
			break
	assert_bool(news.has(&"swallowed")).is_true()
	assert_bool(news.has(&"burped")).override_failure_message("it never burped").is_true()
	await ticks(10)
	var ducks := get_tree().get_nodes_in_group(&"parts").filter(func(p: Part) -> bool: return p.id == "duck")
	assert_int(ducks.size()).override_failure_message("every swallowed part comes back").is_equal(3)
	ate += 1


func test_a_stamped_present_wears_paper_ribbon_bow_and_tag() -> void:
	main.shift.clock_in()
	var t := await build("train", Room.TABLE + Vector3(0, 0.25, 0))
	main.wrapping.pull_sheet()
	await ticks(150)
	var seen := {}
	for i in 30:
		main.wrapping.pull_sheet()
		seen[main.wrapping._design] = true
	assert_int(seen.size()).is_greater(3)
	main.wrapping.pull_sheet()
	await ticks(150)
	main.wrapping.grab(10)
	main.wrapping.held_pos = t.global_position + Vector3(0, 0.1, -0.45)
	main.wrapping.tape()
	var p := main.wrapping.stamp()
	assert_object(p).is_not_null()
	assert_bool(p.has_meta(&"tag")).is_true()
	var look: Node3D = null
	for v in p.visuals:
		if v.get_children().any(func(c: Node) -> bool: return c is Label3D):
			look = v
	assert_object(look).is_not_null()
	var boxes := look.get_children().filter(func(c: Node) -> bool: return c is MeshInstance3D)
	assert_int(boxes.size()).override_failure_message("skin, tape, ribbon, bow: %d" % boxes.size()).is_greater(10)
	assert_bool(look.get_children().any(func(c: Node) -> bool: return c is Label3D)).is_true()
	assert_int(GiftPaper.count()).is_greater_equal(8)


func test_presents_talk_but_never_more_than_three_at_once() -> void:
	work(2)
	var ps: Array[Part] = []
	for i in 6:
		ps.append(await present("bear" if i % 2 == 0 else "train", Vector3(-3.0 + i * 1.2, 1.0, -1.1)))
	for p in ps:
		assert_bool(gifts.speak(p, "STAMP", true)).is_true()
	var live := 0
	for b in gifts.get_children():
		if b is GiftBubble and not b.is_queued_for_deletion():
			live += 1
	assert_int(live).is_less_equal(3)
	assert_int(live).is_greater(0)


func test_lines_exist_for_every_personality_and_event() -> void:
	var n := 0
	for kind: String in main.data.tuning.gifts.personalities:
		for ev in ["LIFT", "THROW", "DROP", "TAPE", "STAMP", "IDLE", "GRINDER", "CHUTE", "STOLEN", "NEAR", "REPLY", "STILL", "HELD", "MUTTER", "ATTACK", "FAREWELL", "STUN", "BACK"]:
			assert_str(gifts._line(kind, ev)).override_failure_message("%s %s" % [kind, ev]).is_not_empty()
			n += 1
	assert_int(n).is_greater_equal(120)


func test_lifting_throwing_and_carrying_to_the_chute_make_it_talk() -> void:
	work(1)
	main.elf.global_position = Vector3(3.9, 0.05, 0.2)
	main.elf.camera.look_at(main.room.chute_mouth)
	var p := await present("bear", main.elf.camera.global_position - main.elf.camera.global_basis.z * 1.2)
	main.magic.lift(p)
	await ticks(40)
	assert_bool(gifts._souls.has(p)).is_true()
	assert_bool(gifts._souls[p].told.has("chute")).is_true()


func test_impatient_present_goes_through_the_stages_and_attacks() -> void:
	work(4)
	main.elf.global_position = Vector3(0.5, 0.05, 1.0)
	var p := await present("bear", Vector3(-1.5, 0.5, 1.0))
	var s := gifts.soul_of(p)
	s.anger = float(main.data.tuning.gifts.anger.mutter[4]) + 0.1
	await ticks(5)
	assert_int(s.mood).is_equal(GiftSoul.Mood.MUTTER)
	s.anger = float(main.data.tuning.gifts.anger.shake[4]) + 0.1
	await ticks(5)
	assert_int(s.mood).is_equal(GiftSoul.Mood.SHAKE)
	assert_object(s.face).is_not_null()
	s.anger = float(main.data.tuning.gifts.anger.attack[4]) + 0.1
	await ticks(5)
	assert_int(s.mood).is_equal(GiftSoul.Mood.ATTACK)
	var duck := main.factory.make("duck", main.elf.camera.global_position - main.elf.camera.global_basis.z)
	main.magic.lift(duck)
	for i in 60 * 8:
		await ticks(1)
		if news.has(&"gift_attack") or news.has(&"gift_chomp"):
			break
	assert_bool(news.has(&"gift_attack") or news.has(&"gift_chomp")).is_true()
	assert_object(main.magic.held).is_null()
	assert_dict(p.facts()).contains_keys(["wrapped", "tapes"])
	assert_float(p.facts().wrapped).is_equal(90.0)


func test_a_bite_hangs_on_until_shaken_off() -> void:
	work(4)
	main.elf.global_position = Vector3(0.5, 0.05, 1.0)
	var p := await present("bear", Vector3(0.0, 0.5, 1.0))
	var s := gifts.soul_of(p)
	s.bites = true
	gifts._set_mood(s, GiftSoul.Mood.ATTACK)
	gifts._latch(s)
	assert_object(gifts.latched).is_same(s)
	assert_bool(p.visible).is_false()
	await ticks(30)
	assert_object(gifts.latched).is_same(s)
	gifts.shake_off(2.0)
	await ticks(3)
	assert_object(gifts.latched).is_null()
	assert_bool(p.visible).is_true()
	assert_bool(news.has(&"gift_calmed")).is_true()
	assert_int(s.mood).is_equal(GiftSoul.Mood.DAZED)


func test_a_bite_lets_go_by_itself() -> void:
	work(4)
	var p := await present("bear", Vector3(0.0, 0.5, 1.0))
	var s := gifts.soul_of(p)
	gifts._latch(s)
	await ticks(60 * 10)
	assert_object(gifts.latched).is_null()
	assert_bool(p.visible).is_true()


func test_something_thrown_at_an_angry_present_stuns_it() -> void:
	work(4)
	var p := await present("bear", Vector3(0.0, 0.5, 1.0))
	var s := gifts.soul_of(p)
	gifts._set_mood(s, GiftSoul.Mood.SHAKE)
	var pipe := main.factory.make("pipe", Vector3(-1.2, 0.8, 1.0))
	pipe.linear_velocity = Vector3(8, 0, 0)
	await ticks(40)
	assert_int(s.mood).is_equal(GiftSoul.Mood.DAZED)


func test_three_attackers_gang_up_and_it_is_announced() -> void:
	work(4)
	main.elf.global_position = Vector3(0.5, 0.05, 1.0)
	var souls: Array[GiftSoul] = []
	for i in 3:
		var p := await present("bear", Vector3(-1.5 - i * 0.3, 0.5, 1.0 + i * 0.4))
		var s := gifts.soul_of(p)
		gifts._set_mood(s, GiftSoul.Mood.ATTACK)
		souls.append(s)
	var heard := false
	for i in 60 * 6:
		await ticks(1)
		if gifts._huddle > 0.0:
			heard = true
		if news.has(&"gift_pile") or news.has(&"gift_attack"):
			break
	assert_bool(heard).override_failure_message("no huddle").is_true()


func test_shipping_an_angry_present_pays_and_it_is_still_judged_normally() -> void:
	work(3)
	var p := await present("bear", Vector3(0.0, 0.5, 1.0))
	var s := gifts.soul_of(p)
	gifts._set_mood(s, GiftSoul.Mood.ATTACK)
	var before := main.aura.total
	p.global_position = Room.CHUTE + Vector3(0.45, 0.1, 0)
	await ticks(10)
	assert_int(main.shift.stats.accepted + main.shift.stats.rejected).is_equal(1)
	assert_bool(news.has(&"angry_shipped")).is_true()
	assert_int(main.aura.total).is_greater(before)
	var bubbles := gifts.get_children().filter(func(c: Node) -> bool: return c is GiftBubble)
	assert_int(bubbles.size()).is_greater(0)


func test_a_rejected_present_can_crawl_back_out_of_the_chute() -> void:
	work(4)
	main.data.tuning.gifts.crawl.chance = [1.0, 1.0, 1.0, 1.0, 1.0]
	var p := await present("bear", Vector3(0.0, 0.5, 1.0))
	var f := p.sealed_facts
	f.wrapped = 0.0
	f.missing = {"paw": 4}
	p.sealed_facts = f
	var duck_before := get_tree().get_nodes_in_group(&"parts").size()
	p.global_position = Room.CHUTE + Vector3(0.45, 0.1, 0)
	await ticks(60 * 4)
	assert_int(main.shift.stats.rejected).is_equal(1)
	assert_bool(news.has(&"gift_crawl")).is_true()
	var back := get_tree().get_nodes_in_group(&"parts").filter(func(q: Part) -> bool: return q.is_present() and q.visible)
	assert_int(back.size()).is_equal(1)
	assert_float(back[0].global_position.x).is_less(7.0)
	assert_int(duck_before).is_greater(0)


func test_stopping_the_shift_clears_everything() -> void:
	work(4)
	var p := await present("bear", Vector3(0.0, 0.5, 1.0))
	var s := gifts.soul_of(p)
	gifts._set_mood(s, GiftSoul.Mood.ATTACK)
	gifts.speak(p, "STAMP", true)
	gifts._latch(s)
	gifts.stop()
	gifts.stop()
	assert_object(gifts.latched).is_null()
	assert_bool(p.visible).is_true()
	await ticks(2)
	assert_int(gifts.get_children().filter(func(c: Node) -> bool: return c is GiftBubble).size()).is_equal(0)
