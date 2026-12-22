extends GdUnitTestSuite
## A frantic elf does random things from Wednesday to Christmas Eve, with every toy, Kevin and all of HR's initiatives. Nothing may crash, vanish into the void or jam.
## gdUnit fails the test on any script error.


@warning_ignore("unused_parameter")
func test_three_shifts_of_mashing_everything(timeout := 3600000) -> void:
	var main: Main = auto_free(load("res://main.tscn").instantiate())
	main.save_path = "user://test_no_such_save.json"
	add_child(main)
	main.rng.seed = 11
	var dice := RandomNumberGenerator.new()
	dice.seed = 5
	var did := {"lift": 0, "sheet": 0, "stamp": 0, "glue": 0, "wind": 0, "shipped": 0}
	await get_tree().physics_frame
	main.career.day = 2
	main.start_day()
	for day in 3:
		main.room.punch_clock.used.emit()
		assert_int(main.shift.state).is_equal(Shift.State.WORKING)
		var t := 0
		while main.shift.state == Shift.State.WORKING:
			await get_tree().physics_frame
			t += 1
			if t % 12:
				continue
			var parts := get_tree().get_nodes_in_group(&"parts")
			if not parts.is_empty():
				var p: Part = parts[dice.randi_range(0, parts.size() - 1)]
				main.elf.global_position = Vector3(clampf(p.global_position.x, -5.5, 5.5), 0.05, clampf(p.global_position.z + 1.2, -2.8, 4.0))
				main.elf.camera.look_at(p.global_position + Vector3(0.01, 0, 0))
			match dice.randi_range(0, 9):
				0, 1, 2:
					main.magic.use()
					did.lift += int(main.magic.held != null)
				3:
					main.magic.throw_held()
				4, 5:
					var before: int = main.shift.stats.glue
					main.magic.glue()
					did.glue += main.shift.stats.glue - before
				6:
					main.magic.wind()
					did.wind += 1
				7:
					for q: Part in parts:           # carry some toy to the table and cover it
						if is_instance_valid(q) and q.toy != "" and not q.covered and not q.is_present() and main.wrapping.toy == null:
							q.global_position = Room.TABLE + Vector3(0, 0.5, 0)
							for w in q.wheels:
								w.global_position = q.global_position
							main.wrapping.pull_sheet()
							did.sheet += int(main.wrapping.toy != null)
							break
				8:
					if main.wrapping.toy != null and not main.wrapping.holding():
						main.wrapping.grab(dice.randi_range(0, 399))
						main.wrapping.held_pos = main.wrapping.toy.global_position
						main.wrapping.tape()
						did.stamp += int(main.wrapping.stamp() != null)
				9:
					for q: Part in parts:
						if is_instance_valid(q) and q.is_present():
							did.shipped += 1
							main.ship(q)
							break
		for p: Part in get_tree().get_nodes_in_group(&"parts"):
			assert_bool(p.global_position.is_finite()).is_true()
		assert_int(main.shift.state).is_equal(Shift.State.REVIEW)
		main.advance_review()
		main.advance_review()
		assert_int(get_tree().get_nodes_in_group(&"parts").size()).is_equal(0)
		await get_tree().physics_frame
	print("monkey did: ", did)
	for k: String in did:
		assert_int(did[k]).override_failure_message("the monkey never managed: " + k).is_greater(0)
