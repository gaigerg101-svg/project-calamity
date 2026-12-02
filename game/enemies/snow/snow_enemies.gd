class_name SnowEnemies
extends RefCounted
## Run 37 lane E: the one F2 row of the Snow's five enemies (F2 SNOW BOSS > R37 SNOW ENEMIES, ON). OFF = a Snow enemy frees itself at once (the spawns stand empty), the Snow plays as the
## layout alone. Every enemy's `_setup()` calls `SnowEnemies.gate(self)`.

const ROW: StringName = &"r37e_snow_enemies"
const KNOCK_ROW: StringName = &"r41e_knock_edge"  ## Run 41 E (rule P12): a Snow enemy's blow never knocks him off ground
const EXAM_ROW: StringName = &"r41e_snow_exam"  ## Run 41 E: THE EXAM (game/enemies/snow/snow_exam.gd), the Snow's set piece before Rimefang
const FAIR_ROW: StringName = &"r40e_snow_fair"  ## Run 40 E: the fairness pass (the spawn overlay, the Pilgrim's level-only shove, walkers keep to their ground)
## One tell at a time (the Run 16 fairness rule, and what makes a PAIR a pair: each covers the other's gap, they never stack tells): the physics frame before which no Snow enemy starts a
## tell. An enemy that starts one calls `claim(frames)`; every other waits (a bell holds its beat, a warden its beam). The gap after a strike is `PAIR_GAP_F`.
static var busy_until: int = 0
const PAIR_GAP_F: int = 24


static func ready() -> bool:
	return Engine.get_physics_frames() >= busy_until


## The enemy took the turn: its tell + its strike (+ the gap) are `frames` long.
static func claim(frames: int) -> void:
	busy_until = Engine.get_physics_frames() + frames + PAIR_GAP_F


static func register_f2() -> void:
	F2Tunables.section_of_tab[Rimefang.TAB] = "BOSSES"
	F2Tunables.add_toggle(Rimefang.TAB, FAIR_ROW, "R40 SNOW FAIR", "ON (Run 40 E, the 2-hit bar): who stands where by data/snow/enemies.json's overlay (no enemy where a drop lands or on a hook line; cubs and wisps stand still until he is near; a new kind met alone first), the Pilgrim shoves only a hero on his own level (never one mid-jump onto his hood), walkers never step off their ground into a pit. OFF: Run 39's spawns and behaviour exactly", true)
	F2Tunables.add_toggle(Rimefang.TAB, KNOCK_ROW, "R41 KNOCK STOPS AT EDGE", "ON (Run 41 E, rule P12): a Snow enemy's blow knocks him back only as far as there is ground to land on (a shove, a pounce, a yank, a toll never sends him into a pit on his first meeting). OFF: the knock-back as Run 40 (it can carry him off a lip)", true)
	F2Tunables.add_toggle(Rimefang.TAB, EXAM_ROW, "R41 SNOW EXAM", "ON (Run 41 E): the Snow's exam stands in its yard (S5 n): 2-3 waves of the kinds he has met, asleep and visible from the first frame, a wave stirs when the one before is down; never more than 3 awake. Also the Prayer Bell shows its toll's reach on the ledge (a solid crimson line and a post each way) during its tell. OFF: the yard stands empty, the bell shows nothing", true)
	F2Tunables.add_toggle(Rimefang.TAB, ROW, "R37 SNOW ENEMIES", "ON (Run 37 E, GG 19 Nov: 'enemies unique to the setting'): the Snow's five enemies (Frozen Pilgrim, Cairn Warden, Prayer Bell, Rime Wisp, Ichor-touched cubs) stand where lane W's layout places them. OFF: the spawns stand empty", true)


static func exam_on() -> bool:
	return F2Tunables.get_b(EXAM_ROW, true)


## The same row says whether lane E's Run 41 fights are on: the exam, the Bell's reach line and the Wasteland kinds' new moves (OFF = Run 40 exactly).
static func fights_on() -> bool:
	return exam_on()


