class_name WarpLook
extends RefCounted
## Run 10 lane B (B3, docs/design/FEEL_SPECS.md): the look of the warp (the dash with Veil of the Hollow, Loadout dash mode blink).
## GG, 9 Nov: "the little beam that pops up on both ends looks really poor". No beams, no columns, no ring: a clean vanish, a readable
## path, a clean reappear. He is unseen for the WARP_F travel ticks (DashModes moves him), then back, solid, at full run speed.
##   out   his silhouette in the Veil's dark violets, left where he was and eaten by ordered dither over OUT_LIFE_F ticks (a dissolve)
##   path  a dithered streak: 1 px lines from where he was to where he is, spread over his body height, thinning by dither, plus
##         the dash's speed lines at the arrival
##   in    nothing over him: he is simply back (the streak ends at his back)
## Three looks for the lead's pick (`-- --warp_look=a|b|c` for the captures; the default is the pick):
##   a  dissolve-out + streak + speed lines (no silhouettes)
##   b  one flat violet silhouette at the start (instead of the own-colour dissolve) + streak
##   c  a flat violet silhouette on each travel tick + streak (the "ghost" trail)
## F2 MOVE > WARP NEW (default ON). OFF: the Run 09 blink (blink-out / blink-in sheets, instant jump, 6-tick hold).
## Sounds: Events.warp_out(pos, dir) / Events.warp_in(pos) (lane D adds them).

const OUT_LIFE_F: int = 8
const STREAK_LIFE_F: int = 10
const GHOST_LIFE_F: int = 8
const VEIL: Array[Color] = [Color("d0c8ff"), Color("8f80f0"), Color("5b47c9"), Color("2e2273")]  ## pick 16's Veil ramp, light to dark
const DEFAULT_LOOK: StringName = &"a"

static var spawned: Dictionary[StringName, int] = {}  ## piece -> count (tests)
static var hidden_ticks: int = 0  ## ticks he was unseen in warps (tests)


static func register_f2() -> void:
	F2Tunables.add_toggle("MOVE", &"r10b_warp", "WARP NEW", "ON (Run 10): the Veil's warp: he dissolves, crosses 112 px unseen in 4 ticks leaving a thin dithered streak, and comes out running; no beams at either end, no wisps on his body. OFF: the Run 09 blink", true)


static func on() -> bool:
	return F2Tunables.get_b(&"r10b_warp", true)


static func look() -> StringName:
	var a: Dictionary[String, String] = Bridge.cmdline()
	if a.has("warp_look"):
		return StringName(a["warp_look"])
	return DEFAULT_LOOK


## The vanish: called by DashModes on the warp's first tick, before he moves.
static func vanish(h: Hero, dir: int) -> void:
	var trail: DashTrail = h.trail
	var k: StringName = look()
	if trail != null:
		if k == &"a":
			_own_colour_ghost(trail, OUT_LIFE_F)
		else:
			trail.spawn_body_ghosts(Vector2.ZERO, [VEIL[1], VEIL[2], VEIL[3]], GHOST_LIFE_F)
			spawned[&"silhouette"] = int(spawned.get(&"silhouette", 0)) + 1
	spawned[&"out"] = int(spawned.get(&"out", 0)) + 1
	Events.warp_out.emit(h.global_position, Vector2(float(dir), 0.0))


## Each travel tick, after he moved (DashModes): look c leaves a silhouette here.
static func travel(h: Hero, _f: int) -> void:
	hidden_ticks += 1
	if look() == &"c" and h.trail != null:
		h.visible = true
		h.trail.spawn_body_ghosts(Vector2.ZERO, [VEIL[1], VEIL[2], VEIL[3]], GHOST_LIFE_F)
		h.visible = false
		spawned[&"silhouette"] = int(spawned.get(&"silhouette", 0)) + 1


## The arrival: the streak from `from` to where he is, speed lines at his back.
static func arrive(h: Hero, from: Vector2, dir: int) -> void:
	h.visible = true
	var trail: DashTrail = h.trail
	if trail != null:
		var layer: Node = trail.effects_layer()
		if layer != null:
			var s: WarpStreak = WarpStreak.new()
			layer.add_child(s)
			s.setup(from, h.global_position, dir, STREAK_LIFE_F, VEIL)
			spawned[&"streak"] = int(spawned.get(&"streak", 0)) + 1
		if look() == &"a":
			trail.streak_burst(4, 18, 6, VEIL[1], VEIL[3])
	spawned[&"in"] = int(spawned.get(&"in", 0)) + 1
	Events.warp_in.emit(h.global_position)


## His drawing in its own colours, left in place and dissolved by the dash shader's ordered dither (own_colour on).
static func _own_colour_ghost(trail: DashTrail, life: int) -> void:
	var before: int = trail.images.size()
	# Run 10 (critic b2: his own dark coat on the dark room did not read, tick 42 looked empty): the dissolve is his silhouette in the
	# Veil's DARK violets (never near-white), where he stood (he is gone, so it is never a second copy beside him), eaten by dither
	trail.spawn_body_ghosts(Vector2.ZERO, [VEIL[2], VEIL[2], VEIL[3]], life)
	for i: int in range(before, trail.images.size()):
		trail.images[i].set_meta(&"dissolve", true)
	spawned[&"dissolve"] = int(spawned.get(&"dissolve", 0)) + 1
