class_name R50Moves
extends RefCounted
## Run 50 lane N (GG 25 Nov after Run 49: "more attacks"): Rimefang's new moves. R46Moves forwards every move `kind` it does not know here (the lead's
## `# R50` hook at each phase of r46_moves.gd); the rows live in data/bosses/rimefang_r50_moves.json, laid over the move table by RimefangR46.r46_data()
## only while F2 SNOW BOSS > R50 NEW ATTACKS is ON (OFF: no row names a kind of ours, so nothing here ever runs). RefCounted and tick-counted: the boss's
## own 60 Hz tick drives every phase (hit-stop and the Beats freeze stop it), no Timer, no delta.
##
## THE TAIL SWEEP (kind "tail": rows `tail_sweep` from phase 2 on, `tail_sweep_teach` once in phase 1). He plants, the tail coils HIGH over his back (the
## tell, 40 ticks every time, never shortened by learning; the teaching one 52), and a crimson ring lies on the floor round him at the tail's reach from
## the FIRST tell tick (hot for the last 12). Then he spins on the spot: the tail whips down, sweeps low behind him, under him and out the other side, and he
## ends facing the other way (the clip n_tail draws the spin's second half mirrored about his anchor; the code turns his facing at the end of the move, the
## same pixels). Counter: JUMP it (the hit is a band `band_h` px tall on the floor) or stay OUT of the ring. After it his back is to you (the window).
## Danger is crimson (the ring, the crack light, the eyes); gold never shows (it cannot be parried).
##
## THE CHARGE RAKE (kind "charge": row `charge_rake`, from phase 2 on). A crouch-and-growl (the clip n_charge: everything low and forward, the jaw growling,
## the tail straight out behind: 40 ticks every time) with a crimson streak along the floor on his line, from his paws to where the run will end (past the
## hero by `overshoot_px`), chevrons pointing the way, from the FIRST tell tick; the end follows the hero until `lock_f` before the run, then it is fixed (never
## re-aimed). Then he gallops along the line at `speed` px/tick (lane R's gallop, drawn by the DISTANCE run so the paws stay planted, its crimson twin when
## R has made it) and rakes at its end (the claws' rake1 strike, one swipe). The body hits low (a band `run_box` high: a full jump clears it).
## Counter: jump over him, or hook up. His back is to you after the rake (the window).
##
## THE WALL SWIPE (kind "wallswipe": row `wall_swipe`, from phase 2 on; the leftover). He runs to the wall face nearest the hero, clings and climbs (the cling
## clip, red from tick 8) while a crimson zone lies on the floor from the wall's base out `reach_px`, slash hatches leaning away from the wall, from the FIRST
## tell tick; at `hot_k` of the tell (the second cue) the zone flashes RED_HOT, then stays hot with caps. Then he drops off the wall to its base (<= 7.5 px a
## tick, drawn as rake1's swipe on the flight path) and skid-rakes OUT along the zone to its end, a low band at his front paws. Counter: jump the low rake as it
## reaches you, stand beyond the zone, or hook up. If no face is within `wall_max_px` of the hero, the move gives up in POSITION (PLAN picks again; its cooldown
## is spent): never a swipe that cannot reach him.
##
## Anything else that is not R46's (a kind no row of ours names) keeps the lead's stub: drawn idle, every phase ends at once (never a crash, never a frozen boss).

## Every kind R46Moves (and R49Moves through it) already handles; any other kind is ours.
const R46_KINDS: Array[String] = ["", "claws", "pounce", "wall_launch", "roll", "lances", "slam", "dive", "hop", "ball"]
const TAIL: String = "tail"
const CHARGE: String = "charge"
const WALL: String = "wallswipe"
## Our kinds the den's brain grades by how far he must run to reach their band (R49Selector._percepts, an `# R50` hunk), like the claws.
const GRADED: Array[String] = ["tail", "charge"]
const GALLOP_DIR: String = "res://assets/bosses/rimefang_r50/"  ## lane R's gallop, read here whatever R50 FRAMES says (the charge never draws a sliding walk)
const RING_SEGS: int = 32
const RING_W: int = 3  ## the floor ring's thickness (px): as bold as lane T's 3-px landing footprint

static var calls: Array[String] = []  ## the stub's log (tests/r50_lead_wiring_test.gd clears it in before_test); unknown kinds only
static var _gallop: Dictionary = {}


static func owns(kind: String) -> bool:
	return not R46_KINDS.has(kind)


static func on() -> bool:
	return F2Tunables.get_b(F2Tunables.R50_NEW_ATTACKS, F2Tunables.R50_NEW_ATTACKS_DEFAULT)


## The den's utility grades this kind by distance (approach_f) as it does the claws: only ours, only while the row is ON (OFF = Run 49's brain exactly).
static func graded(kind: String) -> bool:
	return GRADED.has(kind) and on()


static func _log(s: String) -> void:
	calls.append(s)
	if calls.size() > 256:
		calls.pop_front()


static func _row(cur: Dictionary) -> Dictionary:
	return cur.get("row", {}) as Dictionary


