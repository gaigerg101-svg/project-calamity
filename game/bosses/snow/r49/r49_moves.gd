class_name R49Moves
extends RefCounted
## Run 49 lane F: the two set pieces GG asked for on 19 Nov ("ICE and FLAME attacks", "rolls into a ball and flies across the screen (dodge or parry)", "turns YELLOW"),
## in the den (rows `flame_pounce` and `bounce_ball` of data/bosses/rimefang_r49.json; R46Moves calls these from `# R49` hooks; `b` is the RimefangR46).
##
## FLAME: one verb, one counter. `flame_pounce` is a pounce row with `flame: true` (kind "pounce": every pounce rule holds: aimed where he is GOING, locked 10 ticks before,
## crimson mark) that is faster (12 ticks), throws embers behind it and, where it lands, leaves a burning strip over the ground it crossed (`FirePatch`, ~100 ticks):
## jump it, dash through it or hook away. Ice keeps its own verbs (lances from wall spurs that stay as hooks, the slam's crest). Ember orange lives inside the danger
## colour: the marks are crimson, the embers amber, the brightest thing on screen is still crimson-magenta (gold = parry only).
##
## THE BALL: `bounce_ball` (kind "ball") curls (crimson from tick 8, the lane marked), then hops wall to wall along the lane through the hero (the bounce idea of
## bread-adventure's big_mushroom/behavior/bounce.gd: a ground impact each hop, a reflection at the lane's ends; written `_pos`-driven like the rest of the leopard,
## Apache-2.0, code only, docs/LICENSES.md). CRIMSON = dodge (jump it, walk under its apex, hook out). Its LAST hop is aimed at where the hero stands (locked at the hop's start,
## marked) and in that hop's last `gold_f` ticks (12, shrinking by 2 per spammed parry down to 8) the ball is GOLD with a ring round it (the second cue: shape, not only colour)
## and its hit is parryable; gold shows ONLY in that window. A parry (the hero's own perfect guard, its locked sound) sends the ball back into him: the parry damage, a stagger,
## and the ride opens (the cyan ring). The FIRST ball of a session is the teaching one: slower, 2 hops, and its first hop is the gold one.

const FLAME_EMBER: Color = Color("ffb430")
const RING_R: float = 62.0  ## the gold ring's radius: it wraps the drawn ball (about 110 px across), never sits inside it


# ------------------------------------------------------------------ FLAME
## Embers thrown behind the flight (each tick of the strike).
static func flame_embers(b: RimefangR46, cur: Dictionary) -> void:
	var back: Vector2 = Vector2(-float(b.facing_f), 0.0)
	for i: int in 2:
		b._bit(b._pos + back * float(10 + i * 8) + Vector2(0.0, float(b.rng.randi_range(-12, 12))), back * 0.8 + Vector2(0.0, -0.5), FLAME_EMBER if i == 0 else RimefangR46.RED_LINE, 14, Vector2(2, 2))
	cur["flame_seen"] = true


## Where the pounce lands: a burning strip over the ground it crossed (back toward where it came from), `trail_f` ticks.
static func flame_land(b: RimefangR46, cur: Dictionary, r: Dictionary) -> void:
	if bool(cur.get("fire_made", false)):
		return
	cur["fire_made"] = true
	var from_x: float = (cur.get("from", b._pos) as Vector2).x
	var dir_back: float = signf(from_x - b._pos.x) if absf(from_x - b._pos.x) > 1.0 else -float(b.facing_f)
	var ln: float = clampf(absf(from_x - b._pos.x) * 0.6, float(r.get("trail_min_px", 110)), float(r.get("trail_max_px", 230)))
	var x_end: float = clampf(b._pos.x + dir_back * ln, b.foot_x0(), b.foot_x1())
	var x0: float = minf(b._pos.x, x_end)
	var fire: RimefangHazards.FirePatch = RimefangHazards.FirePatch.new()
	fire.x0 = x0
	fire.w = maxf(60.0, absf(x_end - b._pos.x))
	fire.floor_y = b.stand_y()
	fire.life = int(r.get("trail_f", 100))
	fire.hit_every = 45
	fire.damage = int(r.get("damage", 1))
	fire.owner_node = b
	b._hazards_root.add_child(fire)
	b.log_ev.append("flame_trail")
	Events.camera_shake.emit(2, 8)
	for i: int in 14:
		b._bit(Vector2(b._pos.x + float(b.rng.randi_range(-30, 30)), b.stand_y() - 2.0), Vector2(b.rng.randf_range(-1.4, 1.4), b.rng.randf_range(-2.0, -0.4)), FLAME_EMBER if i % 3 == 0 else RimefangR46.RED_LINE, 26, Vector2(2, 2))


