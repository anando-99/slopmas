class_name Progress
extends Node
## Something to want at three distances: KPIs for this shift, the Break Room (and its catalogue) for this week, ranks, the employee
## file and the collection for ever. A feature: setup(main), start(day), stop(). Design: design/gdd/progression.md

signal paid(amount: int, why: String)

var main: Main
var cfg: Dictionary
var catalog: Catalog
var ledger: Ledger
var kpis: Kpis
var perks: Perks
var looks: Looks
var slip: KpiSlip
var room: BreakRoom
var path := "":
	get:
		return _override_path if _override_path != "" else (Ledger.path_for(main.save_path) if main != null else "")
	set(v):
		_override_path = v
var stops := DisplayServer.get_name() != "headless"      ## the break room holds the game up only when somebody can see it
var report := {"gain": 0, "stamps": [], "bonus": 0, "news": []}                   ## what this shift gave: gain, stamps, bonus, news. The break room reads it.
var armed := false                 ## KPIs count (not on the very first morning)

var _override_path := ""
var _shift_active := false
var _aura_seen := 0
var _poll := 0.0
var _save_in := 15.0
var _check := false
var _popups := 0
var _bubbles := {}
var _supplied := [false, false, false]
var _ms_news: Array[Dictionary] = []
var _live_buf := {}


func setup(m: Main) -> void:
	main = m
	cfg = main.data.tuning.progress
	catalog = Catalog.new(main.data.tuning)
	ledger = Ledger.new(catalog)
	ledger.load_from(path)
	kpis = Kpis.new(main.data.tuning)
	perks = Perks.new()
	add_child(perks)
	perks.setup(main, ledger, catalog)
	looks = Looks.new()
	add_child(looks)
	looks.setup(main, ledger, catalog)
	slip = KpiSlip.new()
	add_child(slip)
	slip.setup(main, self)
	room = BreakRoom.new()
	add_child(room)
	room.setup(main, self)
	main.progress = self
	main.menu.file = open_file
	main.events.happened.connect(_on_news)
	main.shift.state_changed.connect(_on_state)
	main.shift.counted.connect(_on_counted)
	main.hud.popup.closed.connect(_on_popup)
	main.sound.register({}, {}, ["cash", "stamp", "paper", "bell", "boing", "squeak", "coin_jar", "ach_jingle", "fanfare_0", "fanfare_1", "fanfare_2", "fanfare_3",
		"fanfare_4", "yay", "nope", "airhorn", "v_nice", "v_wow", "aura_up", "rimshot", "drumroll", "sparkle", "m_ding", "mail_ding", "ui_tick", "ui_click", "dun"])
	perks.apply()
	looks.apply()


func start(_day: int) -> void:
	pass


## The lucky pen gets the last word on a verdict.
func judge(result: Dictionary) -> Dictionary:
	return perks.judge(result)


## Back to the title or the review: nothing is left half-done, and what was earned is on disk.
func stop() -> void:
	if _shift_active and main.shift.state == Shift.State.REVIEW:
		_end_shift()
	_shift_active = false
	perks.end_shift()
	slip.close()
	flush()


## Fired for good (the Big Santa): everything bought or earned goes; seen things, milestones and lifetime numbers stay in HR's records.
func start_over() -> void:
	var keep := {"seen": ledger.seen, "done_ms": ledger.done_ms, "stats": ledger.stats, "kpi_log": ledger.kpi_log, "best_rank": ledger.best_rank}
	ledger = Ledger.new(catalog)
	for k: String in keep:
		ledger.set(k, keep[k])
	ledger.celebrated = ledger.best_rank
	perks._ledger = ledger
	looks._ledger = ledger
	room._l = ledger
	perks.apply()
	looks.apply()
	ledger.save(path)


func flush() -> void:
	ledger.save(path)
	_save_in = 15.0


# ---------------------------------------------------------------- the shift

func _on_state(state: Shift.State) -> void:
	if state == Shift.State.WORKING:
		_begin_shift()
	elif state == Shift.State.REVIEW:
		_end_shift()


func _rank() -> int:
	return main.aura.rank()


func _is_solo() -> bool:
	return main.modes != null and main.modes.solo()


