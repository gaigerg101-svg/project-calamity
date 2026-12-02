class_name ScreenBot
extends HumanBot
## Run 17 lane A: the SCREEN-READING balance bot (brief: "the balance bot reads the screen, not the code"). Run 16's HumanBot was told which
## move started (Events.boss_move_started + the contract's tell length), so it measured timing, not readability. This one is not.
##
## What it may read, all of it things a player sees on the screen:
##   - Desire's DRAWN POSE: which drawing of its sheet is showing (visual.drawing). A table built from the SHEET, not the move list, says which
##     drawings are calm (the ones its idle, stalk and turn clips use) and which are an action. A change from calm to action is "something is
##     coming": it stops swinging and gets ready.
##   - The HALO COLOUR: the glow layer turning gold (a parryable blow) or crimson.
##   - The CRIMSON DANGER MARKS (DesireFinaleHazards.DangerMark, group desire_danger_mark) and their on-screen boxes; the floor cracks and claws
##     (DesireBurst); floor marks (FloorMark); feathers in flight. Their shape says what to do: several boxes = the floor is taken (leave it), a
##     long low band = feathers (jump or parry them as they come), a short low box = a sweep (jump), a taller box = a body blow (parry if gold,
##     else jump or dash through). A box that does not cover him: watch it.
##   - Its health bar (empty = the phase's last blow; the parry ends it).
## WHEN to answer: it learns, per shape, how long a mark stands before the blow, from marks it has watched appear and vanish (a first sight
## guesses 24-40 ticks). Every sight reaches it after its reaction time (220-300 ms, +40 ms for a shape it has never seen), with timing error,
## misreads (8%), bad spacing and panic dashes at low health, all inherited from HumanBot.
## It NEVER reads move_id, the brain, the runner's frame or the move data to decide. boss_move_started is connected for the LOG only (which
## attack hit it), never for a decision.

var pose_reads: int = 0
var mark_reads: int = 0
var _calm: Dictionary[int, bool] = {}
var _was_calm: bool = true
var _pose_seen_at: int = -1
var _gold_tick: int = -1000
var _marks: Dictionary[int, Dictionary] = {}  ## instance id -> {appear, cls, seen_at, read}
var _gap_learned: Dictionary[StringName, Array] = {}  ## shape -> observed ticks from a mark appearing to it vanishing (its blow)
var _gap_prior: Dictionary[StringName, int] = {}


func setup(h: Hero, b: DesireFinale, r: FinaleRoom, st: StringName, seed_v: int, knows_fight: bool) -> void:
	super(h, b, r, st, seed_v, knows_fight)
	swing_stop = 30  # a person who reads a gold coil stops his string so the parry is free (a parry cannot cut into a swing; Run 18: a 21-tick string started 22 before ended inside the parry press)
	feather_hold = true
	parry_lead = 4  # its estimate of the blow runs a tick late (it sees the mark a tick after it appears) and a press needs a tick to take
	# the calm drawings, from the sheet itself
	var anims: Dictionary = DesireVisual.meta().get("animations", {}) as Dictionary
	for clip: String in ["idle", "stalk", "turn", "drift", "hover", "evade_hop", "hurt", "p1_idle", "p1_drift", "p1_hurt", "p1_blink_in", "p1_cast_recover",
			"p1_lunge_recover", "leap", "stalk_wall", "stalk_under", "p3_glide", "p3_hurt"]:  # Run 18: the tall form's and the crawl's calm drawings
		for v: Variant in ((anims.get(clip, {}) as Dictionary).get("tick_to_frame", []) as Array):
			_calm[int(v)] = true


## The log only: which attack was live when he was hurt (HumanBot._on_hurt reads _last_move). No threat is queued from it.
func _on_move(b: Node, move: StringName) -> void:
	if b != boss:
		return
	starts[move] = int(starts.get(move, 0)) + 1
	_last_move = move
	_last_move_tick = ticks