# ------------------------------------------------------------------ the phases (R46Moves calls these with the boss)
static func position_begin(b: RimefangR46, cur: Dictionary) -> void:
	var k: String = R46Moves.kind_of(cur)
	if k == TAIL or k == CHARGE:
		cur["pos_t"] = 0
		cur["spot_x"] = b.band_spot_x(_row(cur))
		return
	if k == WALL:
		_wall_position_begin(b, cur)
		return
	_log("position_begin:" + k)
	cur["spot_x"] = b._pos.x


## true = in place (the tell starts)
static func position_tick(b: RimefangR46, cur: Dictionary, t: int) -> bool:
	var k: String = R46Moves.kind_of(cur)
	if k == TAIL or k == CHARGE:
		return _tail_position(b, cur, t)  # (the same: into the band on his footing)
	if k == WALL:
		if b.on_wall:
			b.drop_from_wall()  # (a bound down, drawn) then the run to this wall
			return false
		# R51 begin: lane Q (AUDIT 17, F2 SNOW BOSS > R51 FIXES): Run 50 clamped spot_x onto the footing he stood on when POSITION began, so a stale spot (or the wall
		# on ANOTHER footing) made run_to "arrive" far from the wall and the tell's cling_on put him on it 496 px away in one tick. The spot is the wall's own;
		# he runs to it on his footing (across a seam: the den's floor pieces touch), bounds onto it over a gap, and gives the swipe up AT ONCE when the run
		# or the capped bound cannot reach it inside POSITION's 60 ticks (never 60 ticks of running for nothing, never a cling teleport)
		if R51QFixes.on():
			var r51_w: Dictionary = cur.get("wall", {}) as Dictionary
			if not r51_w.is_empty():
				var r51_sx: float = (r51_w.get("pos", b._pos) as Vector2).x + (40.0 if r51_w.get("kind", &"wall_l") == &"wall_l" else -40.0)
				var r51_pmax: int = int(RimefangR46.r46_data().get("position_max_f", 60))
				var r51_dir: float = -1.0 if r51_sx < b._pos.x else 1.0
				var r51_mine: bool = r51_sx >= b.foot_x0() - 2.0 and r51_sx <= b.foot_x1() + 2.0
				var r51_edge: float = b.foot_x0() if r51_dir < 0.0 else b.foot_x1()
				var r51_next: Dictionary = {} if r51_mine else b.geo.footing_at(r51_edge + r51_dir * 4.0, b.stand_y())
				var r51_seam: bool = not r51_next.is_empty() and absf((r51_next["pos"] as Vector2).y - b.stand_y()) < 2.0
				if r51_mine or r51_seam:
					cur["spot_x"] = r51_sx
					var r51_run: float = maxf(1.0, float((b.data().get("speed", {}) as Dictionary).get("run", 6.5)))
					if absf(r51_sx - b._pos.x) > 2.0 and t + ceili(absf(r51_sx - b._pos.x) / r51_run) + 10 >= r51_pmax:
						cur["void"] = true
						b.log_ev.append("wall_swipe_void")
						b.fsm.go(&"plan")
						return false
					if r51_mine:
						return b.run_to(r51_sx)
					if absf(b._pos.x - r51_edge) < 1.0:
						b.settle_on(Vector2(r51_edge + r51_dir * 2.0, b.stand_y()))  # onto the next piece of floor
					b.run_to(r51_sx)
					return false
				var r51_to: Vector2 = b.landing_point(Vector2(r51_sx, b.stand_y() - 8.0))
				var r51_px: float = maxf(1.0, float((RimefangR46.r46_data().get("bound", {}) as Dictionary).get("px_f", 10.0)))
				if t + ceili(r51_to.distance_to(b._pos) / r51_px) + 4 >= r51_pmax:
					cur["void"] = true
					b.log_ev.append("wall_swipe_void")
					b.fsm.go(&"plan")
					return false
				cur["spot_x"] = r51_to.x  # the run after the landing goes to the wall's own spot
				b._bound_settle(r51_to, 22, 60.0)
				return false
		# R51 end
		return b.run_to(float(cur.get("spot_x", b._pos.x)))
	_log("position_tick:" + k)
	return true


static func tell_begin(b: RimefangR46, cur: Dictionary) -> void:
	var k: String = R46Moves.kind_of(cur)
	if k == TAIL:
		b.face_hero()
		cur["dir"] = b.facing_f  # toward the hero: the sweep starts behind him and ends on this side
		cur["cx"] = b._pos.x  # the ring's centre (he never moves while it shows)
		b.log_ev.append("tail_teach" if bool(_row(cur).get("teach", false)) else "tail_sweep")
		return
	if k == CHARGE:
		_charge_begin(b, cur)
		return
	if k == WALL:
		# R51 begin: lane Q (AUDIT 17): never a cling teleport: still > 80 px from the face (POSITION ran out short of it), the move gives up (PLAN picks again)
		if R51QFixes.on() and absf(b._pos.x - (((cur.get("wall", {}) as Dictionary).get("pos", b._pos)) as Vector2).x) > 80.0:
			cur["void"] = true
			b.log_ev.append("wall_swipe_void")
			b.fsm.go(&"plan")
			return
		# R51 end
		b.cling_on(cur.get("wall", {}) as Dictionary)
		# the cling drawing hangs ~88 px below its middle (its origin): he springs straight onto the wall high enough that no drawn pixel is below the floor
		# (the lead's look: the tail hung under the floor line at the climb's start), then climbs the rest
		b._pos.y = minf(b._pos.y, b.stand_y() - float(_row(cur).get("cling_min_dy", 92)))
		cur["dir"] = -b.wall_side  # out from the wall
		cur["cling_y"] = b.stand_y() - float(_row(cur).get("cling_dy", 120))
		b.log_ev.append("wall_swipe")
		return
	_log("tell_begin:" + k)
	if b != null:
		b.face_hero()


