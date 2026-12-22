class_name Inspection
extends RefCounted
## Turns the facts about a shipped object into a verdict. Pure functions. Design: design/gdd/inspection.md

const BOOK := &"BOOK"
const COMPLIANT := &"COMPLIANT"
const REJECTED := &"REJECTED"


## Does an object with these facts obey the memo? An empty memo is always obeyed.
static func obeys(memo: Dictionary, facts: Dictionary) -> bool:
	if memo.is_empty():
		return true
	var v := float(facts.get(memo.fact, 0))
	return v <= memo.value if memo.op == "max" else v >= memo.value


## The Coal Mine has one rule.
static func judge_coal(facts: Dictionary) -> Dictionary:
	var ok: bool = facts.get("part", "") == "coal"
	return {"verdict": BOOK if ok else REJECTED, "score": 100 if ok else 0, "reason": "COAL" if ok else "NOT_COAL"}


## Facts: toy, missing {part: n}, glued, worst_tilt, wrapped (0-100), plus whatever memos look at.
## Returns {verdict, score, reason}.
static func judge(facts: Dictionary, memo: Dictionary, t: Dictionary) -> Dictionary:
	if String(facts.get("toy", "")) == "":
		return {"verdict": REJECTED, "score": 0, "reason": "NOT_TOY"}
	var missing := 0
	for part: String in facts.missing:
		if part != memo.get("bans", ""):
			missing += int(facts.missing[part])
	var cost := {
		"MISSING": missing * float(t.missing_cost),
		"GLUED": facts.glued * float(t.glue_cost),
		"CROOKED": facts.worst_tilt * float(t.tilt_cost),
		"PAPER": maxf(0.0, t.paper_full - facts.wrapped) * float(t.paper_cost),
	}
	var score := 100.0
	var reason := "PERFECT"
	var worst := 5.0   # smaller flaws aren't worth a comment
	for k: String in cost:
		score -= cost[k]
		if cost[k] > worst:
			worst = cost[k]
			reason = k
	score = clampf(score, 0.0, 100.0)
	if reason == "PAPER" and facts.wrapped < 1:
		reason = "NAKED"
	var verdict := BOOK if score >= t.book_score else (COMPLIANT if score >= t.pass_score else REJECTED)
	if not obeys(memo, facts):
		verdict = REJECTED
		reason = "MEMO"
	return {"verdict": verdict, "score": roundi(score), "reason": reason}
