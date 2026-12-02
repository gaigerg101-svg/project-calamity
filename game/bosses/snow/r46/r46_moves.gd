class_name R46Moves
extends RefCounted
## Run 46 lane F: the motion and the hitbox of each of Rimefang's moves, timed by THE MOVE TABLE (data/bosses/rimefang_r46.json). One `kind` per move:
##   claws        claw_string   a committed string of 2-3 lunging swipes (he never turns mid-string: dash through behind him and his back is open), the last one GOLD (parry)
##   pounce       line_pounce   aims where he is GOING (the ring he pulls to, or 12 ticks ahead of his flight), locks 10 before, a drawn leap, claws stuck on landing
##   wall_launch  wall_launch   sprints to a wall, runs up it (the tell), crosses the shaft at the height locked 12 before, clings on the far wall
##   roll         tumble_roll   curls, revs, rolls the footing and bounces off its ends
##   lances       ice_lances    roars: spurs on the walls light crimson and fire lances at him (each warns 20 ticks), then stay as hooks (Arena46.add_spur)
##   slam         ground_slam   rears, cracks run along the footing, slams: a crest runs out (both ways from phase 2); in a BREAK it also calls collapse
##   dive         chain_dive    bounds up to the highest anchor near him, hangs with the eyes crimson, dives at where he was 10 ticks before
##   hop          back_leap     a short hop back off a hugging hero (no damage): the claws follow
## Danger is crimson-magenta and the brightest thing (the marks are RED_LINE / RED_HOT, the crack light crimson); gold only on the claw string's last swipe.

var b: RimefangR46 = null


func _init(boss: RimefangR46) -> void:
	b = boss


static func kind_of(cur: Dictionary) -> String:
	return String((cur.get("row", {}) as Dictionary).get("kind", ""))


func _row(cur: Dictionary) -> Dictionary:
	return cur.get("row", {}) as Dictionary


func _red(t: int) -> bool:
	return t >= int((RimefangR46.r46_data()["floors"] as Dictionary).get("red_from", 8))


# ------------------------------------------------------------------ POSITION
func position_begin(cur: Dictionary) -> void:
	# R50 begin: the lead's dispatch hook (Run 50): a kind R46Moves does not know goes to R50Moves (lane N's file)
	if R50Moves.owns(kind_of(cur)):
		R50Moves.position_begin(b, cur)
		return
	# R50 end
	var r: Dictionary = _row(cur)
	cur["pos_t"] = 0
	# R49 begin: the den's bouncing ball (R49Moves)
	if kind_of(cur) == "ball":
		R49Moves.ball_position_begin(b, cur)
		return
	# R49 end
	match kind_of(cur):
		"claws":
			cur["spot_x"] = b.claw_spot_x(float(r.get("spot_dx", 104)))
		"pounce":
			cur["spot_x"] = b.band_spot_x(r)
		"wall_launch":
			# R50 begin: lane T (the lead, 19:25: a forced launch clung on a wall the camera never showed, 1216 px from the far wall): with R50 TELEGRAPHS both faces
			# are on the hero's screen (RimefangR46.r50_wall_pair), else Run 49's picks
			var w: Dictionary = b.geo.wall_near(b._pos.x)
			if r.has("launch_slack_f"):
				var pair: Dictionary = b.r50_wall_pair()
				if not pair.is_empty():
					w = pair["from"] as Dictionary
					cur["far50"] = pair["far"]
				else:
					cur["r50_abort"] = true  # no launch on his screen (a forced one: the brain never offers it then): the move ends at once
			# R50 end
			cur["wall"] = w
			cur["spot_x"] = clampf((w.get("pos", b._pos) as Vector2).x + (40.0 if w.get("kind", &"wall_l") == &"wall_l" else -40.0), b.foot_x0(), b.foot_x1()) if not w.is_empty() else b._pos.x
		"roll":
			var hx: float = b.hero.global_position.x if b.hero != null else b._pos.x
			var left: bool = absf(hx - b.foot_x0()) > absf(hx - b.foot_x1())
			cur["spot_x"] = (b.foot_x0() + 40.0) if left else (b.foot_x1() - 40.0)
		_:
			cur["spot_x"] = b._pos.x