static func tell_tick(b: RimefangR46, cur: Dictionary, t: int, tf: int) -> void:
	var k: String = R46Moves.kind_of(cur)
	if k == TAIL:
		_tail_tell(b, cur, t, tf)
		return
	if k == CHARGE:
		_charge_tell(b, cur, t, tf)
		return
	if k == WALL:
		_wall_tell(b, cur, t, tf)
		return
	_log("tell_tick:" + k)


static func strike_begin(b: RimefangR46, cur: Dictionary) -> void:
	var k: String = R46Moves.kind_of(cur)
	if k == TAIL or k == CHARGE or k == WALL:
		b.clear_marked()  # one hit per move: the hero's hurtbox is remembered from here on
		cur["hit"] = false
		cur["run_d"] = 0.0
		cur["rake_t"] = -1
		if k == WALL:
			_wall_strike_begin(b, cur)
		return
	_log("strike_begin:" + k)


## true = the strike is over
static func strike_tick(b: RimefangR46, cur: Dictionary, t: int) -> bool:
	var k: String = R46Moves.kind_of(cur)
	if k == TAIL:
		return _tail_strike(b, cur, t)
	if k == CHARGE:
		return _charge_strike(b, cur, t)
	if k == WALL:
		return _wall_strike(b, cur, t)
	_log("strike_tick:" + k)
	return true


static func recover_begin(_b: RimefangR46, cur: Dictionary) -> void:
	var k: String = R46Moves.kind_of(cur)
	if k == TAIL or k == CHARGE or k == WALL:
		cur["turned"] = false
		return
	_log("recover_begin:" + k)


static func recover_tick(b: RimefangR46, cur: Dictionary, t: int, n: int) -> void:
	var k: String = R46Moves.kind_of(cur)
	if k == TAIL:
		_tail_recover(b, cur, t, n)
		return
	if k == CHARGE or k == WALL:
		b.draw_seg(String(_row(cur).get("rake_clip", "rake1")), &"recover", clampf(float(t) / float(maxi(1, n)), 0.0, 1.0), "", "pant")
		return
	_log("recover_tick:" + k)


# R51 begin: lane T: the charge's band spot, picked once: the first spot off his own position is kept; the hero inside the band (the spot = his own x)
# still starts the move where he is
static func r51_lock_spot(cur: Dictionary, spot: float, pos_x: float) -> float:
	if absf(spot - pos_x) < 1.0:
		return spot
	if cur.has("r51_spot"):
		return float(cur["r51_spot"])
	cur["r51_spot"] = spot
	return spot


# R51 end
# ------------------------------------------------------------------ THE TAIL SWEEP
static func _tail_position(b: RimefangR46, cur: Dictionary, _t: int) -> bool:
	if b.on_wall:
		b.drop_from_wall()  # every ground move starts on the footing (a drawn bound down)
		return false
	var r: Dictionary = _row(cur)
	if not b.hero_on_my_footing():
		if b.bound_to_hero_footing():
			cur["spot_x"] = b.band_spot_x(r)
		return false
	cur["spot_x"] = b.band_spot_x(r)  # the spot follows him (it is his own position once the hero is inside the band)
	# R51 begin: lane T (F2 SNOW BOSS > R51 STRINGS): the charge's spot is picked once (Q's audit 01:13: a hero walking past re-aimed it every tick, so he
	# galloped past him, skidded and galloped back for ~110 ticks and gave the move up); the hero stepping into its band still starts it where he is
	if RimefangR46.r51_strings_on() and R46Moves.kind_of(cur) == CHARGE:
		cur["spot_x"] = r51_lock_spot(cur, float(cur["spot_x"]), b._pos.x)
	# R51 end
	# R51 begin: lane T (F2 SNOW BOSS > R51 STRINGS): already on the spot: the tail's tell starts from the pose he holds (no 1-tick walk drawing); arrived
	# facing away from the hero: the skid and the turn clip first (AUDIT 10)
	if RimefangR46.r51_strings_on():
		if absf(float(cur["spot_x"]) - b._pos.x) >= 1.0 and not b.run_to(float(cur["spot_x"])):
			return false
		return not b.r51_turn_first()
	# R51 end
	return b.run_to(float(cur["spot_x"]))


## The tell tick (from 1) the ring goes hot: the clip's snap (n_tail json "hot_k" = 28 / 52) at the same fraction of whatever tell the row gives.
static func hot_tick(r: Dictionary, tf: int) -> int:
	return roundi(float(r.get("hot_k", 0.5385)) * float(tf)) + 1


## The reach of the sweep (px from his middle): the ring's radius and the hitbox's half width.
static func reach_px(r: Dictionary) -> float:
	return float(r.get("reach_px", 150))