# ------------------------------------------------------------------ THE BALL
static func ball_position_begin(b: RimefangR46, cur: Dictionary) -> void:
	cur["pos_t"] = 0
	cur["spot_x"] = b.band_spot_x(cur.get("row", {}) as Dictionary)


## The gold window's length now: 12 ticks, 2 less for every extra parry he has spammed in the last 2 s, never under 8.
static func gold_window_f(b: RimefangR46, r: Dictionary) -> int:
	var base: int = int(r.get("gold_f", 12))
	var presses: int = b.parry_presses_recent()
	return maxi(int(r.get("gold_min_f", 8)), base - 2 * maxi(0, presses - 1))


static func ball_tell_tick(b: RimefangR46, cur: Dictionary, t: int, tf: int) -> void:
	var r: Dictionary = cur.get("row", {}) as Dictionary
	var red: bool = t >= int((RimefangR46.r46_data()["floors"] as Dictionary).get("red_from", 8))
	var k01: float = clampf(float(t) / float(maxi(1, tf)), 0.0, 1.0)
	# R50 begin: lane T: with R50 TELEGRAPHS (the row carries mark_w) every bounce of the lane is a footprint on the floor from the FIRST tell tick (pulsing; hot the last 12)
	if r.has("mark_w"):
		var hot50: bool = t >= tf - 12
		b.draw_seg("roll", &"tell", k01, "_red" if hot50 else "", "crouch_red" if hot50 else "crouch")
		var pl: Dictionary = r50_ball_plan(b, cur, r)
		var xs: Array = (pl["lands"] as Array).duplicate()
		if int(pl["gold_hop"]) == 0:
			xs.append(b.hero_feet().x)  # the teaching ball: its first hop is the aimed one (it comes down where he stands as it leaves)
		for lx: Variant in xs:
			b.r50_bar(float(lx), b.stand_y(), float(r["mark_w"]), RimefangR46.RED_LINE if hot50 or (b.tick / 6) % 2 == 0 else RimefangR46.RED_MID, RimefangR46.RED_HOT if hot50 else Color(0, 0, 0, 0))
		b._eye_glint(RimefangR46.RED_HOT if hot50 else RimefangR46.RED_MID)
		return
	# R50 end
	b.draw_seg("roll", &"tell", k01, "_red" if red else "", "crouch_red" if red else "crouch")
	if red:
		var hot: bool = t >= tf - 12
		var d: float = 1.0 if b.hero_feet().x >= b._pos.x else -1.0
		var end_x: float = clampf(b.hero_feet().x + d * float(r.get("overshoot_px", 380)), b.foot_x0() + 30.0, b.foot_x1() - 30.0)
		b._landing_streak(Vector2(end_x, b.stand_y() - 20.0), true, RimefangR46.RED_LINE if hot else RimefangR46.RED_MID, hot)  # where the lane turns
		b._eye_glint(RimefangR46.RED_HOT if hot else RimefangR46.RED_MID)
		if bool(cur.get("teach_flag", false)) or int(cur.get("sight", 0)) == 0:
			b._landing_streak(Vector2(b.hero_feet().x, b.stand_y() - 2.0), false, RimefangR46.RED_LINE, hot)  # the first ball shows where its parry hop will land


## How far the ball's middle is above its feet-origin drawing's ground line: Run 46's roll 42 px; lane R's rig roll (F2 SNOW BOSS > R49 RIG ANIMATION ON) 52 (its own measure).
static func centre_f(r: Dictionary) -> float:
	if F2Tunables.get_b(&"r49_rig_anim", false):
		return float(r.get("centre_rig", 52.0))
	return float(r.get("centre", 42.0))


