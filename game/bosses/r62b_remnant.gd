class_name R62BRemnant
extends RefCounted
## Run 62 B + D (D8, NEXT 5: "something left where each boss died"; BOSSES > R62 BOSS ENDS, R62Scope.boss_ends()): when a route boss's death
## ends (BossDeath "gone"), one drawn remnant is left where its body was: Rimefang's broken ice horn on a scrap of rune fur, the Iron Procession's
## toppled hatch plate (CUT, see below), the Headmaster's crook planted in the cracked floor (D drew them in context: art/bosses/r62/remnant_<kind>.png, bottom
## centre = the floor line, alpha 0 / 255, no gold, no glow). The Rot Serpent leaves its husk (R58 BOSS STANDARD) and the Iron Procession its
## whole hull (filmed 19:24: D's plate lay hidden behind it): none for them (CUT; the plate's file stays in art/ for a later use).
## Placement: x = the body's x at the end of its death, the bottom centre on the FIRST floor straight below it (a world tile or a one-way plank:
## Rimefang can die above the den's slab), sunk SINK_PX so no seam shows, flipped with the boss's facing, behind the hero (z -1: a prop), no
## collision, nothing in the walk line. OFF: nothing (Run 61).

const ART: Dictionary = {
	&"rimefang": "res://art/bosses/r62/remnant_rimefang.png",
	&"r59_boss": "res://art/bosses/r62/remnant_headmaster.png",
}
const NODE_NAME: String = "R62Remnant"
const SINK_PX: float = 2.0  ## D: each drawing carries 1-2 px of its own ground under the object
const FLOOR_RAY_PX: float = 2400.0
const WALL_PAD_PX: float = 8.0  ## clear space kept between the drawing and a wall beside it
static var placed: Array[Dictionary] = []  ## tests / walks: {boss, x, y} per remnant left


## Leaves the remnant of `boss_id` under `boss` (call it once, when the death ends). Returns the sprite, or null (row OFF, a boss with no
## remnant, no art, no floor below).
static func place(boss: Node2D, boss_id: StringName) -> Sprite2D:
	if not R62Scope.boss_ends() or boss == null or not is_instance_valid(boss) or not boss.is_inside_tree() or not ART.has(boss_id):
		return null
	var path: String = String(ART[boss_id])
	if not ResourceLoader.exists(path):
		return null
	var parent: Node2D = boss.get_parent() as Node2D
	if parent == null:
		return null
	var tex: Texture2D = load(path) as Texture2D
	var at: Vector2 = boss.global_position
	var floor_y: float = floor_below(boss, at)
	if floor_y == INF:
		return null
	var nx: float = clear_of_walls(boss, Vector2(roundf(at.x), floor_y), floorf(float(tex.get_width()) * 0.5) + WALL_PAD_PX)
	if nx != roundf(at.x):  # off a wall (Rimefang died against the den's west wall at x 32, 19:38): the floor again where it now lies
		var fy: float = floor_below(boss, Vector2(nx, at.y))
		if fy != INF:
			at.x = nx
			floor_y = fy
	var s: Sprite2D = Sprite2D.new()
	s.name = NODE_NAME
	s.texture = tex
	s.centered = false
	s.offset = Vector2(-floorf(float(tex.get_width()) * 0.5), -float(tex.get_height()))
	s.z_index = -1
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	parent.add_child(s)
	s.global_position = Vector2(roundf(at.x), roundf(floor_y + SINK_PX))
	s.flip_h = _facing(boss) < 0
	placed.append({"boss": String(boss_id), "x": s.global_position.x, "y": s.global_position.y})
	return s


## x moved so a drawing `half` px wide each way stands clear of a wall on either side (a wall it starts inside counts: hit_from_inside).
static func clear_of_walls(n: Node2D, foot: Vector2, half: float) -> float:
	var x: float = foot.x
	var space: PhysicsDirectSpaceState2D = n.get_world_2d().direct_space_state
	for side: int in [-1, 1]:
		var from: Vector2 = Vector2(x, foot.y - 12.0)
		var q: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(from, from + Vector2(float(side) * half, 0.0), Actor.L_WORLD)
		q.hit_from_inside = true
		var hit: Dictionary = space.intersect_ray(q)
		if not hit.is_empty():
			x -= float(side) * (half - absf(float((hit["position"] as Vector2).x) - x))
	return roundf(x)


## The y of the first floor (a world tile or a one-way plank) at or below `at` (INF when none within FLOOR_RAY_PX).
static func floor_below(n: Node2D, at: Vector2) -> float:
	var q: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(at + Vector2(0.0, -8.0), at + Vector2(0.0, FLOOR_RAY_PX), Actor.L_WORLD | Actor.L_ONEWAY)
	var hit: Dictionary = n.get_world_2d().direct_space_state.intersect_ray(q)
	return float((hit["position"] as Vector2).y) if not hit.is_empty() else INF


static func _facing(boss: Node) -> int:
	for key: StringName in [&"facing_f", &"facing"]:
		var v: Variant = boss.get(key)
		if v is int:
			return int(v)
	return 1
