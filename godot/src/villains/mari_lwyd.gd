class_name MariLwyd
extends Villain
## Welsh folklore: a horse skull on a pole under a sheet, ribbons, a clacking jaw. She challenges you to a rhyme battle at the worst
## moment: she gives a line, you pick one of three answers (keys 1, 2, 3 or the pad), twelve seconds, three rounds at most.
## The shift goes on behind it. Design: design/gdd/villains.md

enum S { KNOCK, ENTER, APPROACH, BATTLE, AFTER }

const GRADE := ["bad", "meh", "good"]

var state := S.KNOCK
var wins := 0
var losses := 0
var at_round := 0
var asking := false
var _wait := 0.0
var _patience := 0.0
var _left := 0.0
var _order: Array[int] = []
var _scores: Array[int] = []       ## grade of each displayed answer: 0 bad, 1 meh, 2 good
var _pause := 0.0
var _laugh := 0.0
var _clap := 0.0
var _won_battle := false


func _build() -> void:
	title = tr("VIL_NAME_MARI")
	tint = Color("c8f0d8")
	voice = ["vil_m_0", "vil_m_1", "vil_m_2", "vil_m_3"]
	head_height = float(_t.scale) * 2.9


func begin() -> void:
	super.begin()
	state = S.KNOCK
	_wait = float(_t.knock_time)
	door.knock()
	main.sound.play("vil_knock", door.OUT)
	ui.chosen.connect(answer)
	say("VIL_M_KNOCK")


func _step(delta: float) -> void:
	_clap = maxf(0.0, _clap - delta)
	_laugh = maxf(0.0, _laugh - delta)
	match state:
		S.KNOCK:
			velocity.x = 0.0
			velocity.z = 0.0
			_wait -= delta
			if _wait <= 0.0:
				door.open(1.3, 0.5)
				main.sound.play("vil_c_creak", door.OUT)
				state = S.ENTER
		S.ENTER:
			var out := door.OUT + Vector3(1.2, 0, 0)
			walk(out, float(_t.speed))
			if flat_to(out) < 0.4:
				state = S.APPROACH
				_patience = 0.0
		S.APPROACH:
			_patience += delta
			var busy := main.magic.held != null or main.wrapping.holding() or main.wrapping.toy != null
			var gap := flat_to(player())
			if gap > float(_t.stop_at):
				walk(player(), float(_t.speed))
			else:
				velocity.x = 0.0
				velocity.z = 0.0
				turn_to(player())
				if busy or _patience > float(_t.patience):    # the worst moment
					_challenge()
		S.BATTLE:
			velocity.x = 0.0
			velocity.z = 0.0
			turn_to(player())
			var gap := flat_to(player())
			if gap > float(_t.stop_at) + 0.6:
				walk(player(), float(_t.speed) * 0.8)
			if asking:
				_left -= delta
				ui.battle_time(_left / float(_t.seconds))
				if _left <= 0.0:
					answer(-1)
			else:
				_pause -= delta
				if _pause <= 0.0:
					_next_round()
		S.AFTER:
			velocity.x = 0.0
			velocity.z = 0.0
			turn_to(player())


# ---------------------------------------------------------------- the battle

func _challenge() -> void:
	state = S.BATTLE
	wins = 0
	losses = 0
	at_round = 0
	_order.clear()
	for i in int(_t.rhymes):
		_order.append(i + 1)
	_order.shuffle()
	main.sound.play("vil_m_theme", global_position)
	say("VIL_M_CHALLENGE")
	ui.battle_open(tr("VIL_M_HEAD").format({"r": 1, "of": int(_t.rounds), "w": 0, "l": 0}))
	_pause = 1.4


func _next_round() -> void:
	at_round += 1
	var n: int = _order.pop_back()
	var texts: Array[String] = [tr("MARI_%d_A" % n), tr("MARI_%d_B" % n), tr("MARI_%d_C" % n)]
	var grades: Array[int] = [2, 1, 0]
	var shuffle: Array[int] = [0, 1, 2]
	shuffle.shuffle()
	var shown: Array[String] = []
	_scores.clear()
	for i in shuffle:
		shown.append(texts[i])
		_scores.append(grades[i])
	var line := tr("MARI_%d_Q" % n)
	ui.battle_round(tr("VIL_M_HEAD").format({"r": at_round, "of": int(_t.rounds), "w": wins, "l": losses}), line, shown)
	ui.say(self, line, float(_t.seconds) * 0.5)
	main.sound.play("vil_m_clack", global_position)
	_talk = 1.5
	_left = float(_t.seconds)
	asking = true


