class_name RollingLog
extends Node2D
## Run 28 lane F: the Logroller's log. Thrown, it ROLLS along the floor (speed_px_f, a little faster than the hero runs) for at most
## roll_px, its hitbox = its drawing (40 x 20 on the floor line); touching the hero is a RED blow (1 damage: jump over it or dash through).
## A wall or the end of its roll stops it; then it rests (harmless) until its owner walks to it and picks it up (or it is freed with him).
## Drawn in code from the bark ramp in whole pixels (alpha 0 / 255), its knots turning with the distance rolled. Goes to /World/Effects.

const BARK: Array[Color] = [Color("040306"), Color("291e2a"), Color("463a41"), Color("615565"), Color("42502f")]
const W: int = 40
const H: int = 20

var owner_enemy: IchorEnemy = null
var dir: int = 1
var speed_px_f: float = 4.0
var roll_px: float = 260.0
var damage: int = 1
var rolled: float = 0.0
var resting: bool = false
var hits: int = 0  ## tests
var _pos: Vector2 = Vector2.ZERO
var _hit_once: bool = false


static func spawn(tree: SceneTree, from: IchorEnemy, at: Vector2, d: int, rest: bool = false) -> RollingLog:
	var l: RollingLog = RollingLog.new()
	l.name = "RollingLog"
	l.owner_enemy = from
	l.dir = d
	l.resting = rest
	if from != null:
		l.speed_px_f = float(from.data.get("log_speed_px_f", 4.0))
		l.roll_px = float(from.data.get("log_roll_px", 260.0))
		l.damage = int(from.data.get("log_dmg", 1))
	l._pos = at
	l.position = at.round()
	IchorDrop.layer(tree).add_child(l)
	if not rest:
		R29Fx.spawn(tree, &"r29f_log_land", at, d)  # Run 29 F: the log hits the floor (nature/quake in bark)
	return l


func _ready() -> void:
	add_to_group(&"enemy_shots")


func hit_rect() -> Rect2:
	return Rect2(_pos + Vector2(-W / 2.0, -H), Vector2(W, H))


func _physics_process(_delta: float) -> void:
	if resting:
		return
	var step: float = speed_px_f * float(dir)
	var to: Vector2 = _pos + Vector2(step, 0.0)
	# a wall ends the roll
	var space: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
	var q: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(_pos + Vector2(dir * W / 2.0, -H / 2.0), to + Vector2(dir * W / 2.0, -H / 2.0), Actor.L_WORLD)
	if not space.intersect_ray(q).is_empty():
		_rest()
		return
	_pos = to
	rolled += absf(step)
	position = _pos.round()
	if not _hit_once:
		var r: Rect2 = hit_rect()
		for n: Node in get_tree().get_nodes_in_group(Hurtbox.GROUP):
			var hb: Hurtbox = n as Hurtbox
			if hb == null or not hb.enabled or hb.team != &"hero" or not hb.is_inside_tree():
				continue
			if r.intersects(hb.global_rect()):
				var info: HitInfo = HitInfo.new()
				info.attacker = owner_enemy if is_instance_valid(owner_enemy) else null
				info.damage = damage
				info.team = &"enemy"
				info.kind = &"red"
				info.parryable = false
				info.source_pos = _pos
				info.contact = (r.get_center() + hb.global_rect().get_center()) / 2.0
				info.knockback = Vector2(float(dir) * 160.0, -140.0)
				if hb.receive(info):
					hits += 1
					_hit_once = true  # one blow a roll: it bowls him over, then rolls on
					if is_instance_valid(owner_enemy):
						owner_enemy.damage_dealt += damage
	if rolled >= roll_px:
		_rest()
	queue_redraw()


func _rest() -> void:
	resting = true
	queue_redraw()


func _draw() -> void:
	var x0: int = -W / 2
	var y0: int = -H
	draw_rect(Rect2(x0 + 1, y0, W - 2, H), BARK[0])
	draw_rect(Rect2(x0, y0 + 1, W, H - 2), BARK[0])
	draw_rect(Rect2(x0 + 1, y0 + 1, W - 2, H - 2), BARK[1])
	draw_rect(Rect2(x0 + 2, y0 + 2, W - 4, 6), BARK[2])
	draw_rect(Rect2(x0 + 3, y0 + 3, W - 8, 2), BARK[3])
	draw_rect(Rect2(x0 + 4, y0 + 1, 10, 2), BARK[4])  # a moss patch on top
	# the end ring (the cut face on the leading side) and the knots that turn as it rolls
	var face_x: int = (W / 2 - 4) if dir > 0 else (-W / 2)
	draw_rect(Rect2(face_x, y0 + 2, 4, H - 4), BARK[2])
	draw_rect(Rect2(face_x + 1, y0 + 6, 2, H - 12), BARK[1])
	var phase: int = int(rolled / 3.0) % 8
	for k: int in 3:
		var kx: int = x0 + 6 + ((k * 12 + phase * 3) % (W - 12))
		var ky: int = y0 + 8 + ((k * 5 + phase) % 7)
		draw_rect(Rect2(kx, ky, 3, 2), BARK[0])
		draw_rect(Rect2(kx + 1, ky, 1, 1), BARK[3])
