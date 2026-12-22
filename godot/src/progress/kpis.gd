class_name Kpis
extends RefCounted
## Three small personal targets per shift, drawn from a pool that fits the day and what the player owns, plus a short queue so there is
## always one within reach. Pure bookkeeping: Progress feeds it the news. Design: design/gdd/progression.md

const TIERS := ["easy", "tricky", "silly"]

var pool: Array
var active: Array[Dictionary] = []     ## what is on the slip now, at most `slots`
var queue: Array[Dictionary] = []      ## waiting to slide in
var finished := 0                      ## stamped this shift
var bonus_due := 0                     ## full slips not yet paid
var _cfg: Dictionary
var _t: Dictionary
var _day := 0


func _init(tuning: Dictionary) -> void:
	_cfg = tuning.progress
	_t = _cfg.kpi
	pool = _cfg.kpis


func by_id(id: String) -> Dictionary:
	for d: Dictionary in pool:
		if d.id == id:
			return d
	return {}


## Could this one turn up today? `ctx`: day, toys (ids available today), villains (visits today), owned (id -> level).
func can(d: Dictionary, ctx: Dictionary) -> bool:
	if int(d.get("day", 0)) > int(ctx.day):
		return false
	if d.has("toy") and not (ctx.toys as Array).has(d.toy):
		return false
	var needs := String(d.get("needs", ""))
	if needs == "villain_any" and int(ctx.villains) < 1:
		return false
	if needs == "villain_all" and int(ctx.villains) < 4:
		return false
	if d.has("tool") and int((ctx.owned as Dictionary).get(d.tool, 0)) < 1:
		return false
	return true


## The target for today: `n` may be one number or one per day.
func target(d: Dictionary, day: int) -> int:
	var n: Variant = d.get("n", 1)
	return int(n[mini(day, n.size() - 1)]) if n is Array else int(n)


func _secs(d: Dictionary, day: int) -> float:
	var s: Variant = d.get("secs", 0)
	return float(s[mini(day, s.size() - 1)]) if s is Array else float(s)


## Pick today's slip and queue. `recent` are ids to avoid, `log` is how often each was done (rarer ones are likelier).
func begin(ctx: Dictionary, recent: Array, log: Dictionary, rng: RandomNumberGenerator) -> void:
	_day = int(ctx.day)
	active.clear()
	queue.clear()
	finished = 0
	bonus_due = 0
	var taken: Array[String] = []
	var groups: Array[String] = []
	var passive := 0
	var order: Array = TIERS.duplicate()
	order.append_array(["easy", "silly", "tricky"])
	for i in order.size():
		var pick := _pick(String(order[i]), ctx, recent, log, rng, taken, groups, i >= 3, passive)
		if pick.is_empty():
			continue
		taken.append(pick.id)
		if pick.has("group"):
			groups.append(pick.group)
		passive += int(pick.get("kind", "") == "end")
		(active if i < 3 else queue).append(_make(pick))


func _pick(tier: String, ctx: Dictionary, recent: Array, log: Dictionary, rng: RandomNumberGenerator, taken: Array[String], groups: Array[String], queued: bool, passive: int) -> Dictionary:
	var options: Array[Dictionary] = []
	var weights: Array[float] = []
	var fresh := true
	for pass_i in 2:                   # second pass ignores `recent` when the pool is too small to avoid it
		for d: Dictionary in pool:
			if d.tier != tier or taken.has(d.id) or not can(d, ctx):
				continue
			if d.has("group") and groups.has(d.group):
				continue
			if d.get("kind", "") == "end" and (passive >= 1 or queued):
				continue
			if fresh and recent.has(d.id):
				continue
			options.append(d)
			var w := 1.0 / (1.0 + float(log.get(d.id, 0)))
			if d.has("tool"):
				w *= 3.0                      # fitting what the player has bought
			weights.append(w)
		if not options.is_empty():
			break
		fresh = false
	if options.is_empty():
		return {}
	var total := 0.0
	for w in weights:
		total += w
	var r := rng.randf() * total
	for i in options.size():
		r -= weights[i]
		if r <= 0.0:
			return options[i]
	return options[-1]


func _make(d: Dictionary) -> Dictionary:
	return {"id": d.id, "def": d, "n": target(d, _day), "have": 0.0, "done": false, "void": false, "t": 0.0, "seen": {}, "secs": _secs(d, _day)}


## Slide the next one in when something on the slip is done or withdrawn.
func refill() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	active = active.filter(func(s: Dictionary) -> bool: return not s.done and not s.void)
	while active.size() < int(_t.slots) and not queue.is_empty():
		var s: Dictionary = queue.pop_front()
		active.append(s)
		out.append(s)
	return out


func evs(d: Dictionary) -> Array:
	var e: Variant = d.get("ev", [])
	return e if e is Array else [e]


