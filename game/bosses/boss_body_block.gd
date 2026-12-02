class_name BossBodyBlock
extends RefCounted
## Run 45 lane B (the lead: "hero-in-body overlaps": the real-damage bot fights showed him standing between Rimefang's legs and under its belly for ~half a fight):
## the boss's BODY IS SOLID to him, the one way Desire's is (game/bosses/desire_finale.gd `_resolve_drawn` / `_clear_hero`, which this copies and does not touch):
## it reads the walkthrough's own drawn-silhouette reader (DrawnOverlap, both bodies, opaque pixels only). 24+ of its drawn pixels on his: when HE moved into it this tick
## (a walk, a dash, a jump) he goes back out the way he came and his speed into it stops; when he did not (it came onto him) he goes out sideways, away from its middle, up to 152 px
## (a wall stops him). The caller decides WHEN (never during a blow that is meeting him, never in a cutscene or a kill): see `RimefangR45._body_block()`.
## One instance per boss; `resolve(boss, hero)` is the last word of the boss's tick.

const DRAWN_PX: int = 24  ## Desire's number; a boss that is fought from beside it passes its own ("px")

var px: int = DRAWN_PX  ## the shared-pixel count that moves him
var shared: int = 0  ## tests: the last tick's shared pixels (after the resolve)
var resolves: int = 0  ## tests: ticks it had to move him
var fails: int = 0  ## tests: ticks it could not clear him
var _prev: Vector2 = Vector2(INF, INF)


## Forget his last position (the boss was not solid a moment ago: a blow, a cutscene, a form change): the next resolve has no step to walk back along.
func rest() -> void:
	_prev = Vector2(INF, INF)
	shared = 0


func resolve(boss: Node2D, hero: Node2D) -> void:
	if boss == null or hero == null or not is_instance_valid(boss) or not is_instance_valid(hero):
		return
	var p0: Vector2 = hero.global_position
	shared = DrawnOverlap.shared(boss, hero)
	if shared >= px:
		resolves += 1
		var dv: Vector2 = p0 - _prev if _prev.x != INF else Vector2.ZERO
		if not _clear(boss, hero, p0, dv):
			hero.global_position = p0
			fails += 1
		var v: Vector2 = hero.get(&"velocity") as Vector2
		if dv.y < -0.5:
			v.y = maxf(v.y, 30.0)  # he was rising into it: he stops and drops
		if absf(dv.x) > 0.5 and signf(dv.x) == signf(boss.global_position.x - p0.x):
			v.x = 0.0
		hero.set(&"velocity", v)
		shared = DrawnOverlap.shared(boss, hero)
	_prev = hero.global_position


## The nearest clear spot for him, tried in order: back along his own step (1-3 steps), down (in the air: under it), then sideways away from its middle, then the other way.
func _clear(boss: Node2D, hero: Node2D, p0: Vector2, dv: Vector2) -> bool:
	if dv.length() > 0.5 and dv.length() < 48.0:
		for k: int in [1, 2, 3]:
			hero.global_position = p0 - dv * float(k)
			if DrawnOverlap.shared(boss, hero) < px:
				return true
	var body: CharacterBody2D = hero as CharacterBody2D
	if body == null:
		return false
	if not body.is_on_floor():
		for dy: float in [8.0, 16.0, 24.0, 36.0, 48.0]:
			hero.global_position = p0
			body.move_and_collide(Vector2(0.0, dy))
			if DrawnOverlap.shared(boss, hero) < px:
				return true
	var side: float = signf(p0.x - boss.global_position.x) if absf(p0.x - boss.global_position.x) >= 1.0 else 1.0
	for sd: float in [side, -side]:
		for dx: float in [8.0, 16.0, 24.0, 32.0, 48.0, 64.0, 80.0, 104.0, 128.0, 152.0]:
			hero.global_position = p0
			body.move_and_collide(Vector2(sd * dx, 0.0))
			if DrawnOverlap.shared(boss, hero) < px:
				return true
	return false
