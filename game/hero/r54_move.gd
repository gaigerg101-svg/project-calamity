class_name R54Move
extends RefCounted
## Run 54 lane M (docs/goal54/MOVE_AUDIT.md, BUGS.md M rows): the hero's movement BUG fixes found by the deterministic probe
## (tools/r54m/move_probe.tscn). hero.gd keeps one-line calls into this file inside `# R54` hunks; every function asks its R54Scope row, so the
## row OFF is Run 53 exactly. No feel number changes here: a fix restores what the code already meant (the buffer, the corner numbers).
##   M1 (r54_move_fixes): an E (grapple) press made while he cannot throw (the dash, the climb, a stagger) was dropped once the 6-tick buffer ran
##      out inside that state (2 of 9 dash ticks, every climb, every stagger). Now such a press is kept and counts on the first tick he can throw
##      (InputSampler.restamp: the same rule R20 HURT CONTROL gives jump / dash / attack).
##   M2 (r54_move_fixes): an AIR dash into a lip or a ledge's underside clipped by 1-3 px died at the face (the ground dash already lifts over a
##      corner_lip_px lip: _lip_correct runs only on the floor). Now the air dash nudges up (feet over a lip) or down (head under a ledge) by up to
##      the same corner_lip_px (3) and carries on.
##   M3 (r54_move_fixes): the head bump nudge (corner_head_px = 4, "up to 4 px") gave 3: the 4th px left him touching the corner inside the physics
##      safe margin. The nudge now clears the margin (+0.25 px, as _lip_correct already does), so the number is what it says.
##   M5 (BUGS S2, r54_move_fixes): an enemy body that lands on him (a cub falling into a pit after him) made move_and_slide's recovery push HIM
##      out of it (his mask has L_ENEMY; enemies never collide with him), 3-5 px a tick into a static face: HERO IN SOLID. Now a move that starts
##      with an enemy body already overlapping him ignores enemy bodies (his mask drops L_ENEMY for that one move, as a dash does).
##   M6 (lane B's find; the lead's ruling 17:53: WORLD > R54 GAMEPLAY outside the finale, SNOW BOSS > R54 BOSS FIXES in the Hall / Cloister / Fall): after a PERFECT parry the catch (7-tick freeze + 20 frames) replaced the guard, and F was the one input that
##      could not end its riposte-ready hold (move, jump, attack, special and dash do: HeroCombat._catch_input_cancels), so for ~27 ticks every gold
##      blow landed even with F pressed again: a perfect parry left him more open than no parry. Now F ends the hold too (from catch frame 2, as
##      the others) and the new guard takes the next blow. One press still guards one blow (a late block ends its guard the same way).

const SAFE_PX: float = 0.25  ## clears the physics safe margin (0.08), as Hero._lip_correct does

var _e_blocked_since: int = -1  ## M1: the tick he last became unable to throw (-1 = he can throw)
var e_kept: int = 0  ## tests / the probe: E presses kept across a blocked state
var dash_nudges: int = 0  ## tests / the probe: air-dash corner nudges (M2)
var head_nudges: int = 0  ## tests / the probe: head bumps cleared with the margin (M3)
var world_guards: int = 0  ## tests / the probe: moves made with an enemy body already on him (M5)


## M1, called every hero tick right before grapple.tick().
func keep_grapple_press(h: Hero) -> void:
	if not R54Scope.move_fixes():
		_e_blocked_since = -1
		return
	var states: Array[StringName] = Grapple.THROW_STATES_V2 if Grapple.hooked_attacks() else Grapple.THROW_STATES
	if not (h.state in states):
		if _e_blocked_since < 0:
			_e_blocked_since = h.tick
		return
	if _e_blocked_since >= 0:
		if h.input.restamp(&"grapple", _e_blocked_since):
			e_kept += 1
		_e_blocked_since = -1


## M2, called from Hero._move() before move_and_slide(): an air dash about to hit a face it overlaps by <= corner_lip_px at the feet or the head.
func air_dash_corner(h: Hero) -> void:
	if not (R54Scope.move_fixes() or R54Scope.move_assists()) or h.state != &"dash" or h.is_on_floor() or h.velocity.x == 0.0:
		return
	var motion: Vector2 = Vector2(h.velocity.x * Actor.DT, 0.0)
	var col: KinematicCollision2D = KinematicCollision2D.new()
	if not h.test_move(h.global_transform, motion, col) or absf(col.get_normal().x) < 0.7:
		return
	for d: int in range(1, lip_px(h) + 1):
		for s: float in [-1.0, 1.0]:  # up first (his feet over a lip), then down (his head under a ledge)
			var nudge: Vector2 = Vector2(0.0, s * (float(d) + SAFE_PX))
			if h.test_move(h.global_transform, nudge):
				continue
			if not h.test_move(h.global_transform.translated(nudge), motion):
				h.global_position += nudge
				dash_nudges += 1
				return