## Run 41 E: the waves of one exam, data/snow/enemies.json "_exam".<spawn id> = {trigger_dx, gap_f, waves: [[{kind, dx, dy, face}, ...], ...]} (dx/dy from the exam's spawn, px).
## A probe's / a test's overlay may carry its own "_exam".
static func exam_cfg(id: String) -> Dictionary:
	var ov: Dictionary = overlay_override.get("_exam", {}) as Dictionary
	if ov.has(id):
		return ov[id] as Dictionary
	if not _exam_loaded:
		_exam_loaded = true
		var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(OVERLAY_PATH)) if FileAccess.file_exists(OVERLAY_PATH) else null
		var whole: Dictionary = v as Dictionary if v is Dictionary else {}
		_exam = whole.get("_exam", {}) as Dictionary
	return _exam.get(id, {}) as Dictionary


static func knock_edge_on() -> bool:
	return F2Tunables.get_b(KNOCK_ROW, true)


## Run 41 E (rule P12): the knock a Snow blow gives him (px/s, away = -1 / 1 from the blow) cut so that he lands on ground. He is carried sideways for knock_reach_s (the arc + the stagger slide);
## the ground is looked for under the end of that carry and, if there is none, nearer and nearer him (down to nothing): never off a lip, never into a pit. A hero in the air is left alone (the
## landing is not known), so is a hero with the row OFF. Returns the new x speed (same sign, smaller or equal).
static func edge_knock(hero: Node2D, kx: float, away: float) -> float:
	if not knock_edge_on() or hero == null or not hero.is_inside_tree() or kx == 0.0:
		return kx
	if hero is CharacterBody2D and not (hero as CharacterBody2D).is_on_floor():
		return kx
	var reach: float = absf(kx) * CombatConfig.get_f("r41e", "knock_reach_s", 0.4)
	var probe: float = CombatConfig.get_f("r41e", "knock_probe_px", 40.0)
	var dir: float = -1.0 if away < 0.0 else 1.0
	var space: PhysicsDirectSpaceState2D = hero.get_world_2d().direct_space_state
	var best: float = 0.0
	for f: float in [1.0, 0.75, 0.5, 0.25]:
		var x: float = hero.global_position.x + dir * reach * f
		var from: Vector2 = Vector2(x, hero.global_position.y - 8.0)
		var q: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(from, from + Vector2(0.0, 8.0 + probe), Actor.L_WORLD | Actor.L_ONEWAY)
		if not space.intersect_ray(q).is_empty():
			best = f
			break
	return kx * best


static func enabled() -> bool:
	return F2Tunables.get_b(ROW, true)


static func fair_on() -> bool:
	return F2Tunables.get_b(FAIR_ROW, true)


## True when the enemy may stand; OFF frees it (call first in `_setup()` and return when false).
static func gate(e: IchorEnemy) -> bool:
	register_f2()
	if enabled():
		_apply_overlay_wake(e)
		return true
	e.set_physics_process(false)
	e.visible = false
	e.queue_free.call_deferred()
	return false


## Run 40 E: a walking Snow enemy keeps to its own ground: is there floor under the step it is about to take (`dir` -1 / 1)? A ray from just in front of its feet down
## EDGE_DROP_PX (a slope or a 12 px step is ground; a ledge's lip, a pit or the thin ice's hole is not). The pounce and the knockback are not walking: they ignore it.
const EDGE_AHEAD_PX: float = 18.0
const EDGE_DROP_PX: float = 26.0


static func ground_ahead(e: IchorEnemy, dir: float) -> bool:
	if dir == 0.0 or not e.is_inside_tree():
		return true
	var from: Vector2 = e.global_position + Vector2(signf(dir) * EDGE_AHEAD_PX, -6.0)
	var q: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(from, from + Vector2(0.0, 6.0 + EDGE_DROP_PX), Actor.L_WORLD | Actor.L_ONEWAY)
	return not e.get_world_2d().direct_space_state.intersect_ray(q).is_empty()


