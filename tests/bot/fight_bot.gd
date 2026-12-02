class_name FightBot
extends Node
## Night 02 B5 (lane B): a "decent player" bot for the two boss fights. It plays the REAL arena (the real hero, the real boss, real
## physics) and touches the hero only through the input seam: Input.action_press / release for the keys (what a keyboard or a tape
## does) and `hero.input.mouse_override` for the mouse (the aim). It never edits a hero or boss file and never changes a number.
##
## What it knows (a player learns it in two tries): the sword reaches about 66 px from a body centre; the red blows are dodged
## (the Golem's slam: jump just before the stomp; its shockwaves: jump when one arrives; the falling rubble and Desire's pillars and
## sigils: leave the marked floor; a boulder: step out of where it lands; Desire's blink strike: dash away when she disappears) and the
## gold blows are parried (the fist, a feather) a few frames before they touch. In the plea it holds attack for the kill. Mana: it holds
## attack, and when the pool runs low it taps in a rhythm (taps cost nothing). Every decision has a little human jitter (seeded), so
## a run is a little different from the next.
##
## Stats are read by tools/fight_bot/fight_run.gd (the numbers) and tests/b5_fight_bot_test.gd (a short smoke run).

const RUN_PX_F: float = 3.4  ## the hero's run speed, px per 60 Hz frame (208 px/s)
const REACH_PX: float = 66.0  ## the sword reaches a body this close (centre to centre)
const STAND_LO: float = 40.0  ## closer than this: step back
const STAND_HI: float = 56.0  ## farther than this: step in
const HERO_HALF: float = 8.0  ## half the hero's hurtbox width (16 px)
const MISS_CHANCE: float = 0.08  ## a decent player misses one blow in about twelve (he does not react, or reacts late)
const TAP_ACTIONS: Array[StringName] = [&"move_left", &"move_right", &"jump", &"dash", &"attack_a", &"parry", &"grapple"]
const FINALE_ACTIONS: Array[StringName] = [&"move_left", &"move_right", &"move_up", &"move_down", &"jump", &"dash", &"attack_a", &"parry", &"grapple", &"weapon_1", &"weapon_2"]

var hero: Hero = null
var boss: Node2D = null
var kind: StringName = &"desire"  ## &"desire", &"worm" or &"finale" (Run 28 B: the Golem and its brain are gone, GG 16 Nov)
var seed_value: int = 1
var style: StringName = &"hug"  ## golem only: &"hug" (stays in the sword's reach: the fastest play) or &"mid" (waits at range, punishes)
var trace_from: int = -1  ## debug: print one line per tick from this fight tick on (to trace_to)
var trace_to: int = -1
var god: bool = false  ## a measuring mode: the hero's hit points refill after every blow (hits are still counted), so the fight's length shows even when the bot dies
var skill: float = 1.0  ## 1 = the decent player; lower = more jitter (a test knob, not used by the runs)

# the numbers
var ticks: int = 0
var fight_start: int = -1  ## the tick the boss woke
var plea_tick: int = -1  ## golem: the tick the plea began
var end_tick: int = -1  ## golem: the kill / the spare; desire: the defeat
var end_result: StringName = &""
var hits_taken: int = 0
var deaths: int = 0
var died_tick: int = -1
var parries_tried: int = 0
var shield_cracks_seen: int = 0  ## Run 03 B2: cracks of Desire's shield that came from this bot's parries
var hooks: int = 0  ## Run 03 B2: grapple throws at an anchor (phase 2)
var air_hits: int = 0  ## Run 03 B2: ticks the bot swung at Desire while hanging or jumping
var parry_perfect: int = 0
var parry_late: int = 0
var missed: int = 0  ## blows the bot let through on purpose (the human miss)
var jumps: int = 0
var dashes: int = 0
var taps_mode_ticks: int = 0
var attack_ticks: int = 0
var min_mana: float = 100.0
var hurt_log: Array[Array] = []  ## [tick since the fight began, boss state, boss attack, its frame, hero x, boss x] for every hit taken
var hp_log: Array[Array] = []  ## [tick since the fight began, boss hp] every 300 ticks

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _hold: Dictionary[StringName, int] = {}  ## action -> ticks it stays down
var _want: Dictionary[StringName, bool] = {}
var _down: Dictionary[StringName, bool] = {}
var _tap_mode: bool = false
var _pulse: int = 0
var _jitter: int = 0
var _parry_cd: int = 0
var _dash_cd: int = 0
var _jump_cd: int = 0
var _dj_cd: int = 0
var double_jumps: int = 0  ## Run 03 B3: second jumps over the Golem's phase-2 wall
var pogos: int = 0  ## Run 04B C-s1: down-attacks the bot made on a lit worm segment
var dodges_worm: int = 0  ## Run 04B C-s1: floor blows of the worm it stepped out of or jumped
var _dodge_dir: int = 0
var _dodge_until: int = -1
var _tele_dashed: bool = false
var _ranged_set: bool = false  ## Run 15 A: the ranged style has switched to its second weapon
var _flub: bool = false
var _hold_off: int = 0
var _flee_x: float = 0.0
var _flee_tick: int = -1000


func setup(h: Hero, b: Node2D, k: StringName, seed_v: int) -> void:
	hero = h
	boss = b
	kind = k
	seed_value = seed_v
	_rng.seed = seed_v * 7919 + 13
	process_physics_priority = -100  # before the hero and the boss in every physics frame
	Events.hero_hurt.connect(func(_p: Vector2, _d: int) -> void:
		hits_taken += 1
		if god:
			hero.hp = hero.max_hp
		var bs: Variant = boss.get("state")
		var ba: Variant = boss.get("attack_id")
		var rn: Variant = boss.get("runner")
		var bf: int = (rn as MoveRunner).frame if rn != null and (rn as MoveRunner).running else -1
		var near: Array[String] = []
		for grp: StringName in [DesireHazards.GROUP]:  # Run 28 B: the Golem is gone (GG 16 Nov)
			for n: Node in get_tree().get_nodes_in_group(grp):
				var n2: Node2D = n as Node2D
				if n2 != null and absf(n2.global_position.x - hero.global_position.x) < 70.0:
					near.append("%s@%d" % [n.get_script().get_global_name() if n.get_script() != null else n.get_class(), int(n2.global_position.x)])
		hurt_log.append([ticks - maxi(fight_start, 0), String(bs), String(ba), bf, int(hero.global_position.x), int(boss.global_position.x), ",".join(near)]))
	Events.hero_died.connect(func(_p: Vector2) -> void:
		deaths += 1
		if died_tick < 0 and not god:
			died_tick = ticks)
	Events.parried.connect(func(_v: Node, _h: HitInfo, perfect: bool) -> void:
		if perfect:
			parry_perfect += 1
		else:
			parry_late += 1)
	Events.boss_defeated.connect(func(_b: Node, r: StringName) -> void:
		if end_tick < 0:
			end_tick = ticks
			end_result = r)


