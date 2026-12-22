class_name EndingPage
extends RefCounted
## The end of the week, three ways: a certificate and cake, a group photo without you, or a cardboard box.
## All three carry your real numbers, what you unlocked, the statistic of the week and the button for another go.


static func build(m: Menu, stage: Control, kind: String, career: Career, rank: int, facts: Dictionary) -> void:
	match kind:
		"PROMOTED":
			_promoted(m, stage)
		"SURVIVED":
			_survived(m, stage)
		_:
			_fired(m, stage)
	var report := _report(m, kind, career, rank)
	report.position = Vector2(1040, 60)
	report.rotation = 0.012
	stage.add_child(report)
	var again := Desk.paper_button(m.tr("END_AGAIN"), Color("8be3a0") if kind != "FIRED" else Color("ffd9a0"), 64)
	again.position = Vector2(90, 860)
	stage.add_child(again)
	m.wire(again, func() -> void: m.began.emit(false))
	var leave := Desk.paper_button(m.tr("PAUSE_TITLE_SCREEN"), Color("d9d3c0"), 36)
	leave.position = Vector2(1500, 960)
	stage.add_child(leave)
	m.wire(leave, func() -> void: m.left_to_title.emit())
	var next := Desk.sticky(_next(m, career, facts), 30, Desk.STICKIES[kind.length() % 4], 640)
	next.position = Vector2(620, 840)
	next.rotation = -0.025
	stage.add_child(next)
	var credits := Ui.label(m.tr("END_CREDITS"), 24, Color.WHITE, Ui.TEXT, 8)
	credits.position = Vector2(90, 1030)
	stage.add_child(credits)
	m._finish(again)


## What next week is: the one real change, and the ones HR says are changes.
static func _next(m: Menu, career: Career, facts: Dictionary) -> String:
	var week := career.week + 2
	var text := m.tr("END_NEXT").format({"week": week, "quota": int(facts.get("quota", 0))})
	return text + "\n" + m.tr("END_NEW_%d" % (1 + career.week % 6))


# ---------------------------------------------------------------- the three heroes

static func _promoted(m: Menu, stage: Control) -> void:
	var cert := Desk.sheet(Color("fff6d0"), {"margin": 40, "width": 960.0, "ring": 70.0, "ring_at": Vector2(0.9, 0.88), "border": 7.0})
	var v := VBoxContainer.new()
	v.add_theme_constant_override(&"separation", 2)
	cert.add_child(v)
	v.add_child(Desk.typed(m.tr("END_PROMOTED_CODE"), 24, Color("8a7a40")))
	v.add_child(Ui.label(m.tr("END_PROMOTED_TITLE"), 130, Color("c28a00"), Ui.BOLD, 0))
	v.add_child(Ui.label(m.tr("END_PROMOTED_SUB"), 44, Ui.INK, Ui.BOLD))
	var body := Desk.typed(m.tr("END_PROMOTED_TEXT"), 26)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.custom_minimum_size.x = 640
	body.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	v.add_child(body)
	v.add_child(Desk.typed(m.tr("END_PROMOTED_SIGNED"), 26, Desk.BIRO))
	cert.position = Vector2(70, 70)
	cert.rotation = -0.012
	stage.add_child(cert)
	var frame := MenuArt.canvas(Vector2.ZERO, func(c: Control) -> void: c.draw_rect(Rect2(14, 14, cert.size.x - 28, cert.size.y - 28), Ui.GOLD, false, 6.0))
	cert.resized.connect(frame.queue_redraw)
	Desk.pin(cert, frame, Vector2.ZERO)
	Desk.pin(cert, MenuArt.seal(140), Vector2(780, 250))
	var cake := MenuArt.cake(330)
	cake.position = Vector2(300, 590)
	stage.add_child(cake)
	var banner := Desk.sticky(m.tr("END_PROMOTED_CAKE"), 30, Desk.STICKIES[1], 280)
	banner.position = Vector2(700, 620)
	banner.rotation = 0.05
	stage.add_child(banner)


static func _survived(m: Menu, stage: Control) -> void:
	var photo := Desk.sheet(Color.WHITE, {"margin": 26, "width": 940.0, "border": 5.0, "shadow": 12.0})
	var v := VBoxContainer.new()
	v.add_theme_constant_override(&"separation", 10)
	photo.add_child(v)
	var scene := ColorRect.new()
	scene.color = Color("8fd0e8")
	scene.custom_minimum_size = Vector2(886, 420)
	v.add_child(scene)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 18)
	row.position = Vector2(26, 120)
	scene.add_child(row)
	var hats := [Color("1f9d4a"), Color("d3182b"), Color("ffe95c"), Color("7a3fc0"), Color("ff7a1a")]
	for i in 6:
		row.add_child(MenuArt.elf_head(120, hats[i % hats.size()], 1, i == 3))
	var cake := MenuArt.cake(220, true)
	cake.position = Vector2(330, 250)
	scene.add_child(cake)
	var floor := ColorRect.new()
	floor.color = Color("c8935a")
	floor.position = Vector2(0, 360)
	floor.size = Vector2(886, 60)
	scene.add_child(floor)
	v.add_child(Desk.typed(m.tr("END_SURVIVED_CAPTION"), 26))
	var text := Desk.typed(m.tr("END_SURVIVED_TEXT"), 26, Color("4a4256"))
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.custom_minimum_size.x = 880
	v.add_child(text)
	photo.position = Vector2(70, 120)
	photo.rotation = -0.02
	stage.add_child(photo)
	var title := Desk.stamp(m.tr("END_SURVIVED_TITLE"), 84, Desk.STAMP_GREEN, 0.07)
	title.position = Vector2(560, 60)
	stage.add_child(title)
	var clip := Desk.clip(0.1)
	clip.position = Vector2(520, 90)
	stage.add_child(clip)


