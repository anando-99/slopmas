extends GdUnitTestSuite
## The four visitors with real physics: entrances, counters, penalties, and clean-up. Design: design/gdd/villains.md

const SAVE := "user://test_villains.json"
var main: Main
var news: Array[StringName] = []


func before_test() -> void:
	main = auto_free(load("res://main.tscn").instantiate())
	main.save_path = SAVE
	add_child(main)
	Conductor.active = null         # these test the systems on their own; the conductor has its own suite
	main.rng.seed = 5
	main.conveyor.position.y = -30.0
	main.events.happened.connect(func(what: StringName, _a: Vector3, _b: Dictionary) -> void: news.append(what))
	news.clear()
	await ticks(2)


func after_test() -> void:
	vil().stop()
	for p: Part in get_tree().get_nodes_in_group(&"parts"):
		p.discard()
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	await ticks(2)


func vil() -> Villains:
	return main.features.filter(func(f: Node) -> bool: return f is Villains)[0]


func gone(v: Node) -> Callable:
	var w: WeakRef = weakref(v)
	return func() -> bool: return w.get_ref() == null


func ticks(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func until(cond: Callable, max_ticks := 900) -> bool:
	for i in max_ticks:
		if cond.call():
			return true
		await get_tree().physics_frame
	return cond.call()


func visit(id: String) -> Villain:
	var v := vil().summon(id, false)
	await ticks(2)
	return v


func throw_at(v: Villain, id := "pipe") -> void:
	var p := main.factory.make(id, v.global_position + Vector3(2.0, 1.3, 0))
	p.linear_velocity = Vector3(-7.0, 0.2, 0)
	await ticks(14)


func present(at: Vector3, toy := "train") -> Part:
	var base := main.factory.make(main.data.toys[toy].base, at)
	await ticks(1)
	for s in base.get_children().filter(func(c: Node) -> bool: return c is Marker3D):
		var p := main.factory.make(s.get_meta(&"part"), s.global_position)
		p.global_basis = s.global_basis
		main.assembly.touch(p)
		main.assembly._try_socket(s)
	await ticks(20)
	base.sealed_facts = base.facts()
	return base


func test_every_line_is_written() -> void:
	for pool in ["VIL_G_ANNOUNCE_%s", "VIL_G_BEATEN_%s"]:
		for id in ["KRAMPUS", "HUMBUG", "CAT", "MARI"]:
			assert_str(tr((pool % id) + "_3")).override_failure_message(pool % id).is_not_equal((pool % id) + "_3")
	for n in range(1, 21):
		for k in ["Q", "A", "B", "C"]:
			assert_str(tr("MARI_%d_%s" % [n, k])).is_not_equal("MARI_%d_%s" % [n, k])
	for pool in ["VIL_K_ARRIVE", "VIL_K_HIT1", "VIL_K_HIT2", "VIL_K_DEFEAT", "VIL_K_COAL", "VIL_H_EARS", "VIL_C_PUSH", "VIL_M_BAD", "VIL_CHAT_KRAMPUS"]:
		assert_str(main._line(pool)).is_not_empty()


func test_monday_has_only_the_teaser() -> void:
	vil().start(0)
	assert_bool(vil()._plan.is_empty()).is_true()
	vil().peek()
	await ticks(70)
	assert_bool(vil().door.is_open()).is_true()
	assert_int(vil().live.size()).is_equal(0)
	await ticks(2)
	assert_bool(news.has(&"krampus_peek")).is_true()


func test_visits_per_day() -> void:
	var counts: Array[int] = []
	for day in 5:
		vil().start(day)
		counts.append(vil()._plan.size())
	assert_array(counts).is_equal([0, 1, 1, 2, 4])
	var ids: Array = vil()._plan.map(func(e: Dictionary) -> String: return e.id)
	assert_str(ids[3]).is_equal("krampus")
	assert_int(ids.size()).is_equal(4)


func test_summon_announces_two_seconds_before() -> void:
	var v := vil().summon("krampus")
	await ticks(50)
	assert_bool(news.has(&"krampus_arrive")).is_false()
	await until(func() -> bool: return news.has(&"krampus_arrive"), 150)
	assert_bool(news.has(&"krampus_arrive")).is_true()
	assert_bool(v.visible).is_true()


func test_krampus_three_hits_beat_him() -> void:
	var k := await visit("krampus") as Krampus
	await until(func() -> bool: return k.state == Krampus.S.HUNT)
	for i in 3:
		await throw_at(k)
		await ticks(60)
	assert_int(k.hits).is_equal(3)
	assert_bool(news.has(&"krampus_hit")).is_true()
	assert_bool(news.has(&"krampus_beaten")).is_true()
	assert_bool(k.beaten_by_player).is_true()
	await until(gone(k), 900)
	assert_bool(news.has(&"krampus_left")).is_true()
	assert_bool(news.has(&"krampus_won")).is_false()


func test_krampus_loves_coal() -> void:
	var k := await visit("krampus") as Krampus
	assert_int(k._coal.size()).is_equal(2)
	await until(func() -> bool: return k.state == Krampus.S.HUNT)
	var coal := k._coal[0]
	coal.global_position = k.global_position + Vector3(0.9, 1.2, 0)
	coal.linear_velocity = Vector3(-2.0, 0, 0)
	await until(func() -> bool: return news.has(&"krampus_beaten"), 120)
	assert_bool(news.has(&"krampus_beaten")).is_true()
	assert_int(k.hits).is_equal(0)
	await until(gone(k), 900)
	assert_bool(news.has(&"krampus_left")).is_true()


func test_krampus_bags_you_and_it_costs() -> void:
	main.shift.stats.accepted = 3
	var k := await visit("krampus") as Krampus
	await until(func() -> bool: return k.state == Krampus.S.CARRY, 1200)
	assert_int(k.state).is_equal(Krampus.S.CARRY)
	assert_bool(main.elf.frozen).is_true()
	assert_bool(vil().ui.in_sack()).is_true()
	await until(func() -> bool: return news.has(&"krampus_won"), 900)
	assert_bool(news.has(&"krampus_won")).is_true()
	assert_bool(main.elf.frozen).is_false()
	assert_bool(vil().ui.in_sack()).is_false()
	assert_int(main.shift.stats.accepted).is_equal(1)
	await until(gone(k), 900)
	assert_bool(news.has(&"krampus_left")).is_true()


func test_krampus_without_presents_takes_the_clock() -> void:
	main.shift.stats.accepted = 0
	var before := main.shift.elapsed
	var k := await visit("krampus") as Krampus
	await until(func() -> bool: return news.has(&"krampus_won"), 2000)
	assert_float(main.shift.elapsed - before).is_greater_equal(14.9)


func test_humbug_unwraps_a_present_and_unplugs_the_lights() -> void:
	var gift := await present(Vector3(-1.0, 1.2, -1.1))
	assert_bool(gift.is_present()).is_true()
	var h := await visit("humbug") as Humbug
	await until(func() -> bool: return news.has(&"humbug_unwrap"), 1500)
	assert_bool(news.has(&"humbug_unwrap")).is_true()
	assert_bool(is_instance_valid(gift) and not gift.is_queued_for_deletion()).is_false()
	await ticks(60)
	var toys := get_tree().get_nodes_in_group(&"parts").filter(func(p: Part) -> bool: return p.toy == "train" and not p.is_present() and not p.is_queued_for_deletion())
	assert_int(toys.size()).is_equal(1)
	await until(func() -> bool: return not vil().plug.lit, 1200)
	assert_bool(vil().plug.lit).is_false()
	vil().plug.machine.used.emit()
	assert_bool(vil().plug.lit).is_true()
	assert_bool(news.has(&"humbug_plugged")).is_true()
	assert_bool(is_instance_valid(h)).is_true()


func test_humbug_hates_the_fish_song() -> void:
	var h := await visit("humbug") as Humbug
	await until(func() -> bool: return h.state != Humbug.S.DROP)
	main.events.tell(&"fish", main.room.fish.global_position)
	await ticks(5)
	assert_bool(news.has(&"humbug_beaten")).is_true()
	await until(gone(h), 900)
	assert_bool(news.has(&"humbug_left")).is_true()
	assert_bool(vil().plug.lit).is_true()


func test_humbug_flees_a_thrown_hit_and_lights_come_back() -> void:
	var h := await visit("humbug") as Humbug
	await until(func() -> bool: return not vil().plug.lit, 1500)
	await throw_at(h)
	await until(func() -> bool: return news.has(&"humbug_beaten"), 60)
	assert_bool(news.has(&"humbug_hit")).is_true()
	await until(gone(h), 900)
	assert_bool(vil().plug.lit).is_true()


func test_cat_sits_and_pushes_things_off() -> void:
	main.elf.global_position = Vector3(-1.0, 0.05, 0.3)
	var c := await visit("cat") as YuleCat
	await until(func() -> bool: return c.state == YuleCat.S.SIT, 1500)
	assert_int(c.state).is_equal(YuleCat.S.SIT)
	var junk := main.factory.make("pipe", c.global_position + Vector3(0.9, 0.3, 0.2))
	assert_str(c.seat_kind).is_not_empty()
	await until(func() -> bool: return news.has(&"cat_push"), 900)
	assert_bool(news.has(&"cat_push")).is_true()
	assert_bool(is_instance_valid(junk)).is_true()


func test_cat_is_only_annoyed_by_throwing() -> void:
	var c := await visit("cat") as YuleCat
	await until(func() -> bool: return c.state == YuleCat.S.SIT, 1500)
	var gap := c._push_gap()
	await throw_at(c)
	assert_int(c.annoyed).is_greater_equal(1)
	assert_float(c._push_gap()).is_less(gap)
	assert_bool(news.has(&"cat_beaten")).is_false()


func test_cat_eats_a_fish_and_leaves() -> void:
	var c := await visit("cat") as YuleCat
	await until(func() -> bool: return c.state == YuleCat.S.SIT, 1500)
	var fish := main.factory.make("fish", c.global_position + Vector3(0, 0.6, 1.8))
	await until(func() -> bool: return news.has(&"cat_beaten"), 900)
	assert_bool(news.has(&"cat_beaten")).is_true()
	assert_bool(is_instance_valid(fish) and not fish.is_queued_for_deletion()).is_false()
	await until(gone(c), 900)
	assert_bool(news.has(&"cat_left")).is_true()


func test_cat_follows_a_fish_down_the_chute() -> void:
	var c := await visit("cat") as YuleCat
	await until(func() -> bool: return c.state == YuleCat.S.SIT, 1500)
	for p: Part in get_tree().get_nodes_in_group(&"parts"):
		if p.id == "fish":
			p.discard()
	await ticks(3)
	var fish := main.factory.make("fish", Vector3(5.5, 1.3, 0.2))
	await ticks(1)
	fish.linear_velocity = Vector3(6.0, 0.0, 0.0)
	await until(func() -> bool: return news.has(&"cat_beaten"), 300)
	assert_bool(news.has(&"cat_beaten")).is_true()


func play_rounds(m: MariLwyd, grade: int, rounds: int) -> void:
	for i in rounds:
		await until(func() -> bool: return m.asking or m.state != MariLwyd.S.BATTLE, 400)
		if not m.asking:
			break
		m.answer(m._scores.find(grade))
		await ticks(5)


func test_mari_rhyme_battle_good_answers_win() -> void:
	var m := await visit("mari") as MariLwyd
	await until(func() -> bool: return m.asking, 1800)
	assert_bool(m.asking).is_true()
	assert_bool(vil().ui.is_battle()).is_true()
	var quota := main.shift.quota
	await play_rounds(m, 2, 3)
	await until(func() -> bool: return news.has(&"mari_beaten"), 600)
	assert_int(m.wins).is_equal(2)
	assert_bool(news.has(&"mari_good")).is_true()
	assert_bool(news.has(&"mari_beaten")).is_true()
	assert_int(main.shift.quota).is_equal(quota - 1)
	assert_bool(vil().ui.is_battle()).is_false()
	await until(gone(m), 900)
	assert_bool(news.has(&"mari_left")).is_true()


func test_mari_bad_answers_cost_you() -> void:
	var gift := await present(Vector3(0.0, 1.2, -1.1))
	var m := await visit("mari") as MariLwyd
	await until(func() -> bool: return m.asking, 1800)
	var quota := main.shift.quota
	await play_rounds(m, 0, 2)
	await until(func() -> bool: return news.has(&"mari_won"), 600)
	assert_bool(news.has(&"mari_won")).is_true()
	assert_int(m.losses).is_equal(2)
	var ate := news.has(&"mari_ate") or main.shift.quota > quota
	assert_bool(ate).is_true()
	assert_bool(news.has(&"mari_bad")).is_true()
	assert_bool(news.has(&"mari_ate") == (not is_instance_valid(gift) or gift.is_queued_for_deletion())).is_true()


func test_mari_rhymes_are_funny_but_timeouts_are_bad() -> void:
	var m := await visit("mari") as MariLwyd
	await until(func() -> bool: return m.asking, 1800)
	m._left = 0.01
	await ticks(4)
	assert_int(m.losses).is_equal(1)
	assert_bool(m.asking).is_false()


func test_pad_and_keys_pick_answers() -> void:
	for a in [&"rhyme_1", &"rhyme_2", &"rhyme_3"]:
		assert_bool(InputMap.has_action(a)).is_true()
		var kinds: Array = InputMap.action_get_events(a).map(func(e: InputEvent) -> String: return e.get_class())
		assert_bool(kinds.has("InputEventKey") and kinds.has("InputEventJoypadButton")).is_true()


func test_stop_undoes_everything() -> void:
	var gift := await present(Vector3(-1.0, 1.2, -1.1))
	var k := await visit("krampus") as Krampus
	var h := await visit("humbug") as Humbug
	var c := await visit("cat") as YuleCat
	await until(func() -> bool: return not vil().plug.lit or news.has(&"krampus_won"), 600)
	vil().stop()
	await ticks(5)
	for v in [k, h, c]:
		assert_bool(is_instance_valid(v)).is_false()
	assert_bool(main.elf.frozen).is_false()
	assert_bool(vil().plug.lit).is_true()
	assert_bool(vil().ui.in_sack()).is_false()
	assert_int(vil().live.size()).is_equal(0)
	vil().stop()
	assert_bool(is_instance_valid(gift)).is_true()


func test_the_director_sends_nobody_on_monday_and_one_on_tuesday() -> void:
	main.playing = true
	main.career.day = 1
	main.career.shipped = 1         # otherwise it is a calm first morning
	main.start_day()
	main.shift.clock_in()
	assert_int(vil()._plan.size()).is_equal(1)
	main.shift.elapsed = main.shift.progress() * 0.0
	main.shift.elapsed = 0.9 * 360.0
	await until(func() -> bool: return vil().live.size() > 0, 400)
	assert_int(vil().live.size()).is_equal(1)
	main.playing = false
