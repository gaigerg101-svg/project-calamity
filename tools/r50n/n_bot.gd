extends RefCounted
## Run 50 lane N: how a person answers the new moves, for the fight bots (tools/r46f/precision_bot.gd and, through it, T's person_bot.gd call it in their
## chain, before the claws' reader). It reads only what a player SEES (Run 17 rule): the leopard's drawn pose name and the crimson marks on screen,
## never the move id or the brain state; it acts through the bot's own reaction model (`_ready_for`: its reaction ticks and its missed reads).
##
## THE TAIL SWEEP: a crimson oval on the floor round him (the ring) and the tail coiled over his back (pose "coil*"), then the spin (pose "sweep*").
##   * outside the ring: stay outside (never walk in while it shows);
##   * inside it with time (the ring is not hot yet): walk out on the near side;
##   * inside it when it is hot (the last 12 tell ticks: its end caps glow) or the spin has started: jump (the hit is a low band on the floor).
##
## THE CHARGE RAKE: he crouches low and growls (pose "charge*"), a crimson streak runs along the floor from his paws past you; then he gallops along it
## (pose "charge_run_red": the crack light is crimson while he runs) and rakes at its end.
##   * on the line: hold still (never walk into him while it shows), and jump when the running body is about 9 ticks away (a full hop is above its
##     42-px band by then); he passes under, rakes past you, and his back is yours;
##   * off the line (behind him, or past its end): stay there.
##
## THE WALL SWIPE: he clings high on a wall (pose "wallswipe*"), a crimson zone with slash hatches lies on the floor from the wall's base outward; he drops and
## skid-rakes out along it (pose "wallswipe_slide_red").
##   * in the zone with time: walk out past its far end; with the zone hot (its second cue) and the end far: hold, and jump the low rake as it comes;
##   * outside it: stay out.
## `tail(bot)` is the one entry the bots call (T's chain): the tail sweep, then the charge, then the wall swipe.

const MARGIN: float = 14.0
const JUMP_AFTER_SNAP: int = 24  ## the sweep's snap comes 36 ticks before the whip: a jump 24 ticks after it is in the air ~9 ticks before the strike (above the band for the whole sweep)


## The ring this tick: {cx, r, hot} from the crimson segments lying on the floor round him, or {} when none shows.
static func ring_seen(bot: Object) -> Dictionary:
	var boss: RimefangR46 = bot.get(&"boss") as RimefangR46
	var hero: Node2D = bot.get(&"hero") as Node2D
	if boss == null or hero == null or not (boss.pose.begins_with("coil") or boss.pose.begins_with("sweep")):
		return {}  # the ring goes with the tail's coil (a person sees both): the charge's chevrons are not a ring
	var floor_y: float = boss.stand_y()
	var lo: float = INF
	var hi: float = -INF
	var n: int = 0
	for l: Dictionary in boss._lines:
		var c: Color = l["c"] as Color
		if not (c.r > 0.6 and c.g < 0.45 and c.b < 0.45):
			continue
		var a: Vector2 = l["a"] as Vector2
		var b2: Vector2 = l["b"] as Vector2
		if a.y < floor_y - 20.0 or a.y > floor_y + 2.0 or b2.y < floor_y - 20.0 or b2.y > floor_y + 2.0:
			continue
		if absf(a.y - b2.y) < 0.5 and absf(a.x - b2.x) > 40.0:
			continue  # a long flat line is the slam's crest path, not a ring
		lo = minf(lo, minf(a.x, b2.x))
		hi = maxf(hi, maxf(a.x, b2.x))
		n += 1
	if n < 12 or hi - lo < 120.0:
		return {}
	var hot: bool = false
	for r: Dictionary in boss._rects:
		var rc: Rect2 = r["r"] as Rect2
		var col: Color = r["c"] as Color
		if col.r > 0.95 and col.g > 0.3 and rc.size.y >= 5.0 and rc.size.x <= 3.0 and (absf(rc.get_center().x - lo) < 6.0 or absf(rc.get_center().x - hi) < 6.0):
			hot = true
	return {"cx": (lo + hi) * 0.5, "r": (hi - lo) * 0.5, "hot": hot}


## true = the bot is busy answering one of the new moves this tick (the bots' one entry).
static func tail(bot: Object) -> bool:
	return _sweep(bot) or charge(bot) or wall(bot)