func _exit_tree() -> void:
	release_all()


func release_all() -> void:
	for a: StringName in FINALE_ACTIONS:
		Input.action_release(a)
	_down.clear()
	if is_instance_valid(hero):
		hero.input.mouse_override = null


## True once the run has an answer (the boss is beaten, or the hero died).
func finished() -> bool:
	return end_tick >= 0 or died_tick >= 0


func seconds_since_start(tick: int) -> float:
	return float(tick - maxi(fight_start, 0)) / 60.0


# ------------------------------------------------------------------ the tick
func _physics_process(_delta: float) -> void:
	if hero == null or boss == null or not is_instance_valid(hero) or not is_instance_valid(boss):
		return
	ticks += 1
	_want.clear()
	if _parry_cd > 0:
		_parry_cd -= 1
	if _dash_cd > 0:
		_dash_cd -= 1
	if _jump_cd > 0:
		_jump_cd -= 1
	if _dj_cd > 0:
		_dj_cd -= 1
	if fight_start < 0 and bool(boss.get("started")):
		fight_start = ticks
	if fight_start >= 0 and (ticks - fight_start) % 300 == 0:
		hp_log.append([ticks - fight_start, int((boss.get("health") as Health).hp)])
	min_mana = minf(min_mana, hero.combat.mana)
	if finished():
		release_all()
		return
	if kind == &"worm":
		_worm_brain()
	elif kind == &"finale":
		_finale_brain()
	else:
		_desire_brain()
	_apply()
	var ft: int = ticks - maxi(fight_start, 0)
	if trace_from >= 0 and ft >= trace_from and ft <= trace_to and ft % 30 == 0:
		var hz: Array[String] = []
		for n: Node in get_tree().get_nodes_in_group(DesireHazards.GROUP):
			var sg: DesireHazards.Sigil = n as DesireHazards.Sigil
			var pl: DesireHazards.Pillar = n as DesireHazards.Pillar
			var kindn: String = "sigil" if sg != null else ("pillar" if pl != null else "feather")
			hz.append("%s@%d,proc=%s,age=%s" % [kindn, int((n as Node2D).global_position.x), n.is_physics_processing(), n.get("age")])
		print("HAZ t=%d state=%s %s" % [ft, boss.get("state"), hz])
	if trace_from >= 0 and ft >= trace_from and ft <= trace_to:
		print("TRACE t=%d boss=%s/%s f=%d hero x=%d y=%d st=%s hp=%d want=%s" % [ft, boss.get("state"), boss.get("attack_id"),
				(boss.get("runner") as MoveRunner).frame, int(hero.global_position.x), int(hero.global_position.y), hero.state, hero.hp, _want.keys()])


# ------------------------------------------------------------------ input seam
func _tap(a: StringName, frames: int = 2) -> void:
	_hold[a] = maxi(frames, int(_hold.get(a, 0)))


func _press(a: StringName, on: bool = true) -> void:
	if on:
		_want[a] = true


func _apply() -> void:
	for a: StringName in _hold.keys():
		if int(_hold[a]) > 0:
			_want[a] = true
			_hold[a] = int(_hold[a]) - 1
	if no_parry:
		_want.erase(&"parry")
	if kind == &"finale" and room != null and (room.stage == &"ledge" or room.stage == &"offer") and _grounded() and bool(_want.get(&"dash", false)):
		_ledge_dash_guard()
	var acts: Array[StringName] = TAP_ACTIONS if kind != &"finale" else FINALE_ACTIONS
	for a: StringName in acts:
		var on: bool = bool(_want.get(a, false))
		var was: bool = bool(_down.get(a, false))
		if on and not was:
			Input.action_press(a)
		elif was and not on:
			Input.action_release(a)
		_down[a] = on


func _aim_at(p: Vector2) -> void:
	hero.input.mouse_override = p


func _walk(dir: int) -> void:
	if dir > 0:
		_press(&"move_right")
	elif dir < 0:
		_press(&"move_left")


func _grounded() -> bool:
	return hero.is_on_floor()


func _jitter_f(spread: int) -> int:
	return int(round(_rng.randf_range(-float(spread), float(spread)) / maxf(skill, 0.2)))


## Attack with hold / tap: hold while the pool is healthy; when it runs low, tap in a rhythm until it is back (taps are free).
func _attack(on: bool) -> void:
	if ticks < _hold_off:
		_pulse = 0
		return  # the guard is going up: no swing in progress, so the parry is accepted
	if not on:
		_pulse = 0
		return
	var mana: float = hero.combat.mana
	if _tap_mode and mana > 55.0:
		_tap_mode = false
	elif not _tap_mode and mana < 22.0:
		_tap_mode = true
	attack_ticks += 1
	if _tap_mode:
		taps_mode_ticks += 1
		_pulse = (_pulse + 1) % 22
		if _pulse < 3:
			_press(&"attack_a")
	else:
		_press(&"attack_a")


## Walk to the sword's range of `target` and (when in range) attack. `can_hit` false = only walk (the boss is not hittable now).
## `bands` are marked floor (x, half width, frames left): the bot never steps INTO one while it is waiting at the edge.
func _melee(target: Node2D, can_hit: bool, bands: Array[Vector3] = []) -> void:
	var dx: float = target.global_position.x - hero.global_position.x
	var dist: float = absf(dx)
	var side: int = 1 if dx >= 0.0 else -1
	_aim_at(target.global_position + Vector2(0.0, -48.0))
	var step_dir: int = 0
	if dist > STAND_HI:
		step_dir = side
	elif dist < STAND_LO:
		step_dir = -side
	if step_dir != 0 and not _blocked(step_dir, bands):
		_walk(step_dir)
	_attack(can_hit and dist <= REACH_PX and absf(target.global_position.y - hero.global_position.y) < 60.0)


## True when a few frames of walking `dir` would put the hero inside one of the bands.
func _blocked(dir: int, bands: Array[Vector3]) -> bool:
	var nx: float = hero.global_position.x + float(dir) * RUN_PX_F * 5.0
	for b: Vector3 in bands:
		if absf(nx - b.x) < b.y + HERO_HALF + 3.0:
			return true
	return false