func _begin_shift() -> void:
	_aura_seen = main.aura.total
	report = _blank()
	_popups = 0
	_bubbles.clear()
	_supplied = [false, false, false]
	armed = false
	_shift_active = false
	slip.close()
	if main.shift.mine or _is_solo():
		return
	if ledger.first_week < 0:                      # the first shift ever: whatever rank you have, you have already been congratulated
		ledger.first_week = main.career.week
		ledger.best_rank = _rank()
		ledger.celebrated = ledger.best_rank
	ledger.best_week = maxi(ledger.best_week, main.career.week)
	_shift_active = true
	perks.begin_shift(main.career.day)
	_try_arm()


func _blank() -> Dictionary:
	return {"gain": 0, "stamps": [], "bonus": 0, "news": [], "start_aura": main.aura.total, "rank": _rank()}


func _context() -> Dictionary:
	var day := main.career.day
	var visits: Array = main.data.tuning.villains.get("visits", [0])
	var n := int(visits[mini(day, visits.size() - 1)]) if day > 0 else 0
	if day > 0 and main.career.week > 0:
		n = mini(n + int(main.data.tuning.villains.get("week_extra", 0)), 4)
	var owned := {}
	for id: String in ledger.owned:
		owned[id] = ledger.level(id)
	var toys: Array = main.data.toys.keys().filter(func(t: String) -> bool: return int(main.data.toys[t].day) <= day)
	return {"day": day, "toys": toys, "villains": n, "owned": owned}


func _try_arm() -> void:
	if armed or main.shift.mine or _is_solo() or main.shift.state != Shift.State.WORKING or not main.playing:
		return
	if main._guide < Main.GUIDE.size():
		return
	armed = true
	kpis.begin(_context(), ledger.recent, ledger.kpi_log, main.rng)
	for s: Dictionary in kpis.active + kpis.queue:
		ledger.recent.append(s.id)
	while ledger.recent.size() > int(cfg.kpi.recent):
		ledger.recent.pop_front()
	for s: Dictionary in kpis.active:
		_supply_toy(s)
	slip.open(kpis)
	if not ledger.noted(1):
		main.events.say("PG_INTRO_KPI", 3.5)


func _end_shift() -> void:
	if not _shift_active:
		return
	_shift_active = false
	slip.close()
	if main.shift.mine or _is_solo() or not main.playing:
		return
	ledger.bump("shifts")
	ledger.best("best_shift", int(main.aura.total) - int(report.get("start_aura", main.aura.total)))
	if armed:
		_stamps(kpis.finish(main.shift.stats))
	_poll_rank()
	_check = true
	_milestones()
	flush()


## KPIs finished by this news or tick: stamp, pay, bonus, and slide the next one in.
func _stamps(done: Array[Dictionary]) -> void:
	for s in done:
		var pay := kpis.pay(s)
		pay_out(pay, "kpi")
		ledger.bump("kpis")
		ledger.kpi_log[s.id] = int(ledger.kpi_log.get(s.id, 0)) + 1
		report.stamps.append({"id": s.id, "pay": pay, "n": int(s.def.get("shown_n", s.n))})
		slip.stamp(s, pay)
		main.sound.ui("stamp")
		main.sound.ui("cash")
		_check = true
	if kpis.bonus_due > 0:
		var n := kpis.bonus_due
		kpis.bonus_due = 0
		for i in n:
			var big: bool = kpis.finished <= int(cfg.kpi.slots)
			var bonus := int(cfg.kpi.bonus if big else cfg.kpi.overtime_bonus)
			pay_out(bonus, "bonus")
			report.bonus += bonus
			ledger.bump("full_slips")
			slip.bonus(bonus)
	if not done.is_empty():
		for s in kpis.refill():
			_supply_toy(s)
		slip.refresh()


## Aura that is simply given: it counts up your rank and the wallet.
func pay_out(n: int, why: String) -> void:
	if n <= 0:
		return
	main.aura.total += n
	_aura_seen += n
	ledger.earn(n)
	report["gain"] = int(report.get("gain", 0)) + n
	if main.playing and main.shift.state == Shift.State.WORKING:
		main.hud.aura_changed(n)
	paid.emit(n, why)


func _on_counted() -> void:
	if armed:
		_stamps(kpis.note(&"counted", {}, _live()))


func _live() -> Dictionary:
	var s := main.shift
	var left := s.time_left()
	_live_buf["elapsed"] = s.elapsed
	_live_buf["left"] = left
	_live_buf["late"] = left <= float(main.data.tuning.shift.last_call)
	_live_buf["memo"] = not s.rule_in_force().is_empty()
	_live_buf["buzz"] = main.elf._buzz > 0.0
	_live_buf["accepted"] = int(s.stats.accepted)
	_live_buf["quota"] = s.quota
	return _live_buf


