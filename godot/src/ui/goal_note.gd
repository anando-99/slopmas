class_name GoalNote
extends RefCounted
## What the sticky note says right now, worked out from the workshop. `read` looks, `say` decides, so the words can be tested
## without a workshop. Design: design/gdd/ui-style.md

static func _t(key: String) -> String:
	return TranslationServer.translate(key)


static func _name(id: String) -> String:
	return id.replace("_", " ")


## A plain description of the room: the first thing worth doing wins in `say`.
static func read(main: Main) -> Dictionary:
	var s := main.shift
	var out := {"state": s.state, "mine": s.mine, "left": maxi(0, s.quota - int(s.stats.accepted)), "secs": s.time_left(), "memo": "",
		"present": "", "taping": "", "paper": "", "wrap": "", "toy": "", "part": "", "held": ""}
	if not s.memo.is_empty():
		out.memo = _t("MEMO_%s_SHORT" % s.memo.id)
	if main.wrapping.holding():
		out.taping = _name(main.wrapping.toy.root().toy) if is_instance_valid(main.wrapping.toy) else "toy"
	elif is_instance_valid(main.wrapping.toy) and not main.wrapping.toy.root().is_present():
		out.paper = _name(main.wrapping.toy.root().toy)
	if is_instance_valid(main.magic.held):
		out.held = main.magic.held.id
	for p: Part in main.get_tree().get_nodes_in_group(&"parts"):
		if p.is_queued_for_deletion() or p.hinged_to != null or not p.is_inside_tree():
			continue
		if p.is_present():
			out.present = _name(str(p.sealed_facts.get("toy", "toy")))
		elif p.toy != "" and not p.covered:
			var missing: Dictionary = p.facts().missing
			if missing.is_empty():
				out.wrap = _name(p.toy)
			elif out.toy == "":
				out.toy = _name(p.toy)
				out.part = _t("PART_" + str(missing.keys()[0]))
	return out


## Head (small, typed) and body (big) of the note. An empty head means "right now".
static func say(s: Dictionary) -> Array[String]:
	var left: int = s.left
	if s.state != Shift.State.WORKING:
		return [_t("UI_GOAL_HEAD_NOW"), _t("UI_GOAL_PUNCH")]
	var now := _t("UI_GOAL_HEAD_NOW")
	if s.mine:
		return [now, _t("UI_GOAL_MINE").format({"n": left}) if left > 0 else _t("UI_GOAL_DONE")]
	if s.present != "":
		return [now, _t("UI_GOAL_PRESENT").format({"toy": s.present})]
	if s.taping != "":
		return [now, _t("UI_GOAL_TAPE").format({"toy": s.taping})]
	if s.paper != "":
		return [now, _t("UI_GOAL_STAMP").format({"toy": s.paper})]
	if s.wrap != "":
		return [now, _t("UI_GOAL_WRAP").format({"toy": s.wrap})]
	if s.toy != "":
		return [now, _t("UI_GOAL_MISSING").format({"toy": s.toy, "part": s.part})]
	if s.held != "":
		return [now, _t("UI_GOAL_HOLD")]
	if left <= 0:
		return [now, _t("UI_GOAL_DONE")]
	if s.secs <= 30.0:
		return [now, _t("UI_GOAL_HURRY").format({"n": left})]
	if s.memo != "":
		return [now, _t("UI_GOAL_START_MEMO").format({"memo": s.memo})]
	return [now, _t("UI_GOAL_START") if left > 1 else _t("UI_GOAL_START_LAST")]


## The small line under the note: how many presents are still owed.
static func foot(s: Dictionary) -> String:
	if s.state != Shift.State.WORKING:
		return ""
	var left: int = s.left
	return _t("UI_GOAL_FOOT_DONE") if left <= 0 else _t("UI_GOAL_FOOT").format({"n": left, "w": _t("UI_PRESENT_1") if left == 1 else _t("UI_PRESENT_N")})
