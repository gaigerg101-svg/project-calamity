class_name Hurtbox
extends Node2D
## A rectangle that can be hurt. Plain geometry (no physics-server latency), so tapes and tests are
## deterministic. `layer_bit` mirrors the physics layer names (Actor.L_HERO_HURT / L_ENEMY_HURT) for tools.
## receive() returns true when the blow landed (damage dealt or parried), false if ignored (i-frames).
## Registers itself in the group "hurtbox"; Hitbox and Projectile scan that group.

const GROUP: StringName = &"hurtbox"

@export var team: StringName = &"enemy"  ## whose body this is ("hero" or "enemy")
@export var rect: Rect2 = Rect2(-8, -32, 16, 32)  ## local to this node, facing right
var enabled: bool = true
var layer_bit: int = Actor.L_ENEMY_HURT
## Called as on_hit.call(info: HitInfo) -> bool. Set by the owner (hero combat, a dummy, the Golem).
var on_hit: Callable = Callable()
var actor: Node = null  ## the body this belongs to (hit-stop target, impact owner)


func _enter_tree() -> void:
	add_to_group(GROUP)


func global_rect() -> Rect2:
	return Rect2(global_position + rect.position, rect.size)


func receive(info: HitInfo) -> bool:
	if not enabled or not on_hit.is_valid():
		return false
	var mult: int = CheatsPage.damage_x() if info.team == &"hero" else 1
	if mult <= 1:
		return bool(on_hit.call(info))
	# Run 17 C (GG): DAMAGE x (Esc > CHEATS / F2 TEST): the hero's blows deal more, for this victim only (the info goes back as it came: one
	# HitInfo may reach several hurtboxes)
	var base: int = info.damage
	info.damage = base * mult
	var r: bool = bool(on_hit.call(info))
	info.damage = base
	return r