static func _clip(r: Dictionary) -> String:
	return String(r.get("clip", "n_tail"))


static func _tail_tell(b: RimefangR46, cur: Dictionary, t: int, tf: int) -> void:
	var r: Dictionary = _row(cur)
	var red: bool = t >= int((RimefangR46.r46_data()["floors"] as Dictionary).get("red_from", 8))
	var k01: float = clampf(float(t - 1) / float(maxi(1, tf)), 0.0, 1.0)  # (t counts from 1: the clip's first tell drawing shows on the first tick)
	b.draw_seg(_clip(r), &"tell", k01, "_red" if red else "", "coil_red" if red else "coil")  # its own pose names: the tail's coil is not the claws' crouch (the bots read the pose)
	# THE SECOND CUE (the lead, 19:10: the pounce's lock flash is what recovers a missed first read): at `hot_k` of the tell the tail SNAPS to its highest point
	# (the clip's drawing at the same fraction) and the ring flashes RED_HOT for 3 ticks, then stays solid with its hot caps until the strike
	var hot_at: int = hot_tick(r, tf)
	var hot: bool = t >= hot_at
	var c: Color = RimefangR46.RED_HOT if hot and t < hot_at + 3 else (RimefangR46.RED_LINE if hot else RimefangR46.RED_MID)
	var cx: float = float(cur.get("cx", b._pos.x))
	ring(b, cx, b.stand_y(), reach_px(r), c, hot)  # from the FIRST tell tick: where the tail will reach
	if bool(r.get("teach", false)):
		ring(b, cx, b.stand_y(), reach_px(r) - 8.0, c, false)  # the teaching sweep: a double ring (a shape, not only a colour)
	if red:
		_eyes(b, RimefangR46.RED_HOT if hot else RimefangR46.RED_MID)


static func _tail_strike(b: RimefangR46, cur: Dictionary, t: int) -> bool:
	var r: Dictionary = _row(cur)
	var sf: int = maxi(1, int(r.get("strike_f", 14)))
	var u: int = t - 1  # the strike's tick from 0 (the clip's strike drawings are 1 tick each at the table's 14 ticks)
	b.draw_seg(_clip(r), &"strike", clampf(float(u) / float(sf), 0.0, 1.0), "_red", "sweep_red")
	var dir: float = float(int(cur.get("dir", b.facing_f)))
	var cx: float = float(cur.get("cx", b._pos.x))
	var rr: float = reach_px(r)
	var box: Rect2 = sweep_box(r, u, dir, cx, b.stand_y())
	if box.size.x > 0.0:
		ring(b, cx, b.stand_y(), rr, RimefangR46.RED_LINE, true)  # the ring stays hot while the tail is low
		if b._hit(box, false, int(r.get("damage", 1)), b._v2(r.get("knock", [220, -160]))):
			b.log_hit(StringName(String(cur.get("id", ""))))
			cur["hit"] = true
			b.stats["tail_hits"] = int(b.stats.get("tail_hits", 0)) + 1
	if u == int((r.get("hit_front", [5, 9]) as Array)[0]):
		Events.camera_shake.emit(2, 6)
		for i: int in 8:  # snow kicked up where the tail lands on the hero's side
			b._bit(Vector2(cx + dir * rr * (0.4 + 0.07 * float(i)), b.stand_y() - 2.0), Vector2(b.rng.randf_range(-0.8, 0.8), b.rng.randf_range(-1.6, -0.4)),
				RimefangR46.ICE_HI if i % 2 == 0 else RimefangR46.ICE_MID, 16, Vector2(2, 1))
	return t >= sf


## The hitbox of strike tick u (0-based): low behind him first, then the whole floor round him (the tail passes under him), then low on the hero's side.
## A band `band_h` px tall on the floor: a jump clears it. Rect2() (empty) when the tail is not low.
static func sweep_box(r: Dictionary, u: int, dir: float, cx: float, floor_y: float) -> Rect2:
	var rr: float = reach_px(r)
	var h: float = float(r.get("band_h", 30))
	var inner: float = float(r.get("inner_px", 20))
	var back: Array = r.get("hit_back", [1, 3]) as Array
	var mid: Array = r.get("hit_all", [3, 5]) as Array
	var front: Array = r.get("hit_front", [5, 9]) as Array
	var x0: float = 0.0
	var x1: float = 0.0
	if u >= int(back[0]) and u < int(back[1]):
		x0 = cx - dir * rr
		x1 = cx - dir * inner
	elif u >= int(mid[0]) and u < int(mid[1]):
		x0 = cx - rr
		x1 = cx + rr
	elif u >= int(front[0]) and u < int(front[1]):
		x0 = cx + dir * inner
		x1 = cx + dir * rr
	else:
		return Rect2()
	return Rect2(minf(x0, x1), floor_y - h, absf(x1 - x0), h)


static func _tail_recover(b: RimefangR46, cur: Dictionary, t: int, n: int) -> void:
	var r: Dictionary = _row(cur)
	b.draw_seg(_clip(r), &"recover", clampf(float(t) / float(maxi(1, n)), 0.0, 1.0), "", "pant")
	if t >= n and not bool(cur.get("turned", false)):
		cur["turned"] = true
		# the clip ended on the rest drawing MIRRORED (he spun round): from now on he faces the other way, drawn unmirrored (the same pixels)
		b.facing_f = -int(cur.get("dir", b.facing_f))