static func _sweep(bot: Object) -> bool:
	var boss: RimefangR46 = bot.get(&"boss") as RimefangR46
	var hero: Node2D = bot.get(&"hero") as Node2D
	if boss == null or hero == null:
		return false
	var pose: String = boss.pose
	var spin: bool = pose.begins_with("sweep")
	var rg: Dictionary = ring_seen(bot)
	if rg.is_empty() and not spin:
		bot.call(&"_forget", "tail")
		bot.set_meta(&"n50_hot_t", -1)
		return false
	var hp: Vector2 = hero.global_position
	var cx: float = float(rg.get("cx", boss.global_position.x))
	var rad: float = float(rg.get("r", 150.0))
	var dx: float = hp.x - cx
	var side: float = signf(dx) if absf(dx) > 1.0 else -float(boss.facing_f)
	var inside: bool = absf(dx) < rad + MARGIN
	var on_floor: bool = (hero as CharacterBody2D).is_on_floor() if hero is CharacterBody2D else true
	if not inside:
		# stay out while it shows: hold just outside the ring (the bot's fight would walk in to 150 px)
		if absf(dx) < rad + 60.0:
			bot.call(&"walk_to", cx + side * (rad + 50.0), 8.0)
		return true
	# two cues, two reads (each with the bot's own reaction and miss): the ring with the coiled tail, and the snap (the tail whips to its highest point, the ring
	# flashes and its ends glow hot) that a missed first read can still catch
	var hot: bool = bool(rg.get("hot", false))
	if hot and int(bot.get_meta(&"n50_hot_t", -1)) < 0:
		bot.set_meta(&"n50_hot_t", boss.tick)  # when the snap showed (what a person counts from: the whip comes about two dozen ticks later)
	if not bool(bot.call(&"_ready_for", "tail")) and not (hot and bool(bot.call(&"_ready_for", "tail_hot"))):
		return false  # not read yet (its reaction time) or a missed read: whatever it was doing goes on
	if not on_floor:
		return true
	var since_hot: int = boss.tick - int(bot.get_meta(&"n50_hot_t", boss.tick)) if hot else -1
	if spin or since_hot >= JUMP_AFTER_SNAP:
		bot.call(&"_jump")  # the tail comes low: over it, timed to the whip (in the air ~10 ticks before it)
		bot.call(&"_did", "tail_jump")
		return true
	if hot and absf(dx) < rad - 30.0:
		bot.call(&"walk_to", hp.x, 4.0)  # deep in the ring after the snap: no time to walk out, wait for the whip
		return true
	bot.call(&"walk_to", cx + side * (rad + 50.0), 4.0)  # time to walk out on the near side
	bot.call(&"_did", "tail_out")
	return true


## The charge's streak this tick: {x0, x1, dir} (x0 = his end, x1 = the far end) from the widest 3-px crimson bar on his floor while he shows a charge
## pose, or {} when none shows.
static func streak_seen(bot: Object) -> Dictionary:
	var boss: RimefangR46 = bot.get(&"boss") as RimefangR46
	if boss == null or not boss.pose.begins_with("charge"):
		return {}
	var floor_y: float = boss.stand_y()
	var best: Rect2 = Rect2()
	for r: Dictionary in boss._rects:
		var rc: Rect2 = r["r"] as Rect2
		var c: Color = r["c"] as Color
		if c.r > 0.6 and c.g < 0.45 and c.b < 0.45 and rc.size.y <= 3.5 and absf(rc.end.y - floor_y) < 2.0 and rc.size.x > best.size.x:
			best = rc
	if best.size.x < 60.0:
		return {}
	var bx: float = boss.global_position.x
	var near_lo: bool = absf(best.position.x - bx) < absf(best.end.x - bx)
	var x0: float = best.position.x if near_lo else best.end.x
	var x1: float = best.end.x if near_lo else best.position.x
	return {"x0": x0, "x1": x1, "dir": signf(x1 - x0)}


static func charge(bot: Object) -> bool:
	var boss: RimefangR46 = bot.get(&"boss") as RimefangR46
	var hero: Node2D = bot.get(&"hero") as Node2D
	if boss == null or hero == null:
		return false
	var st: Dictionary = streak_seen(bot)
	if st.is_empty():
		bot.call(&"_forget", "charge")
		return false
	var hp: Vector2 = hero.global_position
	var d: float = float(st["dir"])
	var bx: float = boss.global_position.x
	var ahead: float = (hp.x - bx) * d  # how far along his line the hero stands (< 0: behind him)
	var on_line: bool = ahead > -10.0 and (hp.x - float(st["x1"])) * d < 24.0
	if bool(bot.get(&"debug")) and boss.tick % 6 == 0:
		print("R50N BOT charge t=%d pose=%s hx=%.0f bx=%.0f ahead=%.0f x1=%.0f on_line=%s act=%s" % [boss.tick, boss.pose, hp.x, bx, ahead, float(st["x1"]), str(on_line), str((bot.get(&"_seen") as Dictionary).get("charge", {}).get("act_at", -1))])
	if not on_line:
		return absf(hp.x - bx) < 400.0  # off the line: stay there (the fight's own walk would bring him onto it)
	var running: bool = boss.pose == "charge_run_red"
	# two cues, two reads (each with the bot's own reaction and miss): the crouch with its streak, and the big cat breaking into a run at him
	if not bool(bot.call(&"_ready_for", "charge")) and not (running and bool(bot.call(&"_ready_for", "charge_run"))):
		return false  # not read yet, or a missed read
	var on_floor: bool = (hero as CharacterBody2D).is_on_floor() if hero is CharacterBody2D else true
	if running:
		if on_floor and ahead < 145.0:
			bot.call(&"_jump")  # over him: ~13 ticks before his body box arrives (3 of them the jump's squat), a full hop is above its band as he passes
			bot.call(&"_did", "charge_jump")
		return true
	if ahead < 170.0:
		bot.call(&"walk_to", bx + d * 210.0, 6.0)  # still crouching: back off along the line (room to see him come and to jump in time)
		bot.call(&"_did", "charge_room")
		return true
	bot.call(&"walk_to", hp.x, 4.0)  # hold still on the line: wait for him
	return true