## true = in place (the tell starts)
func position_tick(cur: Dictionary, t: int) -> bool:
	# R50 begin: the lead's dispatch hook (Run 50): a kind R46Moves does not know goes to R50Moves (lane N's file)
	if R50Moves.owns(kind_of(cur)):
		return R50Moves.position_tick(b, cur, t)
	# R50 end
	var k: String = kind_of(cur)
	if b.on_wall and k != "dive":
		b.drop_from_wall()  # every move but the dive starts on the footing (a bound down, drawn)
		return false
	if k in ["lances", "dive", "hop"]:
		return true
	if k == "slam" and not b.on_main_footing():
		return b.bound_to_main()
	if k == "claws" and not b.hero_on_my_footing():
		if b.bound_to_hero_footing():
			cur["spot_x"] = b.claw_spot_x(float(_row(cur).get("spot_dx", 104)))
		return false
	var sx: float = float(cur.get("spot_x", b._pos.x))
	# R51 begin: lane T (F2 SNOW BOSS > R51 STRINGS): already on the spot: the tell starts from the pose he holds (no 1-tick walk drawing between two drawings:
	# walk>n_tail popped 36 px in the lane check, 23:10); arrived facing AWAY from the hero (a run past him to his band): the skid and the turn clip first,
	# never the tell's first tick flipping him (AUDIT 10: gallop:8 facing away -> rake1:0 facing him in one tick)
	if RimefangR46.r51_strings_on() and not b.on_wall:
		if absf(sx - b._pos.x) >= 1.0 and not b.run_to(sx):
			return false
		return not b.r51_turn_first()
	# R51 end
	return b.run_to(sx)


# ------------------------------------------------------------------ TELL
func tell_begin(cur: Dictionary) -> void:
	# R50 begin: the lead's dispatch hook (Run 50): a kind R46Moves does not know goes to R50Moves (lane N's file)
	if R50Moves.owns(kind_of(cur)):
		R50Moves.tell_begin(b, cur)
		return
	# R50 end
	b.face_hero()
	cur["aim"] = b.hero_c()
	match kind_of(cur):
		"wall_launch":
			b.cling_on(cur.get("wall", {}) as Dictionary)
		"dive":
			# he leaps to the shaft's WALL nearer him and clings there above him (a drawn cling on rock: never a leopard standing on a ring in the air), then dives
			var w: Dictionary = b.geo.wall_near(b.hero_feet().x)
			if w.is_empty():
				cur["hang"] = Vector2(b._pos.x, b.stand_y() - 220.0)
			else:
				var top: float = maxf(float(w.get("y0", b.geo.rect.position.y)) + 40.0, b.geo.rect.position.y + 112.0)
				cur["hang"] = Vector2((w["pos"] as Vector2).x, clampf(b.hero_feet().y - 180.0, top, b.stand_y() - 112.0))
				cur["hang_wall"] = w
			cur["from"] = b._pos if b.on_wall else b._pos + Vector2(0.0, -RimefangR46.BODY_CY)
			# R50 begin: lane T: the climb to the hang flies at most climb_cap_px_f; the hang (the readable part, the mark on him) keeps the table's whole tell
			r50_plan_dive_climb(cur, _row(cur))
			# R50 end