## Move out of the danger bands (x centre, half width, frames until it strikes; 0 or less = striking now). Picks the nearest free x
## whose path does not cross a band that is striking now or will strike before the hero is across. Returns true when the hero stands
## in a band (it then walks, dashes, or waits for a wall to pass); false = no danger here.
func _leave_bands(bands: Array[Vector3]) -> bool:
	var hx: float = hero.global_position.x
	var bad: bool = false
	var soonest: float = 999.0
	for b: Vector3 in bands:
		if absf(hx - b.x) < b.y + HERO_HALF + 2.0:
			bad = true
			soonest = minf(soonest, b.z)
	if not bad:
		return false
	var best: float = hx
	var best_cost: float = 1e9
	var bx: float = (boss.global_position.x)
	var x: float = hx - 260.0
	while x <= hx + 260.0:
		if _free_spot(x, bands) and _path_ok(hx, x, bands):
			var cost: float = absf(x - hx) + 0.35 * absf(x - (bx - 50.0 * signf(bx - hx)))
			if absf(x - _flee_x) < 8.0 and ticks - _flee_tick < 30:
				cost -= 25.0  # keep the spot already chosen (no flicker between two nearly equal ones)
			if cost < best_cost:
				best_cost = cost
				best = x
		x += 4.0
	if trace_from >= 0 and ticks - maxi(fight_start, 0) >= trace_from and ticks - maxi(fight_start, 0) <= trace_to:
		print("FLEE hx=%d best=%d soonest=%d bands=%s" % [int(hx), int(best), int(soonest), bands])
	if best_cost >= 1e8:
		return true  # boxed in: wait for a wall to pass
	_flee_x = best
	_flee_tick = ticks
	var dir: int = 1 if best > hx else -1
	var travel: float = absf(best - hx)
	if travel > 2.5:
		_walk(dir)
	if travel / RUN_PX_F > soonest - 3.0 and _dash_cd <= 0 and travel > 24.0:
		_tap(&"dash", 2)
		_dash_cd = 40
		dashes += 1
	return true


func _free_spot(x: float, bands: Array[Vector3]) -> bool:
	for b: Vector3 in bands:
		if absf(x - b.x) < b.y + HERO_HALF + 4.0:
			return false
	return true


## The straight way from `hx` to `x` crosses no band that is striking now, and every later one is crossed before it strikes.
func _path_ok(hx: float, x: float, bands: Array[Vector3]) -> bool:
	var lo: float = minf(hx, x)
	var hi: float = maxf(hx, x)
	for b: Vector3 in bands:
		var half: float = b.y + HERO_HALF
		if b.x + half < lo or b.x - half > hi or absf(hx - b.x) < half:
			continue
		var far: float = (b.x + half - hx) if x > hx else (hx - (b.x - half))
		if b.z <= 2.0 or far / RUN_PX_F > b.z - 3.0:
			return false
	return true


# ------------------------------------------------------------------ Desire
## Phase 1, shield up: nothing to hit. Keep a middle distance (her gold blows come to you: the parries are above), aim at her, wait.
## Run 04B C-s1: the worm's floor blows (roots, thorns, the vine) and its pools and clouds. A root comes up under one spot: jump just before it.
## Thorns and the vine cover a stretch of floor: walk out of it (jump as the last resort). A cloud or a pool: do not stand in it.
func _worm_dodge(w: Veinwyrm) -> bool:
	var hx: float = hero.global_position.x
	var grounded: bool = _grounded()
	for n: Node in get_tree().get_nodes_in_group(WormHazards.GROUP):
		if n is WormHazards.Eruption:
			var e: WormHazards.Eruption = n as WormHazards.Eruption
			var left: float = e.mark_f + e.active_f - e.age
			if left <= 0:
				continue
			var cx: float = e.global_position.x + e.rect_dx
			var half: float = e.rect_size.x * 0.5 + 12.0
			if absf(hx - cx) > half:
				continue
			if e.kind_name == "root":
				if grounded and _jump_cd <= 0 and e.age >= e.mark_f - 12:
					_tap(&"jump", 12)
					_jump_cd = 30
					jumps += 1
					dodges_worm += 1
				elif grounded and e.age < e.mark_f - 12:
					_walk(1 if hx >= e.global_position.x else -1)
				return true
			var away: int = 1 if hx >= cx else -1
			if e.kind_name == "vine":
				away = 1 if hx >= e.global_position.x else -1
				if (e.facing > 0 and hx < e.global_position.x) or (e.facing < 0 and hx > e.global_position.x):
					return false  # behind the vine's base: the whip goes the other way
			_walk(away)
			if grounded and _jump_cd <= 0 and e.age >= e.mark_f - 4:
				_tap(&"jump", 12)
				_jump_cd = 30
				jumps += 1
			dodges_worm += 1
			return true
		elif n is WormHazards.Spit:
			var sp: WormHazards.Spit = n as WormHazards.Spit
			var land_x: float = sp.global_position.x + sp.vel.x * 24.0
			if absf(hx - land_x) < 56.0 and grounded:
				_walk(1 if hx >= land_x else -1)
				if absf(hx - sp.global_position.x) < 40.0 and _jump_cd <= 0:
					_tap(&"jump", 10)
					_jump_cd = 30
				dodges_worm += 1
				return true
		elif n is WormHazards.Pool:
			var pl: WormHazards.Pool = n as WormHazards.Pool
			if absf(hx - pl.global_position.x) < pl.half_w + 6.0 and grounded:
				_walk(1 if hx >= pl.global_position.x else -1)
				dodges_worm += 1
				return true
	return false


