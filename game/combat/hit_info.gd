class_name HitInfo
extends RefCounted
## One blow in flight from a Hitbox or a Projectile to a Hurtbox. Plain data, no behaviour.

var attacker: Node = null
var data: AttackData = null  ## null for projectiles and enemy attacks that have no AttackData
var damage: int = 1
var knockback: Vector2 = Vector2.ZERO  ## px/s, already mirrored by the attacker's facing
var source_pos: Vector2 = Vector2.ZERO  ## where the blow came from (the victim is pushed away from it)
var contact: Vector2 = Vector2.ZERO  ## where to spawn the impact effect
var hitstop_f: int = 0
var parryable: bool = false  ## pale gold tell: a parry in its window reflects or destroys it
var crit: bool = false
var team: StringName = &"hero"  ## the attacker's team ("hero" or "enemy")
var kind: StringName = &"melee"  ## melee, gold, red (projectile colours)
var projectile: Node = null
var riposte: bool = false  ## the hero's riposte window was open: the damage already includes the bonus
var pogo: bool = false
## Run 04B B1 (Impact): the impact tier of a hero blow (light, medium, finisher, special, parry; &"" = an enemy blow or old data), the stun it
## asks of a normal target in frames (a boss ignores it and fills its Poise instead), and the screen shake it was given. Filled by Impact.prepare.
var tier: StringName = &""
var stun_f: int = 0
var shake_px: int = 0
var shake_f: int = 0


## Builds the blow a melee AttackData deals from `attacker` at `facing`.
static func from_attack(d: AttackData, attacker_node: Node, facing: int, origin: Vector2, hitstop: int, team_name: StringName) -> HitInfo:
	var h: HitInfo = HitInfo.new()
	h.attacker = attacker_node
	h.data = d
	h.damage = d.damage
	h.knockback = Vector2(d.knockback_px_s.x * float(facing), d.knockback_px_s.y)
	h.source_pos = origin
	h.hitstop_f = hitstop
	h.parryable = d.parryable
	h.crit = d.crit
	h.team = team_name
	h.pogo = d.pogo
	return h