func _on_punish(_b: Node, _on: bool) -> void:
	pass  # the punish signal is not on the screen: the mobile style reads "it is open" from its pose going calm after an action (below)


## What reaches its eyes this tick.
func _see() -> void:
	if style == &"ranged" and is_instance_valid(boss) and boss.health.hp <= 0 and room != null and room.stage == &"chamber":
		style = &"parry"  # its bar is empty: the phase ends on a parry, so even a ranged player walks in for it
	_read_pose()
	_read_gold()
	_read_marks()


func _read_pose() -> void:
	var calm: bool = bool(_calm.get(boss.visual.drawing, false)) or not boss.visual.visible
	if _was_calm and not calm:
		_pose_seen_at = ticks + reaction_ticks(&"_pose")
	if not _was_calm and calm:
		_punish_seen_tick = -1
	if not calm and not _was_calm and _pose_seen_at >= 0 and ticks == _pose_seen_at:
		pose_reads += 1
		if _threat.is_empty() or ticks > int(_threat["end"]):
			# something is coming and it does not know what yet: it stops swinging and gets ready (a provisional read, no keys)
			_threat = {"move": &"", "start": ticks, "seen": ticks, "hit": ticks + 24, "end": ticks + 40, "kind": &"red", "class": "pose",
					"answer": &"ready", "done": false, "first": false}
	_was_calm = calm


var _gold_on_at: int = -1  ## when the halo turning gold reaches its eyes


func _read_gold() -> void:
	var c: Color = boss.visual.glow.self_modulate
	if boss.visual.glow.visible and c.g > 1.4 and c.b < 0.6 and c.r < 2.7:
		if ticks - _gold_tick > 12:
			_gold_on_at = ticks + reaction_ticks(&"_gold")  # the halo just went gold: seen after a reaction
		_gold_tick = ticks
	if _gold_on_at >= 0 and ticks == _gold_on_at:
		_gold_on_at = -1
		if _threat.is_empty() or ticks > int(_threat["end"]) or String(_threat.get("class", "")) == "pose":
			# gold: a parryable blow is coming; it stops its string and waits for the mark to say where and when
			_threat = {"move": &"", "start": ticks, "seen": ticks, "hit": ticks + 24, "end": ticks + 60, "kind": &"gold", "class": "pose",
					"answer": &"ready", "done": false, "first": false}


func _gold_recent(at: int) -> bool:
	return at - _gold_tick <= 12


