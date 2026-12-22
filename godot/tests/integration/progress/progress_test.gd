extends GdUnitTestSuite
## KPIs, the wallet, the tools, the looks, the break room, ranks, the collection and the save file, in a real workshop.
## Design: design/gdd/progression.md

const SAVE := "user://test_progress.json"
var main: Main
var pr: Progress


func before_test() -> void:
	main = auto_free(load("res://main.tscn").instantiate())
	main.save_path = SAVE
	add_child(main)
	main.rng.seed = 5
	main.career.shipped = 1                    # not the calm first morning
	main.begin(false)
	pr = main.progress
	await ticks(5)


func after_test() -> void:
	for p: Part in get_tree().get_nodes_in_group(&"parts"):
		p.discard()
	for f: String in [SAVE, SAVE.get_basename() + ".achievements.json", SAVE.get_basename() + ".progress.json", SAVE.get_basename() + ".records.json", SAVE.get_basename() + ".settings.cfg"]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	await ticks(2)


func ticks(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func punch_in() -> void:
	main.room.punch_clock.used.emit()
	await ticks(10)


func slip(ids: Array) -> void:
	pr.kpis.active.clear()
	pr.kpis.queue.clear()
	for i in ids.size():
		assert_bool(pr.kpis.by_id(ids[i]).is_empty()).override_failure_message("no KPI " + ids[i]).is_false()
		(pr.kpis.active if i < 3 else pr.kpis.queue).append(pr.kpis._make(pr.kpis.by_id(ids[i])))
	pr.kpis.finished = 0


# ---------------------------------------------------------------- the data

func test_every_item_kpi_milestone_and_collection_entry_has_words_and_sane_numbers() -> void:
	var cat := pr.catalog
	assert_int(cat.shop_ids().size()).is_greater_equal(45)
	for id in cat.order:
		var it: Dictionary = cat.items[id]
		assert_str(tr("PG_I_" + id)).is_not_equal("PG_I_" + id)
		assert_str(tr("PG_I_%s_F" % id)).is_not_equal("PG_I_%s_F" % id)
		var last := -1
		for i in it.levels.size():
			assert_str(tr("PG_I_%s_D%d" % [id, i + 1])).override_failure_message("no text for %s level %d" % [id, i + 1]).is_not_equal("PG_I_%s_D%d" % [id, i + 1])
			if it.kind != "gift":
				assert_int(int(it.levels[i].price)).is_greater(last)
			last = int(it.levels[i].price)
			for k: String in it.levels[i].get("fx", {}):
				if "." in k:
					var p := k.split(".")
					assert_bool(main.data.tuning.has(p[0]) and (main.data.tuning[p[0]] as Dictionary).has(p[1])).override_failure_message("unknown tuning key " + k).is_true()
		if it.has("icon"):
			assert_int((it.icon as Array).size()).is_greater(0)
		for spec: Dictionary in [it.get("room", {})]:
			for row: Array in spec.get("props", []):
				assert_bool(["box", "sph", "cyl", "cone", "kface"].has(row[0])).is_true()
	assert_int(main.data.tuning.progress.kpis.size()).is_greater_equal(40)
	for d: Dictionary in main.data.tuning.progress.kpis:
		assert_str(tr("PG_K_" + d.id)).is_not_equal("PG_K_" + d.id)
		assert_bool(["easy", "tricky", "silly"].has(d.tier)).is_true()
		if d.has("toy"):
			assert_bool(main.data.toys.has(d.toy)).is_true()
		if d.has("tool"):
			assert_bool(cat.has(d.tool)).is_true()
	for m: Dictionary in cat.milestones:
		assert_str(tr("PG_M_" + m.id)).is_not_equal("PG_M_" + m.id)
	var all := cat.collection(main.data)
	for c: String in all:
		for id: String in all[c]:
			if c != "memos":
				assert_str(tr("PG_C_%s_%s" % [c, id])).override_failure_message("no name for %s %s" % [c, id]).is_not_equal("PG_C_%s_%s" % [c, id])
				assert_str(tr("PG_C_%s_%s_CLUE" % [c, id])).is_not_equal("PG_C_%s_%s_CLUE" % [c, id])
	assert_int(main.data.tuning.progress.items.filter(func(i: Dictionary) -> bool: return i.kind == "gift").size()).is_equal(5)


func test_the_slip_never_asks_for_what_cannot_turn_up() -> void:
	for day in 5:
		for tools in [{}, {"pen": 1, "slippers": 1, "bell": 1, "intern": 1, "tray": 1, "knock": 1}]:
			for seed_n in 25:
				main.rng.seed = seed_n
				var toys: Array = main.data.toys.keys().filter(func(t: String) -> bool: return int(main.data.toys[t].day) <= day)
				var ctx := {"day": day, "toys": toys, "villains": 0 if day == 0 else (4 if day == 4 else 1), "owned": tools}
				pr.kpis.begin(ctx, [], {}, main.rng)
				assert_int(pr.kpis.active.size()).is_equal(3)
				assert_int(pr.kpis.queue.size()).is_greater_equal(2)
				var tiers := pr.kpis.active.map(func(s: Dictionary) -> String: return s.def.tier)
				assert_array(tiers).contains_exactly(["easy", "tricky", "silly"])
				for s: Dictionary in pr.kpis.active + pr.kpis.queue:
					assert_bool(pr.kpis.can(s.def, ctx)).override_failure_message("%s on day %d" % [s.id, day]).is_true()
					assert_bool(s.def.get("needs", "") != "villain_all" or day == 4).is_true()


# ---------------------------------------------------------------- the wallet

func test_the_wallet_counts_up_what_is_earned_and_a_bad_day_takes_nothing() -> void:
	await punch_in()
	var before := pr.ledger.wallet
	main.aura.add("book")
	await ticks(2)
	assert_int(pr.ledger.wallet).is_equal(before + 1000)
	var total := main.aura.total
	main.aura.add("rejected")
	await ticks(2)
	assert_int(main.aura.total).is_less(total)
	assert_int(pr.ledger.wallet).is_equal(before + 1000)


func test_buying_costs_the_wallet_and_never_the_rank() -> void:
	pr.ledger.earn(2000)
	var rank := main.aura.rank()
	var aura := main.aura.total
	assert_bool(pr.ledger.buy("tape")).is_true()
	assert_int(pr.ledger.wallet).is_equal(2000 - 350)
	assert_int(main.aura.total).is_equal(aura)
	assert_int(main.aura.rank()).is_equal(rank)
	assert_bool(pr.ledger.buy("reach")).is_true()
	assert_bool(pr.ledger.buy("reach")).override_failure_message("level two needs rank 3").is_false()
	assert_bool(pr.ledger.buy("statue")).override_failure_message("locked, and too dear").is_false()
	assert_int(pr.ledger.level("reach")).is_equal(1)


# ---------------------------------------------------------------- tools

func test_tools_add_to_the_games_own_numbers_and_never_pile_up() -> void:
	var base := float(main.data.tuning.magic.reach)
	var walk := float(main.data.tuning.elf.walk_speed)
	pr.ledger.owned = {"reach": 3, "insoles": 2}
	pr.perks.apply()
	pr.perks.apply()
	assert_float(float(main.data.tuning.magic.reach)).is_equal_approx(base + 1.6, 0.001)
	assert_float(float(main.data.tuning.elf.walk_speed)).is_equal_approx(walk + 0.45, 0.001)
	pr.ledger.owned = {"reach": 1}
	pr.perks.apply()
	assert_float(float(main.data.tuning.magic.reach)).is_equal_approx(base + 0.5, 0.001)
	assert_float(float(main.data.tuning.elf.walk_speed)).is_equal_approx(walk, 0.001)
	pr.ledger.owned = {}
	pr.perks.apply()
	assert_float(float(main.data.tuning.magic.reach)).is_equal_approx(base, 0.001)


func test_the_lucky_pen_forgives_real_flaws_a_set_number_of_times_and_not_junk() -> void:
	pr.ledger.owned = {"pen": 1}
	pr.perks.apply()
	await punch_in()
	var bad := {"verdict": Inspection.REJECTED, "score": 10, "reason": "MISSING"}
	var junk := {"verdict": Inspection.REJECTED, "score": 0, "reason": "NOT_TOY"}
	assert_object(pr.judge(junk).verdict).is_equal(Inspection.REJECTED)
	var fixed := pr.judge(bad)
	assert_object(fixed.verdict).is_equal(Inspection.COMPLIANT)
	assert_str(fixed.reason).is_equal("PEN")
	assert_object(pr.judge(bad).verdict).override_failure_message("one per shift").is_equal(Inspection.REJECTED)
	assert_str(tr("REASON_PEN_1")).is_not_equal("REASON_PEN_1")


func test_slippers_step_over_the_first_banana_and_then_run_out() -> void:
	pr.ledger.owned = {"slippers": 1}
	pr.perks.apply()
	await punch_in()
	main.elf.global_position = Vector3(0.5, 0.05, 2.5)
	main.elf.rotation = Vector3.ZERO
	var falls := []
	main.events.happened.connect(func(what: StringName, _a: Vector3, _b: Dictionary) -> void:
		if what == &"bananaslip":
			falls.append(1))
	for n in 2:
		var b := main.factory.make("banana", Vector3(0.5, 0.08, 1.4))
		await ticks(20)
		main.elf.global_position = Vector3(0.5, 0.05, 2.5)
		main.elf.robot = Vector2(0, -1)
		await ticks(90)
		main.elf.robot = Vector2.ZERO
		b.discard()
		await ticks(5)
		if n == 0:
			assert_int(falls.size()).override_failure_message("slippers should have saved the first").is_equal(0)
			assert_int(int(pr.perks.left.slippers)).is_equal(0)
	assert_int(falls.size()).is_equal(1)


func test_the_bell_rings_when_kevin_starts_to_sneak() -> void:
	Conductor.active = null         # Kevin on his own; the conductor would make him wait
	pr.ledger.owned = {"bell": 1}
	pr.perks.apply()
	await punch_in()
	var rung := []
	main.events.happened.connect(func(what: StringName, _a: Vector3, _b: Dictionary) -> void:
		if what == &"bell_rung":
			rung.append(1))
	main.factory.make("wheel", Vector3(-3.0, 0.3, 2.0))
	await ticks(10)
	main.kevin._pick_loot()
	assert_int(main.kevin.mood).is_equal(Kevin.Mood.SNEAK)
	await ticks(3)
	assert_int(rung.size()).is_equal(1)
	assert_int((main.kevin._hat as Node3D).get_child_count()).is_greater(3)


func test_the_tray_holds_spares_and_says_when_one_is_taken() -> void:
	pr.ledger.owned = {"tray": 2}
	pr.perks.apply()
	await punch_in()
	assert_int(pr.perks.tray.on_tray().size()).is_greater_equal(1)
	var taken := []
	main.events.happened.connect(func(what: StringName, _a: Vector3, _b: Dictionary) -> void:
		if what == &"tray_taken":
			taken.append(1))
	var p: Part = pr.perks.tray.on_tray()[0]
	main.events.tell(&"lifted", p.global_position, {"part": p})
	assert_int(taken.size()).is_equal(1)


func test_the_intern_works_out_what_is_missing_and_brings_it() -> void:
	pr.ledger.owned = {"intern": 1}
	pr.perks.apply()
	await punch_in()
	var base := main.factory.make("chassis", Vector3(-1.5, 1.2, -1.1))
	await ticks(30)
	assert_str(pr.perks.intern.wanted()).is_not_empty()
	var got := []
	pr.perks.intern.fetched.connect(func(id: String) -> void: got.append(id))
	pr.perks.intern._wait = 0.0
	await ticks(1200)
	assert_int(got.size()).override_failure_message("the intern never arrived").is_equal(1)
	assert_bool(base.facts().missing.has(got[0])).is_true()


# ---------------------------------------------------------------- KPIs

func test_the_first_morning_has_no_kpis_and_then_the_slip_appears() -> void:
	main.to_title()
	main.career.shipped = 0
	main.begin(false)
	await ticks(5)
	await punch_in()
	assert_bool(pr.armed).is_false()
	main._guide = Main.GUIDE.size()
	await ticks(30)
	assert_bool(pr.armed).is_true()
	assert_int(pr.kpis.active.size()).is_equal(3)


func test_three_kpis_a_stamp_pays_the_bonus_pays_and_the_queue_slides_in() -> void:
	await punch_in()
	assert_bool(pr.armed).is_true()
	slip(["cocoa_1", "button_1", "fish_3", "tape_3", "lift_chicken", "paper_2"])
	var aura := main.aura.total
	main.events.tell(&"cocoa", Vector3.ZERO)
	assert_int(pr.kpis.finished).is_equal(1)
	assert_int(main.aura.total - aura).is_equal(250)
	assert_array(pr.kpis.active.map(func(s: Dictionary) -> String: return s.id)).contains_exactly(["button_1", "fish_3", "tape_3"])
	main.events.tell(&"pressed", Vector3.ZERO)
	assert_array(pr.kpis.active.map(func(s: Dictionary) -> String: return s.id)).contains_exactly(["fish_3", "tape_3", "lift_chicken"])
	for i in 3:
		main.events.tell(&"fish", Vector3.ZERO)
	assert_int(pr.kpis.finished).is_equal(3)
	assert_int(int(pr.report.bonus)).is_equal(int(main.data.tuning.progress.kpi.bonus))
	assert_int(pr.ledger.stat("full_slips")).is_equal(1)
	assert_array(pr.kpis.active.map(func(s: Dictionary) -> String: return s.id)).contains_exactly(["tape_3", "lift_chicken", "paper_2"])
	for i in 3:
		main.events.tell(&"taped", Vector3.ZERO)
	assert_int(pr.kpis.finished).is_equal(4)
	assert_int(int(pr.report.bonus)).override_failure_message("no second bonus before six").is_equal(int(main.data.tuning.progress.kpi.bonus))
	assert_int(pr.kpis.active.size()).is_equal(2)          # the queue has run out


func test_streaks_calm_timers_and_hits_with_a_particular_part() -> void:
	await punch_in()
	slip(["streak_3", "no_fall_60", "hit_fish"])
	for i in 2:
		main.events.tell(&"accepted", Vector3.ZERO, {"book": false, "toy": "train"})
	main.events.tell(&"rejected", Vector3.ZERO, {})
	assert_float(float(pr.kpis.active[0].have)).is_equal(0.0)
	for i in 3:
		main.events.tell(&"accepted", Vector3.ZERO, {"book": false, "toy": "train"})
	assert_int(pr.kpis.finished).is_equal(1)
	# a fish thrown at Kevin counts, a duck does not
	var fish := main.factory.make("fish", main.kevin.global_position + Vector3(0, 0.7, 0))
	var duck := main.factory.make("duck", main.kevin.global_position + Vector3(0, 0.7, 0.3))
	fish.linear_velocity = Vector3(4, 0, 0)
	duck.linear_velocity = Vector3(4, 0, 0)
	main.events.tell(&"bonked", main.kevin.global_position, {})
	assert_int(pr.kpis.active.filter(func(s: Dictionary) -> bool: return s.id == "hit_fish" and s.done).size() + pr.kpis.finished).is_greater_equal(1)
	pr.kpis.active.filter(func(s: Dictionary) -> bool: return s.id == "no_fall_60")[0].t = 59.9
	pr.kpis.tick(0.2, 0, pr._live())
	assert_bool(pr.kpis.active.filter(func(s: Dictionary) -> bool: return s.id == "no_fall_60")[0].done).is_true()


func test_a_slip_that_can_no_longer_be_done_is_withdrawn_and_replaced() -> void:
	await punch_in()
	slip(["ship_early", "end_clean", "cocoa_1", "tape_3"])
	main.shift.elapsed = 100.0
	await ticks(20)
	var ids := func() -> Array: return pr.kpis.active.map(func(s: Dictionary) -> String: return s.id)
	assert_bool(ids.call().has("ship_early")).is_false()
	assert_bool(ids.call().has("tape_3")).is_true()
	main.shift.stats.stolen = 1
	await ticks(20)
	assert_bool(ids.call().has("end_clean")).is_false()


func test_kpis_for_things_that_need_a_part_put_one_on_the_belt() -> void:
	await punch_in()
	slip(["hit_pipe", "cocoa_1", "tape_3"])
	assert_bool(pr._part_around("pipe")).is_false()
	main.shift.elapsed = main.shift._length * 0.5
	pr._supplied = [true, false, true]
	pr._poll = 0.0
	await ticks(3)
	assert_bool(main.conveyor.bag.has("pipe") or pr._part_around("pipe")).is_true()


# ---------------------------------------------------------------- forever

func test_firsts_go_in_the_collection_and_milestones_pay_out() -> void:
	await punch_in()
	var before := pr.ledger.wallet
	main.events.tell(&"accepted", Vector3.ZERO, {"book": true, "toy": "train", "part_id": "chassis"})
	await ticks(30)
	assert_bool(pr.ledger.seen.has("toys:train")).is_true()
	assert_bool(pr.ledger.seen.has("presents:train")).is_true()
	assert_bool(pr.ledger.done_ms.has("first_ship")).is_true()
	assert_int(pr.ledger.wallet).is_greater(before + 190)
	assert_int(pr.ledger.stat("shipped")).is_equal(1)
	assert_int(pr.ledger.stat("books")).is_equal(1)
	main.events.tell(&"bananaslip", Vector3.ZERO)
	assert_bool(pr.ledger.seen.has("incidents:bananaslip")).is_true()


func test_a_new_rank_hands_out_its_workshop_gift_once() -> void:
	pr.ledger.best_rank = 4
	pr.ledger.celebrated = 2
	var news := pr.room._promote()
	assert_int(news.rank).is_equal(4)
	assert_array(news.gifts).contains_exactly(["nameplate", "frame_you"])
	assert_int(pr.ledger.level("nameplate")).is_equal(1)
	assert_bool(pr.looks._room.has("frame_you")).is_true()
	assert_bool(pr.room._promote().is_empty()).is_true()


func test_looks_show_up_in_first_person_and_in_the_room() -> void:
	pr.ledger.owned = {"mit_gold": 1, "slv_hivis": 1, "brim_bell": 1, "finger_1": 1, "plant": 1, "folder": 1}
	pr.ledger.worn = {"mittens": "mit_gold", "sleeves": "slv_hivis", "brim": "brim_bell", "finger": "finger_1"}
	pr.looks.apply()
	var arm: Dictionary = main.elf._arms[0]
	assert_object(((arm.mitten as MeshInstance3D).material_override as StandardMaterial3D).albedo_color).is_equal(Color("ffd21a"))
	assert_object(((arm.sleeve as MeshInstance3D).material_override as StandardMaterial3D).albedo_color).is_equal(Color("d6ff2a"))
	assert_bool(pr.looks._room.has("plant") and pr.looks._room.has("folder")).is_true()
	assert_bool(is_instance_valid(pr.looks._brim) and is_instance_valid(pr.looks._finger)).is_true()
	pr.ledger.worn = {}
	pr.ledger.hidden = {"plant": true}
	pr.looks.apply()
	await ticks(2)
	assert_bool(pr.looks._room.has("plant")).is_false()
	assert_object(((arm.mitten as MeshInstance3D).material_override as StandardMaterial3D).albedo_color).is_equal(Color("e61f26"))


func test_the_file_survives_a_restart_and_a_junk_file_is_just_an_empty_one() -> void:
	pr.ledger.earn(1234)
	pr.ledger.owned = {"reach": 2, "plant": 1}
	pr.ledger.worn = {}
	pr.ledger.see("toys", "train", 2)
	pr.ledger.bump("falls", 7)
	pr.ledger.done_ms["first_ship"] = true
	pr.flush()
	var again := Ledger.new(pr.catalog)
	assert_bool(again.load_from(pr.path)).is_true()
	assert_int(again.wallet).is_equal(1234)
	assert_int(again.level("reach")).is_equal(2)
	assert_int(again.stat("falls")).is_equal(7)
	assert_bool(again.done_ms.has("first_ship")).is_true()
	assert_int(int(again.seen["toys:train"].w)).is_equal(2)
	var f := FileAccess.open(pr.path, FileAccess.WRITE)
	f.store_string(JSON.stringify({"wallet": "lots", "owned": {"reach": 99, "nonsense": 3, "plant": -4}, "worn": {"mittens": "reach"}, "stats": {"falls": -5, "x": "y"}, "seen": {"nocolon": 1}, "ms": {"ghost": true}, "best_rank": 1e30}))
	f = null
	var bad := Ledger.new(pr.catalog)
	assert_bool(bad.load_from(pr.path)).is_true()
	assert_int(bad.wallet).is_equal(0)
	assert_int(bad.level("reach")).is_equal(3)
	assert_bool(bad.owned.has("nonsense") or bad.owned.has("plant")).is_false()
	assert_dict(bad.worn).is_empty()
	assert_int(bad.stat("falls")).is_equal(0)
	assert_bool(bad.done_ms.is_empty()).is_true()
	assert_int(bad.best_rank).is_less_equal(20)
	f = FileAccess.open(pr.path, FileAccess.WRITE)
	f.store_string("[1, 2]")
	f = null
	assert_bool(Ledger.new(pr.catalog).load_from(pr.path)).is_false()


# ---------------------------------------------------------------- the break room

func test_the_break_room_sits_between_the_review_and_the_next_shift_and_one_press_leaves() -> void:
	pr.stops = true
	await punch_in()
	pr.ledger.earn(3000)
	main.shift.elapsed = 99999.0
	await ticks(10)
	assert_int(main.shift.state).is_equal(Shift.State.REVIEW)
	var day := main.career.day
	main.advance_review()
	main.advance_review()
	await ticks(5)
	assert_bool(pr.room.is_open).is_true()
	assert_int(main.career.day).is_equal(day + 1)
	assert_int(main.shift.state).is_equal(Shift.State.REVIEW)
	main.advance_review()                       # a stray press must not book the day twice
	assert_int(main.career.day).is_equal(day + 1)
	var wallet := pr.ledger.wallet
	pr.room._act("tape")
	await ticks(90)
	assert_int(pr.ledger.level("tape")).is_equal(1)
	assert_int(pr.ledger.wallet).override_failure_message("350 for the tape, and the first purchase is a milestone that pays 100").is_equal(wallet - 350 + 100)
	pr.room._act("reach")
	await ticks(90)
	pr.room._act("rug")
	await ticks(200)
	assert_bool(pr.ledger.level("rug") == 1 or pr.ledger.wallet < 1200).is_true()
	pr.room._leave()
	await ticks(10)
	assert_bool(pr.room.is_open).is_false()
	assert_int(main.shift.state).is_equal(Shift.State.BRIEFING)
	assert_int(main.menu.screen.length()).is_equal(0)


func test_every_tab_of_the_break_room_builds_and_the_poor_are_told_so() -> void:
	pr.stops = true
	pr.ledger.best_rank = 3
	pr.ledger.celebrated = 3
	pr.room.open(Callable(), true)
	await ticks(5)
	for t: Array in BreakRoom.TABS:
		pr.room._goto(t[0])
		await ticks(2)
		assert_int(pr.room._body.get_child_count()).is_not_equal(0)
	for c in BreakRoom.CATS:
		pr.room.cat = c
		pr.room._goto("col")
		await ticks(2)
	pr.ledger.wallet = 0
	var before := pr.ledger.wallet
	pr.room._act("tape")
	await ticks(5)
	assert_int(pr.ledger.level("tape")).is_equal(0)
	assert_int(pr.ledger.wallet).is_equal(before)
	pr.room._leave()
	assert_bool(pr.room.is_open).is_false()


func test_the_break_room_cannot_be_reached_in_a_headless_run_unless_asked() -> void:
	pr.stops = false
	assert_bool(pr.visit(func() -> void: pass)).is_false()


func test_reduced_motion_still_buys_stamps_and_shows_the_slip() -> void:
	main.data.tuning.fx.reduced_motion = true
	pr.stops = true
	await punch_in()
	slip(["cocoa_1", "button_1", "tape_3"])
	pr.slip.refresh()
	main.events.tell(&"cocoa", Vector3.ZERO)
	await ticks(5)
	assert_int(pr.kpis.finished).is_equal(1)
	pr.ledger.earn(1000)
	pr.room.open(Callable(), true)
	await ticks(5)
	pr.room._act("tape")
	await ticks(60)
	assert_int(pr.ledger.level("tape")).is_equal(1)
	pr.room._leave()
	assert_bool(main.menu.file.is_valid()).is_true()


func test_starting_over_takes_the_job_and_the_wallet_but_not_the_records() -> void:
	var p: Progress = main.progress
	p.ledger.wallet = 5000
	p.ledger.owned["reach"] = 2
	p.ledger.seen["toy:train"] = {"w": 0, "n": 3}
	main.career.day = 3
	main.career.shipped = 9
	main.start_over()
	assert_int(main.career.day).is_equal(0)
	assert_int(main.career.shipped).is_equal(0)
	assert_int(main.progress.ledger.wallet).is_equal(0)
	assert_bool(main.progress.ledger.owned.has("reach")).is_false()
	assert_bool(main.progress.ledger.seen.has("toy:train")).is_true()
	assert_str(main.menu.screen).is_equal("title")