func tell_tick(cur: Dictionary, t: int, tf: int) -> void:
	# R50 begin: the lead's dispatch hook (Run 50): a kind R46Moves does not know goes to R50Moves (lane N's file)
	if R50Moves.owns(kind_of(cur)):
		R50Moves.tell_tick(b, cur, t, tf)
		return
	# R50 end
	var r: Dictionary = _row(cur)
	var k01: float = clampf(float(t) / float(maxi(1, tf)), 0.0, 1.0)
	var red: bool = _red(t)
	var lock_at: int = tf - int(r.get("lock_f", 10))
	match kind_of(cur):
		"claws":
			b.draw_seg(String(r.get("clip", "rake")), &"tell", k01, "_red" if red else "", "crouch_red" if red else "crouch")
			if red:
				b.claw_tell_marks(r, t >= tf - 12)
			# R51 begin: lane T (F2 SNOW BOSS > R51 STRINGS): the claws' clearer read (the person bot's top HP sink, 56 % dodged): the floor under the WHOLE
			# string's reach (every swipe's box with every lunge) marked from the first tell tick, pulsing, hot (with caps) 12 ticks before the first swipe
			b.r51_claw_floor(r, t, tf)
			# R51 end
		"pounce":
			# R50 begin: lane T: with R50 TELEGRAPHS (the row carries mark_w) the coil, the lock flash and the footprint from the first tick (RimefangR46.r50_jump_tell)
			if t <= lock_at:
				cur["aim"] = b.predict_target(int(r.get("lead_f", 12)))
			if r.has("mark_w"):
				b.r50_jump_tell(cur, r, t, tf, lock_at, String(r.get("clip", "pounce")))
			else:
				b.draw_seg(String(r.get("clip", "pounce")), &"tell", k01, "_red" if red else "", "crouch_red" if red else "crouch")
				if red:
					b.target_mark(cur["aim"] as Vector2, t > lock_at)
			# R50 end
		"wall_launch":
			var w: Dictionary = cur.get("wall", {}) as Dictionary
			if t <= lock_at:
				var hy: float = b.hero_c().y
				cur["aim_y"] = clampf(hy, maxf(float(w.get("y0", b.stand_y() - 300.0)) + 30.0, b.geo.rect.position.y + 112.0), b.stand_y() - RimefangR46.BODY_CY)  # never above the segment's camera window (the lead's play)  # the line's height at the far wall (locked)
			var ty: float = float(cur.get("aim_y", b.stand_y() - 80.0))
			b.climb_toward(minf(ty, b.stand_y() - 112.0), float(r.get("climb_px_f", 6.0)))  # he clings at least his own height up the wall (the drawing never sinks into the floor)
			# R50 begin: lane T: the far wall's mark from the first tick (pulsing, then locked), the body plain until the lock's flash
			if r.has("mark_w"):
				b.r50_draw_coil_wall(RimefangR46.r50_tell_variant(t, lock_at) != "")
				b.r50_wall_mark(ty, t > lock_at, r, cur.get("far50", {}) as Dictionary)
			else:
				b.draw_cling(red)
				if red:
					b.wall_line_mark(cur, ty, t > lock_at)
			# R50 end
		"roll":
			if not b.look.a_clip("roll").is_empty():
				b.draw_seg("roll", &"tell", k01, "_red" if red else "", "crouch_red" if red else "crouch")  # lane A's curl + rev over the whole tell
			elif t < 10:
				b.draw_seg("roll", &"tell", float(t) / 10.0, "_red" if red else "", "crouch_red" if red else "crouch")
			else:
				b.draw_ball_rev(t)
			if red:
				b.roll_tell_marks(cur, t >= tf - 12)
		"lances":
			b.draw_seg(String(r.get("clip", "roar")), &"tell", k01, "_red" if red else "", "howl_red" if red else "howl")
			# R63B begin: B2's ice shards (a "shards" row exists only in data/bosses/rimefang_r63.json, laid over with the row ON): the mouth's streaks from
			# the tell's first tick, the aim locked lock_f before the throw
			if bool(r.get("shards", false)):
				R63BRime.shards_tell(b, cur, r, t, tf)
				return
			# R63B end
			# R50 begin: lane T: the rain's warnings (its column streaks and footprints) from the roar's FIRST tick (the roar itself may be off his screen), Run 49's
			# spur squares only for the wall lances
			if bool(r.get("rain", false)):
				if not cur.has("spurs"):
					cur["spurs"] = b.pick_spurs(int(b.per_phase(r.get("count", [3, 4, 5]))))
				b.r50_rain_marks(cur["spurs"] as Array, t >= tf - 12, r)
			elif red:
				if not cur.has("spurs"):
					cur["spurs"] = b.pick_spurs(int(b.per_phase(r.get("count", [3, 4, 5]))))
				b.spur_marks(cur["spurs"] as Array, t >= tf - 12)
			# R50 end
		"slam":
			b.draw_seg(String(r.get("clip", "slam")), &"tell", k01, "_red" if red else "", "howl_red" if red else "howl")
			if red:
				b.slam_marks(bool(b.per_phase(r.get("both_ways", [false, true, true]))), t >= tf - 12)
			# R51 begin: lane T (F2 SNOW BOSS > R51 STRINGS): the crest's line on the floor from the tell's FIRST tick (Q's AUDIT 14: it started 8 ticks in;
			# every danger marks from tick 0), in the cooler crimson until red_from
			if not red and RimefangR46.r51_strings_on():
				b.slam_marks(bool(b.per_phase(r.get("both_ways", [false, true, true]))), false)
			# R51 end
		# R49 begin
		"ball":
			R49Moves.ball_tell_tick(b, cur, t, tf)
		# R49 end
		"dive":
			# R50 begin
			var cf: int = int(cur.get("climb_f", r.get("climb_f", 20)))
			var r50m: bool = r.has("mark_w")
			if r50m:
				red = RimefangR46.r50_tell_variant(t, lock_at) != ""  # plain while the aim tracks him, the flash at the lock
				if t <= lock_at:
					cur["aim"] = b.hero_feet()
				b.r50_landing_mark(cur["aim"] as Vector2, t > lock_at, r)  # the footprint from the first tick (the climb too)
			# R50 end
			if t <= cf:
				b.bound_arc(cur["from"] as Vector2, cur["hang"] as Vector2, float(t) / float(maxi(1, cf)), 60.0)
				b.draw_flight((cur["hang"] as Vector2) - (cur["from"] as Vector2), false)
			else:
				if cur.has("hang_wall") and not b.on_wall:
					b.cling_on(cur["hang_wall"] as Dictionary)
				b._pos = cur["hang"] as Vector2
				# R50 begin: lane T: with R50 TELEGRAPHS the hang is lane R's coiled cling (when drawn)
				if b.on_wall and r50m:
					b.r50_draw_coil_wall(red)
				elif b.on_wall:
					b.draw_cling(red)
				else:
					b.draw_hang(red)
				# R50 end
				if t <= lock_at:
					cur["aim"] = b.hero_feet()
				# R50 begin
				if red and not r50m:
					b.target_mark(cur["aim"] as Vector2, t > lock_at)
				# R50 end