## Run 03 B4: the Veinwyrm. Aim at a segment that can be hurt (phase 1: a dark one above ground, else the lowest plain one; phase 2: the head).
## Low targets are fought with the sword from the floor; a target above the double jump's reach is reached with the grapple (a ring near it).
func _worm_brain() -> void:
	var w: Veinwyrm = boss as Veinwyrm
	var hx: float = hero.global_position.x
	if plea_tick < 0 and (w.state == &"plea_in" or w.state == &"plea"):
		plea_tick = ticks
	if w.state == &"kill" or w.state == &"spare" or w.state == &"done" or w.state == &"intro":
		return
	var head: Vector2 = w.pts[0]
	if w.state == &"plea" or w.state == &"plea_in":
		_aim_at(head)
		if absf(head.x - hx) > 50.0:
			_walk(1 if head.x > hx else -1)
		if w.state == &"plea":
			_press(&"attack_a")
			attack_ticks += 1
		return
	# Run 04B C-s1: dodge the floor blows first (the ground moves), then pick a target by the styles: a lit segment (pogo it), the eye while the
	# jaw is open, else the lowest segment above the floor, else the head.
	if _worm_dodge(w):
		return
	var tgt: Vector2 = head
	var found: bool = not w.hidden(0)
	var tgt_i: int = 0
	var best: float = -INF
	for i: int in w.pts.size():
		if w.hidden(i) or w.pts[i].y > w.floor_y - 8.0:
			continue
		var sc: float = w.pts[i].y
		if w.lit[i]:
			sc += 3000.0
		if sc > best:
			best = sc
			tgt = w.pts[i]
			tgt_i = i
			found = true
	var grounded: bool = _grounded()
	if not found:
		_aim_at(head)
		if grounded and w.state == &"attack":
			# under the arch's top (the head breaks out at one end and lands at the other: keep away from both), else off the break-out point
			var stand: float = hx
			if w.attack_id == &"arch":
				stand = (w._ex + w._x2) * 0.5
			elif w.attack_id in [&"burst", &"tornado", &"rear_spit", &"spore_burst"]:
				stand = w._ex + (140.0 if hx >= w._ex else -140.0)
			if absf(stand - hx) > 36.0:
				_walk(1 if stand > hx else -1)
		return
	_aim_at(tgt)
	var dx: float = tgt.x - hx
	var dy: float = tgt.y - hero.global_position.y
	var close: float = (hero.global_position + Vector2(0.0, -28.0)).distance_to(tgt)
	if hero.state == &"grapple" or not grounded:
		if w.lit[tgt_i] and hero.state != &"grapple" and hero.global_position.y < tgt.y - 10.0 and absf(dx) < 22.0 and hero.velocity.y > -40.0:
			_press(&"move_down")  # a down-attack in the air on a ripe segment: the pogo
			_attack(true)
			pogos += 1
			return
		if close <= REACH_PX + 14.0:
			_attack(true)
			air_hits += 1
		else:
			_attack(false)
			if absf(dx) > 20.0 and hero.state != &"grapple":
				_walk(1 if dx > 0.0 else -1)
			if not grounded and hero.state != &"grapple" and hero.velocity.y > 40.0 and _jump_cd <= 0 and hero.air_jumps_left > 0 and dy < -60.0:
				_tap(&"jump", 3)
				_jump_cd = 30
				jumps += 1
				double_jumps += 1
		return
	if dy > -75.0:  # within the sword's reach from the floor (with a jump)
		if absf(dx) > 26.0:
			_walk(1 if dx > 0.0 else -1)
		if dy < -30.0 and _jump_cd <= 0 and absf(dx) < 60.0:
			_tap(&"jump", 8)
			_jump_cd = 24
			jumps += 1
		_attack(absf(dx) < 50.0 and dy > -90.0)
		return
	var ring: GrappleRing = null
	var ring_d: float = INF
	for n: Node in get_tree().get_nodes_in_group(&"grapple_ring"):
		var r: GrappleRing = n as GrappleRing
		var dd: float = r.global_position.distance_to(tgt)
		if dd < ring_d and r.global_position.distance_to(hero.global_position + Vector2(0.0, -28.0)) < float(hero.tuning.grapple_range_px) - 20.0:
			ring_d = dd
			ring = r
	if ring != null and _jump_cd <= 0 and hero.relics.has(&"line"):
		_aim_at(ring.global_position)
		_tap(&"grapple", 3)
		_jump_cd = 70
		hooks += 1
		return
	_aim_at(tgt)
	if absf(dx) > 30.0:
		_walk(1 if dx > 0.0 else -1)
	_attack(false)



func _desire_shielded(d: Desire, bands: Array[Vector3], _f: int) -> void:
	var dx: float = d.global_position.x - hero.global_position.x
	var dist: float = absf(dx)
	var side: int = 1 if dx >= 0.0 else -1
	_aim_at(d.global_position + Vector2(0.0, -44.0))
	# stand 170 px from her on the side with room (towards the middle of the arena: never pinned against a wall by a point-blank fan)
	var mid: float = (d.bounds.x + d.bounds.y) * 0.5
	var room_side: int = 1 if mid >= d.global_position.x else -1
	var goal: float = d.global_position.x + float(room_side) * 170.0
	var gx: float = goal - hero.global_position.x
	if absf(gx) > 22.0:
		var gdir: int = 1 if gx > 0.0 else -1
		if not _blocked(gdir, bands):
			_walk(gdir)
	_attack(false)
	shield_cracks_seen = d.shield_breaks * d.cracks_needed() + d.shield_cracks


## Phase 2: she floats. Hook the anchor nearest to her (the Leviathan Line), hang beside her and swing: a close melee hit drops her, then
## the ground fight (x1.5) until she floats up again. Floor sunburst pulses are jumped; columns are left (the bands).
func _desire_air(d: Desire, bands: Array[Vector3], grounded: bool) -> void:
	var dx: float = d.global_position.x - hero.global_position.x
	var side: int = 1 if dx >= 0.0 else -1
	var chest: Vector2 = d.global_position + Vector2(0.0, -40.0)
	var hero_chest: Vector2 = hero.global_position + Vector2(0.0, -28.0)
	var close: float = hero_chest.distance_to(chest)
	if d.state == &"stagger":
		_melee(d, d.hurtbox.enabled, bands)
		return
	# a sunburst pulse about to go off under the bot's feet: jump over it (a double jump is the air control the fight asks for)
	if grounded and _jump_cd <= 0:
		for n: Node in get_tree().get_nodes_in_group(DesireHazards.GROUP):
			var sp: DesireHazards.SunPulse = n as DesireHazards.SunPulse
			if sp != null and absf(sp.global_position.x - hero.global_position.x) < 52.0 and sp.age >= sp.tell_f - 7 and sp.age < sp.tell_f + 10:
				_tap(&"jump", 3)
				_jump_cd = 30
				jumps += 1
				break
	if hero.state == &"grapple" or not grounded:
		_aim_at(chest)
		if close <= REACH_PX + 14.0:
			_attack(true)
			air_hits += 1
			return
		if not grounded and hero.state != &"grapple" and hero.velocity.y > 40.0 and _jump_cd <= 0 and close > REACH_PX:
			_tap(&"jump", 3)  # the second jump, at the top of the fall
			_jump_cd = 40
			jumps += 1
		_attack(false)
		return
	# on the ground: leave marked floor first, else throw the hook at the anchor nearest to her
	if not bands.is_empty() and _leave_bands(bands):
		_attack(false)
		return
	var best: DesireAnchor = null
	var best_d: float = INF
	for a: DesireAnchor in d.anchors:
		if is_instance_valid(a) and a.is_ready_to_grab():
			if kind == &"finale" and room != null and absf(room.nearest_floor_x(a.global_position.x) - a.global_position.x) > 8.0:
				continue  # never hang over a crumbled gap: letting go there is a pit
			var dd: float = a.global_position.distance_to(chest)
			if dd < best_d and a.global_position.distance_to(hero_chest) < float(hero.tuning.grapple_range_px) - 20.0:
				best_d = dd
				best = a
	if best != null and _jump_cd <= 0 and hero.relics.has(&"line"):
		_aim_at(best.global_position)
		_tap(&"grapple", 3)
		_jump_cd = 70
		hooks += 1
		return
	_aim_at(chest)
	if absf(dx) > 120.0 and not _blocked(side, bands):
		_walk(side)
	_attack(false)


