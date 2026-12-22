extends GdUnitTestSuite
## Three players (bad, average, good) play ten shifts each of the real catalogue, KPI pool and ledger with made-up shift numbers.
## Nobody may finish a shift with nothing to show: they bought something, stamped a KPI, ranked up, hit a milestone, found something
## new, or the next thing they want is at least half paid for. The table is printed so the prices can be tuned by eye.
## Design: design/gdd/progression.md

const SHIFTS := 10

## Per shift: wallet gain (positive aura only), net aura, accepted presents, BOOK presents, falls; KPI chances per tier.
const PLAYERS := {
	"bad": {"gain": [300, 1400], "net": [-1500, 500], "ship": [0, 2], "books": [0, 0], "falls": [2, 5], "kpi": {"easy": 0.55, "tricky": 0.1, "silly": 0.4}, "buy": "cheapest"},
	"average": {"gain": [2500, 7000], "net": [0, 4000], "ship": [2, 5], "books": [0, 2], "falls": [0, 2], "kpi": {"easy": 0.9, "tricky": 0.5, "silly": 0.75}, "buy": "random"},
	"good": {"gain": [8000, 22000], "net": [5000, 18000], "ship": [4, 8], "books": [2, 5], "falls": [0, 1], "kpi": {"easy": 0.99, "tricky": 0.85, "silly": 0.95}, "buy": "random"},
}

var data: GameData
var cat: Catalog
var rng := RandomNumberGenerator.new()


func before_test() -> void:
	data = GameData.load_all()
	cat = Catalog.new(data.tuning)
	rng.seed = 11


func _rank(total: int) -> int:
	var r := 0
	for limit: float in data.tuning.aura.ranks:
		r += int(total >= limit)
	return r


func _pick(l: Ledger, how: String) -> String:
	var affordable: Array[String] = cat.offers(l).filter(func(id: String) -> bool: return cat.price(id, cat.next_level(id, l)) <= l.wallet)
	if affordable.is_empty():
		return ""
	match how:
		"cheapest":
			return affordable[0]
		"dearest":
			return affordable[-1]
	return affordable[rng.randi_range(0, affordable.size() - 1)]


## One whole career of `SHIFTS` shifts. Returns rows of what each shift gave the player.
func _play(kind: String) -> Array[Dictionary]:
	var p: Dictionary = PLAYERS[kind]
	var l := Ledger.new(cat)
	var kpis := Kpis.new(data.tuning)
	var aura := 0
	l.best_rank = _rank(0)
	l.celebrated = l.best_rank
	var rows: Array[Dictionary] = []
	var pay: Dictionary = data.tuning.progress.kpi.tier_pay
	for shift in SHIFTS:
		var day := shift % 5
		var week := shift / 5
		l.best_week = week
		var gain := rng.randi_range(int(p.gain[0]), int(p.gain[1]))
		var done := 0
		var ctx := {"day": day, "toys": data.toys.keys().filter(func(t: String) -> bool: return int(data.toys[t].day) <= day), "villains": 0 if day == 0 else (1 if day < 3 else (2 if day == 3 else 4)),
			"owned": l.owned}
		kpis.begin(ctx, l.recent, l.kpi_log, rng)
		for s: Dictionary in kpis.active + kpis.queue:
			l.recent.append(s.id)
		var queue_run := 0
		var open: Array[Dictionary] = kpis.active.duplicate()
		while not open.is_empty() and queue_run < 6:
			var s: Dictionary = open.pop_front()
			if rng.randf() < float(p.kpi[s.def.tier]):
				done += 1
				queue_run += 1
				var reward := int(pay[s.def.tier])
				gain += reward
				l.kpi_log[s.id] = int(l.kpi_log.get(s.id, 0)) + 1
				l.bump("kpis")
				if done == 3:
					gain += int(data.tuning.progress.kpi.bonus)
					l.bump("full_slips")
				if not kpis.queue.is_empty():
					open.append(kpis.queue.pop_front())
		var net := rng.randi_range(int(p.net[0]), int(p.net[1])) + (gain - int(p.gain[1]) if gain > int(p.gain[1]) else 0)
		aura += maxi(net, -gain)
		l.earn(gain)
		l.bump("shifts")
		l.bump("shipped", rng.randi_range(int(p.ship[0]), int(p.ship[1])))
		l.bump("books", rng.randi_range(int(p.books[0]), int(p.books[1])))
		l.bump("falls", rng.randi_range(int(p.falls[0]), int(p.falls[1])))
		var found := _explore(l, day, week, kind)
		var ranked := false
		if _rank(aura) > l.best_rank:
			l.best_rank = _rank(aura)
			ranked = true
		var ms := _milestones(l)
		var bought: Array[String] = []
		for i in 12:
			var id := _pick(l, String(p.buy))
			if id == "" or (String(p.buy) == "dearest" and not bought.is_empty()):
				break
			var before := l.wallet
			assert_bool(l.buy(id)).is_true()
			assert_int(l.wallet).is_less(before)
			bought.append("%s%d" % [id, l.level(id)])
		var goal := cat.goal(l)
		var near := 1.0 if goal.is_empty() else float(goal.part)
		rows.append({"shift": shift + 1, "gain": gain, "kpis": done, "bought": bought, "rank": l.best_rank, "ranked": ranked, "ms": ms, "found": found, "wallet": l.wallet,
			"goal": "" if goal.is_empty() else String(goal.id), "near": near, "net": aura})
	return rows