func _on_popup(id: String) -> void:
	_popups += 1
	_on_news(&"popup_closed", Vector3.ZERO, {"id": id})


# ---------------------------------------------------------------- news

func _on_news(what: StringName, where: Vector3, info: Dictionary) -> void:
	if not main.playing or _is_solo():
		return
	_count(what, info)
	_collect(what, info)
	if armed and main.shift.state == Shift.State.WORKING:
		_stamps(kpis.note(what, _enrich(what, where, info), _live()))


func _enrich(what: StringName, where: Vector3, info: Dictionary) -> Dictionary:
	var out := info.duplicate()
	if info.get("part") is Part and is_instance_valid(info.part):
		out.part_id = (info.part as Part).id
	if what == &"bonked":
		var best := 1.3
		for p: Part in get_tree().get_nodes_in_group(&"parts"):
			var d := p.global_position.distance_to(where + Vector3(0, 0.7, 0))
			if d < best and (p.fast.length() > 1.5 or p.linear_velocity.length() > 1.5):
				best = d
				out.hit_id = p.id
	return out


## Lifetime numbers.
func _count(what: StringName, info: Dictionary) -> void:
	var stat: String = cfg.stats.get(String(what), "")
	if stat != "":
		ledger.bump(stat)
	if what == &"accepted" and info.get("book", false):
		ledger.bump("books")
	if String(what).ends_with("_beaten"):
		ledger.bump("villains_beaten")
	if what == &"ground":
		ledger.bump("ground", int(info.get("parts", 0)))
	_check = true


## The collection: the first sight of a thing is a small event.
func _collect(what: StringName, info: Dictionary) -> void:
	match what:
		&"delivered":
			var p: Part = info.get("part")
			if is_instance_valid(p):
				var toy := main.data.toy_of_base(p.id)
				if toy != "":
					_seen("toys", toy)
				elif main.data.parts[p.id].get("junk", false):
					_seen("junk", p.id)
		&"accepted":
			if String(info.get("toy", "")) != "":
				_seen("toys", String(info.toy))
				_seen("presents", String(info.toy))
		&"memo":
			if not main.shift.memo.is_empty():
				_seen("memos", String(main.shift.memo.id))
	var s := String(what)
	if s.ends_with("_arrive") and ["krampus", "humbug", "cat", "mari"].has(s.trim_suffix("_arrive")):
		_seen("villains", s.trim_suffix("_arrive"))
	if (cfg.incidents as Array).has(s):
		_seen("incidents", s)


func _seen(cat: String, id: String) -> void:
	if ledger.see(cat, id, main.career.week):
		_check = true
		report.news.append({"cat": cat, "id": id})
		if main.shift.state == Shift.State.WORKING:
			main.events.message.emit(tr("PG_CL_FOUND").format({"name": collection_name(cat, id)}), 2.2)
			main.sound.ui("m_ding")


func collection_name(cat: String, id: String) -> String:
	var key := "PG_C_%s_%s" % [cat, id]
	if cat == "memos":
		return tr("MEMO_%s_SHORT" % id)
	return tr(key) if tr(key) != key else id


# ---------------------------------------------------------------- every tick

func _physics_process(delta: float) -> void:
	if not main.playing or _is_solo():
		return
	var working := main.shift.state == Shift.State.WORKING
	if working:
		var t := main.aura.total
		if t > _aura_seen:
			ledger.earn(int((t - _aura_seen) * float(cfg.wallet.rate)))
			report["gain"] = int(report.get("gain", 0)) + (t - _aura_seen)
		_aura_seen = t
		ledger.best("best_combo", main.aura.combo)
	_poll -= delta
	_save_in -= delta
	if _poll <= 0.0:
		_poll = float(cfg.kpi.poll)
		_poll_rank()
		if working:
			_try_arm()
			if armed and not main.shift.mine:
				_bubbles_check()
				_supply()
				if kpis.check_end(main.shift.stats):
					slip.refresh()
					for s in kpis.refill():
						_supply_toy(s)
		if _check:
			_check = false
			_milestones()
	if armed and working and not main.shift.mine:
		_stamps(kpis.tick(delta, main.aura.combo, _live()))
		var any_void := false
		for s: Dictionary in kpis.active:
			if s.void:
				any_void = true
				break
		if any_void:
			for s in kpis.refill():
				_supply_toy(s)
			slip.refresh()
	if _save_in <= 0.0:
		flush()