func _desire_brain() -> void:
	var d: Desire = boss as Desire
	var hx: float = hero.global_position.x
	var dx: float = d.global_position.x - hx
	var dist: float = absf(dx)
	var side: int = 1 if dx >= 0.0 else -1
	var grounded: bool = _grounded()
	var f: int = d.runner.frame if d.runner.running else -1
	_aim_at(d.global_position + Vector2(0.0, -44.0))
	if d.state == &"withdraw" or d.state == &"done":
		return
	# --- the time stop: the sigils are on the floor round him; step to a free gap, then take the free move (the first attack ends the stop)
	if d.time_is_stopped:
		var sbands: Array[Vector3] = []
		for sg0: DesireHazards.Sigil in d.sigils:
			if is_instance_valid(sg0):
				sbands.append(Vector3(sg0.global_position.x, sg0.half, float(sg0.tell_f)))
		var in_sigil: bool = _leave_bands(sbands) if d.stop_f < 70 else false
		if not in_sigil:
			if dist > STAND_HI and not _blocked(side, sbands):
				_walk(side)
			elif dist < STAND_LO:
				_walk(-side)
		if (not in_sigil and dist <= REACH_PX) or d.stop_f >= 76:
			_tap(&"attack_a", 3)
			attack_ticks += 1
		return
	if d.state == &"stop_in" or d.state == &"transition":
		return
	# --- the fan thrown at point-blank range: the feathers appear next to him, so the guard goes up just BEFORE the throw (frame 30)
	if d.state == &"attack" and d.attack_id == &"fan" and dist < 150.0 and f >= 14 and f <= 40:
		_hold_off = ticks + 4  # guard first, swing later
	if d.state == &"attack" and d.attack_id == &"fan" and _parry_cd <= 0 and dist < 150.0 and f >= 30 + _jitter_f(1) and f <= 34:
		_parry_cd = 30
		if _rng.randf() > MISS_CHANCE:
			_tap(&"parry", 2)
			parries_tried += 1
		else:
			missed += 1
	# --- gold feathers: parry the ones that will touch, a few frames before they do
	var bands: Array[Vector3] = []
	var hr: Rect2 = hero.combat.hurtbox.global_rect()
	for n: Node in get_tree().get_nodes_in_group(DesireHazards.GROUP):
		var fe: DesireHazards.Feather = n as DesireHazards.Feather
		if fe != null:
			if fe.active and not fe.reflected and _parry_cd <= 0:
				var t_hit: int = -1
				for t: int in range(0, 24):
					var r: Rect2 = Rect2(fe.global_position + fe.vel * float(t) - fe.half, fe.half * 2.0)
					if r.intersects(hr):
						t_hit = t
						break
				if t_hit >= 0 and t_hit <= 8:
					_hold_off = ticks + 4
				if t_hit >= 0 and t_hit <= 3 + _jitter_f(1):
					_parry_cd = 24
					if _rng.randf() > MISS_CHANCE:
						_tap(&"parry", 2)
						parries_tried += 1
					else:
						missed += 1
			continue
		var pi: DesireHazards.Pillar = n as DesireHazards.Pillar
		if pi != null:
			var left_p: float = float(pi.tell_f + pi.hold_f - pi.age)
			if left_p > -4.0:
				bands.append(Vector3(pi.global_position.x, pi.half, float(pi.tell_f - pi.age)))
			continue
		var sg: DesireHazards.Sigil = n as DesireHazards.Sigil
		if sg != null and sg.armed and not sg.burst_done:
			bands.append(Vector3(sg.global_position.x, sg.half, float(sg.tell_f - sg.arm_age)))
		elif sg != null and sg.burst_done:
			bands.append(Vector3(sg.global_position.x, sg.half, 0.0))
	if kind == &"finale":
		_finale_bands(bands)
	if not bands.is_empty() and _leave_bands(bands):
		_attack(false)
		return
	# --- the blink strike: she vanishes and comes out behind him; leave when she is gone (never into marked floor)
	if d.state == &"attack" and d.attack_id == &"tele" and DesireMoves.build(&"tele").parryable:
		# gold now: she steps out behind him and strikes at frame startup_f; the guard goes up just before it (perfect window = 6 frames)
		var sf: int = d.runner.data.startup_f
		if f >= sf - 14 and f <= sf - 4:
			_hold_off = ticks + 4
		if _parry_cd <= 0 and f >= sf - 4 + _jitter_f(1) and f <= sf - 2 and dist < 120.0:
			_parry_cd = 40
			if _rng.randf() > MISS_CHANCE:
				_tap(&"parry", 2)
				parries_tried += 1
			else:
				missed += 1
		return
	if d.state == &"attack" and d.attack_id == &"tele":
		if f >= 14 and f <= 44 and dist < 110.0:
			if not _blocked(-side, bands):
				_walk(-side)
				if not _tele_dashed and _dash_cd <= 0 and f >= 22 + _jitter_f(2) and _path_ok(hx, hx - float(side) * 90.0, bands):
					_tap(&"dash", 2)
					_tele_dashed = true
					_dash_cd = 40
					dashes += 1
			return
	else:
		_tele_dashed = false
	var hittable: bool = d.started and d.hurtbox.enabled and d.state != &"intro"
	if DesireMoves.new_fight():
		if d.phase == 2:
			_desire_air(d, bands, grounded)
			return
		if d.shield_up:
			_desire_shielded(d, bands, f)
			return
	_melee(d, hittable, bands)


# ------------------------------------------------------------------ Run 13 lane A: Desire's finale (FINALE.md section 13)
## Plays the finale through the same input seam. `finale_target`: 1 stop after the Chamber, 2 after the Ledge, 3 at the end (the choice is `finale_choice`).
## `no_parry` (check 1: the shield must not break without it) and `stand` (check 2: the ledge cannot be stood through) are the two ways of NOT playing it right.
var room: FinaleRoom = null
var finale_target: int = 3
var finale_choice: StringName = &"kill"
var no_parry: bool = false
var stand: bool = false
var grapple_hits: int = 0  ## latches on her or on debris while falling
var hook_cd: int = 0
var weapon_cd: int = 0
var on_her_hooks: int = 0
var _fall_weapon: int = 0
var _latch_wired: bool = false
var pits: int = 0
var _band_way: Dictionary = {}  ## band instance id -> +1 under it, -1 over it
var parry_shards: bool = true  ## the fall: stand still for a launched shard and parry it back at her (FINALE section 13, parry in the fall)
var shard_parries: int = 0
var pit_log: Array = []
var finale_y_max: float = -1e9  ## the lowest he got in the fall (check 5: never below the box)


func _finale_done() -> bool:
	if room.stage == &"t1" or room.stage == &"walk":
		return finale_target == 1
	if room.stage == &"t2" or room.stage == &"fall":
		return finale_target == 2
	return room.stage == &"over"