static func ball_strike_begin(b: RimefangR46, cur: Dictionary) -> void:
	var r: Dictionary = cur.get("row", {}) as Dictionary
	b.clear_marked()
	var hx: float = b.hero_feet().x
	var d: float = 1.0 if hx >= b._pos.x else -1.0
	var rad: float = float(r.get("r", 27))
	var end_x: float = clampf(hx + d * float(r.get("overshoot_px", 380)), b.foot_x0() + rad, b.foot_x1() - rad)
	var teach: bool = int(cur.get("sight", 0)) == 0 and bool(r.get("teach", true))
	var hops: int = 2 if teach else int(b.per_phase(r.get("hops", [3, 4, 4])))
	var spd: float = float(b.per_phase(r.get("speed", [6.5, 7.5, 8.0]))) * (float(r.get("teach_speed", 0.75)) if teach else 1.0)
	var hop_f: int = roundi(float(b.per_phase(r.get("hop_f", [46, 40, 36]))) * (float(r.get("teach_hop_mult", 1.25)) if teach else 1.0))
	cur["ball"] = {"x": b._pos.x, "start_x": b._pos.x, "lo": minf(b._pos.x, end_x), "hi": maxf(b._pos.x, end_x), "vx": d * spd, "spd": spd, "hop": 0, "hops": hops, "hop_t": 0,
		"hop_f": hop_f, "gold_hop": 0 if teach else hops - 1, "teach": teach, "gy": b.stand_y(), "cy": centre_f(r), "tx": NAN, "gold_w": gold_window_f(b, r), "back_t": -1, "bounces": 0}
	cur["roll_t"] = 0
	# R50 begin: lane T: the lane's bounces before the aimed hop, locked now (the same flight ball_strike_tick will fly)
	if r.has("mark_w"):
		var s50: Dictionary = cur["ball"] as Dictionary
		cur["r50_lands"] = r50_ball_lands(float(s50["x"]), float(s50["vx"]), float(s50["lo"]), float(s50["hi"]), hop_f, int(s50["gold_hop"]))
	# R50 end
	b.log_ev.append("ball_teach" if teach else "ball")


