class_name R63Grapple
extends RefCounted
## Run 63 lane K (GG 1 Dec: "other QOl and refind grappel controls or shift to dash"; the brief's reading 4, the default built), FEEL > R63 COMBAT:
##   target(g)    the ONE ring a press of E would take now (in reach, a free line from his chest, inside R61's snap: SNAP_PX of the cursor or SNAP_DEG of
##                the aim; nearest to the cursor first, else the smallest angle); null when the hook is sealed (R63Hex), not his, or held.
##   buffer(g, w) E is buffered 8 ticks: a press while no ring is in reach but one is COMING (in the snap cone, at most COMING_PX past the reach)
##                waits up to BUFFER_F ticks and throws the moment that ring is in reach (else it throws as before when the wait ends).
##   R63RingRim   the target's opal rim (the eye's cycle: silver-white, cyan, violet, rose; never gold) BEFORE the press.
##   the cancel   a jump that lets go mid-pull (not a slingshot: R62 HOOK SLING's grace and line untouched) gives him air control within 2 ticks
##                (Grapple's "keep" held his speed and took his control 20 ticks).
## OFF: nothing here acts (Grapple's own path exactly).

const BUFFER_F: int = 8
const COMING_PX: float = 96.0
const CANCEL_KEEP_F: int = 1  ## the release tick + 1: his x speed answers a direction 2 ticks after the jump press (probe: OFF 21)
const OPAL: Array[Color] = [Color("eef4ff"), Color("8fe8ff"), Color("b89cff"), Color("ffb3d6")]  ## R60Goal.OPAL: the eye's cycle

static var buffered_throws: int = 0  ## probes / tests: throws the buffer held and then made at a ring
static var cancels: int = 0  ## probes / tests: mid-pull jump cancels given control back early


static func on() -> bool:
	return R63Scope.combat()


## The ring E would take now (reach = the hook's range), or null.
static func target(g: Grapple, extra_px: float = 0.0) -> Node2D:
	if not on() or g == null or g.hero == null or not g.hero.is_inside_tree() or not g.enabled() or g.attached():
		return null
	var origin: Vector2 = g.pull_point()
	var d: Vector2 = g.aim_vector()
	var cursor: Vector2 = g._r61b_cursor()
	var reach: float = g.range_px() + extra_px
	var px: float = F2Tunables.get_f(R61BFeel.SNAP_PX_ROW, 56.0) if R61Scope.feel() else 0.0
	var cos_max: float = cos(deg_to_rad(F2Tunables.get_f(R61BFeel.SNAP_DEG_ROW, 18.0) if R61Scope.feel() else 4.0))
	var best: Node2D = null
	var best_score: float = INF
	var space: PhysicsDirectSpaceState2D = g.hero.get_world_2d().direct_space_state
	for n: Node in g.hero.get_tree().get_nodes_in_group(Grapple.RING_GROUP):
		var r: Node2D = n as Node2D
		if r == null or r == g._skip_ring or not r.is_inside_tree() or not r.is_visible_in_tree():
			continue
		var to: Vector2 = r.global_position - origin
		var dist: float = to.length()
		if dist < 2.0 or dist > reach:
			continue
		var near_cursor: bool = px > 0.0 and cursor.is_finite() and cursor.distance_to(r.global_position) <= px
		var on_line: bool = to.normalized().dot(d.normalized()) >= cos_max
		if not (near_cursor or on_line):
			continue
		var q: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(origin, r.global_position, Actor.L_WORLD)
		if not space.intersect_ray(q).is_empty():
			continue  # a wall between: the hook would stop on it
		var score: float = cursor.distance_to(r.global_position) if cursor.is_finite() else (1.0 - to.normalized().dot(d.normalized())) * 1000.0
		if score < best_score:
			best_score = score
			best = r
	return best


## Grapple.tick's want, ON: true = throw now. Holds a press for a ring that is coming into reach (BUFFER_F ticks at most).
static func buffer(g: Grapple, want: bool) -> bool:
	if g.r63k_pend > 0:
		g.r63k_pend -= 1
		if target(g) != null:
			g.r63k_pend = 0  # one throw per press (the hook in flight is not re-thrown)
			buffered_throws += 1
			return true
		return g.r63k_pend == 0  # the wait ran out: the throw he asked for, as before
	if not want or target(g) != null:
		return want
	if target(g, COMING_PX) == null:
		return want  # nothing coming: a free throw at once (a tile, a plank, the air)
	g.hero.input.consume(&"grapple")
	g.r63k_pend = BUFFER_F
	return false


## Grapple.release, ON: a jump that let go mid-pull (not a slingshot) gives the air back within CANCEL_KEEP_F ticks.
static func after_release(g: Grapple, how: StringName, from: StringName) -> void:
	if not on() or how != &"jump" or from != Grapple.PHASE_PULL:
		return
	if g.keep_until > g.hero.tick + CANCEL_KEEP_F:
		g.keep_until = g.hero.tick + CANCEL_KEEP_F
		cancels += 1


## The rim node under the hero (one, at setup; it draws nothing with the row OFF).
static func attach(h: Hero) -> void:
	if h == null or h.get_node_or_null(^"R63RingRim") != null:
		return
	var n: R63RingRim = R63RingRim.new()
	n.name = "R63RingRim"
	n.hero = h
	h.add_child(n)