func _finale_brain() -> void:
	var d: DesireFinale = boss as DesireFinale
	if hook_cd > 0:
		hook_cd -= 1
	if weapon_cd > 0:
		weapon_cd -= 1
	if _finale_done():
		if end_tick < 0:
			end_tick = ticks
			end_result = room.stage if room.stage != &"over" else room.result
		return
	if room.stage == &"fall":
		finale_y_max = maxf(finale_y_max, hero.global_position.y)
	if not _latch_wired:
		_latch_wired = true
		Events.hero_hazard.connect(func(_p: Vector2, _dmg: int) -> void:
			pits += 1
			pit_log.append([ticks, int(_p.x), String(hero.state), String(d.state), String(d.attack_id)]))
		hero.grapple.latched.connect(func(_at: Vector2, kind: StringName) -> void:
			if room.stage == &"fall":
				if hero.grapple.anchor_node == d.chest_ring:
					on_her_hooks += 1
				elif kind == &"ring" or kind == &"platform" or kind == &"tile":
					grapple_hits += 1)
	match room.stage:
		&"chamber":
			_finale_chamber(d)
		&"walk":
			_walk(1)
		&"ledge", &"offer":
			_finale_ledge(d)
		&"fall":
			_finale_fall(d)
		&"choose":
			_press(&"attack_a" if finale_choice == &"kill" else &"grapple")


## Run 15 A: three ways to play the Chamber (DESIRE_FIGHT.md section 10). "parry" (the default; "hug" from fight_run reads as it): parries every
## gold blow, then punishes up close. "mobile": never parries her palms (only the Last Gift, which must be); jumps or dashes out of them and
## hits her in the recovery. "ranged": switches to the second weapon and keeps 170-260 px away, shooting; parries what reaches him.
func _finale_style() -> StringName:
	return style if style in [&"mobile", &"ranged"] else &"parry"


func _finale_chamber(d: DesireFinale) -> void:
	var st: StringName = _finale_style()
	if d.state == &"open" and st != &"ranged":  # Run 15 A: a parry opened her (hits always land; the old "shield up, nothing to hit" rule is gone): punish
		var nob0: Array[Vector3] = []
		_melee(d, true, nob0)
		return
	if st == &"mobile" and d.state == &"idle" and not d.last_gift_on:  # the mobile player presses her between attacks (hits always land)
		var nob2: Array[Vector3] = []
		_melee(d, true, nob2)
		return
	var palm: bool = d.state == &"attack" and d.attack_id in [&"reach", &"gift1", &"gift2", &"gift3", &"last_gift"]
	if palm and st == &"mobile" and d.attack_id == &"reach":  # the Three Gifts and the Last Gift are the phase's set-pieces: parried by every style
		var sf0: int = d.runner.data.startup_f
		var f0: int = d.runner.frame
		if f0 >= sf0 + d.runner.data.active_f:  # her recovery is the mobile player's punish window
			var nob1: Array[Vector3] = []
			_melee(d, true, nob1)
			return
		var away: int = -1 if d.global_position.x >= hero.global_position.x else 1
		if f0 >= sf0 - 12 + _jitter_f(2) and f0 <= sf0 - 2:
			_walk(away)
			if _dash_cd <= 0 and _rng.randf() > MISS_CHANCE:
				_tap(&"dash", 2)
				_dash_cd = 40
				dashes += 1
			elif _grounded():
				_tap(&"jump", 6)
		return
	if st == &"ranged" and not palm and not d.last_gift_on:
		if not _ranged_set:
			_ranged_set = true
			_tap(&"weapon_2", 2)
		var dx: float = d.global_position.x - hero.global_position.x
		var side: int = 1 if dx >= 0.0 else -1
		_aim_at(d.global_position + Vector2(0.0, -44.0))
		if d.state == &"open" or d.state == &"exposed":
			_desire_brain()  # she is open: walk in and hit her with whatever is in hand
			return
		# her feathers, pillars, sigils and the blink: the same reads as every style (parry the feathers, leave the marked floor)
		var busy: bool = d.time_is_stopped or d.state == &"stop_in" or (d.state == &"attack" and d.attack_id in [&"fan", &"pillars", &"tele"])
		if not busy:
			for n: Node in get_tree().get_nodes_in_group(DesireHazards.GROUP):
				if n is DesireHazards.Feather or n is DesireHazards.Pillar or n is DesireHazards.Sigil:
					busy = true
					break
		if busy:
			_desire_brain()
			return
		var nob: Array[Vector3] = []
		if absf(dx) < 170.0 and not _blocked(-side, nob):
			_walk(-side)
		elif absf(dx) > 260.0:
			_walk(side)
		_tap(&"attack_a", 2)
		attack_ticks += 1
		return
	if palm:  # Run 15 A: the Palm Reach is parried the same way as the Gifts
		var sf: int = d.runner.data.startup_f
		var f: int = d.runner.frame
		_aim_at(d.global_position + Vector2(0.0, -44.0))
		if f >= sf - 14:
			_hold_off = ticks + 4
		if _parry_cd <= 0 and f >= sf - 4 + _jitter_f(1) and f <= sf - 2:
			_parry_cd = 16
			if d.attack_id == &"last_gift" or _rng.randf() > MISS_CHANCE:
				_tap(&"parry", 2)
				parries_tried += 1
			else:
				missed += 1
		return
	if d.last_gift_on:
		return
	_desire_brain()


## The red things only the finale has, as danger bands on the floor.
func _finale_bands(bands: Array[Vector3]) -> void:
	for n: Node in get_tree().get_nodes_in_group(DesireHazards.GROUP):
		var l: DesireFinaleHazards.TellLine = n as DesireFinaleHazards.TellLine
		if l != null and l.to.x == 0:
			bands.append(Vector3(l.global_position.x, 56.0, float(l.life - l.age)))
		var fm: DesireFinaleHazards.FloorMark = n as DesireFinaleHazards.FloorMark
		if fm != null:  # Run 15 A: the dive's tell is a mark on the floor now
			bands.append(Vector3(fm.global_position.x, 56.0, float(fm.life - fm.age)))


