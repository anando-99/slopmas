class_name SantaOver
extends RefCounted
## The end of the career, on the desk: a Notice of Permanent Termination with the reason, the numbers of the career that just
## ended, a coffee ring stained with charcoal, a stamp, a sticky note from somebody who has opinions, and one button.
## `facts`: reason, shipped, aura, rank, week, day, writeups, wallet, charcoal, shots. Design: design/gdd/big-santa.md


static func build(m: Menu, stage: Control, facts: Dictionary, restart: Callable) -> void:
	var why: String = facts.get("reason", "shooting")
	var notice := Desk.sheet(Desk.PAPER, {"margin": 40, "width": 1080.0, "ruled": 44.0, "ring": 0.0, "fold": 40.0, "border": 6.0, "shadow": 12.0})
	var v := VBoxContainer.new()
	v.add_theme_constant_override(&"separation", 4)
	notice.add_child(v)
	v.add_child(Desk.typed(m.tr("SANTA_OVER_CODE"), 24, Color("7a7266")))
	var title := Ui.label(m.tr("SANTA_OVER_TITLE"), 84, Ui.BAD, Ui.BOLD)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.custom_minimum_size.x = 980
	v.add_child(title)
	v.add_child(_wrap(Desk.typed(m.tr("SANTA_OVER_TO"), 28), 980))
	v.add_child(Desk.typed(m.tr("SANTA_OVER_REASON_HEAD"), 26, Color("7a7266")))
	v.add_child(_wrap(Desk.typed(m.tr("SANTA_OVER_REASON_" + why.to_upper()), 44, Desk.BIRO), 980))
	v.add_child(_gap(8))
	v.add_child(_wrap(Desk.typed(m.tr("SANTA_OVER_BODY"), 26, Color("4a4256")), 980))
	v.add_child(_gap(6))
	v.add_child(_wrap(Desk.typed(m.tr("SANTA_OVER_SMALL"), 24, Color("7a7266")), 980))
	v.add_child(Desk.typed(m.tr("SANTA_OVER_SIGNED"), 28, Desk.BIRO))
	notice.position = Vector2(70, 50)
	notice.rotation = -0.012
	stage.add_child(notice)
	Desk.pin(notice, Desk.tape(150, -0.35), Vector2(470, -16))
	Desk.pin(notice, _ring(), Vector2(520, 430))
	_career(m, stage, facts)
	var stamp := Desk.stamp(m.tr("SANTA_OVER_STAMP"), 96, Desk.STAMP_RED, -0.13)
	stamp.position = Vector2(820, 520)
	stage.add_child(stamp)
	Desk.slam(stamp, m.still(), 0.22)
	var note := Desk.sticky(m.tr("SANTA_OVER_NOTE_" + why.to_upper()), 32, Desk.STICKIES[1], 520)
	note.position = Vector2(1250, 120)
	note.rotation = 0.05
	stage.add_child(note)
	var note2 := Desk.sticky(m.tr("SANTA_OVER_NOTE2_" + why.to_upper()), 30, Desk.STICKIES[3], 470)
	note2.position = Vector2(1330, 450)
	note2.rotation = -0.04
	stage.add_child(note2)
	var clip := Desk.clip(0.15)
	clip.position = Vector2(1150, 90)
	stage.add_child(clip)
	var again := Desk.paper_button(m.tr("SANTA_OVER_RESTART"), Color("ffd9a0"), 76)
	again.position = Vector2(1240, 800)
	stage.add_child(again)
	m.wire(again, restart)
	var hint := Desk.typed(m.tr("SANTA_OVER_HINT"), 24, Color.WHITE)
	hint.position = Vector2(1130, 960)
	hint.custom_minimum_size.x = 700
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stage.add_child(hint)
	m._finish(again)


## The numbers, on their own slip under the notice.
static func _career(m: Menu, stage: Control, facts: Dictionary) -> void:
	var slip := Desk.sheet(Color("fff3d6"), {"margin": 28, "width": 940.0, "ruled": 40.0, "border": 5.0, "shadow": 10.0, "fold": 30.0})
	var v := VBoxContainer.new()
	v.add_theme_constant_override(&"separation", 2)
	slip.add_child(v)
	v.add_child(Desk.typed(m.tr("SANTA_OVER_STATS"), 26, Color("7a7266")))
	for r: Array in _rows(m, facts):
		v.add_child(Desk.typed(PauseSlip._leader(r[0], r[1], 52), 28))
	slip.position = Vector2(110, 660)
	slip.rotation = 0.008
	stage.add_child(slip)


static func _rows(m: Menu, f: Dictionary) -> Array[Array]:
	var out: Array[Array] = [[m.tr("SANTA_L_SHIPPED"), str(int(f.get("shipped", 0)))], [m.tr("SANTA_L_AURA"), Hud._commas(int(f.get("aura", 0)))],
		[m.tr("SANTA_L_RANK"), m.tr("AURA_RANK_%d" % int(f.get("rank", 0)))], [m.tr("SANTA_L_WEEK"), "%d / %d" % [int(f.get("week", 0)) + 1, int(f.get("day", 0)) + 1]],
		[m.tr("SANTA_L_WRITEUPS"), str(int(f.get("writeups", 0)))], [m.tr("SANTA_L_WALLET"), m.tr("SANTA_L_WALLET_VALUE").format({"n": Hud._commas(int(f.get("wallet", 0)))})],
		[m.tr("SANTA_L_CHARCOAL"), str(int(f.get("charcoal", 0)))]]
	if int(f.get("shots", 0)) > 0:
		out.insert(5, [m.tr("SANTA_L_SHOTS"), str(int(f.shots))])
	return out


static func _wrap(l: Label, width: float) -> Label:
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = width
	return l


static func _gap(h: float) -> Control:
	var g := Control.new()
	g.custom_minimum_size.y = h
	return g


## A coffee ring, but the coffee was charcoal. Lumpy, grey-black and slightly smudged on one side.
static func _ring() -> Control:
	return MenuArt.canvas(Vector2(200, 200), func(c: Control) -> void:
		var mid := Vector2(100, 100)
		var prev := mid + Vector2(78, 0)
		for i in range(1, 41):
			var a := TAU * i / 40.0
			var r := 78.0 + sin(a * 5.0) * 3.0 + cos(a * 3.0) * 2.0
			var p := mid + Vector2(cos(a), sin(a)) * r
			c.draw_line(prev, p, Color(0.1, 0.09, 0.09, 0.55 + 0.25 * sin(a * 2.0 + 1.0)), 9.0)
			prev = p
		c.draw_circle(mid + Vector2(40, 48), 18.0, Color(0.12, 0.1, 0.1, 0.35))
		c.draw_circle(mid + Vector2(52, 60), 9.0, Color(0.12, 0.1, 0.1, 0.5)))