static func _fired(m: Menu, stage: Control) -> void:
	var box := MenuArt.box_of_things(520)
	box.position = Vector2(90, 330)
	box.rotation = -0.03
	stage.add_child(box)
	var slip := Desk.sheet(Color("ffd0d0"), {"margin": 30, "width": 480.0, "ruled": 36.0, "fold": 30.0})
	var v := VBoxContainer.new()
	slip.add_child(v)
	v.add_child(Desk.typed(m.tr("END_FIRED_CODE"), 24, Color("8a5a5a")))
	var body := Desk.typed(m.tr("END_FIRED_TEXT"), 26)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.custom_minimum_size.x = 420
	v.add_child(body)
	slip.position = Vector2(110, 40)
	slip.rotation = -0.03
	stage.add_child(slip)
	var title := Desk.stamp(m.tr("END_FIRED_TITLE"), 84, Desk.STAMP_RED, -0.1)
	title.position = Vector2(560, 420)
	stage.add_child(title)
	Desk.slam(title, m.still(), 0.2)
	var tape := Desk.tape(150, 0.1)
	tape.position = Vector2(180, 470)
	stage.add_child(tape)


# ---------------------------------------------------------------- the numbers

static func _report(m: Menu, kind: String, career: Career, rank: int) -> Control:
	var s := Desk.sheet(Desk.PAPER, {"margin": 30, "width": 780.0, "ruled": 36.0, "fold": 34.0})
	var v := VBoxContainer.new()
	v.add_theme_constant_override(&"separation", 2)
	s.add_child(v)
	v.add_child(Ui.label(m.tr("END_REPORT"), 56, Ui.BAD, Ui.BOLD))
	var lines := [[m.tr("END_L_SHIPPED"), str(career.shipped)], [m.tr("END_L_AURA"), Hud._commas(career.aura)], [m.tr("END_L_RANK"), m.tr("AURA_RANK_%d" % rank)],
		[m.tr("END_L_WRITEUPS"), str(career.writeups)]]
	if career.mines > 0:
		lines.append([m.tr("END_L_MINE"), str(career.mines)])
	for l: Array in lines:
		v.add_child(Desk.typed(PauseSlip._leader(l[0], l[1], 40), 26))
	v.add_child(Desk.typed(m.tr("END_UNLOCKED"), 26, Color("7a7266")))
	for n in _unlocked(m):
		var t := Desk.typed("  * " + n, 26, Desk.BIRO)
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		t.custom_minimum_size.x = 700
		v.add_child(t)
	var gap := Control.new()
	gap.custom_minimum_size.y = 12
	v.add_child(gap)
	var stat := Desk.sheet(Desk.STICKY, {"margin": 14, "border": 3.0, "shadow": 5.0, "width": 720.0})
	var sv := VBoxContainer.new()
	sv.add_theme_constant_override(&"separation", -2)
	stat.add_child(sv)
	sv.add_child(Desk.typed(m.tr("END_FUNNY"), 24, Color("7a6a20")))
	var fun := Ui.label(_funny(m, kind, career), 34, Ui.INK, Ui.BOLD)
	fun.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	fun.custom_minimum_size.x = 690
	sv.add_child(fun)
	v.add_child(stat)
	return s


## The most embarrassing thing the numbers say, picked by what they are.
static func _funny(m: Menu, kind: String, career: Career) -> String:
	var key := "END_STAT_DEFAULT"
	if career.shipped == 0:
		key = "END_STAT_NONE"
	elif career.aura < 0:
		key = "END_STAT_NEGATIVE"
	elif career.mines > 0:
		key = "END_STAT_MINE"
	elif kind == "PROMOTED":
		key = "END_STAT_PERFECT"
	elif career.writeups >= 2:
		key = "END_STAT_WRITEUPS"
	return m.tr(key).format({"n": career.shipped, "mines": career.mines, "w": career.writeups, "per": career.aura / maxi(1, career.shipped)})


## Badges earned since this session began, or in the last week if it began somewhere we don't know.
static func _unlocked(m: Menu) -> Array[String]:
	var out: Array[String] = []
	if m.achievements == null:
		return out
	var since: int = m._since if m._since > 0 else int(Time.get_unix_time_from_system()) - 604800
	for id: String in m.achievements.done:
		if int(m.achievements.done[id]) >= since:
			out.append(TranslationServer.translate("PU_ACH_" + id))
	if out.is_empty():
		return [m.tr("END_NOTHING")]
	if out.size() > 3:
		var more := out.size() - 3
		out.resize(3)
		out.append(m.tr("END_MORE").format({"n": more}))
	return out