# ------------------------------------------------------------------ THE CHARGE RAKE
static func _charge_begin(b: RimefangR46, cur: Dictionary) -> void:
	b.face_hero()
	cur["dir"] = b.facing_f  # the line: it never turns
	cur["x0"] = b._pos.x
	cur["end_x"] = charge_end(b, _row(cur), b._pos.x, b.facing_f, b.hero_feet().x)
	b.log_ev.append("charge_rake")


## How far past the line's end the rake reaches (he stops rake_at_px before it, lunges lunge_px, the claws' box starts 8 px out and is box_reach long): the
## streak is drawn this much farther, so the mark is the whole danger.
static func rake_tail(r: Dictionary) -> float:
	return maxf(0.0, float(r.get("lunge_px", 24)) + 8.0 + float(r.get("box_reach", 92)) - float(r.get("rake_at_px", 50)))


## Where the run ends: past the hero by overshoot_px along the line (at least min_run_px from the start), inside his footing.
static func charge_end(b: RimefangR46, r: Dictionary, x0: float, dir: int, hero_x: float) -> float:
	var d: float = float(dir)
	var want: float = maxf((hero_x - x0) * d + float(r.get("overshoot_px", 60)), float(r.get("min_run_px", 200)))
	want = minf(want, float(r.get("max_run_px", 640)))
	return clampf(x0 + d * want, b.foot_x0() + 40.0, b.foot_x1() - 40.0)


static func _charge_tell(b: RimefangR46, cur: Dictionary, t: int, tf: int) -> void:
	var r: Dictionary = _row(cur)
	var red: bool = t >= int((RimefangR46.r46_data()["floors"] as Dictionary).get("red_from", 8))
	var lock_at: int = tf - int(r.get("lock_f", 10))
	var dir: int = int(cur.get("dir", b.facing_f))
	b.facing_f = dir
	if t <= lock_at:
		cur["end_x"] = charge_end(b, r, float(cur.get("x0", b._pos.x)), dir, b.hero_feet().x)  # the end follows the hero until the lock
	b.draw_seg(String(r.get("clip", "n_charge")), &"tell", clampf(float(t - 1) / float(maxi(1, tf)), 0.0, 1.0), "_red" if red else "", "charge_red" if red else "charge")
	streak(b, b._pos.x + float(dir) * float(r.get("streak_from_px", 70)), float(cur["end_x"]) + float(dir) * rake_tail(r), b.stand_y(), t > lock_at)
	if red:
		_eyes(b, RimefangR46.RED_HOT if t > lock_at else RimefangR46.RED_MID)


## true = the strike is over. The run (the launch drawings, then the gallop by distance), the body box low on the line, then one rake at the end.
static func _charge_strike(b: RimefangR46, cur: Dictionary, t: int) -> bool:
	var r: Dictionary = _row(cur)
	var dir: int = int(cur.get("dir", b.facing_f))
	var d: float = float(dir)
	var end_x: float = float(cur.get("end_x", b._pos.x))
	b.facing_f = dir
	var rake_t: int = int(cur.get("rake_t", -1))
	if rake_t < 0:
		var u: int = t - 1
		var ramp: Array = r.get("launch", [4.0, 6.0]) as Array
		var sp: float = float(ramp[u]) if u < ramp.size() else float(r.get("speed", 7.0))
		var rake_at: float = float(r.get("rake_at_px", 50))
		var left: float = (end_x - rake_at * d - b._pos.x) * d
		var step: float = clampf(left, 0.0, sp)
		b._pos.x = clampf(b._pos.x + d * step, b.foot_x0(), b.foot_x1())
		b._pos.y = b.stand_y()
		cur["run_d"] = float(cur.get("run_d", 0.0)) + step
		var launch_f: int = int(r.get("launch_draw_f", 5))
		if u < launch_f:
			b.draw_seg(String(r.get("clip", "n_charge")), &"strike", clampf(float(u) / float(launch_f), 0.0, 1.0), "_red", "charge_run_red")
		else:
			draw_gallop(b, float(cur["run_d"]))
		streak(b, b._pos.x + d * float(r.get("streak_from_px", 70)), end_x + d * rake_tail(r), b.stand_y(), true)
		var bw: Array = r.get("run_box", [64, 42]) as Array
		var box: Rect2 = Rect2(b._pos.x + d * 20.0 - float(bw[0]) * 0.5, b.stand_y() - 8.0 - float(bw[1]), float(bw[0]), float(bw[1]))
		if b._hit(box, false, int(r.get("damage", 1)), b._v2(r.get("knock", [240, -160]))):
			b.log_hit(StringName(String(cur.get("id", ""))))
			cur["hit"] = true
			b.stats["charge_hits"] = int(b.stats.get("charge_hits", 0)) + 1
		if t % 3 == 0:
			b._scrape(Vector2(b._pos.x - d * 40.0, b.stand_y() - 2.0), 0, 0.6)  # snow kicked up behind the hind paws
		if left <= 0.5 or step <= 0.0 or u >= int(r.get("max_run_f", 110)):
			cur["rake_t"] = 0  # the rake starts next tick, where he stopped
		return false
	# the rake: one swipe of the claws' strike (the same drawings), the claw box in front, a short lunge
	cur["rake_t"] = rake_t + 1
	var rf: int = int(r.get("rake_f", 12))
	var act: int = int(r.get("active_f", 4))
	b.draw_seg(String(r.get("rake_clip", "rake1")), &"strike", clampf(float(rake_t) / float(rf), 0.0, 1.0), "_red", "strike_red")
	if rake_t >= 2 and rake_t < 2 + act:
		b._pos.x = clampf(b._pos.x + d * float(r.get("lunge_px", 24)) / float(act), b.foot_x0(), b.foot_x1())
		if rake_t == 2:
			b.spawn_fx("claw", Vector2.ZERO, false)
		if b._hit(b.claw_box(r), false, int(r.get("damage", 1)), b._v2(r.get("knock", [240, -160]))):
			b.log_hit(StringName(String(cur.get("id", ""))))
			cur["hit"] = true
			b.stats["charge_hits"] = int(b.stats.get("charge_hits", 0)) + 1
	return rake_t + 1 >= rf