func _finale_ledge(d: DesireFinale) -> void:
	if stand:
		return
	var hx: float = hero.global_position.x
	var grounded: bool = _grounded()
	if room.stage == &"offer":
		if hero.state == &"grapple" and hero.grapple.anchor_node != d.chest_ring and _jump_cd <= 0:
			_tap(&"jump", 3)  # off whatever he hangs on: she is at the cliff
			_jump_cd = 20
			return
		if not d.chest_ring.visible:
			_ledge_step(1 if d.global_position.x > hx else -1, grounded)
			return
		var ring: Vector2 = d.chest_ring.global_position
		_aim_at(ring)
		var to: Vector2 = ring - (hero.global_position + Vector2(0.0, -28.0))
		if to.length() < 260.0 and hook_cd <= 0:
			hero.grapple.aim_point = ring
			_tap(&"grapple", 3)
			hook_cd = 40
			hooks += 1
		elif to.length() >= 260.0:
			_ledge_step(1 if to.x > 0.0 else -1, grounded)
		return
	# a section about to go: get off it
	for s: LedgeSection in room.sections:
		if s.tell_left > 0 and hx >= s.global_position.x and hx <= s.global_position.x + float(s.size.x):
			var goal: float = room.nearest_floor_x(hx + (260.0 if s.global_position.x < d.cliff_x - 500.0 else -260.0))
			_ledge_step(1 if goal > hx else -1, grounded)
			return
	# a band at his height: jump out of it
	for n: Node in get_tree().get_nodes_in_group(DesireHazards.GROUP):
		var b: DesireFinaleHazards.Band = n as DesireFinaleHazards.Band
		if b != null and b.age < b.tell_f and grounded and _jump_cd <= 0 and b.age >= b.tell_f - 16:
			_tap(&"jump", 16)
			_jump_cd = 30
			jumps += 1
		elif b != null and b.age >= b.tell_f - 16 and b.age < b.tell_f + b.active_f and not grounded and absf(hero.global_position.y - 23.0 - b.global_position.y) < float(b.h) * 0.5 + 24.0:
			if hero.state == &"grapple" and _jump_cd <= 0:
				_tap(&"jump", 10)  # off the rope and up, over the band
				_jump_cd = 20
			elif hero.air_jumps_left > 0 and _dj_cd <= 0 and hero.velocity.y > -60.0:
				_tap(&"jump", 10)
				_dj_cd = 20
				double_jumps += 1
	_desire_brain()
	_ledge_guard(grounded)


## Walks `dir`, jumping a gap in the floor rather than walking off it.
func _ledge_step(dir: int, grounded: bool) -> void:
	_walk(dir)
	_ledge_guard(grounded, true)


## Never walks off the floor by accident: at a gap it stops, unless `cross` (then it jumps it, double-jumps, dashes).
func _ledge_guard(grounded: bool, cross: bool = false) -> void:
	var dir: int = 1 if bool(_want.get(&"move_right", false)) else (-1 if bool(_want.get(&"move_left", false)) else 0)
	if dir == 0:
		return
	var ahead: float = hero.global_position.x + float(dir) * 44.0
	var floor_ok: bool = false
	for s: LedgeSection in room.sections:
		if s.solid() and ahead >= s.global_position.x and ahead <= s.global_position.x + float(s.size.x):
			floor_ok = true
	if ahead < float(FinaleRoom.LEDGE_X0):
		floor_ok = false
	if grounded and not floor_ok and not cross:
		_want.erase(&"move_left")
		_want.erase(&"move_right")
		return
	if grounded and not floor_ok:
		if _jump_cd <= 0:
			_tap(&"jump", 22)
			_jump_cd = 26
			jumps += 1
	elif not grounded and hero.velocity.y > 20.0 and not floor_ok and hero.air_jumps_left > 0 and _dj_cd <= 0:
		_tap(&"jump", 12)
		_dj_cd = 24
		double_jumps += 1
	elif not grounded and not floor_ok and hero.air_jumps_left <= 0 and hero.air_dashes_left > 0 and _dash_cd <= 0 and hero.velocity.y > 40.0:
		_tap(&"dash", 2)
		_dash_cd = 40
		dashes += 1