# ------------------------------------------------------------------ STRIKE
func strike_begin(cur: Dictionary) -> void:
	# R50 begin: the lead's dispatch hook (Run 50): a kind R46Moves does not know goes to R50Moves (lane N's file)
	if R50Moves.owns(kind_of(cur)):
		R50Moves.strike_begin(b, cur)
		return
	# R50 end
	b.clear_marked()
	var cy: Vector2 = Vector2(0.0, -RimefangR46.BODY_CY)
	cur["from"] = b._pos if b.on_wall else b._pos + cy  # flights fly the body's middle (the drawing is centred)
	match kind_of(cur):
		"claws":
			cur["from"] = b._pos
			cur["swipe"] = 0
		"pounce":
			var aim: Vector2 = cur.get("aim", b.hero_feet()) as Vector2
			var on_floor: Dictionary = b.geo.footing_at(aim.x, aim.y)
			if not on_floor.is_empty() and (on_floor["pos"] as Vector2).y - aim.y < 70.0:
				aim = Vector2(aim.x, (on_floor["pos"] as Vector2).y) + cy  # a pounce at the ground lands ON it
			cur["to"] = b.clamp_in_segment(aim)
			# R50 begin: lane T (GG 25 Nov: "the jump attack are too fast"): the flight's ticks per use, so no tick of the arc moves more than flight_px_f (7.5, ~2x his run); the apex scales with it
			r50_plan_pounce(cur, _row(cur))
			# R50 end
			# R63B begin: B2 (GG 1 Dec: "when its secon or last phase needs to jump faster"; the lead's call): 7.5 / 8.5 / 9.5 px a tick by phase
			if R63BBoss.on() and float(_row(cur).get("flight_px_f", 0.0)) > 0.0:
				var r63: Dictionary = _row(cur).duplicate()
				r63["flight_px_f"] = R63BRime.pounce_px(b, float(r63["flight_px_f"]))
				r50_plan_pounce(cur, r63)
			# R63B end
		"wall_launch":
			# R50 begin
			var far: Dictionary = cur["far50"] as Dictionary if cur.has("far50") else b.geo.wall_far(b._pos.x)
			# R50 end
			cur["far"] = far
			var fx: float = (far.get("pos", Vector2(b.foot_x1(), 0.0)) as Vector2).x
			var ty: float = float(cur.get("aim_y", b._pos.y))
			cur["dir"] = (Vector2(fx, ty) - b._pos).normalized() if absf(fx - b._pos.x) > 1.0 else Vector2(1, 0)
			# R50 begin: lane T: the launch's limit is its own crossing at launch_px_f plus a slack (Run 49: a flat 120 ticks)
			if float(_row(cur).get("launch_slack_f", -1.0)) >= 0.0:
				if not far.is_empty():
					ty = clampf(ty, float(far.get("y0", ty - 40.0)) + 40.0, float(far.get("y1", ty)))  # a height the far wall holds (cling_on clamps there: a 90 px snap on arrival)
					cur["aim_y"] = ty
					cur["dir"] = (Vector2(fx, ty) - b._pos).normalized() if absf(fx - b._pos.x) > 1.0 else Vector2(1, 0)
				cur["launch_lim"] = ceili(Vector2(fx, ty).distance_to(b._pos) / maxf(0.5, float(_row(cur).get("launch_px_f", 14.0)))) + int(_row(cur)["launch_slack_f"])
			# R50 end
			b.on_wall = false
		"roll":
			cur["dir"] = 1.0 if b._pos.x < (b.foot_x0() + b.foot_x1()) * 0.5 else -1.0
			cur["bounces_left"] = int(b.per_phase(_row(cur).get("bounces", [1, 2, 2])))
			cur["roll_t"] = 0
		"lances":
			# R63B begin: B2's ice shards (a "shards" row exists only with the row ON)
			if bool(_row(cur).get("shards", false)):
				R63BRime.fire_shards(b, cur)
			else:
				b.fire_lances(cur)
			# R63B end
		"slam":
			b.do_slam(cur)
		"dive":
			var to: Vector2 = (cur.get("aim", b.hero_feet()) as Vector2) + cy
			var fr: Vector2 = cur["from"] as Vector2
			cur["dir"] = (to - fr).normalized() if to.distance_to(fr) > 1.0 else Vector2.DOWN
			# R50 begin: lane T: the dive's limit fits its own reach at dive_px_f (Run 49: strike_f 30 at 11 px a tick)
			if float(_row(cur).get("dive_slack_f", -1.0)) >= 0.0:
				cur["dive_lim"] = ceili(to.distance_to(fr) / maxf(0.5, float(_row(cur).get("dive_px_f", 11.0)))) + int(_row(cur)["dive_slack_f"])
			# R50 end
			b._pos = fr
			b.on_wall = false
		"hop":
			var away: float = -1.0 if (b.hero != null and b.hero.global_position.x > b._pos.x) else 1.0
			cur["to"] = Vector2(clampf(b._pos.x + away * float(_row(cur).get("hop_px", 120)), b.foot_x0(), b.foot_x1()), b.stand_y()) + cy
		# R49 begin
		"ball":
			R49Moves.ball_strike_begin(b, cur)
		# R49 end


