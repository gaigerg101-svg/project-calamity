class_name TurretDummy
extends Actor
## Lab turret (NOT an enemy): fires pooled projectiles on a fixed rhythm so parry and dash i-frames can be
## tested. GOLD = pale gold, parryable; RED = dodge. Every shot has a visible tell (a glow on the muzzle for
## `telegraph_f` frames, pale gold or red) before it leaves. Takes hits too (a reflected gold shot lands on it).
## The pattern is fixed (no randomness), so tapes line up frame for frame.

@export var pattern: Array[StringName] = [&"gold", &"red"]
@export var period_f: int = 150
@export var telegraph_f: int = 36
@export var speed_px_f: int = 2
@export var shot_damage: int = 1
@export var muzzle: Vector2 = Vector2(-14.0, -26.0)  ## local, facing left
var enabled: bool = true
var shots: int = 0
var tell: StringName = &""
var last_shot: Projectile = null
var health: Health = Health.new()
var hurtbox: Hurtbox = Hurtbox.new()
var hits_taken: int = 0
var show_numbers: bool = true
## Run 18 C Step 0 (GG's 03_sky_opening.png, "a purple placeholder box"): a drawn skin instead of the stone block (bottom centre at the origin,
## 18 px of it left of the origin). The opening uses art/props/opening_drum.png; the lab keeps the block.
var skin: Texture2D = null
const SKIN_ORIGIN_X: int = 18

var _cycle: int = 0


func _ready() -> void:
	facing = -1
	add_to_group(&"turrets")
	collision_layer = 0
	collision_mask = 0
	health.max_hp = 60
	health.refill_after_f = 60
	health.floor_hp = 1
	add_child(health)
	hurtbox.team = &"enemy"
	hurtbox.rect = Rect2(-12, -40, 24, 40)
	hurtbox.layer_bit = Actor.L_ENEMY_HURT
	hurtbox.actor = self
	hurtbox.on_hit = on_hit
	add_child(hurtbox)
	if has_node(^"/root/Bridge"):
		get_node(^"/root/Bridge").call("watch", self)
	queue_redraw()


func _tick() -> void:
	if not enabled:
		tell = &""
		return
	_cycle += 1
	var kind: StringName = pattern[shots % pattern.size()]
	var until: int = period_f - _cycle
	if until == telegraph_f:
		tell = kind
		queue_redraw()
	if _cycle >= period_f:
		_cycle = 0
		_fire(kind)
		tell = &""
		queue_redraw()
	elif tell != &"" and _cycle % 2 == 0:
		queue_redraw()


func fire_now(kind: StringName) -> Projectile:
	return _fire(kind)


func _fire(kind: StringName) -> Projectile:
	shots += 1
	var dir: float = float(facing)
	var origin: Vector2 = global_position + Vector2(muzzle.x * -dir, muzzle.y)
	last_shot = Projectile.spawn(get_tree(), kind, origin, Vector2(float(speed_px_f) * dir, 0.0), shot_damage, self)
	return last_shot


func on_hit(info: HitInfo) -> bool:
	var dealt: int = health.take(info.damage)
	if dealt <= 0:
		return false
	hits_taken += 1
	HitFeedback.apply(get_tree(), self, info, {&"dealt": dealt, &"no_flash": true, &"no_number": true})  # Run 11 lane C: the hit-feedback API
	if show_numbers:
		DamageNumber.spawn(get_tree(), global_position + Vector2(0.0, -46.0), dealt, Color("fff08a"))
	return true


func log_state() -> Dictionary:
	var d: Dictionary = super.log_state()
	d["shots"] = shots
	d["tell"] = String(tell)
	d["hits"] = hits_taken
	return d


func _draw() -> void:
	# a stone block with a muzzle on the left; the tell glows at the muzzle (code art, lab only)
	if skin != null:
		draw_texture(skin, Vector2(-SKIN_ORIGIN_X, -skin.get_height()))
	else:
		draw_rect(Rect2(-12, -40, 24, 40), Color("0b0912"))
		draw_rect(Rect2(-11, -39, 22, 38), Color("4a4166"))
		draw_rect(Rect2(-11, -39, 22, 2), Color("766c98"))
		draw_rect(Rect2(-11, -3, 22, 2), Color("2e2742"))
		draw_rect(Rect2(-16, -30, 6, 8), Color("0b0912"))
		draw_rect(Rect2(-15, -29, 5, 6), Color("2e2742"))
	if tell == &"gold":
		var on: bool = (_cycle / 2) % 2 == 0
		draw_rect(Rect2(-17, -31, 8, 10), Color(2.2, 2.0, 1.1) if on else Color(1.0, 0.78, 0.2))
		draw_rect(Rect2(-15, -29, 4, 6), Color(1.0, 1.0, 0.9))
	elif tell == &"red":
		var on2: bool = (_cycle / 2) % 2 == 0
		# dodge tell: danger_red / skin_shade / white only, never a Ferrum ramp step (night doc 4.2)
		draw_rect(Rect2(-17, -31, 8, 10), Color("ff3b2f") if on2 else Color("7a3f48"))
		draw_rect(Rect2(-15, -29, 4, 6), Color("f8f2e0"))