func _match(d: Dictionary, what: StringName, info: Dictionary, live: Dictionary) -> bool:
	if not evs(d).has(String(what)):
		return false
	for k: String in d.get("flag", {}):
		if info.get(k) != d.flag[k]:
			return false
	for k: String in d.get("min", {}):
		if float(info.get(k, 0)) < float(d.min[k]):
			return false
	if d.has("part") and info.get("part_id", "") != d.part:
		return false
	if d.has("hit_with") and info.get("hit_id", "") != d.hit_with:
		return false
	if d.has("ship") and info.get("toy", "") != d.ship:
		return false
	if d.has("early") and float(live.elapsed) > float(d.early):
		return false
	if d.get("late", false) and not live.late:
		return false
	if d.get("memo", false) and not live.memo:
		return false
	if d.get("buzz", false) and not live.buzz:
		return false
	return true


## One piece of news. Returns the KPIs it finished. `live`: elapsed, late, memo, buzz, accepted, quota, left.
func note(what: StringName, info: Dictionary, live: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for s: Dictionary in active:
		if s.done or s.void:
			continue
		var d: Dictionary = s.def
		match d.get("kind", "count"):
			"streak":
				if (d.get("reset", []) as Array).has(String(what)):
					s.have = 0.0
				elif _match(d, what, info, live):
					s.have += 1.0
			"distinct":
				if _match(d, what, info, live):
					s.seen[str(info.get(d.key, ""))] = true
					s.have = float(s.seen.size())
			"calm":
				if what == StringName(d.ev):
					s.t = 0.0
					s.have = 0.0
			"quota":
				if what == &"counted":
					_quota(s, live)
			"end", "combo":
				pass
			_:
				if _match(d, what, info, live):
					s.have += float(info.get("sum", 1.0)) if d.has("sum") else 1.0
		_settle(s, out)
	return out


## Time passes (only while working).
func tick(delta: float, combo: int, live: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for s: Dictionary in active:
		if s.done or s.void:
			continue
		var d: Dictionary = s.def
		match d.get("kind", "count"):
			"calm":
				s.t += delta
				s.have = s.t
			"combo":
				s.have = maxf(float(s.have), float(combo))
			"quota":
				_quota(s, live)
			_:
				if d.has("early") and float(live.elapsed) > float(d.early) and s.have < s.n:
					s.void = true
		_settle(s, out)
	return out


func _quota(s: Dictionary, live: Dictionary) -> void:
	if int(live.accepted) >= int(live.quota):
		if float(live.left) >= float(s.secs):
			s.have = float(s.n)
		else:
			s.void = true
	elif float(live.left) < float(s.secs):
		s.void = true


func _settle(s: Dictionary, out: Array[Dictionary]) -> void:
	var d: Dictionary = s.def
	if s.done or s.void or d.get("kind", "") == "end":
		return
	var need := float(s.secs) if d.get("kind", "") == "calm" else float(s.n)
	if float(s.have) >= need:
		_stamp(s, out)


func _stamp(s: Dictionary, out: Array[Dictionary]) -> void:
	s.done = true
	finished += 1
	if finished == int(_t.slots) or finished == 2 * int(_t.slots):
		bonus_due += 1
	out.append(s)


## The shift is over: passive KPIs settle. `stats` are the shift's numbers.
func finish(stats: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for s: Dictionary in active:
		var d: Dictionary = s.def
		if s.done or s.void or d.get("kind", "") != "end":
			continue
		if float(stats.get(d.stat, 0)) <= float(d.max):
			_stamp(s, out)
	return out


## An end KPI whose number is already past its limit can no longer be achieved: withdraw it.
func check_end(stats: Dictionary) -> bool:
	var changed := false
	for s: Dictionary in active:
		var d: Dictionary = s.def
		if d.get("kind", "") == "end" and not s.done and not s.void and float(stats.get(d.stat, 0)) > float(d.max):
			s.void = true
			changed = true
	return changed


func pay(s: Dictionary) -> int:
	return int((_t.tier_pay as Dictionary)[s.def.tier])


## How far along, as a number between 0 and 1.
func part(s: Dictionary) -> float:
	var d: Dictionary = s.def
	if d.get("kind", "") == "calm":
		return clampf(float(s.have) / maxf(float(s.secs), 1.0), 0.0, 1.0)
	if d.get("kind", "") == "end":
		return 0.0
	if d.get("kind", "") == "quota":
		return 1.0 if s.done else 0.0
	return clampf(float(s.have) / maxf(float(s.n), 1.0), 0.0, 1.0)


## "2 / 5", "41 / 60 s", or "" when a number would say nothing.
func progress_text(s: Dictionary) -> String:
	var d: Dictionary = s.def
	match d.get("kind", "count"):
		"calm":
			return TranslationServer.translate("PG_KS_TIMER").format({"a": int(s.have), "b": int(s.secs)})
		"end", "quota":
			return ""
	if s.n <= 1:
		return ""
	return "%d / %d" % [mini(int(s.have), int(s.n)), int(s.n)]