## true = the strike is over
func strike_tick(cur: Dictionary, t: int) -> bool:
	# R50 begin: the lead's dispatch hook (Run 50): a kind R46Moves does not know goes to R50Moves (lane N's file)
	if R50Moves.owns(kind_of(cur)):
		return R50Moves.strike_tick(b, cur, t)
	# R50 end
	var r: Dictionary = _row(cur)
	match kind_of(cur):
		"claws":
			return _claws(cur, r, t)
		"pounce":
			# R50 begin: lane T: the flight ticks and apex planned per use in strike_begin (Run 49: strike_f and apex from the row)
			var f: int = int(cur.get("flight_f", r.get("strike_f", 16)))
			# R50 end
			var k: float = clampf(float(t) / float(f), 0.0, 1.0)
			var from: Vector2 = cur["from"] as Vector2
			var to: Vector2 = cur["to"] as Vector2
			var prev: Vector2 = b._pos
			# R50 begin
			b.bound_arc(from, to, k, float(cur.get("apex", r.get("apex", 50))))
			# R50 end
			b.draw_flight(b._pos - prev if b._pos != prev else (to - from), true, k)
			b.body_hit(r, true)
			# R50 begin: lane T: the locked footprint stays on its spot through the flight (Run 49: the mark went out at the leap)
			if r.has("mark_w") and cur.has("aim"):
				b.r50_landing_mark(cur["aim"] as Vector2, true, r)
			# R50 end
			# R49 begin
			if bool(r.get("flame", false)):
				R49Moves.flame_embers(b, cur)
			# R49 end
			return t >= f
		"wall_launch":
			var far: Dictionary = cur.get("far", {}) as Dictionary
			var fx: float = (far.get("pos", Vector2(b.foot_x1(), 0.0)) as Vector2).x
			var dv: Vector2 = cur.get("dir", Vector2(signf(fx - b._pos.x), 0.0)) as Vector2  # the locked line: from where he clings to the crimson mark on the far wall
			var dirx: float = signf(dv.x)
			b._pos += dv * float(r.get("launch_px_f", 14.0))
			b.facing_f = 1 if dirx >= 0.0 else -1
			b.draw_flight(dv, true)
			b.body_hit(r, true)
			# R50 begin: lane T: the locked mark stays on the far wall through the launch
			if r.has("mark_w"):
				b.r50_wall_mark(float(cur.get("aim_y", b._pos.y)), true, r, cur.get("far", {}) as Dictionary)
			# R50 end
			if (dirx > 0.0 and b._pos.x >= fx - 30.0) or (dirx < 0.0 and b._pos.x <= fx + 30.0) or dirx == 0.0:
				b.cling_on(far)
				return true
			# R50 begin
			return t >= int(cur.get("launch_lim", 120))
			# R50 end
		"roll":
			return b.roll_step(cur, r)
		# R49 begin
		"ball":
			return R49Moves.ball_strike_tick(b, cur, r)
		# R49 end
		"lances":
			b.draw_seg(String(r.get("clip", "roar")), &"strike", clampf(float(t) / 20.0, 0.0, 1.0), "", "howl")
			# R51 begin: lane R (agreed with T, Q's audit 4): once the roar's strike drawings are spent (k = 1 at tick 20) its held peak loops (the clip's
			# "hold" range, d50 -> d33 is 4.5 px) instead of one drawing held for the rest of the lances
			if t > 20 and F2Tunables.get_b(F2Tunables.R51_TRANSITIONS, F2Tunables.R51_TRANSITIONS_DEFAULT):
				var r51_lf: int = b.look.loop_frame(String(r.get("clip", "roar")), t - 21)
				if r51_lf >= 0:
					b._put_a(b.look.a_clip(String(r.get("clip", "roar"))), r51_lf, "", "howl")
			# R51 end
			# R50 begin: lane T: the rain's footprints stay hot while its lances fall
			if bool(r.get("rain", false)) and cur.has("spurs"):
				b.r50_rain_marks(cur["spurs"] as Array, true, r)
			# R50 end
			return t >= int(r.get("hold_f", 20)) + int(r.get("warn_f", 20))
		"slam":
			b.draw_seg(String(r.get("clip", "slam")), &"strike", clampf(float(t) / float(maxi(1, int(r.get("slam_f", 6)))), 0.0, 1.0), "", "howl")
			return t >= int(r.get("slam_f", 6))
		"dive":
			var d: Vector2 = cur["dir"] as Vector2
			b._pos += d * float(r.get("dive_px_f", 11.0))
			b.facing_f = 1 if d.x >= 0.0 else -1
			b.draw_flight(d, true)
			b.body_hit(r, true)
			# R51 begin: lane Q (AUDIT 2, T agreed by id): the box on the head-down drawing's leading head too (his middle's box alone hit a standing hero only
			# when the drawn head was ~60 px into the floor)
			if R51QFixes.on():
				R51QFixes.dive_head_hit(b, r, d)
			# R51 end
			# R50 begin: lane T: the locked footprint stays under the dive
			if r.has("mark_w") and cur.has("aim"):
				b.r50_landing_mark(cur["aim"] as Vector2, true, r)
			# R50 end
			var landed: bool = b.landed_on_footing()
			# R50 begin
			return landed or t >= int(cur.get("dive_lim", r.get("strike_f", 30))) or not b.geo.rect.grow(-8.0).has_point(b._pos)
			# R50 end
		"hop":
			var f2: int = int(r.get("strike_f", 16))
			var prev2: Vector2 = b._pos
			b.bound_arc(cur["from"] as Vector2, cur["to"] as Vector2, clampf(float(t) / float(f2), 0.0, 1.0), float(r.get("apex", 34)))
			b.draw_flight(b._pos - prev2 if b._pos != prev2 else Vector2(1, 0), false)
			return t >= f2
	return true