## The player's pick, 0 to 2 as shown, or -1 when time ran out.
func answer(i: int) -> void:
	if not asking or state != S.BATTLE:
		return
	asking = false
	var grade := 0 if i < 0 else _scores[i]
	var kind: String = GRADE[grade]
	var note := ""
	match kind:
		"good":
			wins += 1
			note = tr("VIL_M_NOTE_GOOD")
			tell(&"good")
			main.sound.ui("vil_m_right")
			_clap = 1.2
			say("VIL_M_GOOD")
		"meh":
			note = tr("VIL_M_NOTE_MEH")
			main.sound.play("vil_m_clack", global_position)
			say("VIL_M_MEH")
		_:
			losses += 1
			note = tr("VIL_M_NOTE_TIME") if i < 0 else tr("VIL_M_NOTE_BAD")
			tell(&"bad")
			main.sound.ui("vil_m_wrong")
			main.sound.play("vil_m_laugh", global_position)
			_laugh = 2.0
			say("VIL_M_BAD")
			_punish()
	ui.battle_result(i, note, kind == "good")
	_pause = float(_t.result_pause)
	if wins >= 2 or losses >= 2 or at_round >= int(_t.rounds):
		var ws: WeakRef = weakref(self)
		get_tree().create_timer(float(_t.result_pause), false).timeout.connect(func() -> void:
			var s := ws.get_ref() as MariLwyd
			if s != null:
				s._end_battle(), CONNECT_ONE_SHOT)
		_pause = 99.0


func _end_battle() -> void:
	if _done or leaving or state != S.BATTLE:
		return
	state = S.AFTER
	ui.battle_close()
	if wins > losses:
		_won_battle = true
		if main.shift.quota > 1:
			main.shift.quota -= 1
			main.hud.say(tr("VIL_M_QUOTA_DOWN"), 3.0)
		say("VIL_M_LOST")
		beaten(2.5)
	elif losses > wins:
		tell(&"won")
		main.hud.flash(Color("ff4020"), 0.2)
		say("VIL_M_WON")
		_laugh = 2.5
		_leave_in = 3.0
	else:
		say("VIL_M_DRAW")
		_leave_in = 2.5


## A bad answer costs a present, or the quota goes up.
func _punish() -> void:
	var victim: Part = null
	var best := INF
	for p: Part in get_tree().get_nodes_in_group(&"parts"):
		if p.hinged_to == null and not p.covered and p != main.magic.held and p.is_present() and p.global_position.y < 2.3:
			var d := flat_to(p.global_position)
			if d < best:
				best = d
				victim = p
	if victim == null or main.rng.randf() < float(_t.quota_chance):
		main.shift.raise_quota()
		return
	victim.covered = true            # nobody else may touch it now
	victim.freeze = true
	victim.collision_layer = 0
	var ws: WeakRef = weakref(self)
	var snd := main.sound
	var at := global_position
	var wv: WeakRef = weakref(victim)
	var tw := victim.create_tween()
	tw.tween_property(victim, "global_position", at + Vector3(0, 2.0, 0) - global_basis.z * 0.9, 0.45).set_trans(Tween.TRANS_QUAD)
	tw.tween_callback(func() -> void:
		var s := ws.get_ref() as MariLwyd
		var pos := s.global_position if s != null else at
		if is_instance_valid(snd):
			snd.play("chew", pos)
			snd.play("vil_m_clack", pos)
		var v := wv.get_ref() as Part
		if v != null and not v.is_queued_for_deletion():
			v.discard())
	_laugh = 2.0
	tell(&"ate")


func _on_leave() -> void:
	ui.battle_close()
	asking = false
	if not beaten_by_player and state != S.AFTER:
		say("VIL_M_GIVEUP")


func _struck(_p: Part, v: Vector3) -> void:
	if thrown(v) and state != S.KNOCK:
		main.sound.play("vil_m_clack", global_position)
		if main.rng.randf() < 0.5:
			say("VIL_M_RUDE")


func _undo() -> void:
	asking = false
	ui.battle_close()
	if ui.chosen.is_connected(answer):
		ui.chosen.disconnect(answer)


# ---------------------------------------------------------------- body

func _animate(delta: float) -> void:
	var pace := Vector2(velocity.x, velocity.z).length()
	var hop := absf(sin(_time * (4.2 + pace))) if pace > 0.2 else 0.0
	put("body", Vector3(0, hop * 0.18 + (0.08 * absf(sin(_time * 18.0)) if _laugh > 0.0 else 0.0), 0), 20.0, delta)
	pose("body", Vector3(sin(_time * 2.0) * 0.03 + (0.15 * sin(_time * 14.0) if _laugh > 0.0 else 0.0), 0, sin(_time * 4.2) * 0.05 * float(pace > 0.2)), 8.0, delta)
	var step := sin(_time * 4.2)
	pose("foot_l", Vector3(step * 0.5 if pace > 0.2 else 0.0, 0, 0), 14.0, delta)
	pose("foot_r", Vector3(-step * 0.5 if pace > 0.2 else 0.0, 0, 0), 14.0, delta)
	var open := 0.1
	if _talk > 0.0 or _laugh > 0.0 or state == S.KNOCK:
		open = 0.45 * absf(sin(_time * 22.0))
	elif pace > 0.2:
		open = 0.25 * absf(sin(_time * 8.4))
	pose("jaw", Vector3(open, 0, 0), 30.0, delta)
	look_at_player("head", 0.6, delta)
	pose("head", Vector3(0.08 + (0.25 * sin(_time * 12.0) if _clap > 0.0 else 0.0) + (-0.25 if _laugh > 0.0 else 0.0), 0, 0), 10.0, delta)
