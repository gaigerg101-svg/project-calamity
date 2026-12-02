extends "res://tools/r60b/person_bot.gd"
## Run 62 B (D8 / Run 61 NEXT 3: "the final boss with magic is too easy for the bot: a staff person bot that keeps its distance first"): THE STAFF
## PERSON BOT. Run 60's person bot (tools/r60b/person_bot.gd, by path: its reader, reactions, misreads, parry timing and every dodge are its own,
## unchanged) with ONE difference, between tells: a staff player does not hug the boss, he keeps KEEP_PX away on his side (backs off when the boss
## comes closer than TOO_CLOSE_PX, holds at a wall behind him), never walks into a warn mark, and casts a bolt at the body every
## 14-20 ticks while the boss is within CAST_RANGE. The sword's person bot measured the staff swapped into a hugger's game (Run 61: 20 of 24, 84 s).
## Loaded by tools/r60b/boss_balance.gd with --bot=res://tools/r62b/staff_bot.gd (# R62B hunk). Frozen once its first 24-fight reading is read.

const KEEP_PX: float = 150.0
const KEEP_BAND: float = 30.0
const TOO_CLOSE_PX: float = 100.0
const CAST_RANGE: Vector2 = Vector2(70.0, 260.0)
## v2, NOT READ (written after reading 1 at 20:37: 2 of 24, motes 65 % of hits): the crimson lantern read takes him to the boss's back side at range, the
## sword bot's own answer without the hug. A rule changed after a reading is a NEW reading on 24 (Run 57 lesson 2): the next run reads it first.
const R62B_MOTES_BEHIND: bool = true


