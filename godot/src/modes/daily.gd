class_name Daily
extends RefCounted
## The shift of the day: one challenge per calendar day, worked out from the date alone (no network, same for everyone).
## The first week has one twist, after that two. Design: design/gdd/modes.md

const DAY := 86400


## "2026-12-21" in local time.
static func today() -> String:
	var d := Time.get_date_dict_from_system()
	return "%04d-%02d-%02d" % [d.year, d.month, d.day]


static func valid(date: String) -> bool:
	var p := date.split("-")
	if p.size() != 3 or not (p[0].is_valid_int() and p[1].is_valid_int() and p[2].is_valid_int()) or date.length() != 10:
		return false
	return int(p[0]) >= 2020 and int(p[0]) < 2200 and int(p[1]) >= 1 and int(p[1]) <= 12 and int(p[2]) >= 1 and int(p[2]) <= 31


## Days since 1970, from the date text only.
static func index(date: String) -> int:
	var p := date.split("-")
	return int(Time.get_unix_time_from_datetime_dict({"year": int(p[0]), "month": int(p[1]), "day": int(p[2]), "hour": 12, "minute": 0, "second": 0}) / DAY)


static func date_of(idx: int) -> String:
	var d := Time.get_date_dict_from_unix_time(idx * DAY + DAY / 2)
	return "%04d-%02d-%02d" % [d.year, d.month, d.day]


static func weekday(date: String) -> int:
	return Time.get_date_dict_from_unix_time(index(date) * DAY + DAY / 2).weekday


## The shift for a date: {date, number, seed, twists: [id], goal: {type, n}, seconds}. `t` is tuning.modes.
static func make(date: String, t: Dictionary) -> Dictionary:
	var idx := index(date)
	var number := idx - index(t.daily.epoch) + 1
	var rng := RandomNumberGenerator.new()
	rng.seed = (idx + 1) * 2654435761 + 40503
	var twists: Array = t.twists.duplicate()
	var first: Dictionary = twists.pop_at(rng.randi_range(0, twists.size() - 1))
	var picked: Array[String] = [first.id]
	if number > int(t.daily.single_days):
		var rest := twists.filter(func(w: Dictionary) -> bool: return w.group != first.group)
		picked.append(rest[rng.randi_range(0, rest.size() - 1)].id)
	var goals: Array = t.daily.easy if number <= int(t.daily.single_days) else t.daily.goals
	var goal: Dictionary = goals[rng.randi_range(0, goals.size() - 1)]
	for id: String in picked:
		if t.daily.prefer.has(id) and number > int(t.daily.single_days):
			goal = t.daily.prefer[id]
	var step := int(goal.get("step", 1))
	var n := int(goal.min) + step * rng.randi_range(0, (int(goal.max) - int(goal.min)) / step)
	return {"date": date, "number": number, "seed": int(rng.randi()), "twists": picked, "goal": {"type": goal.type, "n": n}, "seconds": float(t.daily.seconds)}


## Did the shift reach its goal? `s`: shipped, perfect, rejected, aura.
static func met(goal: Dictionary, s: Dictionary) -> bool:
	match goal.type:
		"ship":
			return int(s.shipped) >= int(goal.n)
		"perfect":
			return int(s.perfect) >= int(goal.n)
		"clean":
			return int(s.shipped) >= int(goal.n) and int(s.rejected) == 0
		"aura":
			return int(s.aura) >= int(goal.n)
	return false


## How far along, as numbers for "a / b".
static func progress(goal: Dictionary, s: Dictionary) -> Array[int]:
	var a := {"ship": s.shipped, "perfect": s.perfect, "clean": s.shipped, "aura": s.aura}.get(goal.type, 0) as int
	return [clampi(a, 0, 999999999), int(goal.n)]


## The text to share: a title, the verdict, one square per present (green perfect, yellow fine, red rejected), the time. No names, no twist, no spoilers.
static func share(day: Dictionary, grid: String, met_goal: bool, left: int, title: String, goal_met: String, goal_miss: String, time_text: String) -> String:
	var rows := PackedStringArray([title.format({"n": day.number}), "%s %s" % ["✅" if met_goal else "❌", goal_met if met_goal else goal_miss]])
	if grid != "":
		rows.append(grid)
	rows.append("⏱ " + time_text)
	return "\n".join(rows)


## 🟩 perfect, 🟨 accepted, 🟥 rejected. At most 12 squares.
static func squares(seq: String) -> String:
	var out := ""
	for c in seq.substr(0, 12):
		out += {"B": "🟩", "C": "🟨", "R": "🟥"}.get(c, "")
	return out