func _claws(cur: Dictionary, r: Dictionary, t: int) -> bool:
	var swipes: int = int(b.per_phase(r.get("swipes", [2, 3, 3])))
	var sf: int = int(r.get("strike_f", 10))
	var act: int = int(r.get("active_f", 4))
	var link: int = b.learned_ticks(r.get("link_f", [18, 14]), cur)
	var per: int = sf + link
	var i: int = t / per  # which swipe
	var u: int = t % per  # ticks into it: 0..sf-1 the swing, sf.. the re-cock (the link)
	if i >= swipes:
		return true
	var gold: bool = bool(r.get("gold_last", true)) and i == swipes - 1
	var box: Rect2 = b.claw_box(r)
	if u < sf:
		var k: float = float(u) / float(sf)
		b.draw_seg(String(r.get("clip", "rake")), &"strike", k, "_gold" if gold else "_red", "strike_gold" if gold else "strike_red")
		if u >= 2 and u < 2 + act:
			b._pos.x = clampf(b._pos.x + float(b.facing_f) * float(r.get("lunge_px", 24)) / float(act), b.foot_x0(), b.foot_x1())
			if u == 2:
				b.spawn_fx("claw", Vector2.ZERO, false)  # lane A's pixelfx claw smear on the body's origin, above the body (never a code smear: GG called the trails awful)
			if b._hit(box, gold, int(r.get("damage", 1)), b._v2(r.get("knock", [220, -110]))):
				b.log_hit(StringName(String(cur.get("id", ""))))
		if u == sf - 1:
			b.clear_marked()
	else:
		# the re-cock between two swipes (a link >= 14): the claws come back up; the LAST one glints gold for the whole link
		var nxt_gold: bool = bool(r.get("gold_last", true)) and i + 1 == swipes - 1
		if i + 1 < swipes:
			var k2: float = float(u - sf) / float(maxi(1, link))
			b.draw_seg(String(r.get("clip", "rake")), &"tell", 0.6 + 0.4 * k2, "_gold" if nxt_gold else "_red", "swipe_gold" if nxt_gold else "swipe_red")
			b._claw_marks(box, Rimefang.GOLD_MID if nxt_gold else Rimefang.RED_LINE)
			if nxt_gold:
				b._claw_glint(Rimefang.GOLD_HOT)
		else:
			return true
	if b.parried:
		b.parried = false
		b.on_gold_parried()
		return true
	return false