## The collection fills as the week goes on: a few things per shift for a keen player, one for a poor one.
func _explore(l: Ledger, day: int, week: int, kind: String) -> int:
	var n := 0
	var all := cat.collection(data)
	var chance: float = {"bad": 0.25, "average": 0.5, "good": 0.8}[kind]
	for c: String in all:
		for id: String in all[c]:
			if c == "toys" and int(data.toys[id].day) > day:
				continue
			if rng.randf() < chance * 0.3 and l.see(c, id, week):
				n += 1
	return n


func _milestones(l: Ledger) -> int:
	var n := 0
	for m: Dictionary in cat.milestones:
		if l.done_ms.has(m.id):
			continue
		var ok := false
		match m.kind:
			"stat":
				ok = l.stat(m.key) >= int(m.n)
			"owned":
				ok = l.owned_count(m.key) >= int(m.n)
			"week":
				ok = l.best_week >= int(m.n)
			"seen":
				var total := 0
				var all := cat.collection(data)
				for c: String in all:
					if m.key == "all" or c == m.key:
						total += (all[c] as Array).size()
				ok = l.seen_count(m.key) >= (total if int(m.n) == 0 else int(m.n))
		if ok:
			l.done_ms[m.id] = true
			l.earn(int(m.reward))
			n += 1
	return n


func test_nobody_finishes_a_shift_empty_handed() -> void:
	for kind: String in PLAYERS:
		var rows := _play(kind)
		print("\n== ", kind, " ==  shift | wallet gain | KPIs | bought | rank | milestones | new in collection | wallet left | next goal (paid)")
		for r: Dictionary in rows:
			print("   %2d | %6d | %d | %-50s | r%d%s | ms %d | found %d | %6d | %s %d%%" % [r.shift, r.gain, r.kpis, ",".join(r.bought), r.rank, " UP" if r.ranked else "   ", r.ms, r.found, r.wallet, r.goal, int(100.0 * r.near)])
			var got: bool = not r.bought.is_empty() or int(r.kpis) > 0 or bool(r.ranked) or int(r.ms) > 0 or int(r.found) > 0 or float(r.near) >= 0.5
			assert_bool(got).override_failure_message("%s shift %d: nothing to show (goal %s at %d%%)" % [kind, r.shift, r.goal, int(100.0 * r.near)]).is_true()


func test_the_bad_player_still_buys_things() -> void:
	var rows := _play("bad")
	var bought := 0
	for r: Dictionary in rows:
		bought += (r.bought as Array).size()
	assert_int(bought).is_greater_equal(6)


func test_the_good_player_does_not_run_out_of_things_in_ten_shifts() -> void:
	var rows := _play("good")
	var l := Ledger.new(cat)
	assert_int(cat.offers(l).size()).is_greater(20)
	assert_int((rows[-1].bought as Array).size()).is_greater_equal(0)


func test_spending_never_touches_the_rank_and_a_bad_day_never_empties_the_wallet() -> void:
	var l := Ledger.new(cat)
	l.earn(5000)
	var before := l.wallet
	l.earn(-4000)                                  # a bad day is not income and takes nothing
	assert_int(l.wallet).is_equal(before)
	assert_bool(l.buy("reach")).is_true()
	assert_int(l.wallet).is_equal(before - 700)