## Lane R's gallop (assets/bosses/rimefang_r50/gallop, 24 drawings on ones, `stride_px` a cycle) at the drawing the distance run says (the paws stay planted at
## any speed), its crimson-crack twin `gallop_red` when R has made it (the run IS the danger, like the pounce's flight); the walk only when no gallop exists.
## Always this drawing, whatever R50 TELEGRAPHS says: lane T's r50_draw_gait adds gallop_in / skid at speed changes the charge does not have (a 2-tick
## launch drawn by n_charge, then a constant 7) and has no red variant.
static func draw_gallop(b: RimefangR46, dist: float) -> void:
	var c: Dictionary = gallop_clip()
	if c.is_empty():
		b._draw_walk()
		b.pose = "charge_run_red"
		return
	var n: int = int(c.get("frames", 1))
	var stride: float = maxf(1.0, float(c.get("stride_px", 156.0)))
	var tot: int = int(c.get("total", n))
	var f: int = RimefangClips.frame_at(c, int(fposmod(dist, stride) / stride * float(tot) + 1e-6))  # (R's formula: the epsilon stops float error repeating a drawing)
	b._put_a(c, f, "_red", "charge_run_red")


static func gallop_clip() -> Dictionary:
	if not _gallop.is_empty():
		return _gallop
	var jp: String = GALLOP_DIR + "gallop.json"
	var pp: String = GALLOP_DIR + "gallop.png"
	if not FileAccess.file_exists(jp) or not ResourceLoader.exists(pp):
		return {}
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(jp))
	var tex: Texture2D = load(pp) as Texture2D
	if not (raw is Dictionary) or tex == null:
		return {}
	_gallop = RimefangClips._parse(raw as Dictionary, tex)
	_gallop["id"] = "gallop"
	if ResourceLoader.exists(GALLOP_DIR + "gallop_red.png"):
		_gallop["texture_red"] = load(GALLOP_DIR + "gallop_red.png") as Texture2D
	_gallop["stride_px"] = float((raw as Dictionary).get("stride_px", 156.0))
	return _gallop


## The charge's line on the floor: a 3-px crimson bar from x0 to x1 (pulsing RED_LINE / RED_MID while it tracks, solid once locked), chevrons every 40 px
## pointing the way he will run, a hot cap at its end once locked. Whole pixels, solid (never dotted).
static func streak(b: RimefangR46, x0: float, x1: float, floor_y: float, locked: bool) -> void:
	var d: float = signf(x1 - x0) if absf(x1 - x0) > 1.0 else 1.0
	var col: Color = RimefangR46.RED_LINE if locked or (b.tick / 6) % 2 == 0 else RimefangR46.RED_MID
	var lo: float = roundf(minf(x0, x1))
	var w: float = roundf(absf(x1 - x0))
	b._mark_rect(Rect2(lo, roundf(floor_y) - 3.0, w, 3.0), col, true, 0)
	var x: float = x0 + d * 24.0
	while (x1 - x) * d > 12.0:
		var tip: Vector2 = Vector2(roundf(x), roundf(floor_y) - 6.0)
		b._mark_line(tip, tip + Vector2(-d * 6.0, -5.0), col, 1)
		b._mark_line(tip, tip + Vector2(-d * 6.0, 5.0), col, 1)
		x += d * 40.0
	if locked:
		b._mark_rect(Rect2(roundf(x1) - 1.0, roundf(floor_y) - 8.0, 2.0, 8.0), RimefangR46.RED_HOT, true, 0)


