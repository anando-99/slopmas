class_name Career
extends RefCounted
## The working week: which day it is, write-ups, the Coal Mine and how it ends. No nodes. Design: design/gdd/work-week.md

enum Next { DAY, MINE, ENDING }

var day := 0                       ## 0 is Monday
var week := 0
var writeups := 0
var mine := false                  ## the next shift is a punishment shift
var mines := 0                     ## mine shifts this week
var aura := 0
var shipped := 0
var _t: Dictionary


func _init(data: GameData) -> void:
	_t = data.tuning.career


## Book a finished shift and say what comes next.
func finish(stats: Dictionary, quota: int) -> Next:
	if mine:
		mine = false
		mines += 1
		writeups = 0
	else:
		shipped += int(stats.accepted)
		writeups += int(stats.accepted < quota)
		day += 1
		if writeups >= int(_t.max_writeups):
			mine = true
			return Next.MINE
	return Next.ENDING if day >= int(_t.days) else Next.DAY


func ending() -> String:
	if mines > 0:
		return "FIRED"
	return "PROMOTED" if writeups == 0 else "SURVIVED"


func new_week() -> void:
	week += 1
	day = 0
	writeups = 0
	mines = 0
	mine = false


func to_dict() -> Dictionary:
	return {"day": day, "week": week, "writeups": writeups, "mine": mine, "mines": mines, "aura": aura, "shipped": shipped}


## A save file can hold anything, so every number is forced into range.
func from_dict(d: Dictionary) -> void:
	day = clampi(_int(d, "day"), 0, int(_t.days) - 1)
	week = clampi(_int(d, "week"), 0, 999)
	writeups = clampi(_int(d, "writeups"), 0, int(_t.max_writeups))
	mines = clampi(_int(d, "mines"), 0, 99)
	mine = d.get("mine") is bool and d.mine
	if mine:                       # a mine shift can follow the last day
		day = clampi(_int(d, "day"), 0, int(_t.days))
	aura = _int(d, "aura")
	shipped = maxi(0, _int(d, "shipped"))


static func _int(d: Dictionary, key: String) -> int:
	var v: Variant = d.get(key, 0)
	return int(clampf(v, -1e9, 1e9)) if v is float or v is int else 0


func save(path: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_error("Can't save: %s" % error_string(FileAccess.get_open_error()))
		return
	f.store_string(JSON.stringify(to_dict()))


## False when there is no usable save.
func load_from(path: String) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not d is Dictionary:
		return false
	from_dict(d)
	return true