## Marks: a new one is seen after the reaction time; when it is seen its shape is read and the answer chosen; when it vanishes, how long it
## stood is learned (that is the blow's timing, seen on the screen).
func _read_marks() -> void:
	if not _threat.is_empty() and _threat.get("answer", &"") == &"watch" and _threat.has("node"):
		var nd: Variant = _threat["node"]
		if is_instance_valid(nd) and _covers_me(nd as Node2D):
			if int(_threat.get("recheck", -1)) < 0:
				_threat["recheck"] = ticks + int(reaction_ticks(StringName(String(_threat["class"]))) / 2)  # it grew over him: half a reaction
			elif ticks >= int(_threat["recheck"]):
				_threat["answer"] = _choose_answer(_threat)
				answers[String(_threat["answer"]) + "_late"] = int(answers.get(String(_threat["answer"]) + "_late", 0)) + 1
	var now: Dictionary[int, Node2D] = {}
	for n: Node in get_tree().get_nodes_in_group(&"desire_danger_mark"):
		now[n.get_instance_id()] = n as Node2D
	if now.is_empty():
		for n: Node in get_tree().get_nodes_in_group(DesireHazards.GROUP):  # the Cloister and the Fall: their floor marks are the marks
			if n is DesireFinaleHazards.FloorMark or (n is DesireBurst and not (n as DesireBurst).erupted and not (n as DesireBurst).wave):
				now[n.get_instance_id()] = n as Node2D
	for id: int in now:
		if not _marks.has(id):
			var cls0: StringName = _shape(now[id])
			_marks[id] = {"appear": ticks, "cls": cls0, "seen_at": ticks + reaction_ticks(cls0), "read": false}
	for id: int in _marks.keys():
		var e: Dictionary = _marks[id]
		# a sweep whose mark is still up well after its blow went by: its arm is coming back (the Rake's second sweep). Read it again
		if now.has(id) and bool(e["read"]) and e["cls"] == &"sweep" and not e.has("appear2") and not _threat.is_empty() \
				and _threat.get("node") == now[id] and ticks > int(_threat["hit"]) + 10:
			e["appear2"] = ticks
			e["seen2"] = ticks + reaction_ticks(&"sweep2")
		if now.has(id) and e.has("seen2") and ticks == int(e["seen2"]):
			var e2: Dictionary = {"appear": int(e["appear2"]), "cls": &"sweep2", "seen_at": ticks, "read": true}
			_on_mark_seen(now[id], e2)
			_threat["class"] = "sweep"
		if not now.has(id):
			if bool(e["read"]):
				var cls: StringName = e["cls"]
				if e.has("appear2"):
					cls = &"sweep2"  # what it learns is the second sweep's timing, from when it saw the arm come back
					e["appear"] = e["appear2"]
				if cls != &"feathers":
					_punish_seen_tick = ticks + reaction_ticks(&"_open")  # the blow is over and it is stuck in its recovery: he sees it is open
				if not _gap_learned.has(cls):
					_gap_learned[cls] = []
				(_gap_learned[cls] as Array).append(ticks - int(e["appear"]))
			_marks.erase(id)
			continue
		if not bool(e["read"]) and ticks >= int(e["seen_at"]):
			e["read"] = true
			_on_mark_seen(now[id], e)


## He sees its body: he does not plan to stand inside it (it would push him out).
func _blocked_x(x: float) -> bool:
	if not is_instance_valid(boss):
		return false
	var sp: Vector2 = boss.body_span()
	return not sp.is_equal_approx(Vector2.ZERO) and x > sp.x - 8.0 and x < sp.y + 8.0


## A mark's shape, read from its boxes on the screen.
func _shape(n: Node2D) -> StringName:
	if n is DesireFinaleHazards.DangerMark:
		var dm: DesireFinaleHazards.DangerMark = n as DesireFinaleHazards.DangerMark
		# Run 18: the marks are drawn in their attack's shape, and the shape is what a player reads
		if dm.shape == DesireFinaleHazards.DangerMark.FLARE or dm.shape == DesireFinaleHazards.DangerMark.RING:
			return &"shots"  # shots will appear here: the shots themselves are read as they fly (_shots)
		if dm.shape == DesireFinaleHazards.DangerMark.COLUMN:
			return &"floor"  # falling light: off its x
		if dm.shape == DesireFinaleHazards.DangerMark.GLOW and not dm.rects.is_empty() and dm.bounds().size.x < 40.0:
			return &"floor"  # a small glow on the floor: something lands there (a pane, a glob): off it
		if dm.shape == DesireFinaleHazards.DangerMark.LINE:
			return &"lunge"  # a body along a line
		var rs: Array[Rect2] = dm.rects
		if rs.is_empty():
			return &"floor"
		for rr: Rect2 in rs:
			if rr.size.x > 150.0 and rr.size.y <= 34.0:
				# a long low lane: feathers when a dive box from its wing comes with it (the Volley); alone it is its own body sweeping along it
				# (the Scythe): jump that
				return &"feathers" if rs.size() >= 2 else &"sweep"
		if rs.size() >= 3 and absf(rs[0].get_center().y - rs[rs.size() - 1].get_center().y) > 8.0:
			return &"line"  # a chain of boxes that climbs or drops: a body blow along a line (the Plunge)
		if rs.size() >= 2:
			return &"floor"
		if rs[0].size.y > 100.0 and rs[0].size.x <= 90.0:
			return &"column"  # one tall narrow box: step sideways out of it (the Sky Lance)
		var r: Rect2 = rs[0]
		if r.size.x > 150.0 and r.size.y <= 34.0:
			return &"feathers"
		if r.size.y <= 34.0:
			return &"sweep"
		return &"lunge"
	return &"floor"