# ------------------------------------------------------------------ THE WALL SWIPE
static func _wall_position_begin(b: RimefangR46, cur: Dictionary) -> void:
	var r: Dictionary = _row(cur)
	var hx: float = b.hero_feet().x
	var w: Dictionary = b.geo.wall_near(hx)
	if w.is_empty() or absf((w["pos"] as Vector2).x - hx) > float(r.get("wall_max_px", 220)) or not wall_in_view(b, w, b.stand_y() - float(r.get("cling_dy", 120))):
		cur["void"] = true
		b.log_ev.append("wall_swipe_void")
		b.fsm.go(&"plan")  # no wall near him: never a swipe that cannot reach him (the pick's cooldown is spent, PLAN picks again at once)
		return
	cur["wall"] = w
	var wx: float = (w["pos"] as Vector2).x
	cur["spot_x"] = clampf(wx + (40.0 if w.get("kind", &"wall_l") == &"wall_l" else -40.0), b.foot_x0(), b.foot_x1())


## The whole cling must be ON SCREEN (the lead, after today's wall-launch bug): the face inside the hero's view (8 px in; the drawn body hangs from it INTO the
## room) and the cling height inside it (40 px under its top). No camera (a test without one): true.
static func wall_in_view(b: RimefangR46, w: Dictionary, cling_y: float) -> bool:
	var view: Rect2 = b.cam_view()
	if not view.has_area():
		return true
	var wx: float = (w["pos"] as Vector2).x
	return wx >= view.position.x + 8.0 and wx <= view.end.x - 8.0 and cling_y >= view.position.y + 40.0 and cling_y <= view.end.y


## The zone's two ends on the floor: from the wall's base (+ start_px) out reach_px.
static func wall_zone(r: Dictionary, wx: float, dir: float) -> Vector2:
	return Vector2(wx + dir * float(r.get("start_px", 30)), wx + dir * float(r.get("reach_px", 240)))


static func _wall_tell(b: RimefangR46, cur: Dictionary, t: int, tf: int) -> void:
	var r: Dictionary = _row(cur)
	var red: bool = t >= int((RimefangR46.r46_data()["floors"] as Dictionary).get("red_from", 8))
	if b.on_wall:
		b.climb_toward(float(cur.get("cling_y", b._pos.y)), float(r.get("climb_px_f", 7.5)))
	b.draw_cling(red)
	b.pose = "wallswipe_red" if red else "wallswipe"  # its own name: the bots read it (the wall launch's cling is not this)
	var hot_at: int = hot_tick(r, tf)
	var hot: bool = t >= hot_at
	var dir: float = float(int(cur.get("dir", 1)))
	var wx: float = (((cur.get("wall", {}) as Dictionary).get("pos", b._pos)) as Vector2).x
	var z: Vector2 = wall_zone(r, wx, dir)
	slash_zone(b, z.x, z.y, b.stand_y(), hot, hot and t < hot_at + 3)
	if red:
		_eyes(b, RimefangR46.RED_HOT if hot else RimefangR46.RED_MID)


static func _wall_strike_begin(b: RimefangR46, cur: Dictionary) -> void:
	var r: Dictionary = _row(cur)
	var dir: float = float(int(cur.get("dir", 1)))
	var wx: float = (((cur.get("wall", {}) as Dictionary).get("pos", b._pos)) as Vector2).x
	var z: Vector2 = wall_zone(r, wx, dir)
	var from: Vector2 = b._pos if b.on_wall else b._pos + Vector2(0.0, -RimefangR46.BODY_CY)
	var to: Vector2 = Vector2(clampf(z.x, b.foot_x0(), b.foot_x1()), b.stand_y() - RimefangR46.BODY_CY)
	cur["from"] = from
	cur["to"] = to
	cur["drop_f"] = maxi(int(r.get("drop_f", 16)), ceili(from.distance_to(to) / float(r.get("drop_px_f", 7.5))))  # never faster than 7.5 px a tick
	cur["zone"] = z
	b.on_wall = false
	b.facing_f = int(dir)


## true = the strike is over: the drop off the wall to its base, then the skid-rake out along the zone to its end.
static func _wall_strike(b: RimefangR46, cur: Dictionary, t: int) -> bool:
	var r: Dictionary = _row(cur)
	var dir: float = float(int(cur.get("dir", 1)))
	var z: Vector2 = cur.get("zone", Vector2(b._pos.x, b._pos.x)) as Vector2
	var u: int = t - 1
	var df: int = int(cur.get("drop_f", 16))
	slash_zone(b, z.x, z.y, b.stand_y(), true, false)
	b.facing_f = int(dir)
	if u < df:
		var k: float = float(u + 1) / float(df)
		b.bound_arc(cur["from"] as Vector2, cur["to"] as Vector2, k, float(r.get("apex", 10)))
		b.facing_f = int(dir)
		b.draw_flight(Vector2(dir, 1.0), true, k)  # the swipe drawn on the flight path (rake1's strike, the row's clip)
		b.pose = "wallswipe_drop_red"
		b.body_hit(r, true)
		return false
	# the skid-rake: the paw low and out (rake1's hit drawing), sliding out along the zone; sparks off the claws
	var s: int = u - df
	var front: float = float(r.get("slide_box_px", 80))
	var span: float = maxf(0.0, absf(z.y - z.x) - front)  # the rake's box (front px ahead of him) ends exactly at the zone's drawn end: the mark is the whole danger
	var run: float = minf(float(s + 1) * float(r.get("slide_px_f", 7.5)), span)
	b._pos = Vector2(clampf(z.x + dir * run, b.foot_x0(), b.foot_x1()), b.stand_y())
	b.draw_seg(String(r.get("clip", "rake1")), &"strike", float(r.get("slide_k", 0.6)), "_red", "wallswipe_slide_red")
	# R51 begin: lane R (agreed with T, Q's audit 17b): the skid-rake is a drawn loop while he slides (slide_rake: rake1's slide drawing shuddering as the
	# claws catch, the tail streaming; tools/r51r/slide51.py), not one drawing held for the whole slide
	if F2Tunables.get_b(F2Tunables.R51_TRANSITIONS, F2Tunables.R51_TRANSITIONS_DEFAULT):
		var r51_sc: Dictionary = b.look.a_clip("slide_rake")
		if not r51_sc.is_empty():
			b._put_a(r51_sc, s % maxi(1, int(r51_sc.get("frames", 1))), "_red", "wallswipe_slide_red")
	# R51 end
	b.pose = "wallswipe_slide_red"
	var h: float = float(r.get("band_h", 36))
	var box: Rect2 = Rect2(minf(b._pos.x, b._pos.x + dir * front), b.stand_y() - h, front, h)
	if b._hit(box, false, int(r.get("damage", 1)), b._v2(r.get("knock", [220, -160]))):
		b.log_hit(StringName(String(cur.get("id", ""))))
		cur["hit"] = true
		b.stats["wall_hits"] = int(b.stats.get("wall_hits", 0)) + 1
	if t % 2 == 0:
		b._scrape(Vector2(b._pos.x + dir * 30.0, b.stand_y() - 2.0), 0, 0.8)
	return run >= span - 0.5


