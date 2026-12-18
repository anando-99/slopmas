class_name Review
extends RefCounted
## Grades a finished shift. Pure functions. Design: design/gdd/performance-review.md


static func grade(stats: Dictionary, quota: int) -> String:
	var ratio := float(stats.accepted) / maxi(quota, 1)
	if ratio >= 1.0:
		return "S" if stats.book == stats.accepted and stats.rejected == 0 else "A"
	if ratio >= 0.66:
		return "B"
	return "C" if ratio >= 0.33 else "F"


## The stat furthest above its normal level, or "" when nothing stands out.
static func most_embarrassing(stats: Dictionary, normal: Dictionary) -> String:
	var worst := ""
	var top := 1.0
	for k: String in normal:
		var r := float(stats[k]) / float(normal[k])
		if r > top:
			top = r
			worst = k
	return worst