# ------------------------------------------------------------------ RECOVER
func recover_begin(cur: Dictionary) -> void:
	# R50 begin: the lead's dispatch hook (Run 50): a kind R46Moves does not know goes to R50Moves (lane N's file)
	if R50Moves.owns(kind_of(cur)):
		R50Moves.recover_begin(b, cur)
		return
	# R50 end
	match kind_of(cur):
		"pounce", "dive", "hop":
			cur["land_from"] = b._pos
			if b.on_wall or not b.foot.is_empty() and absf(b._pos.y - b.stand_y()) < 1.0:
				cur["land_to"] = b._pos  # (the dive already landed: settle_on put the feet on the footing)
				cur["landed"] = true
			else:
				cur["land_to"] = b.landing_point(b._pos + Vector2(0.0, RimefangR46.BODY_CY))
			# R50 begin: lane T: the drop to the footing after a flight that ended in the air flies at most bound.px_f (10) a tick (Run 49: 14 ticks, up to 20 a tick)
			var bt50: Dictionary = RimefangR46.r46_data().get("bound", {}) as Dictionary
			if float(bt50.get("px_f", 0.0)) > 0.0 and not bool(cur.get("landed", false)):
				cur["land_f"] = r50_flight_ticks(cur["land_from"] as Vector2, (cur["land_to"] as Vector2) + Vector2(0.0, -RimefangR46.BODY_CY), 24.0, float(bt50["px_f"]), 14)
			# R50 end


