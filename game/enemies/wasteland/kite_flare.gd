class_name KiteFlare
extends Node2D
## Run 42 lane E: the Flare Kite's flare (also the Warden's Eye's drone flare). It falls straight down (rule P9: the line it will take was shown from the tell), and where it meets the floor it burns
## a patch BURN_F ticks (a solid row of crimson flames, whole pixels): a RED blow on touch (no parry), at most one per HIT_CD ticks. A direct hit on the way down bursts it there.

const BURN_F: int = 90
const HIT_CD: int = 40
const INK: Color = Color("12081a")
const RAMP: Array[Color] = [Color("5a1e2e"), Color("c02a5a"), Color("e0314a"), Color("ff5a5a")]
const HOT: Color = Color("ffc8d0")

var owner_enemy: Node2D = null
var vel_y: float = 3.4
var damage: int = 1
var age: int = 0
var burning: bool = false
var burn_f: int = 0
var landed: bool = false  ## tests
var hit_hero: bool = false  ## tests
var light_color: Color = Color("e0314a")
var light_energy: float = 0.6
var light_radius_px: int = 26
var _cd: int = 0
var _pos: Vector2 = Vector2.ZERO


static func spawn(tree: SceneTree, from: Node2D, at: Vector2, fall_px_tick: float = 3.4) -> KiteFlare:
	var f: KiteFlare = KiteFlare.new()
	f.name = "KiteFlare"
	f.owner_enemy = from
	f.vel_y = fall_px_tick
	f._pos = at
	f.position = at.round()
	IchorDrop.layer(tree).add_child(f)
	return f


func _ready() -> void:
	add_to_group(&"light_sources")
	add_to_group(&"enemy_shots")
	z_index = 3


func patch_rect() -> Rect2:
	return Rect2(global_position + Vector2(-14.0, -11.0), Vector2(28.0, 11.0))


func _hurt(rect: Rect2, from: Vector2, kx: float) -> bool:
	for n: Node in get_tree().get_nodes_in_group(Hurtbox.GROUP):
		var hb: Hurtbox = n as Hurtbox
		if hb == null or not hb.enabled or hb.team != &"hero" or not hb.is_inside_tree():
			continue
		if rect.intersects(hb.global_rect()):
			var info: HitInfo = HitInfo.new()
			info.attacker = owner_enemy if is_instance_valid(owner_enemy) else null
			info.damage = damage
			info.team = &"enemy"
			info.kind = &"red"
			info.parryable = false
			info.source_pos = from
			info.contact = global_position.round()
			info.knockback = Vector2(kx, -120.0)
			# R55D begin: lane D (Run 55, RULES R5): the knock stops at an edge (R55AttackSets.edge_stop: SnowEnemies.edge_knock for a shot too)
			R55AttackSets.edge_stop(hb, info)
			# R55D end
			if hb.receive(info):
				if is_instance_valid(owner_enemy) and owner_enemy is IchorEnemy:
					(owner_enemy as IchorEnemy).damage_dealt += damage
				return true
	return false


func _physics_process(_delta: float) -> void:
	age += 1
	if burning:
		burn_f -= 1
		if burn_f <= 0:
			queue_free()
			return
		if _cd > 0:
			_cd -= 1
		elif _hurt(patch_rect(), global_position, 0.0):
			hit_hero = true
			_cd = HIT_CD
		light_energy = 0.6 * clampf(float(burn_f) / 20.0, 0.2, 1.0)
		queue_redraw()
		return
	if age > 300:
		queue_free()
		return
	var to: Vector2 = _pos + Vector2(0.0, vel_y)
	var q: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(_pos, to + Vector2(0.0, 2.0), Actor.L_WORLD | Actor.L_ONEWAY)
	var hit: Dictionary = get_world_2d().direct_space_state.intersect_ray(q)
	if _hurt(Rect2(to + Vector2(-3.0, -6.0), Vector2(6.0, 8.0)), _pos, 0.0):
		hit_hero = true
		queue_free()
		return
	if not hit.is_empty():
		_pos = (hit["position"] as Vector2)
		position = _pos.round()
		burning = true
		landed = true
		burn_f = BURN_F
		queue_redraw()
		return
	_pos = to
	position = _pos.round()
	queue_redraw()


func _draw() -> void:
	if not burning:
		if R45mAttacks.on() and R45mFx.draw_loop(self, &"kite_flare", age):  # Run 45 M: the pixelfx falling flare (a crimson teardrop with a white-hot core and a flickering tail), not the 4 x 8 block
			return
		# the falling flare: a 4 x 8 px crimson streak, hot head, ink outline
		draw_rect(Rect2(-3, -9, 6, 11), INK)
		draw_rect(Rect2(-2, -8, 4, 9), RAMP[1])
		draw_rect(Rect2(-1, -8, 2, 9), RAMP[2])
		draw_rect(Rect2(-1, -1, 2, 2), HOT)
		draw_rect(Rect2(0 if age % 2 == 0 else -1, -13, 1, 4), RAMP[3])
		return
	# the burning patch: a row of 2 px flame columns, heights from a fixed hash of (column, 6-tick step), shrinking in the last 20 ticks
	var shrink: float = clampf(float(burn_f) / 20.0, 0.25, 1.0)
	draw_rect(Rect2(-15, -2, 30, 3), INK)
	for i: int in 14:
		var x: int = -14 + i * 2
		var h: int = int(float(4 + int((i * 7 + (burn_f / 6) * 5 + i * i) % 7)) * shrink)
		draw_rect(Rect2(x, -2 - h - 1, 2, h + 1), INK)
		draw_rect(Rect2(x, -2 - h, 2, h), RAMP[2] if h > 3 else RAMP[1])
		if h > 6:
			draw_rect(Rect2(x, -2 - h, 2, 1), RAMP[3])
	draw_rect(Rect2(-14, -2, 28, 2), RAMP[0])