## M3: the sideways step of the head bump, d px: with the row ON it clears the safe margin so the corner_head_px-th pixel works.
func head_shift(d: int) -> float:
	if R54Scope.move_fixes() or R54Scope.move_assists():
		return float(d) + SAFE_PX
	return float(d)



## M5: called right before move_and_slide. An enemy body that already overlaps his body this tick is left out of this one move (his mask drops
## L_ENEMY, as a dash does), so the physics' recovery never pushes him out of it into a wall; he walks out of it on his own. Returns the mask to
## put back after the move (-1 = nothing changed).
func enemy_free_move(h: Hero) -> int:
	if not R54Scope.move_fixes() or (h.collision_mask & Actor.L_ENEMY) == 0 or h._fits(h.global_position, Actor.L_ENEMY):
		return -1
	# Run 54 lead (the full gate, r24_a_body_push_test "still inside the enemy's body"): only when he has NO ROOM to be pushed out. In the open the
	# physics' push, eased by Hero._ease_body_push (Run 24: at most 3 px a tick), still separates them, so he never stands inside an enemy or walks
	# through one; squeezed against the world (S2: the cub in the pit, the pillar's leaning face) this move ignores enemy bodies instead.
	if _room_to_leave(h):
		return -1
	var m: int = h.collision_mask
	h.collision_mask = m & ~Actor.L_ENEMY
	world_guards += 1
	return m


## True when the side the overlapping enemy body would push him to is free of the world for his whole way out (his body fits 4, 8, 12 and 16 px
## along it, at his own height). The side is away from the nearest overlapping enemy body (x); no overlap found = room.
const ROOM_STEPS: Array[float] = [4.0, 8.0, 12.0, 16.0]


func _room_to_leave(h: Hero) -> bool:
	var q: PhysicsShapeQueryParameters2D = PhysicsShapeQueryParameters2D.new()
	q.shape = h._query_shape
	q.transform = Transform2D(0.0, h.global_position + Vector2(0.0, -Hero.BODY_H * 0.5 - 0.5))
	q.collision_mask = Actor.L_ENEMY
	q.exclude = [h.get_rid()]
	var hits: Array[Dictionary] = h.get_world_2d().direct_space_state.intersect_shape(q, 4)
	var side: float = 0.0
	var best: float = INF
	for hit: Dictionary in hits:
		var c: Node2D = hit.get("collider") as Node2D
		if c == null:
			continue
		var dx: float = h.global_position.x - c.global_position.x
		if absf(dx) < best:
			best = absf(dx)
			side = 1.0 if dx >= 0.0 else -1.0
	if side == 0.0:
		return true
	for d: float in ROOM_STEPS:
		if not h._fits(h.global_position + Vector2(side * d, 0.0)):
			return false
	return true


func restore_mask(h: Hero, m: int) -> void:
	if m >= 0:
		h.collision_mask = m


## M6: the catch's riposte-ready hold ends on a parry press too (HeroCombat._catch_input_cancels asks this first). Outside the finale it asks
## R54Scope.gameplay(); in the finale only R54Scope.hall() and R54Scope.boss_fixes() (listed in tests/r54_off_test.gd HALL_BOSS_FIX_HUNKS).
static func parry_ends_catch(inp: InputSampler, window: int) -> bool:
	if not (R54Scope.gameplay() or (R54Scope.hall() and R54Scope.boss_fixes())):
		return false
	return inp.buffered(&"parry", window)



# ------------------------------------------------------------------ R54 MOVE ASSISTS (OFF: GG's feel; each a PLAY line in MOVE_AUDIT.md)
const ASSIST_HEAD_PX: int = 6  ## the research's 4 px head bump at Celeste's 8 px body, scaled to our 12 px (OFF: corner_head_px 4)
const ASSIST_LIP_PX: int = 4  ## the research's 4 px dash corner correction (OFF: corner_lip_px 3), ground run / dash and the air dash


## A1: Jump in the air with no direction held, a wall within 2 px (Hero._wall_at's strip) and no air jump to spend: the side to kick off (0 = none).
func neutral_wall_side(h: Hero) -> int:
	if not R54Scope.move_assists() or h.input.dir_x() != 0:
		return 0
	if h._wall_at(1):
		return 1
	if h._wall_at(-1):
		return -1
	return 0


## A2: the head bump's reach.
func head_px(h: Hero) -> int:
	return maxi(h.tuning.corner_head_px, ASSIST_HEAD_PX) if R54Scope.move_assists() else h.tuning.corner_head_px


## A2: the lip / dash corner reach.
func lip_px(h: Hero) -> int:
	return maxi(h.tuning.corner_lip_px, ASSIST_LIP_PX) if R54Scope.move_assists() else h.tuning.corner_lip_px
