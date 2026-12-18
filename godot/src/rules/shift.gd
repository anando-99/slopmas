class_name Shift
extends RefCounted
## One working day: clock, quota, the memo and HR's goalposts. No nodes, no physics. Design: shift-and-quota.md, hr-memos.md

signal state_changed(state: State)
signal memo_issued(memo: Dictionary)
signal quota_raised(quota: int)
signal last_call
signal counted

enum State { BRIEFING, WORKING, REVIEW }

var state := State.BRIEFING
var number := 0                 ## how many shifts have been started
var elapsed := 0.0
var quota := 0
var stats := {}
var memo := {}                  ## the memo on the wall, {} before it arrives
var memo_age := 0.0

var _t: Dictionary
var _memos: Array
var _bag: Array = []
var _rng: RandomNumberGenerator
var _raised := false
var _called := false


func _init(data: GameData, rng: RandomNumberGenerator) -> void:
	_t = data.tuning.shift
	_memos = data.memos
	_rng = rng
	_reset()


func _reset() -> void:
	elapsed = 0.0
	quota = mini(int(_t.quota_first) + number, int(_t.quota_max))
	stats = {"accepted": 0, "book": 0, "rejected": 0, "glue": 0, "wasted": 0, "dropped": 0}
	memo = {}
	memo_age = 0.0
	_raised = false
	_called = false


func progress() -> float:
	return clampf(elapsed / float(_t.length), 0.0, 1.0)


func time_left() -> float:
	return maxf(0.0, float(_t.length) - elapsed)


## Workday clock: 9:00 to 17:00.
func clock_text() -> String:
	var minutes := int(540.0 + progress() * 480.0)
	return "%d:%02d" % [minutes / 60, minutes % 60]


## Briefing -> Working.
func clock_in() -> void:
	if state == State.BRIEFING:
		number += 1
		_go(State.WORKING)


## Review -> Briefing, with a fresh day.
func next_day() -> void:
	if state == State.REVIEW:
		_reset()
		_go(State.BRIEFING)


func tick(delta: float) -> void:
	if state != State.WORKING:
		return
	elapsed += delta
	if not memo.is_empty():
		memo_age += delta
	elif progress() >= _t.memo_at:
		memo = _draw_memo()
		memo_issued.emit(memo)
	if not _called and time_left() <= _t.last_call:
		_called = true
		last_call.emit()
	if time_left() <= 0.0:
		_go(State.REVIEW)


## The memo presents are judged by: none until its grace period is over.
func rule_in_force() -> Dictionary:
	return memo if memo_age >= _t.memo_grace else {}


func record(verdict: StringName) -> void:
	if verdict == Inspection.REJECTED:
		stats.rejected += 1
	else:
		stats.accepted += 1
		if verdict == Inspection.BOOK:
			stats.book += 1
		if stats.accepted >= quota and not _raised and time_left() > _t.raise_min_left:
			_raised = true
			quota += 1
			quota_raised.emit(quota)
	counted.emit()


func _draw_memo() -> Dictionary:
	if _bag.is_empty():
		_bag = _memos.duplicate()
	return _bag.pop_at(_rng.randi_range(0, _bag.size() - 1))


func _go(to: State) -> void:
	state = to
	state_changed.emit(to)