func _covers_me(n: Node2D) -> bool:
	if not (n is DesireFinaleHazards.DangerMark):
		return true
	var me: Rect2 = Rect2(hero.global_position.x - 22.0, hero.global_position.y - Hero.BODY_H, 44.0, Hero.BODY_H)
	var dm: DesireFinaleHazards.DangerMark = n as DesireFinaleHazards.DangerMark
	if dm.shape == DesireFinaleHazards.DangerMark.LINE and dm.rects.size() >= 2:  # Run 18: a line: does it pass through him?
		var a: Vector2 = dm.rects[0].get_center()
		var b: Vector2 = dm.rects[dm.rects.size() - 1].get_center()
		var c: Vector2 = me.get_center()
		var q: Vector2 = Geometry2D.get_closest_point_to_segment(c, a, b)
		return absf(q.x - c.x) < 30.0 and absf(q.y - c.y) < Hero.BODY_H * 0.5 + 8.0
	for r: Rect2 in (n as DesireFinaleHazards.DangerMark).rects:
		if r.grow(14.0).intersects(me):
			return true
	return false


## Its health bar is empty and a gold body blow is coming: the phase's last blow. Everyone parries it, whatever the style (a person reads the
## empty bar and the gold coil together).
func _choose_answer(th: Dictionary) -> StringName:
	if String(th.get("class", "")) == "lunge" and is_instance_valid(boss) and boss.health.hp <= 0 and _gold_recent(ticks):
		return &"parry"
	var a: StringName = super(th)
	# Run 18: the tall form's glide comes DOWN its line at him: a jump goes up into it. Without a parry he gets off the line once it is fixed
	if String(th.get("class", "")) == "lunge" and is_instance_valid(boss) and boss.state == &"tall" and a in [&"jump", &"dash_through"]:
		a = &"dash_away"
	if is_instance_valid(boss) and boss.state == &"sky" and th.has("node") and is_instance_valid(th["node"]) and th["node"] is DesireFinaleHazards.DangerMark:
		var gm: DesireFinaleHazards.DangerMark = th["node"] as DesireFinaleHazards.DangerMark
		if gm.shape == DesireFinaleHazards.DangerMark.GLOW and gm.bounds().size.x > 150.0:
			return &"gap"
	if a == &"line_leave" and is_instance_valid(boss) and boss.state == &"sky":
		a = &"parry" if style == &"parry" and _gold_recent(ticks) else &"dash_away"  # Run 18: in the Fall a dash takes him off the Plunge's band
	return a


## How long it thinks a mark of this shape stands before the blow: what it has watched, else a guess.
func gap_estimate(cls: StringName) -> int:
	var seen_gaps: Array = _gap_learned.get(cls, []) as Array
	if not seen_gaps.is_empty():
		var s: float = 0.0
		for g: Variant in seen_gaps:
			s += float(g)
		return roundi(s / float(seen_gaps.size()))
	if not _gap_prior.has(cls):
		_gap_prior[cls] = 30 if knows else _rng.randi_range(24, 40)
	return _gap_prior[cls]


