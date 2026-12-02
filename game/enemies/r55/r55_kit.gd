class_name R55Kit
extends RefCounted
## Run 55 lane N: what lane N's kinds share (the Rime Fencer, the Rime Cantor, the Wire Sapper).

static var trace: bool = false  ## tools/r55n/e_room_n55 (balance runs): print which attack of which kind landed on him ("R55N HIT <id> <atk>")


## IchorEnemy.strike with the edge-stop knock for every kind (RULES R5 / lane D's SnowEnemies.edge_knock: a knock never throws him off a ledge;
## the base applies it only to "snow_" ids, and lane N's ids are "<name>_r54" / "<name>_r55"). The same HitInfo otherwise, byte for byte.
static func strike_edge(e: IchorEnemy, hb: Hurtbox, dmg: int, kind: StringName, at: Vector2) -> bool:
	var info: HitInfo = HitInfo.new()
	info.attacker = e
	info.damage = dmg
	info.team = &"enemy"
	info.kind = kind
	info.parryable = kind == &"gold"
	info.source_pos = e.global_position
	info.contact = at
	var k: Array = e.atk.get("knock", [180, -120])
	info.knockback = Vector2(float(k[0]) * float(e.facing), float(k[1]))
	if e.hero != null:
		info.knockback.x = SnowEnemies.edge_knock(e.hero, info.knockback.x, signf(e.hero.global_position.x - e.global_position.x))
	var hp_before: int = e.hero.hp if e.hero != null else 0
	var landed: bool = hb.receive(info)
	if landed and e.hero != null and e.hero.hp < hp_before:
		e.damage_dealt += hp_before - e.hero.hp
		if trace:
			print("R55N HIT %s %s" % [e.enemy_id, e.atk_id])
	return landed


## A lane N kind never walks or slides off a ledge (the lead, 01:09: "its own slide must stop at the edge too"): when it stands on a floor
## and the floor 10 px ahead in its move direction is gone, its x speed is cut. Called after every velocity it sets.
static func hold_edge(e: IchorEnemy) -> void:
	if e.velocity.x == 0.0 or not e.is_inside_tree() or not e.is_on_floor():
		return
	var dir: float = signf(e.velocity.x)
	var from: Vector2 = e.global_position + Vector2(dir * 10.0, -4.0)
	var q: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(from, from + Vector2(0.0, 22.0), Actor.L_WORLD | Actor.L_ONEWAY)
	if e.get_world_2d().direct_space_state.intersect_ray(q).is_empty():
		e.velocity.x = 0.0