func recover_tick(cur: Dictionary, t: int, n: int) -> void:
	# R50 begin: the lead's dispatch hook (Run 50): a kind R46Moves does not know goes to R50Moves (lane N's file)
	if R50Moves.owns(kind_of(cur)):
		R50Moves.recover_tick(b, cur, t, n)
		return
	# R50 end
	var r: Dictionary = _row(cur)
	var k: float = clampf(float(t) / float(maxi(1, n)), 0.0, 1.0)
	match kind_of(cur):
		"pounce", "dive", "hop":
			var lf: Vector2 = cur.get("land_from", b._pos) as Vector2  # the flight's end (the body's middle)
			var lt: Vector2 = cur.get("land_to", b._pos) as Vector2  # where the feet land
			var lc: Vector2 = lt + Vector2(0.0, -RimefangR46.BODY_CY)
			# R50 begin
			var lnd: int = int(cur.get("land_f", 14))
			if not bool(cur.get("landed", false)) and lf.distance_to(lc) > 24.0 and t <= lnd:
				b.bound_arc(lf, lc, float(t) / float(lnd), 24.0)
			# R50 end
				b.draw_flight(lc - lf, false)
				return
			if not bool(cur.get("landed", false)):
				cur["landed"] = true
				b.settle_on(lt)
			# R49 begin
			if bool(r.get("flame", false)):
				R49Moves.flame_land(b, cur, r)
			# R49 end
			# R50 begin: lane T: after an R50 pounce, lane R's landing squash first (its own hold), then the pounce's recovery
			if cur.has("flight_f") and b.r50_land_squash(cur, t):
				return
			# R50 end
			b.draw_seg(String(r.get("clip", "pounce")), &"recover", k, "", "pant")
		"wall_launch":
			b.draw_cling(false)  # the window: he pants on the far wall (the next move bounds him down)
		"roll":
			b.draw_seg("roll", &"recover", k, "", "pant")
		_:
			if b.on_wall:
				b.draw_cling(false)
			else:
				b.draw_seg(String(r.get("clip", "pant")), &"recover", k, "", "pant")
# R50 begin: lane T (Run 50, GG 25 Nov: "jumps way too fast ... the jump attack are too fast and hard to doge, need to be more telegrphed"). The numbers live in
# data/bosses/rimefang_r50.json (F2 SNOW BOSS > R50 TELEGRAPHS); with the row OFF none of these keys exists and every path below is Run 49's exactly.


## The ticks a flight from `from` to `to` on an arc of `apex` (Rimefang._arc_point) needs so that NO tick of it moves more than `px_f`: the arc is fastest at
## take-off and landing, where it moves |(dx, |dy| + 4 apex)| per unit of k (rejected: chord / px_f, which flies 8.3 px a tick at take-off with apex 0.12 x d).
static func r50_flight_ticks(from: Vector2, to: Vector2, apex: float, px_f: float, min_f: int) -> int:
	var d: Vector2 = to - from
	var peak: float = Vector2(d.x, absf(d.y) + 4.0 * maxf(0.0, apex)).length()
	return maxi(min_f, ceili(peak / maxf(0.1, px_f)))


## The pounce / flame pounce: cur["apex"] = apex_k x the distance (at least apex_min, so a long flight still arcs), cur["flight_f"] = the ticks at flight_px_f.
static func r50_plan_pounce(cur: Dictionary, r: Dictionary) -> void:
	var px_f: float = float(r.get("flight_px_f", 0.0))
	if px_f <= 0.0 or not cur.has("to") or not cur.has("from"):
		return
	var from: Vector2 = cur["from"] as Vector2
	var to: Vector2 = cur["to"] as Vector2
	var apex: float = maxf(float(r.get("apex_min", 30.0)), float(r.get("apex_k", 0.12)) * from.distance_to(to))
	cur["apex"] = apex
	cur["flight_f"] = r50_flight_ticks(from, to, apex, px_f, int(r.get("flight_min_f", 16)))


## The chain dive's climb to its hang (part of its tell): at most climb_cap_px_f a tick; the climb's ticks are added to the tell, so the hang with the mark on him
## keeps the table's whole tell (Run 49: a 20-tick climb inside a 20-tick learned tell left no hang at all).
static func r50_plan_dive_climb(cur: Dictionary, r: Dictionary) -> void:
	var px_f: float = float(r.get("climb_cap_px_f", 0.0))
	if px_f <= 0.0 or not cur.has("hang") or not cur.has("from"):
		return
	var cf: int = r50_flight_ticks(cur["from"] as Vector2, cur["hang"] as Vector2, 60.0, px_f, int(r.get("climb_f", 20)))
	cur["climb_f"] = cf
	cur["tell_f"] = int(cur.get("tell_f", 30)) + cf
# R50 end