func _on_mark_seen(n: Node2D, e: Dictionary) -> void:
	mark_reads += 1
	var cls: StringName = e["cls"]
	if cls == &"shots":
		return  # Run 18: a flare or a ring says shots are coming: it reads the shots themselves when they fly (_shots)
	var read_as: StringName = &"sweep" if cls == &"sweep2" else cls
	var gold: bool = _gold_recent(ticks)
	var gap: int = gap_estimate(cls)
	if cls == &"feathers":
		gap += 14  # the band stands until the last feather has left: the feathers are tracked on screen anyway
	var th: Dictionary = {"move": cls, "start": int(e["appear"]), "seen": ticks, "kind": &"gold" if gold else &"red", "class": String(cls), "done": false, "first": true}
	th["hit"] = int(e["appear"]) + gap + timing_error(cls)
	th["end"] = int(th["hit"]) + (90 if cls in [&"feathers", &"floor"] else 30)
	th["class"] = String(read_as)
	if read_as in [&"sweep", &"lunge"] and not _covers_me(n):
		th["answer"] = &"watch"
	elif cls == &"lunge" and gold and is_instance_valid(boss) and boss.health.hp <= 0:
		th["answer"] = &"parry"  # its bar is empty and it coils gold: the phase's last blow, everyone parries it
	else:
		th["node"] = n  # (Run 19 A: the answer may read the mark itself: the Curtain's gap)
		th["answer"] = _choose_answer(th)
	th["node"] = n
	answers[String(th["answer"])] = int(answers.get(String(th["answer"]), 0)) + 1
	_seen[cls] = int(_seen.get(cls, 0)) + 1
	_mark_seen = ticks  # the mark IS what it reacted to: no second wait before it walks off a marked floor
	_threat = th
	if OS.get_cmdline_user_args().has("--botlog"):
		print("BOTLOG t=%d mark %s appear=%d hit=%d answer=%s gold=%s boss_move=%s f=%d hp=%d" % [ticks, cls, int(e["appear"]), int(th["hit"]), th["answer"], str(gold), boss.move_id, boss.runner.frame, boss.health.hp])


# ------------------------------------------------------------------ Run 18: the shots it can see
var shot_reads: int = 0
var _shot_seen: Dictionary[int, int] = {}  ## shot instance id -> the tick it reaches its eyes
var _shot_busy: int = 0
var _shot_cut_cd: int = 0


## Every DesireShot on the screen reaches its eyes after a reaction; then it watches where each one is going (straight on from its heading:
## a player reads a feather's line, a wisp's heading). One that will reach him within 26 ticks is answered: a gold one parried (the parry
## style), a cuttable one cut when it is in reach (a melee style), a low level one jumped, anything else stepped away from, a dash when late.
func _answer() -> bool:
	# Run 19 A: the Feather Curtain's warning is one glowing band broken at its gaps: a player goes to the gap (it read as "jump the floor")
	if not _threat.is_empty() and _threat.get("answer", &"") == &"gap" and _threat.has("node") and is_instance_valid(_threat["node"]):
		var gx: float = _gap_x(_threat["node"] as DesireFinaleHazards.DangerMark)
		if not is_nan(gx) and absf(gx - hero.global_position.x) > 4.0:
			_walk(1 if gx > hero.global_position.x else -1)
			return true
	if _sweeps():
		return true
	if super():
		return true
	return _shots()


