class_name Ledger
extends RefCounted
## What the player owns and has done, across weeks and careers: the wallet, the catalogue, lifetime numbers, the collection and
## milestones. A separate wallet means spending never touches the rank. No nodes. Design: design/gdd/progression.md

var wallet := 0                    ## aura you can spend; only ever goes up by earning and down by buying
var owned := {}                    ## item id -> level
var worn := {}                     ## slot -> item id; "" is nothing
var hidden := {}                   ## workshop item id -> true when switched off
var best_rank := 0                 ## the highest aura rank ever reached: rank unlocks never go away
var best_week := 0
var celebrated := 0                ## the highest rank whose ceremony was shown
var first_week := -1
var stats := {}                    ## lifetime numbers
var seen := {}                     ## "category:id" -> {"w": week first seen, "n": times}
var done_ms := {}                  ## milestone id -> true
var kpi_log := {}                  ## KPI id -> times achieved
var recent: Array = []             ## the last KPI ids, so the next slip is not the same one
var intro := 0                     ## which first-time notes were shown
var _cat: Catalog


func _init(catalog: Catalog) -> void:
	_cat = catalog


static func path_for(save_path: String) -> String:
	return save_path.get_basename() + ".progress.json"


func level(id: String) -> int:
	return int(owned.get(id, 0))


func stat(key: String) -> int:
	return int(stats.get(key, 0))


## Was this first-time note shown before? Marks it shown either way.
func noted(bit: int) -> bool:
	var was := (intro >> bit) & 1 == 1
	intro |= 1 << bit
	return was


func bump(key: String, n := 1) -> void:
	stats[key] = mini(stat(key) + n, 1000000000)


func best(key: String, v: int) -> void:
	stats[key] = maxi(stat(key), v)


## Aura earned: it counts up the wallet. Nothing ever takes it away except spending it.
func earn(n: int) -> void:
	if n <= 0:
		return
	wallet = mini(wallet + n, 1000000000)
	bump("earned", n)


## True the first time. `week` is when it happened.
func see(cat: String, id: String, week: int) -> bool:
	var k := cat + ":" + id
	if seen.has(k):
		seen[k].n = mini(int(seen[k].n) + 1, 1000000)
		return false
	seen[k] = {"w": week, "n": 1}
	return true


func seen_count(cat: String) -> int:
	var n := 0
	for k: String in seen:
		if cat == "all" or k.begins_with(cat + ":"):
			n += 1
	return n


func owned_count(kind: String) -> int:
	var n := 0
	for id: String in owned:
		if _cat.has(id) and _cat.kind(id) == kind:
			n += 1
	return n


## Buy the next level of an item. False when it is locked, maxed or too dear. Nothing changes then.
func buy(id: String) -> bool:
	if not _cat.open(id, self):
		return false
	var n := _cat.next_level(id, self)
	var p := _cat.price(id, n)
	if p > wallet:
		return false
	wallet -= p
	owned[id] = n
	bump("spent", p)
	bump("purchases")
	if _cat.items[id].kind == "look" and n == 1:
		var slot := String(_cat.items[id].get("slot", ""))
		if slot != "" and slot != "room":
			worn[slot] = id
	return true


## Hand over something for free (rank gifts).
func give(id: String) -> void:
	owned[id] = maxi(level(id), 1)


func to_dict() -> Dictionary:
	return {"version": 1, "wallet": wallet, "owned": owned, "worn": worn, "hidden": hidden, "best_rank": best_rank, "best_week": best_week,
		"celebrated": celebrated, "first_week": first_week, "stats": stats, "seen": seen, "ms": done_ms, "kpis": kpi_log, "recent": recent, "intro": intro}


func save(path: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(to_dict()))


## A file can hold anything: unknown ids, wrong types and silly numbers are dropped. Returns false when there was nothing usable.
func load_from(path: String) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not d is Dictionary:
		return false
	wallet = _num(d.get("wallet"), 0, 1000000000)
	best_rank = _num(d.get("best_rank"), 0, 20)
	best_week = _num(d.get("best_week"), 0, 9999)
	celebrated = _num(d.get("celebrated"), 0, 20)
	first_week = _num(d.get("first_week"), -1, 9999)
	intro = _num(d.get("intro"), 0, 1023)
	owned = {}
	if d.get("owned") is Dictionary:
		for id: Variant in d.owned:
			if id is String and _cat.has(id):
				var n := _num(d.owned[id], 0, _cat.levels(id).size())
				if n > 0:
					owned[id] = n
	worn = {}
	if d.get("worn") is Dictionary:
		for slot: Variant in d.worn:
			var id: Variant = d.worn[slot]
			if slot is String and id is String and (id == "" or (owned.has(id) and String(_cat.items[id].get("slot", "")) == slot)):
				worn[slot] = id
	hidden = {}
	if d.get("hidden") is Dictionary:
		for id: Variant in d.hidden:
			if id is String and owned.has(id):
				hidden[id] = true
	stats = {}
	if d.get("stats") is Dictionary:
		for k: Variant in d.stats:
			if k is String and (d.stats[k] is float or d.stats[k] is int):
				stats[k] = _num(d.stats[k], 0, 1000000000)
	seen = {}
	if d.get("seen") is Dictionary:
		for k: Variant in d.seen:
			var v: Variant = d.seen[k]
			if k is String and ":" in k and v is Dictionary:
				seen[k] = {"w": _num(v.get("w"), 0, 9999), "n": maxi(1, _num(v.get("n"), 1, 1000000))}
	done_ms = {}
	if d.get("ms") is Dictionary:
		for id: Variant in d.ms:
			if id is String and _cat.milestones.any(func(m: Dictionary) -> bool: return m.id == id):
				done_ms[id] = true
	kpi_log = {}
	if d.get("kpis") is Dictionary:
		for id: Variant in d.kpis:
			if id is String and _cat.cfg.kpis.any(func(k: Dictionary) -> bool: return k.id == id):
				kpi_log[id] = _num(d.kpis[id], 1, 1000000)
	recent = []
	if d.get("recent") is Array:
		for id: Variant in d.recent:
			if id is String and recent.size() < 12:
				recent.append(id)
	return true


static func _num(v: Variant, lo: int, hi: int) -> int:
	return clampi(int(v), lo, hi) if v is float or v is int else lo