## Stops a walk that would step off its ground (call after the AI set velocity.x). True when it stopped.
static func hold_edge(e: IchorEnemy) -> bool:
	if absf(e.velocity.x) < 0.01 or not e.is_on_floor() or not fair_on():
		return false
	if ground_ahead(e, signf(e.velocity.x)):
		return false
	e.velocity.x = 0.0
	return true


## Run 41 E: an overlay entry's "grounded" (ticks): the spawn wakes only after he has stood on the ground within its wake range that long (IchorEnemy.wake_grounded_f).
static func _apply_overlay_wake(e: IchorEnemy) -> void:
	var key: String = String(e.get_meta(&"snow_key", ""))
	if key == "" or not fair_on():
		return
	var ch: Dictionary = (overlay().get("spawns", {}) as Dictionary).get(key.get_slice(":", 1), {}) as Dictionary
	if ch.has("grounded"):
		e.wake_grounded_f = int(ch["grounded"])


# ---- Run 40 E (lead 18:12): the spawn overlay ---------------------------------------------------------------------------------------------------------------
## data/snow/enemies.json "_overlay" says who stands where on top of lanes A/B's layouts (their chunk items stay theirs, their ids are the keys):
##   "spawns": {<id>: {dx, dy: px moved from the layout's own spot; wake: px he comes within before it stirs (IchorEnemy.wake_px); kind: another kind; off: true = moved by "add"}}
##   "add":    [{piece (the layout's data id: trail, falls, ridge, mountain, join), id, kind, x, y (world px), wake}]: new spawns in that piece's chunk under (x, y)
## Empty = the layouts' spawns exactly (tests/r40_e_overlay_test.gd). Read by one line in SnowItems.make() and one in SnowChunk._ready().
const OVERLAY_PATH: String = "res://data/snow/enemies.json"
static var _exam: Dictionary = {}
static var _exam_loaded: bool = false
static var overlay_override: Dictionary = {}  ## tests and the probe's --overlay=<file>: an overlay instead of the file's
static var _overlay: Dictionary = {}
static var _overlay_loaded: bool = false
# R61D begin
static var _overlay_r61: Dictionary = {}  ## Run 61 D: "_overlay" with "_overlay_r61" laid over it (R61SnowKinds.merged_overlay)
# R61D end


static func overlay() -> Dictionary:
	if not fair_on():
		return {}
	if not overlay_override.is_empty():
		return overlay_override
	if not _overlay_loaded:
		_overlay_loaded = true
		var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(OVERLAY_PATH)) if FileAccess.file_exists(OVERLAY_PATH) else null
		var whole: Dictionary = v as Dictionary if v is Dictionary else {}
		_overlay = whole.get("_overlay", {}) as Dictionary
		# R61D begin
		_overlay_r61 = R61SnowKinds.merged_overlay(_overlay, whole.get("_overlay_r61", {}) as Dictionary)  # Run 61 D (N20): placed to press a person, read only with WORLD > R61 SNOW ON
		# R61D end
	# R61D begin
	if R61Scope.snow():
		return _overlay_r61
	# R61D end
	return _overlay


static func reset_overlay_for_test() -> void:
	_exam = {}
	_exam_loaded = false
	overlay_override = {}
	_overlay = {}
	_overlay_loaded = false
	# R61D begin
	_overlay_r61 = {}
	# R61D end


## Run 42 E: an overlay entry may name an F2 row ("row": "r42e_new_enemies"): it applies only while that row is ON, so OFF is the layout exactly (nothing re-kinded, nothing added).
static func _row_on(entry: Dictionary) -> bool:
	var r: String = String(entry.get("row", ""))
	return r == "" or F2Tunables.get_b(StringName(r), true)


