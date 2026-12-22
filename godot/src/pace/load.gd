class_name PaceLoad
extends RefCounted
## How many separate things are happening to the player right now. One definition for the conductor and for the robot's report.
## Design: design/gdd/pacing.md


## Each running initiative, each visitor, an open window, a theft in progress, a consequence, an angry present, a fight with the wheel.
static func count(main: Main) -> int:
	return names(main).size()


## Zero-allocation check for whether any headline trouble is currently running.
static func has_headline(main: Main, headline_ids: Array) -> bool:
	if main.shift.state != Shift.State.WORKING:
		return false
	for id: String in main.chaos._active:
		if headline_ids.has(id):
			return true
	if main.hud.popup.visible and headline_ids.has(String(main.hud.popup.event.get("id", ""))):
		return true
	for f in main.features:
		if f is Villains:
			if not (f as Villains).live.is_empty():
				return true
		elif f is Punish:
			var p := f as Punish
			if p.wheel.busy():
				return true
			for id: String in p.effects.active:
				if headline_ids.has(id):
					return true
	return false


static func names(main: Main) -> Array[String]:
	var out: Array[String] = []
	if main.shift.state != Shift.State.WORKING:
		return out
	for id: String in main.chaos._active:
		out.append("chaos:" + id)
	if main.hud.popup.visible:
		out.append("window:" + String(main.hud.popup.event.get("id", "")))
	if main.kevin.mood == Kevin.Mood.SNEAK or main.kevin.mood == Kevin.Mood.FLEE:
		out.append("kevin")
	for f in main.features:
		if f is Villains:
			for id: String in (f as Villains).live:
				out.append("visitor:" + id)
		elif f is Punish:
			var p := f as Punish
			for id: String in p.effects.active:
				out.append("effect:" + id)
			if p.wheel.busy():
				out.append("wheel")
		elif f is Gifts:
			if (f as Gifts)._attackers() > 0 or (f as Gifts).latched != null:
				out.append("gifts")
	return out