## Run 20 B: the new ring and wall patterns (DesireSweep) as a player reads them: a ring or a wall coming at him with a gap in it = go
## to where the gap will cross him and wait there; a ray (no gap) near him = step away from it into the wedge. After a reaction.
func _sweeps() -> bool:
	var hc: Vector2 = hero.global_position + Vector2(0.0, -22.0)
	# Bone Eruption (a running wave of claws along a crack he can see): he jumps as the wave reaches his feet, not when the crack shows
	if hero.is_on_floor():
		for n: Node in get_tree().get_nodes_in_group(DesireHazards.GROUP):
			var bu: DesireBurst = n as DesireBurst
			if bu == null or bu.erupted or not bu.wave:
				continue
			var id0: int = bu.get_instance_id()
			if not _shot_seen.has(id0):
				_shot_seen[id0] = ticks + reaction_ticks(&"_wave")
			if ticks < _shot_seen[id0]:
				continue
			var left: int = bu.tell_f - bu.age
			if absf(bu.global_position.x - hc.x) < bu.half + 14.0 and left >= 0 and left <= 9:
				_tap(&"jump", 14)
				return true
	var best_k: float = 999.0
	var target: float = NAN
	var target_y: float = NAN  ## the Fall: he can dive (Down) or flare (Jump) toward a gap above or below
	for n: Node in get_tree().get_nodes_in_group(DesireShot.GROUP):
		var sw: DesireSweep = n as DesireSweep
		if sw == null or not sw.active:
			continue
		var id: int = sw.get_instance_id()
		if not _shot_seen.has(id):
			_shot_seen[id] = ticks + reaction_ticks(&"_sweep")
		if ticks < _shot_seen[id]:
			continue
		var wait: float = float(maxi(0, sw.arm_f - sw.age))
		var k: float = 999.0
		var tx: float = NAN
		var mv_y: float = NAN
		if sw.mode == DesireSweep.RING:
			var dist: float = hc.distance_to(sw.centre)
			if sw.speed > 0.0 and dist + 6.0 >= sw.radius:
				k = wait + (dist - sw.radius) / sw.speed
				var ga: float = sw.gap_a + sw.gap_spin * k
				var dy0: float = hc.y - sw.centre.y
				if absf(dy0) > 8.0 and sin(ga) * signf(dy0) > 0.15:
					tx = sw.centre.x + cos(ga) * dy0 / sin(ga)  # where the gap's wedge crosses his height (the whole wedge is safe)
				else:
					tx = sw.centre.x + cos(ga) * dist
					mv_y = sw.centre.y + sin(ga) * dist
			elif sw.speed < 0.0 and dist <= sw.radius + 6.0:
				k = wait + (sw.radius - dist) / -sw.speed
				var ga2: float = sw.gap_a + sw.gap_spin * k
				tx = sw.centre.x + cos(ga2) * maxf(70.0, sw.radius * 0.7)  # out through the gap while it is wide
				mv_y = sw.centre.y + sin(ga2) * maxf(70.0, sw.radius * 0.7)
		else:
			var dy: float = sw.b.y - sw.a.y
			if sw.g0 >= 0.0:
				var len: float = maxf(1.0, sw.a.distance_to(sw.b))
				var dv: Vector2 = (sw.b - sw.a) / len
				var y_at: float = sw.a.y + (hc.x - sw.a.x) * (sw.b.y - sw.a.y) / (sw.b.x - sw.a.x if absf(sw.b.x - sw.a.x) > 0.5 else 0.5)
				if sw.va.y > 0.0 and y_at < hc.y + 4.0:
					k = wait + maxf(0.0, (hc.y - 24.0 - y_at) / sw.va.y)
					tx = (sw.a + dv * ((sw.g0 + sw.g1) * 0.5 + sw.gv * k)).x
			elif absf(dy) > 1.0:
				var x_at: float = sw.a.x + (sw.b.x - sw.a.x) * (hc.y - sw.a.y) / dy
				var gapx: float = absf(x_at - hc.x)
				if gapx < 44.0:
					k = wait + gapx / 2.0
					var away: float = signf(hc.x - x_at) if absf(hc.x - x_at) > 1.0 else (1.0 if sw.vb.x <= 0.0 else -1.0)
					tx = hc.x + away * 50.0
		if not is_nan(tx) and k < (110.0 if sw.mode == DesireSweep.SEG and sw.g0 >= 0.0 else 70.0) and k < best_k:
			best_k = k
			target = tx
			target_y = mv_y
	if is_nan(target):
		return false
	target = clampf(target, boss.bounds.x + 16.0, boss.bounds.y - 16.0)
	if absf(target - hero.global_position.x) > 5.0:
		_walk(1 if target > hero.global_position.x else -1)
	if not is_nan(target_y) and room != null and room.stage == &"fall" and not hero.is_on_floor():
		var dyt: float = target_y - hc.y
		if dyt > 14.0:
			_want[&"move_down"] = true  # a dive
		elif dyt < -24.0 and hero.velocity.y >= 0.0 and _rng.randf() < 0.08:
			_tap(&"jump", 4)  # a flare
	return true