## The wall swipe's zone this tick: {x0 (the wall's side), x1 (the far end), hot} from the widest 3-px crimson bar on his floor while he shows a wall-swipe pose.
static func zone_seen(bot: Object) -> Dictionary:
	var boss: RimefangR46 = bot.get(&"boss") as RimefangR46
	if boss == null or not boss.pose.begins_with("wallswipe"):
		return {}
	var floor_y: float = boss.stand_y()
	var best: Rect2 = Rect2()
	var hot: bool = false
	for r: Dictionary in boss._rects:
		var rc: Rect2 = r["r"] as Rect2
		var c: Color = r["c"] as Color
		if c.r > 0.6 and c.g < 0.45 and c.b < 0.45 and rc.size.y <= 3.5 and absf(rc.end.y - floor_y) < 2.0 and rc.size.x > best.size.x:
			best = rc
		if c.r > 0.95 and c.g > 0.3 and rc.size.y >= 8.0 and rc.size.x <= 3.0:
			hot = true
	if best.size.x < 60.0:
		return {}
	var wx: float = boss.global_position.x if boss.on_wall else float(bot.get_meta(&"n50_wall_x", boss.global_position.x))
	if boss.on_wall:
		bot.set_meta(&"n50_wall_x", wx)
	var near_lo: bool = absf(best.position.x - wx) < absf(best.end.x - wx)
	return {"x0": best.position.x if near_lo else best.end.x, "x1": best.end.x if near_lo else best.position.x, "hot": hot}


static func wall(bot: Object) -> bool:
	var boss: RimefangR46 = bot.get(&"boss") as RimefangR46
	var hero: Node2D = bot.get(&"hero") as Node2D
	if boss == null or hero == null:
		return false
	var z: Dictionary = zone_seen(bot)
	if z.is_empty():
		bot.call(&"_forget", "wallswipe")
		return false
	var hp: Vector2 = hero.global_position
	var x0: float = float(z["x0"])
	var x1: float = float(z["x1"])
	var d: float = signf(x1 - x0) if absf(x1 - x0) > 1.0 else 1.0
	var along: float = (hp.x - x0) * d  # how far out along the zone the hero stands
	var inside: bool = along > -30.0 and (hp.x - x1) * d < 16.0
	if not inside:
		if absf(hp.x - x1) < 60.0:
			bot.call(&"walk_to", x1 + d * 50.0, 8.0)  # just past the end: stay out
			return true
		return false
	var sliding: bool = boss.pose == "wallswipe_slide_red"
	var dropping: bool = boss.pose == "wallswipe_drop_red"
	if dropping and int(bot.get_meta(&"n50_drop_t", -1)) < 0:
		bot.set_meta(&"n50_drop_t", boss.tick)  # he left the wall: the skid starts at its base ~16 ticks later
	elif not dropping and not sliding:
		bot.set_meta(&"n50_drop_t", -1)
	var hot: bool = bool(z.get("hot", false))
	if not bool(bot.call(&"_ready_for", "wallswipe")) and not (hot and bool(bot.call(&"_ready_for", "wallswipe_hot"))) and not (sliding and bool(bot.call(&"_ready_for", "wallswipe_slide"))):
		return false
	var on_floor: bool = (hero as CharacterBody2D).is_on_floor() if hero is CharacterBody2D else true
	var bx: float = boss.global_position.x
	if dropping:
		# close to the wall's base, the skid's box (80 px at his paws) reaches him soon after the landing: jump timed from the leave (drop ~16 ticks, then 7.5 px a
		# tick), so he is ~9 ticks in the air when the box arrives
		var contact: float = 16.0 + maxf(0.0, along - 88.0) / 7.5
		if on_floor and float(boss.tick - int(bot.get_meta(&"n50_drop_t", boss.tick))) >= contact - 12.0:
			bot.call(&"_jump")
			bot.call(&"_did", "wall_jump")
		return true
	if sliding:
		var ahead: float = (hp.x - bx) * d
		if on_floor and ahead > -10.0 and ahead < 170.0:
			bot.call(&"_jump")  # over the low rake: ~12 ticks before its box (80 px at his paws, 7.5 px a tick) reaches him, in the air ~9 of them
			bot.call(&"_did", "wall_jump")
		return true
	var out: float = (x1 + d * 40.0 - hp.x) * d  # px to walk to be past the zone
	if not hot or out < 70.0:
		bot.call(&"walk_to", x1 + d * 50.0, 4.0)  # walk out past the far end
		bot.call(&"_did", "wall_out")
		return true
	if along < 90.0:
		bot.call(&"walk_to", x0 + d * 120.0, 4.0)  # under the drop: step out from the wall's base, then jump the rake
		return true
	bot.call(&"walk_to", hp.x, 4.0)  # too deep to walk out now: hold, the rake is jumped
	return true