## A layout item as the overlay places it: a spawn named in "spawns" moved, woken late or re-kinded; anything else comes back as it was (the same Dictionary).
static func placed(it: Dictionary) -> Dictionary:
	if String(it.get("k", "")) != "spawn":
		return it
	var ch: Dictionary = (overlay().get("spawns", {}) as Dictionary).get(String(it.get("id", "")), {}) as Dictionary
	if ch.is_empty() or not _row_on(ch):
		return it
	if bool(ch.get("off", false)):
		return {}  # moved elsewhere by "add" (the same kind, its question kept): the layout's spot stands empty
	var out: Dictionary = it.duplicate()
	out["x"] = float(it.get("x", 0.0)) + float(ch.get("dx", 0.0))
	out["y"] = float(it.get("y", 0.0)) + float(ch.get("dy", 0.0))
	if ch.has("wake"):
		out["wake"] = float(ch["wake"])
	if ch.has("kind"):
		out["kind"] = String(ch["kind"])
	return out


## The overlay's new spawns that stand in this chunk of this piece (x in [x0, x0 + width)), in chunk-local px.
static func added(chunk: Node2D, room: SnowRoom, width: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var adds: Array = overlay().get("add", []) as Array
	if adds.is_empty() or room == null:
		return out
	var piece: String = String(room.rd.get("id", ""))
	for v: Variant in adds:
		var a: Dictionary = v as Dictionary
		var x: float = float(a.get("x", 0.0))
		if not _row_on(a) or String(a.get("piece", "")) != piece or x < chunk.position.x or x >= chunk.position.x + width:
			continue
		var it: Dictionary = {"k": "spawn", "kind": String(a.get("kind", "")), "id": String(a.get("id", "")), "x": x - chunk.position.x, "y": float(a.get("y", 0.0)) - chunk.position.y}
		if a.has("wake"):
			it["wake"] = float(a["wake"])
		out.append(it)
	return out


## A Snow enemy's death (lead 05:00: the base burst drew a dotted ring): a few solid ice shards thrown up and out (1-3 px, different sizes and speeds, gravity), and a short dithered flash
## of the body's own height: no ring, no row of dots. Whole pixels, gone in 24 ticks.
static func death_puff(host: Node, at: Vector2) -> void:
	if host == null or not host.is_inside_tree():
		return
	var p: DeathPuff = DeathPuff.new()
	p.position = at.round()
	p.z_index = 4
	host.add_child(p)


class DeathPuff extends Node2D:
	const SHARDS: Array[Vector3] = [Vector3(-2.2, -3.4, 3.0), Vector3(-1.1, -4.2, 2.0), Vector3(0.4, -4.8, 3.0), Vector3(1.6, -3.9, 2.0), Vector3(2.6, -3.0, 1.0), Vector3(-3.2, -2.2, 1.0), Vector3(3.4, -2.0, 2.0)]
	const ICE: Color = Color("c8d8ff")
	const HOT_ICE: Color = Color("f0f6ff")
	const BAYER4: Array[int] = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
	var t: int = 0

	func _physics_process(_d: float) -> void:
		t += 1
		if t >= 24:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		if t < 8:  # a dithered flash that shrinks (an area, never a line)
			var lvl: int = 16 - t * 2
			for yy: int in range(-12, 4):
				for xx: int in range(-7, 8):
					if BAYER4[((yy + 12) % 4) * 4 + ((xx + 7) % 4)] < lvl / 2 and absi(xx) + absi(yy + 4) < 11:
						draw_rect(Rect2(xx, yy, 1, 1), HOT_ICE)
		for sh: Vector3 in SHARDS:
			var x: float = sh.x * float(t) * 0.9
			var y: float = sh.y * float(t) * 0.9 + 0.22 * float(t * t) * 0.5
			var sz: int = int(sh.z)
			draw_rect(Rect2(roundf(x), roundf(y), sz, sz), ICE if t < 14 else HOT_ICE)