func _finale_fall(d: DesireFinale) -> void:
	var chest: Vector2 = d.global_position + Vector2(0.0, -40.0)
	var me: Vector2 = hero.global_position + Vector2(0.0, -28.0)
	var to: Vector2 = chest - me
	var dist: float = to.length()
	_aim_at(chest)
	if d.state == &"spent":
		_walk(1 if to.x > 0.0 else -1)
		if to.y > 0.0:
			_press(&"move_down")
		return
	var ff: FallFrame = room.frame
	# gold: parry shards and the grab
	var waiting: bool = false
	for n: Node in get_tree().get_nodes_in_group(DesireHazards.GROUP):
		var s: DesireFinaleHazards.Shard = n as DesireFinaleHazards.Shard
		if s != null and s.active and not s.orbiting and not s.reflected and _parry_cd <= 0:
			var hr: Rect2 = hero.combat.hurtbox.global_rect().grow(8.0)
			if parry_shards and s.global_position.distance_to(me) < 170.0 and s.vel.dot(me - s.global_position) > 0.0:
				waiting = true  # let it come: a parry sends it back at her
			for t: int in range(0, 40):
				if Rect2(s.global_position + s.vel * float(t) - s.half, s.half * 2.0).intersects(hr):
					_hold_off = ticks + 6  # no swing or cast in progress when it arrives: a shot in the hand cannot be turned into a parry
					if t <= 4:
						_parry_cd = 12
						if _rng.randf() > MISS_CHANCE:
							_tap(&"parry", 2)
							parries_tried += 1
							shard_parries += 1
						else:
							missed += 1
					break
	if d.state == &"attack" and d.attack_id == &"grab":
		var sf: int = d.runner.data.startup_f
		var f: int = d.runner.frame
		if f >= sf - 14:
			_hold_off = ticks + 4
		if _parry_cd <= 0 and f >= sf - 4 + _jitter_f(1) and f <= sf - 2:
			_parry_cd = 30
			_tap(&"parry", 2)
			parries_tried += 1
		return
	# red: a thrown slab (her arm winding up, its line when F2 shows one, then the slab itself): step off its path, up or down if it comes
	# flat, sideways if it comes steep. Run 15 A: the line is off by default, so the bot reads her BODY: in the throw's last 30 wind-up ticks
	# the slab will leave her hand toward where he is now.
	var paths: Array[Node] = []
	paths.append(null)
	paths.append_array(get_tree().get_nodes_in_group(DesireHazards.GROUP))
	for n: Node in paths:
		var tl: DesireFinaleHazards.TellLine = n as DesireFinaleHazards.TellLine
		var th: DesireFinaleHazards.Thrown = n as DesireFinaleHazards.Thrown
		var path_dir: Vector2 = Vector2.ZERO
		var path_from: Vector2 = Vector2.ZERO
		var body_key: int = 0
		if n == null:
			if d.state == &"attack" and d.attack_id == &"debris_throw" and d.runner.running and d.runner.frame >= d.runner.data.startup_f - 30 and d.runner.frame < d.runner.data.startup_f:
				path_from = d.global_position + Vector2(float(d.facing) * 30.0, -60.0)
				path_dir = (me - path_from).normalized()
				body_key = 1000000 + int(d.attacks_started.get(&"debris_throw", 0))
		elif tl != null and tl.to.x != 0:
			path_dir = Vector2(tl.to).normalized()
			path_from = tl.global_position
		elif th != null and is_instance_valid(th.piece) and th.piece.thrown_f > 0:
			path_dir = Vector2(th.piece.thrown_v).normalized()
			path_from = th.piece.global_position + Vector2(th.piece.size) * 0.5
		if path_dir == Vector2.ZERO:
			continue
		var rel: Vector2 = me - path_from
		var off: float = absf(rel.cross(path_dir))
		if off < 62.0 and rel.dot(path_dir) > -20.0:  # the slab is 72 px wide: half of it plus his half plus a margin
			var key: int = body_key if n == null else (tl.get_instance_id() if tl != null else th.piece.get_instance_id())
			var flat: bool = absf(path_dir.y) < 0.6
			if not _band_way.has(key):  # one decision per slab: which way off its path
				if flat:
					_band_way[key] = -1 if hero.global_position.y > ff.box.end.y - 120.0 else 1
				else:
					_band_way[key] = 1 if rel.cross(path_dir) < 0.0 else -1
			var way: int = int(_band_way[key])
			var close: bool = th != null and rel.dot(path_dir) < 130.0
			if flat:
				if way > 0:
					_press(&"move_down")
				elif ff.flares_left > 0 and _jump_cd <= 0 and hero.velocity.y >= 0.0:
					_tap(&"jump", 3)
					_jump_cd = 30
					jumps += 1
			else:
				_walk(way)
			if close and hero.air_dashes_left > 0 and _dash_cd <= 0 and hero.combat.mana > 20.0:
				if flat:
					_press(&"move_down" if way > 0 else &"move_up")
				_tap(&"dash", 2)  # the dash's i-frames and its distance, the same way
				_dash_cd = 40
				dashes += 1
			return
	# red: leave a band by height, a lance sideways
	var band_live: bool = false
	for n: Node in get_tree().get_nodes_in_group(DesireHazards.GROUP):
		var b: DesireFinaleHazards.Band = n as DesireFinaleHazards.Band
		if b != null and b.age < b.tell_f + b.active_f:
			band_live = true
		if b != null and b.age < b.tell_f + b.active_f and absf(hero.global_position.y - 23.0 - b.global_position.y) < float(b.h) * 0.5 + 26.0:
			var key: int = b.get_instance_id()
			if not _band_way.has(key):  # one decision per band: under it, or over it when too low to dive (never both)
				_band_way[key] = -1 if hero.global_position.y > ff.box.end.y - 120.0 else 1
			var way: int = int(_band_way[key])
			if way > 0:
				_press(&"move_down")  # dive under it
			elif ff.flares_left > 0 and _jump_cd <= 0 and hero.velocity.y >= 0.0:
				_tap(&"jump", 3)  # rise over it
				_jump_cd = 30
				jumps += 1
			if b.age >= b.tell_f - 18 and hero.air_dashes_left > 0 and _dash_cd <= 0 and hero.combat.mana > 20.0:
				_press(&"move_down" if way > 0 else &"move_up")  # and an 8-way dash the same way
				_tap(&"dash", 2)
				_dash_cd = 40
				dashes += 1
			return
		var la: DesireFinaleHazards.Lance = n as DesireFinaleHazards.Lance
		if la != null and la.age < la.tell_f + la.active_f and absf(hero.global_position.x - la.global_position.x) < float(la.half) + 16.0:
			var side: int = 1 if hero.global_position.x < ff.box.get_center().x else -1
			_walk(side)
			if la.age >= la.tell_f - 16 and hero.air_dashes_left > 0 and _dash_cd <= 0:
				_tap(&"dash", 2)
				_dash_cd = 40
				dashes += 1
			return
	if band_live:  # out of the band's height: stay out of it until it has cut (no flare or dive back into it), shoot from here
		_aim_at(chest)
		_attack(_fall_weapon == 1 and d.hurtbox.enabled)
		return
	if waiting:  # (after the red dodges: a shard to parry never keeps him in the path of a slab or a band)
		_aim_at(chest)
		_attack(false)
		return
	# swap weapons now and then, so the sword and the bolt both get used
	if weapon_cd <= 0:
		weapon_cd = 480
		_fall_weapon = 1 - _fall_weapon
		_tap(&"weapon_2" if _fall_weapon == 1 else &"weapon_1", 2)
	var ranged: bool = _fall_weapon == 1
	if dist <= REACH_PX + 6.0 or (ranged and dist < 300.0):
		_attack(d.hurtbox.enabled and not d.shield_up)
		if dist <= REACH_PX + 6.0:
			return
	if absf(to.x) > (160.0 if ranged else 34.0):
		_walk(1 if to.x > 0.0 else -1)
	if hook_cd <= 0 and dist > 150.0 and dist < 280.0 and d.chest_ring.visible and hero.state != &"grapple" and not ranged:
		hero.grapple.aim_point = d.chest_ring.global_position
		_aim_at(d.chest_ring.global_position)
		_tap(&"grapple", 3)
		hook_cd = 60
		hooks += 1
		return
	if hero.state == &"grapple":
		return
	if hook_cd <= 0 and to.y < -40.0 and ff.flares_left <= 1:
		for n: Node in get_tree().get_nodes_in_group(&"fall_debris"):
			var p: FallDebris = n as FallDebris
			if p != null and p.ring != null and not p.gone and p.ring.global_position.distance_to(me) < 240.0 and p.ring.global_position.y < me.y - 30.0:
				hero.grapple.aim_point = p.ring.global_position
				_aim_at(p.ring.global_position)
				_tap(&"grapple", 3)
				hook_cd = 60
				hooks += 1
				return
	if not ranged and dist > 100.0 and dist < 220.0 and hero.air_dashes_left > 0 and _dash_cd <= 0 and hero.combat.mana > 30.0:
		_walk(1 if to.x > 0.0 else -1)
		_tap(&"dash", 2)
		_dash_cd = 70
		dashes += 1
		return
	if to.y < -30.0 and _jump_cd <= 0 and (ff.flares_left > 0 or _grounded()):
		_tap(&"jump", 3)
		_jump_cd = 34
		jumps += 1
	elif to.y > 60.0:
		_press(&"move_down")


## A dash on the ledge never goes off the floor into a gap (the bands would happily send him there).
func _ledge_dash_guard() -> void:
	var dir: int = 1 if bool(_want.get(&"move_right", false)) else (-1 if bool(_want.get(&"move_left", false)) else hero.facing)
	var ahead: float = hero.global_position.x + float(dir) * 150.0
	for s: LedgeSection in room.sections:
		if s.solid() and ahead >= s.global_position.x and ahead <= s.global_position.x + float(s.size.x):
			return
	_want.erase(&"dash")
	_hold.erase(&"dash")