func _fight() -> void:  # R62B: person_bot.gd's _fight, the dodges unchanged; only the part between tells differs (below)
	var hr: Rect2 = hurt_rect()
	var bx: float = boss.global_position.x
	last_act = ""
	# the gold question: parry the seed when it arrives (as seen), else hold still facing it
	if _active("gold_glint") or _active("gold_seed"):
		var gs: Array[Dictionary] = reader.call(&"marks_shaped", "shot") as Array[Dictionary]
		for m: Dictionary in gs:
			if String(m["kind"]) != "gold":
				continue
			var c: Vector2 = (m["rect"] as Rect2).get_center()
			var sp: float = c.distance_to(_gold_prev) if _gold_prev != Vector2.INF else 0.0
			_gold_prev = c
			var dist: float = maxf(0.0, absf(c.x - hr.get_center().x) - 11.0)  # its edge to his body's edge (the seed is 10 wide, his hurt rect 12)
			var eta: float = dist / maxf(0.5, sp)
			var early: bool = bool(_answer.get("parry_early", false))
			if eta <= (16.0 if early else 4.0):
				hero.input.mouse_override = c
				press(&"parry", 3)
				last_act = "parry"
			_count("gold")
			return
	else:
		_gold_prev = Vector2.INF
	# the rain's columns: the nearest gap, held while the columns are drawn
	var cols: Array[Dictionary] = reader.call(&"marks_shaped", "column_warn") as Array[Dictionary]
	cols.append_array(reader.call(&"marks_shaped", "column") as Array[Dictionary])
	if not cols.is_empty() and (_active("rain_columns") or _gap_x != INF):
		if not _in_any(cols, hr):
			_gap_x = hero.global_position.x  # already clear: stand still (a person stops in the gap)
		elif _gap_x == INF or _in_any(cols, Rect2(Vector2(_gap_x - hr.size.x * 0.5, hr.position.y), hr.size)):
			_gap_x = _nearest_gap(cols, hr)
		_walk_to(_gap_x, 2.0)
		last_act = "gap"
		_count("gap")
		return
	_gap_x = INF
	# the floor ring and its waves: hop each front as it reaches him
	if _active("floor_ring"):
		for m: Dictionary in reader.call(&"marks_shaped", "wave", "live") as Array[Dictionary]:
			var r: Rect2 = m["rect"] as Rect2
			if r.grow_individual(30.0, 0.0, 30.0, 0.0).intersects(hr):
				_hop()  # a front 5 of its ticks away: up before it arrives (a hop passes 20 px about 4 ticks in)
		var ring: Array[Dictionary] = reader.call(&"marks_shaped", "wave_warn") as Array[Dictionary]
		if not ring.is_empty() and absf(hr.get_center().x - (ring[0]["rect"] as Rect2).get_center().x) < 60.0:
			var pl: Dictionary = plan.get("floor_ring", {}) as Dictionary
			var wl: int = int(warn_len.get("floor_ring", -1))
			if wl < 0 or bt >= int(pl.get("seen", bt)) + wl - HOP_LEAD:
				_hop()  # near the ring when it slams: up on the reaction (first met) or timed to the slam it has seen
	# the motes: hop a shot whose path crosses him within 14 ticks (only when the glint was read)
	var shots: Array[Vector2] = []
	for m: Dictionary in reader.call(&"marks_shaped", "shot") as Array[Dictionary]:
		if String(m["kind"]) == "red":
			shots.append((m["rect"] as Rect2).get_center())
	if _active("red_glint"):
		for c: Vector2 in shots:
			var v: Vector2 = _vel_of(c)
			for k: int in range(2, 15, 2):
				if Rect2(c + v * float(k) - Vector2(4.0, 4.0), Vector2(8.0, 8.0)).intersects(hr.grow(4.0)):
					_hop()
					break
	_shot_prev = shots
	# the crook: a full hop when he stands in the arc's mark
	if _active("crook_arc"):
		for m: Dictionary in reader.call(&"marks_of", "crook_arc") as Array[Dictionary]:
			if (m["rect"] as Rect2).grow(10.0).intersects(hr):
				var pl: Dictionary = plan.get("crook_arc", {}) as Dictionary
				var wl: int = int(warn_len.get("crook_arc", -1))
				if wl < 0 or String(m["stage"]) == "live" or bt >= int(pl.get("seen", bt)) + wl - HOP_LEAD:
					_hop()  # first met: on its reaction; learned: timed to the strike it has seen before
				_count("crook")
				return
	# R62B: between tells a STAFF player keeps his distance: KEEP_PX (+- KEEP_BAND) from the boss's body on the side he stands, backs off when closer
	# than TOO_CLOSE_PX, never walks into a warn mark, and casts a bolt at the boss every SWING ticks while in CAST_RANGE (aimed at the body)
	var side: float = signf(hero.global_position.x - bx)
	if side == 0.0:
		side = -1.0
	if R62B_MOTES_BEHIND and _active("red_glint"):
		side = -float(int(boss.get(&"facing")))  # v2 (Run 62 B, after reading 1's 65 % motes): the lantern read: his BACK side at range (his motes fly the way he faces)
		last_act = "behind"
	var room_l: float = hall.x + 16.0
	var room_r: float = hall.y - 16.0
	var want: float = clampf(bx + side * KEEP_PX, room_l, room_r)  # his back to a wall: he holds there (never walks through the boss)
	var dxb: float = absf(hero.global_position.x - bx)
	var into_warn: bool = false
	var step: Rect2 = hr
	step.position.x += signf(want - hero.global_position.x) * 8.0
	for m: Dictionary in reader.get(&"marks") as Array:
		if String(m["kind"]) == "red" and String(m["shape"]) in ["sweep", "column_warn", "column"] and (m["rect"] as Rect2).intersects(step) and not (m["rect"] as Rect2).intersects(hr):
			into_warn = true
	if not into_warn and (dxb < TOO_CLOSE_PX or absf(hero.global_position.x - want) > KEEP_BAND):
		_walk_to(want, 8.0)
	hero.input.mouse_override = boss.global_position + Vector2(0.0, -30.0)
	if dxb >= CAST_RANGE.x and dxb <= CAST_RANGE.y and t >= _swing_at and boss.visible:
		press(&"attack_a", 3)
		_swing_at = t + rng.randi_range(SWING.x, SWING.y)
		last_act = "cast"
		_count("in_reach")
	else:
		_count("walking")
