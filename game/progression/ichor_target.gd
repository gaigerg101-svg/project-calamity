class_name IchorTarget
extends RefCounted
## Run 22 lane B (item 4, GG F4: "an Ichor source ... progression you can see"): where an Ichor shard flies. With F2 SKILLS > R22 ICHOR TO THE COUNTER
## ON, and where the HUD shows its Ichor counter, a shard flies to the COUNTER (top left, under the plate) instead of his chest; it lands there, the counter
## ticks up (HeroHud counts the number up) and a soft new tick plays (sound event ichor_tick). Where there is no counter (the story rooms, no HUD) or with the
## switch OFF it is Run 21: the shard flies to his chest and the pickup flash plays on him.
##   aim(hero) -> Vector2        the world point to fly to now (the counter under the camera, else his chest)
##   step(base, dist, remain)    the speed this tick: the counter is far, so the flight is sped up to land inside `remain` ticks
##   arrived(hero, n) -> bool    true when it landed on the counter (the HUD pops it; the caller skips the chest flash)

const ROW: StringName = &"r22b_ichor_counter"
const COUNTER: Vector2 = Vector2(71.0, 35.0)  ## the counter's icon centre in screen pixels (HeroHud.AT_ICHOR + 5, 4)
const CHEST: Vector2 = Vector2(0.0, -28.0)


static func on() -> bool:
	return F2Tunables.get_b(ROW, true)


static func counter_shown(hero: Node) -> bool:
	if not on() or hero == null or not is_instance_valid(hero):
		return false
	var hud: HeroHud = hero.get_node_or_null(^"HeroHud") as HeroHud
	return hud != null and HeroHud.r10_on() and hud.ichor_shown()


static func aim(hero: Node2D) -> Vector2:
	if counter_shown(hero):
		return hero.get_viewport().get_canvas_transform().affine_inverse() * COUNTER
	return hero.global_position + CHEST


static func step(base: float, dist: float, remain: int, hero: Node2D) -> float:
	if counter_shown(hero):
		return maxf(base, dist / float(maxi(remain, 1)))
	return base


## The shard landed. True = on the counter (the HUD ticks up; the caller does not play the flash on his chest).
static func arrived(hero: Node2D, n: int) -> bool:
	if not counter_shown(hero):
		return false
	var hud: HeroHud = hero.get_node_or_null(^"HeroHud") as HeroHud
	hud.ichor_landed(n)
	return true