func _poll_rank() -> void:
	var r := _rank()
	if r > ledger.best_rank:
		ledger.best_rank = r
		_check = true
		perks.apply()


## A living present's speech bubble that lived its whole life counts as a finished sentence.
func _bubbles_check() -> void:
	if kpis.active.filter(func(s: Dictionary) -> bool: return kpis.evs(s.def).has("bubble_done") and not s.done).is_empty():
		return
	for b in get_tree().get_nodes_in_group(&"gift_bubbles"):
		_bubbles[b.get_instance_id()] = [b, float(b.get("_age")) / maxf(float(b.life), 0.1)]
	for id: int in _bubbles.keys():
		var e: Array = _bubbles[id]
		if not is_instance_valid(e[0]) or (e[0] as Node).is_queued_for_deletion():
			_bubbles.erase(id)
			if float(e[1]) >= 0.8:
				_on_news(&"bubble_done", Vector3.ZERO, {})


# ---------------------------------------------------------------- never impossible

## A KPI about a part that is not around: put one on the belt, a few times a shift.
func _supply() -> void:
	if _is_solo():
		return
	var p := main.shift.progress()
	for i in 3:
		if _supplied[i] or p < float(cfg.kpi.supply_at[i]):
			continue
		_supplied[i] = true
		for s: Dictionary in kpis.active:
			var want := String(s.def.get("supply", ""))
			if want == "" or s.done or s.void:
				continue
			if want == "popup":
				if _popups == 0 and not main.hud.popup.visible:
					main.chaos.trigger(main.chaos.by_id("ad"))
			elif main.data.parts.has(want) and not _part_around(want):
				main.conveyor.bag.push_back(want)


func _part_around(id: String) -> bool:
	for p: Part in get_tree().get_nodes_in_group(&"parts"):
		if p.id == id and p.is_loose_part() and not p.is_queued_for_deletion():
			return true
	return false


## A KPI about a toy that is not in today's first bags: make it one of the next.
func _supply_toy(s: Dictionary) -> void:
	var toy := String(s.def.get("toy", ""))
	if toy != "" and main.data.toys.has(toy) and not (main.conveyor._first_two as Array).has(toy):
		main.conveyor._first_two.append(toy)


# ---------------------------------------------------------------- milestones, ranks

func _milestones() -> void:
	for m: Dictionary in catalog.milestones:
		if ledger.done_ms.has(m.id) or not _reached(m):
			continue
		ledger.done_ms[m.id] = true
		pay_out(int(m.reward), "milestone")
		_ms_news.append(m)
		report.news.append({"cat": "ms", "id": m.id})
		if main.shift.state == Shift.State.WORKING:
			main.sound.ui("ach_jingle")
			_toast(tr("PG_BR_MS"), tr("PG_M_" + String(m.id)), tr("PG_M_%s_D" % m.id))
		_check = true


func _reached(m: Dictionary) -> bool:
	var n := int(m.n)
	match m.kind:
		"stat":
			return ledger.stat(m.key) >= n
		"owned":
			return ledger.owned_count(m.key) >= n
		"week":
			return ledger.best_week >= n
		"seen":
			var all := catalog.collection(main.data)
			var cat := String(m.key)
			var total := 0
			for c: String in all:
				if cat == "all" or c == cat:
					total += (all[c] as Array).size()
			return ledger.seen_count(cat) >= (total if n == 0 else n)
	return false


func _toast(head: String, title: String, desc: String) -> void:
	for f in main.features:
		if f.get("ui") != null and f.ui.has_method("toast"):
			f.ui.toast(head, title, desc)
			return
	main.events.message.emit("%s: %s" % [head, title], 3.0)


## Milestones since the break room was last open, and clear them.
func take_milestones() -> Array[Dictionary]:
	var out := _ms_news.duplicate()
	_ms_news.clear()
	return out


# ---------------------------------------------------------------- the break room

## Open the break room and call `then` when the player leaves it. False when there is none (a test, the title).
func visit(then: Callable) -> bool:
	if not stops or not main.playing:
		return false
	flush()
	room.open(then, false)
	return true


## From the pause slip or the title: the same room, nothing to hurry back to.
func open_file() -> void:
	room.open(Callable(), true)
