class_name R61BFeel
extends RefCounted
## Run 61 lane B (FEEL > R61 FEEL): the hero numbers GG's notes of 1 Dec lift, ONE each; every other hero number stays frozen.
## N24 ("slow down charaters air acceleration just a bit so its easier to do small platforming jumps"): the air acceleration (the preset's
## air_accel: Crisp 3600 px/s2 from frames_to_full_drift 4, an int that cannot hold -15 %) is multiplied by AIR ACCEL (X), 0.85 by default, in
## EVERY preset (Crisp, Classic, Momentum, D2 Port: GG's saved cheats file names Momentum). Air friction (letting go) and the brake ratio keep
## their values; the ground is untouched. An F1 slider (MANA MOMENTUM list, 0.70-1.00) and an F2 FEEL number. OFF: x1.0 (Run 60).

const AIR_ROW: StringName = &"r61b_air_accel_mult"


static func register_f2() -> void:
	if not F2Tunables.has(SNAP_PX_ROW):
		F2Tunables.add_number("FEEL", SNAP_PX_ROW, "R61 RING SNAP (PX)", "R61 FEEL (GG 13:36): E takes a hook ring this close to where he points (the cursor), nearest first", 0.0, 120.0, 4.0, 56.0)
		F2Tunables.add_number("FEEL", SNAP_DEG_ROW, "R61 RING SNAP (DEG)", "R61 FEEL: ... or this far off the aim line (keys, a stick), whichever is kinder", 0.0, 45.0, 1.0, 18.0)
	if F2Tunables.has(AIR_ROW):
		return
	F2Tunables.add_number("FEEL", AIR_ROW, "R61 AIR ACCEL (X)", "R61 FEEL (N24): the air acceleration as a multiple of the preset's (0.85 = -15 %); air friction and the ground unchanged", 0.7, 1.0, 0.01, 0.85)


# ------------------------------------------------------------------ the ring snap (GG live 13:36)
## "for areas that have a grapple ring the ring should be bigger where even if your a little off it might snap to that area instead": with R61 FEEL
## ON a throw that points near a hook ring in reach goes to that ring: the ring within SNAP_PX of the cursor (mouse aim) or within SNAP_DEG of the aim
## line (any aim), nearest to the cursor first (else the smallest angle). No ring near: today's free Terraria-style hook, unchanged. OFF: the aim as is.
const SNAP_PX_ROW: StringName = &"r61b_ring_snap_px"
const SNAP_DEG_ROW: StringName = &"r61b_ring_snap_deg"
static var snaps: int = 0  ## tests: throws the snap turned onto a ring


## The throw's direction after the snap. `origin` = where the hook leaves (Grapple.pull_point), `d` = the aim, `cursor` = the world point he points
## at (INF = no point: keys or a stick), `reach` = the hook's range, `skip` = a ring the hook must not take again (it hangs from it).
static func ring_snap(tree: SceneTree, origin: Vector2, d: Vector2, cursor: Vector2, reach: float, skip: Node) -> Vector2:
	if not R61Scope.feel() or tree == null or d.length_squared() < 0.0001:
		return d
	var px: float = F2Tunables.get_f(SNAP_PX_ROW, 56.0)
	var cos_max: float = cos(deg_to_rad(F2Tunables.get_f(SNAP_DEG_ROW, 18.0)))
	var best: Node2D = null
	var best_score: float = INF
	for n: Node in tree.get_nodes_in_group(Grapple.RING_GROUP):
		var r: Node2D = n as Node2D
		if r == null or r == skip or not r.is_inside_tree() or not r.is_visible_in_tree():
			continue
		var to: Vector2 = r.global_position - origin
		var dist: float = to.length()
		if dist < 2.0 or dist > reach:
			continue
		var near_cursor: bool = cursor.is_finite() and cursor.distance_to(r.global_position) <= px
		var on_line: bool = to.normalized().dot(d.normalized()) >= cos_max
		if not (near_cursor or on_line):
			continue
		var score: float = cursor.distance_to(r.global_position) if cursor.is_finite() else (1.0 - to.normalized().dot(d.normalized())) * 1000.0
		if score < best_score:
			best_score = score
			best = r
	if best == null:
		return d
	snaps += 1
	return (best.global_position - origin).normalized()


## The multiplier on the preset's air acceleration this tick: AIR ACCEL (X) with R61 FEEL ON, else 1.0.
static func air_accel_mult() -> float:
	if not R61Scope.feel():
		return 1.0
	return clampf(F2Tunables.get_f(AIR_ROW, 0.85), 0.5, 1.0)


## The same for one tick of the air move: the tick a direction starts (he stood still in x, or the press turns him) keeps the preset's full step,
## so a press always moves him on its own tick (Run 12's rule: every press acts on its press tick; Crisp's step is exactly 1 px and x0.85 left the
## whole-pixel x where it was: r12_a_chain_test's "1 dead tick"); from the next tick on the step is x0.85.
static func air_step_mult(vx: float, dir: int) -> float:
	if absf(vx) < 1.0 or signf(vx) != float(dir):
		return 1.0
	return air_accel_mult()