## true = the strike is over
static func ball_strike_tick(b: RimefangR46, cur: Dictionary, r: Dictionary) -> bool:
	var s: Dictionary = cur["ball"] as Dictionary
	var rad: float = float(r.get("r", 27))
	var apex: float = float(r.get("apex", 92))
	var gy: float = float(s["gy"])
	cur["roll_t"] = int(cur.get("roll_t", 0)) + 1
	if int(s["back_t"]) >= 0:
		return _ball_back(b, cur, s)
	var hop_f: int = int(s["hop_f"])
	s["hop_t"] = int(s["hop_t"]) + 1
	var ht: int = int(s["hop_t"])
	var is_gold_hop: bool = int(s["hop"]) == int(s["gold_hop"])
	if ht == 1 and is_gold_hop:
		# the parry hop is aimed: the ground point it comes down on is where the hero stands as the hop starts (locked), the ball never faster than 1.5x its pace
		var tx: float = clampf(b.hero_feet().x, float(s["lo"]), float(s["hi"]))
		s["tx"] = tx
		var vx: float = (tx - float(s["x"])) / float(hop_f)
		var cap: float = float(s["spd"]) * 1.5
		# R50 begin: lane T: the aimed hop never flies faster than hop_cap_px_f (7.5 a tick, ~2x his run; data/bosses/rimefang_r50.json)
		cap = minf(cap, float(r.get("hop_cap_px_f", INF)))
		# R50 end
		s["vx"] = clampf(vx, -cap, cap) if absf(vx) > 0.5 else float(s["vx"])
	var x: float = float(s["x"]) + float(s["vx"])
	if x <= float(s["lo"]) or x >= float(s["hi"]):
		x = clampf(x, float(s["lo"]), float(s["hi"]))
		s["vx"] = -float(s["vx"])
		s["bounces"] = int(s["bounces"]) + 1
		Events.camera_shake.emit(2, 6)
		b.log_ev.append("ricochet")
	s["x"] = x
	var u: float = float(ht) / float(maxi(1, hop_f))
	var arc: float = apex * 4.0 * u * (1.0 - u)
	var cy: float = float(s["cy"])
	b._pos = Vector2(x, gy - cy - arc)
	b.facing_f = 1 if float(s["vx"]) >= 0.0 else -1
	var win: bool = is_gold_hop and ht > hop_f - int(s["gold_w"])
	s["in_window"] = win
	# the drawing: lane A's drawn tumble (its looped range); crimson, gold only inside the window
	var rc: Dictionary = b.look.a_clip("roll")
	var rf: int = b.look.loop_frame("roll", int(cur["roll_t"]))
	var variant: String = "_gold" if win else "_red"
	var land_t: int = int(s.get("land_t", 0))
	var lc: Dictionary = b.look.a_clip("roll_land") if land_t > 0 else {}  # lane R's 3-drawing impact squash (the rig set only): 6 ticks at each ground impact
	if not lc.is_empty():
		b._put_a(lc, clampi((6 - land_t) / 2, 0, maxi(0, int(lc.get("frames", 3)) - 1)), variant, ("ball_gold_%d" if win else "ball_red_%d") % 0)
		b.body.position.y += cy
		b.hurtbox.rect = Rect2(-36, -36, 72, 72)
		s["land_t"] = land_t - 1
	elif not rc.is_empty() and rf >= 0:
		b._put_a(rc, rf, variant, ("ball_gold_%d" if win else "ball_red_%d") % (int(cur["roll_t"] / 2) % 8))
		b.body.position.y += cy
		b.hurtbox.rect = Rect2(-36, -36, 72, 72)
	else:
		b._show_ball("gold" if win else "red", (int(cur["roll_t"] / 2)) % 8 if b.facing_f > 0 else 7 - (int(cur["roll_t"] / 2)) % 8)
	if not win:
		b._roll_trail("red")  # the trail is crimson: inside the parry window there is none, so nothing red shows on the gold ball
	# the marks: where this hop comes down (crimson, hot in the last 12 ticks); in the parry window a gold ring round the ball (a shape, never only a colour)
	var land_x: float = x + float(s["vx"]) * float(hop_f - ht)
	# R50 begin: lane T: footprints: this hop's landing hot (gold inside the parry window), every later known bounce pulsing
	if r.has("mark_w"):
		var mw: float = float(r["mark_w"])
		var lands: Array = cur.get("r50_lands", []) as Array
		for i50: int in range(int(s["hop"]) + 1, lands.size()):
			b.r50_bar(float(lands[i50]), gy, mw, RimefangR46.RED_LINE if (b.tick / 6) % 2 == 0 else RimefangR46.RED_MID, Color(0, 0, 0, 0))
		var lx50: float = float(lands[int(s["hop"])]) if int(s["hop"]) < lands.size() else clampf(land_x, float(s["lo"]), float(s["hi"]))  # a known bounce: its true landing (a reflection on the way included)
		if win:
			_ring(b, b._pos, RING_R, RimefangR46.GOLD_MID, RimefangR46.GOLD_HOT)
			_ring(b, b._pos, RING_R + 3.0, RimefangR46.GOLD_DARK, RimefangR46.GOLD_MID)
			b.r50_bar(lx50, gy, mw, RimefangR46.GOLD_MID, RimefangR46.GOLD_HOT)
		else:
			b.r50_bar(lx50, gy, mw, RimefangR46.RED_LINE, RimefangR46.RED_HOT)
	elif win:
		_ring(b, b._pos, RING_R, RimefangR46.GOLD_MID, RimefangR46.GOLD_HOT)
		_ring(b, b._pos, RING_R + 3.0, RimefangR46.GOLD_DARK, RimefangR46.GOLD_MID)
		b._landing_streak(Vector2(clampf(land_x, float(s["lo"]), float(s["hi"])), gy - 2.0), false, RimefangR46.GOLD_MID, true)
	else:
		# a hop's landing is fixed the moment it leaves the ground, so its mark is HOT (the locked crimson) for the whole hop: a person has the whole flight to step off it
		b._landing_streak(Vector2(clampf(land_x, float(s["lo"]), float(s["hi"])), gy - 2.0), false, RimefangR46.RED_LINE, true)
	# R50 end
	# the hit: a crimson ball hurts; a gold one hurts too unless the hero's guard catches it (the same gold machinery as the claws' last swipe)
	var rect: Rect2 = Rect2(b._pos - Vector2(rad, rad), Vector2(rad * 2.0, rad * 2.0))
	if b._hit(rect, win, int(r.get("damage", 1)), b._v2(r.get("knock", [260, -140]))):
		b.log_hit(&"bounce_ball")
		b.stats["ball_hit_gold" if win else "ball_hit_red"] = int(b.stats.get("ball_hit_gold" if win else "ball_hit_red", 0)) + 1
	if win and b.parried:
		b.parried = false
		b.on_gold_parried()  # the parry damage + the stagger (the ride opens)
		s["back_t"] = 0
		s["back_from"] = b._pos
		b.log_ev.append("ball_parried")
		b.stats["ball_parried"] = int(b.stats.get("ball_parried", 0)) + 1
		return false
	if ht >= hop_f:
		# the ground impact
		Events.camera_shake.emit(2, 8)
		for i: int in 8:
			b._bit(Vector2(x + float(b.rng.randi_range(-18, 18)), gy - 2.0), Vector2(b.rng.randf_range(-1.4, 1.4), b.rng.randf_range(-1.6, -0.3)), RimefangR46.ICE_HI if i % 2 == 0 else RimefangR46.BROWN_DIRT, 18, Vector2(2, 2))
		s["hop"] = int(s["hop"]) + 1
		s["hop_t"] = 0
		s["land_t"] = 6
		if int(s["hop"]) >= int(s["hops"]):
			b._pos = Vector2(x, gy)
			# R51 begin: lane R (Run 51): the last hop's drawing stays where it was drawn this tick (the body carries +cy for the ball's middle; moving the
			# node down by cy sank the ball 53 px into the floor for one tick: the 74 px "roll (within)" pop)
			if F2Tunables.get_b(F2Tunables.R51_TRANSITIONS, F2Tunables.R51_TRANSITIONS_DEFAULT):
				b.body.position.y -= cy
			# R51 end
			return true
	return false