## The middle of the nearest stretch of the band's span that no rect covers (the gap), or NAN.
func _gap_x(dm: DesireFinaleHazards.DangerMark) -> float:
	if dm == null or dm.rects.is_empty():
		return NAN
	var b: Rect2 = dm.bounds()
	var best: float = NAN
	var hx: float = hero.global_position.x
	var x: float = b.position.x - 40.0
	while x <= b.end.x + 40.0:
		var covered: bool = false
		for r: Rect2 in dm.rects:
			if x >= r.position.x - 10.0 and x <= r.end.x + 10.0:
				covered = true
				break
		if not covered and (is_nan(best) or absf(x - hx) < absf(best - hx)):
			best = x
		x += 4.0
	return best


func _shots() -> bool:
	_shot_cut_cd = maxi(0, _shot_cut_cd - 1)
	if _shot_busy > 0:
		_shot_busy -= 1
	var me: Rect2 = Rect2(hero.global_position.x - Hero.HALF_W - 3.0, hero.global_position.y - Hero.BODY_H - 2.0, Hero.HALF_W * 2.0 + 6.0, Hero.BODY_H + 4.0)
	var best: DesireShot = null
	var best_k: int = 999
	var alive_ids: Dictionary[int, bool] = {}
	for n: Node in get_tree().get_nodes_in_group(DesireShot.GROUP):
		var s: DesireShot = n as DesireShot
		if not s.active or s.reflected:
			continue
		var id: int = s.get_instance_id()
		alive_ids[id] = true
		if not _shot_seen.has(id):
			_shot_seen[id] = ticks + reaction_ticks(&"_shot")
		if ticks < _shot_seen[id]:
			continue
		var v: Vector2 = s.vel
		if s.orbit_f > 0 or s.spin != 0.0:
			v = Vector2.ZERO if s.spin == 0.0 else (s.global_position - s.centre).normalized() * s.speed
		for k: int in range(0, 27):
			var p: Vector2 = s.global_position + v * float(k)
			if me.grow(s.half.x).has_point(p):
				if k < best_k:
					best_k = k
					best = s
				break
	for id: int in _shot_seen.keys():
		if not alive_ids.has(id):
			_shot_seen.erase(id)
	if best == null:
		return _shot_busy > 0
	shot_reads += 1
	var dx: float = best.global_position.x - hero.global_position.x
	if best.gold and style == &"parry" and best_k <= parry_lead + 3:
		_tap(&"parry", 2)
		_shot_busy = 6
		return true
	if best.cuttable and style != &"ranged" and absf(dx) < REACH_PX - 10.0 and best_k <= 10 and _shot_cut_cd == 0:
		hero.input.mouse_override = best.global_position
		_press(&"attack_a")
		_shot_cut_cd = 4
		return true
	var low: bool = best.global_position.y > hero.global_position.y - 30.0 and absf(best.vel.y) < absf(best.vel.x) * 0.6
	if low and hero.is_on_floor() and best_k <= 14:
		_tap(&"jump", 12)
		_shot_busy = 14
		return true
	var away: int = 1 if dx < 0.0 else -1
	if absf(best.vel.x) > absf(best.vel.y) * 1.5:
		away = 1 if best.vel.x > 0.0 else -1  # a shot flying across: he runs on with it and out from under its line (or jumps, above)
	if (away > 0 and hero.global_position.x > boss.bounds.y - 30.0) or (away < 0 and hero.global_position.x < boss.bounds.x + 30.0):
		away = -away
	_walk(away)
	if best_k <= 8 and not bool(_want.get(&"dash", false)) and _rng.randf() < 0.5:
		_tap(&"dash", 2)
	_shot_busy = 4
	return true


func result() -> Dictionary:
	var r: Dictionary = super()
	r["shot_reads"] = shot_reads
	r["bot"] = "screen"
	r["pose_reads"] = pose_reads
	r["mark_reads"] = mark_reads
	var learned_gaps: Dictionary = {}
	for k: StringName in _gap_learned:
		learned_gaps[String(k)] = _gap_learned[k]
	r["gaps_seen"] = learned_gaps
	return r
