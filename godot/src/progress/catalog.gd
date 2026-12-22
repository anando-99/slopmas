class_name Catalog
extends RefCounted
## The HR catalogue as data: what exists, what it costs, what unlocks it. No nodes. Design: design/gdd/progression.md

var items := {}                    ## id -> item dictionary, in catalogue order
var order: Array[String] = []
var milestones: Array = []
var cfg: Dictionary


func _init(tuning: Dictionary) -> void:
	cfg = tuning.progress
	for it: Dictionary in cfg.items:
		items[it.id] = it
		order.append(it.id)
	milestones = cfg.milestones


func has(id: String) -> bool:
	return items.has(id)


func levels(id: String) -> Array:
	return items[id].levels


func kind(id: String) -> String:
	return items[id].kind


## A level's price; the cheapest thing in the catalogue is 150.
func price(id: String, level: int) -> int:
	return int(items[id].levels[level - 1].price)


func shop_ids() -> Array[String]:
	var out: Array[String] = []
	for id in order:
		if items[id].kind != "gift":
			out.append(id)
	return out


## What stands between the player and `level` of `id`: {} when nothing does. Keys: rank, week, ms, need.
func locks(id: String, level: int, l: Ledger) -> Dictionary:
	var c: Dictionary = items[id].levels[level - 1]
	var out := {}
	if int(c.get("rank", 0)) > l.best_rank:
		out.rank = int(c.rank)
	if int(c.get("week", 0)) > l.best_week:
		out.week = int(c.week)
	if c.has("ms") and not l.done_ms.has(c.ms):
		out.ms = String(c.ms)
	if c.has("need") and l.level(String(c.need)) < 1:
		out.need = String(c.need)
	if level > 1 and l.level(id) < level - 1:
		out.need = id                      # the previous level comes first
	return out


## The level that would be bought next, 0 when maxed.
func next_level(id: String, l: Ledger) -> int:
	var n := l.level(id) + 1
	return n if n <= items[id].levels.size() else 0


## Can be bought right now, ignoring money.
func open(id: String, l: Ledger) -> bool:
	var n := next_level(id, l)
	return n > 0 and items[id].kind != "gift" and locks(id, n, l).is_empty()


## Everything that can be bought now, cheapest first.
func offers(l: Ledger) -> Array[String]:
	var out: Array[String] = []
	for id in shop_ids():
		if open(id, l):
			out.append(id)
	out.sort_custom(func(a: String, b: String) -> bool: return price(a, next_level(a, l)) < price(b, next_level(b, l)))
	return out


## Locked items: those with a next level that is not open yet, cheapest lock first.
func teasers(l: Ledger) -> Array[String]:
	var out: Array[String] = []
	for id in shop_ids():
		var n := next_level(id, l)
		if n > 0 and not locks(id, n, l).is_empty():
			out.append(id)
	return out


## The thing to save for: the cheapest open offer. {} when the shelf is bare.
func goal(l: Ledger) -> Dictionary:
	var o := offers(l)
	if o.is_empty():
		return {}
	var id := o[0]
	var p := price(id, next_level(id, l))
	return {"id": id, "price": p, "part": clampf(float(l.wallet) / float(p), 0.0, 1.0), "need": maxi(0, p - l.wallet)}


## Items (or levels) that open at exactly this rank, and the workshop gift for it.
func rank_news(rank: int) -> Dictionary:
	var new_items: Array[String] = []
	var gift := ""
	for id in order:
		var it: Dictionary = items[id]
		if it.kind == "gift":
			if int(it.rank) == rank:
				gift = id
			continue
		for i in it.levels.size():
			if int(it.levels[i].get("rank", 0)) == rank:
				new_items.append(id)
				break
	return {"items": new_items, "gift": gift}


## Everything a tool item does at its owned level: {"magic.reach": 0.5, "slipper_uses": 1, ...}.
func effect(id: String, level: int) -> Dictionary:
	return items[id].levels[level - 1].get("fx", {}) if level > 0 else {}


## Every tuning key any tool touches, so the base values can be remembered before the first change.
func tuned_keys() -> Array[String]:
	var out: Array[String] = []
	for id in order:
		for lv: Dictionary in items[id].levels:
			for k: String in lv.get("fx", {}):
				if "." in k and not out.has(k):
					out.append(k)
	return out


static func _t(key: String) -> String:
	return TranslationServer.translate(key)


## The lock as words for the teaser shelf.
func lock_text(lock: Dictionary) -> String:
	if lock.has("ms"):
		return _t("PG_BR_LOCKED_MS").format({"name": _t("PG_M_" + String(lock.ms))})
	if lock.has("rank"):
		return _t("PG_BR_LOCKED_RANK").format({"n": lock.rank, "name": _t("AURA_RANK_%d" % int(lock.rank))})
	if lock.has("week"):
		return _t("PG_BR_LOCKED_WEEK").format({"n": int(lock.week) + 1})
	if lock.has("need"):
		return _t("PG_BR_LOCKED_NEED").format({"name": _t("PG_I_" + String(lock.need))})
	return ""


## Which toys, junk parts, villains, memos and incidents there are to find: category -> ids.
func collection(data: GameData) -> Dictionary:
	var out := {}
	out.toys = data.toys.keys()
	out.presents = data.toys.keys()
	out.junk = data.parts.keys().filter(func(id: String) -> bool: return data.parts[id].get("junk", false))
	out.villains = ["krampus", "humbug", "cat", "mari"]
	out.memos = data.memos.map(func(m: Dictionary) -> String: return String(m.id))
	out.incidents = cfg.incidents.duplicate()
	return out
