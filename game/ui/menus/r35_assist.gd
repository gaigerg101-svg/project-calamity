class_name R35Assist
extends RefCounted
## Run 35 lane U, item 6 (brief: "Assist settings, for family"): three rows in Esc > Settings, labels only, GG's defaults unchanged (100 % damage, 100 % speed, aim help OFF).
##   DAMAGE TAKEN 100 / 50 / 0 %  : every hit he takes is scaled (Inventory.stat(&"damage_taken_mult") reads damage_mult(): Hero.armour_damage already carries the fraction between hits); 0 % keeps him at full health
##   GAME SPEED 100 / 80 %        : Engine.time_scale (live play only; the game is tick-based so everything slows together)
##   AIM HELP OFF / ON            : the aim bends up to `r35u.aim_pull_deg` toward the nearest live enemy inside a `aim_cone_deg` cone in front within `aim_range_px` (InputSampler reads bend())
## The values are saved in user://settings.cfg like the other accessibility settings and, like them, are read only in live play: tests, headless runs and tape captures always see the defaults.

const DAMAGE_STEPS: Array[float] = [1.0, 0.5, 0.0]
const SPEED_STEPS: Array[float] = [1.0, 0.8]


static func damage_mult() -> float:
	return clampf(GameSettings.damage_taken_mult(), 0.0, 1.0)


static func speed() -> float:
	return clampf(GameSettings.game_speed(), 0.5, 1.0)


static func aim_on() -> bool:
	return GameSettings.aim_help()


## Sets the engine's time scale (live play only; 1.0 otherwise).
static func apply_speed() -> void:
	if GameSettings.live():
		Engine.time_scale = speed()


## 0 % damage: the full health bar stays full (a late parry's chip and a hazard bypass armour_damage).
static func keep_full(hero: Hero) -> void:
	if hero != null and is_instance_valid(hero) and damage_mult() <= 0.0 and hero.hp < hero.max_hp and hero.hp > 0:
		hero.hp = hero.max_hp


## The aim bent toward the nearest live enemy in front: `aim` (unit) from `origin` (his chest, world px). Unchanged when nothing stands in the cone.
static func bend(aim: Vector2, origin: Vector2, tree: SceneTree) -> Vector2:
	if tree == null or aim == Vector2.ZERO:
		return aim
	var cone: float = deg_to_rad(CombatConfig.get_f("r35u", "aim_cone_deg", 25.0))
	var reach: float = CombatConfig.get_f("r35u", "aim_range_px", 360.0)
	var pull: float = deg_to_rad(CombatConfig.get_f("r35u", "aim_pull_deg", 10.0))
	var best_a: float = INF
	var best: Vector2 = aim
	for n: Node in tree.get_nodes_in_group(&"enemies"):
		var e: Node2D = n as Node2D
		if e == null or not is_instance_valid(e) or not e.is_inside_tree():
			continue
		var dead: Variant = e.get(&"dead")
		if dead != null and bool(dead):
			continue
		var to: Vector2 = e.global_position + Vector2(0.0, -16.0) - origin
		var d: float = to.length()
		if d < 24.0 or d > reach:
			continue
		var a: float = absf(aim.angle_to(to))
		if a <= cone and a < best_a:
			best_a = a
			best = to.normalized()
	if best_a == INF:
		return aim
	return aim.rotated(minf(best_a, pull) * signf(aim.angle_to(best)))