## The wall swipe's zone on the floor: a 3-px crimson bar from x0 (the wall's side) to x1, with "/" slash hatches leaning away from the wall every 20 px
## (not the charge's chevrons, not the sweep's ring); pulsing RED_LINE / RED_MID, solid when hot with RED_HOT caps, all RED_HOT on the flash.
static func slash_zone(b: RimefangR46, x0: float, x1: float, floor_y: float, hot: bool, flash: bool) -> void:
	var d: float = signf(x1 - x0) if absf(x1 - x0) > 1.0 else 1.0
	var col: Color = RimefangR46.RED_HOT if flash else (RimefangR46.RED_LINE if hot or (b.tick / 6) % 2 == 0 else RimefangR46.RED_MID)
	var fy: float = roundf(floor_y)
	b._mark_rect(Rect2(roundf(minf(x0, x1)), fy - 3.0, roundf(absf(x1 - x0)), 3.0), col, true, 0)
	var x: float = x0 + d * 10.0
	while (x1 - x) * d > 6.0:
		var a: Vector2 = Vector2(roundf(x), fy - 4.0)
		b._mark_line(a, a + Vector2(d * 6.0, -8.0), col, 1)
		x += d * 20.0
	if hot:
		for e: float in [x0, x1]:
			b._mark_rect(Rect2(roundf(e) - 1.0, fy - 9.0, 2.0, 9.0), RimefangR46.RED_HOT, true, 0)


## A ring on the floor round x = cx: a flat ellipse `rad` wide and 7 px deep lying on the floor (its lowest row on the floor line), RING_W px thick
## (concentric ellipses 1 px apart: the same thickness all round), whole-pixel segments joined end to end (never dotted). Bold like lane T's landing
## footprint: it pulses crimson (RED_LINE / RED_MID every 6 ticks) while it tells, solid RED_LINE with RED_HOT end caps when hot.
static func ring(b: RimefangR46, cx: float, floor_y: float, rad: float, c: Color, hot: bool) -> void:
	var ry: float = 7.0
	var cy: float = floor_y - 2.0 - ry
	var col: Color = c if c == RimefangR46.RED_HOT else (RimefangR46.RED_LINE if hot or c == RimefangR46.RED_LINE or (b.tick / 6) % 2 == 0 else RimefangR46.RED_MID)
	for k: int in RING_W:
		var rx: float = rad - float(k)
		var rk: float = ry - float(k)
		var prev: Vector2 = Vector2(cx + rx, cy).round()
		for i: int in range(1, RING_SEGS + 1):
			var a: float = TAU * float(i) / float(RING_SEGS)
			var p: Vector2 = Vector2(cx + cos(a) * rx, cy + sin(a) * rk).round()
			b._mark_line(prev, p, col, 1)
			prev = p
	if hot:
		for s: float in [-1.0, 1.0]:
			b._mark_rect(Rect2(cx + s * rad - 1.0, cy - 4.0, 2.0, 8.0), RimefangR46.RED_HOT, true, 0)


## His eyes catch the danger colour, at the clip's own eye socket (the cell of n_tail is wider than the stand clips', so Rimefang._eye_glint's
## fractions of the texture would miss the head).
static func _eyes(b: RimefangR46, c: Color) -> void:
	if b.a_cur.is_empty():
		return
	var e: Vector2 = b._pos + RimefangClips.socket(b.a_cur, b._cur_frame, &"eye", b.body.flip_h)
	b._mark_rect(Rect2(e + Vector2(-1.0, 0.0), Vector2(3.0, 1.0)), c, true, 0)
	b._mark_rect(Rect2(e + Vector2(0.0, -1.0), Vector2(1.0, 3.0)), c, true, 0)