## The ball sent back into him: 12 ticks along an arc to where it began, then the stagger (OPEN) takes him.
static func _ball_back(b: RimefangR46, cur: Dictionary, s: Dictionary) -> bool:
	s["back_t"] = int(s["back_t"]) + 1
	var k: float = clampf(float(s["back_t"]) / 12.0, 0.0, 1.0)
	var from: Vector2 = s["back_from"] as Vector2
	var to: Vector2 = Vector2(clampf(float(s["start_x"]), b.foot_x0() + 30.0, b.foot_x1() - 30.0), float(s["gy"]) - float(s["cy"]))
	b._pos = from.lerp(to, k) + Vector2(0.0, -40.0 * 4.0 * k * (1.0 - k))
	var rc: Dictionary = b.look.a_clip("roll")
	var rf: int = b.look.loop_frame("roll", int(cur["roll_t"]))
	if not rc.is_empty() and rf >= 0:
		b._put_a(rc, rf, "_gold", "ball_gold_%d" % (int(s["back_t"]) % 8))
		b.body.position.y += float(s["cy"])
	_ring(b, b._pos, RING_R - float(s["back_t"]) * 2.0, RimefangR46.GOLD_MID, RimefangR46.GOLD_HOT)
	if int(s["back_t"]) >= 12:
		b._pos = Vector2(to.x, float(s["gy"]))
		return true
	return false


## A solid 2 px ring (a 24-sided polyline of whole pixels, never dots) round `c`.
static func _ring(b: RimefangR46, c: Vector2, rad: float, col: Color, hot: Color) -> void:
	var n: int = 24
	var prev: Vector2 = c + Vector2(rad, 0.0)
	for i: int in range(1, n + 1):
		var a: float = TAU * float(i) / float(n)
		var p: Vector2 = c + Vector2(cos(a), sin(a)) * rad
		b._mark_line(prev.round(), p.round(), hot if i % 6 == 0 else col, 2)
		prev = p


# R50 begin: lane T (Run 50): the ball's lane read before it flies (F2 SNOW BOSS > R50 TELEGRAPHS, the row carries mark_w). Run 49 marked only the NEXT
# landing with a 16 px dash, so a person 20 px off it was still hit by the 54 px ball (and by its low exit after the bounce): 36 % dodged by the person bot.


## The ball's lane as ball_strike_begin would set it NOW (the tell's preview: the same numbers), and the bounces before its aimed hop.
static func r50_ball_plan(b: RimefangR46, cur: Dictionary, r: Dictionary) -> Dictionary:
	var hx: float = b.hero_feet().x
	var d: float = 1.0 if hx >= b._pos.x else -1.0
	var rad: float = float(r.get("r", 27))
	var end_x: float = clampf(hx + d * float(r.get("overshoot_px", 380)), b.foot_x0() + rad, b.foot_x1() - rad)
	var teach: bool = int(cur.get("sight", 0)) == 0 and bool(r.get("teach", true))
	var hops: int = 2 if teach else int(b.per_phase(r.get("hops", [3, 4, 4])))
	var spd: float = float(b.per_phase(r.get("speed", [6.5, 7.5, 8.0]))) * (float(r.get("teach_speed", 0.75)) if teach else 1.0)
	var hop_f: int = roundi(float(b.per_phase(r.get("hop_f", [46, 40, 36]))) * (float(r.get("teach_hop_mult", 1.25)) if teach else 1.0))
	var gold_hop: int = 0 if teach else hops - 1
	return {"lands": r50_ball_lands(b._pos.x, d * spd, minf(b._pos.x, end_x), maxf(b._pos.x, end_x), hop_f, gold_hop), "gold_hop": gold_hop}


## Where each of the first n hops lands, flown exactly as ball_strike_tick flies them (x += vx a tick, reflected at lo / hi).
static func r50_ball_lands(x0: float, vx0: float, lo: float, hi: float, hop_f: int, n: int) -> Array[float]:
	var out: Array[float] = []
	var x: float = x0
	var vx: float = vx0
	for h: int in n:
		for _t: int in hop_f:
			var nx: float = x + vx
			if nx <= lo or nx >= hi:
				nx = clampf(nx, lo, hi)
				vx = -vx
			x = nx
		out.append(x)
	return out
# R50 end
