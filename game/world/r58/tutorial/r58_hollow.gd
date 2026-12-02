class_name R58Hollow
extends Actor
## Run 58 T (docs/goal58/TUTORIAL_DESIGN.md v3, findings 2 + 3): the Hollow, lesson 14's REAL, HARMLESS foe. Story mana pays +5 only for a
## hit on a real foe (ManaMomentum.is_dummy is false for it: not a StrawDummy or TurretDummy, no group `dummies` / `turrets`, a non-null
## actor), so this is what refills the bar in the mana lesson. It stands still, takes blows (it rocks), never attacks and never dies (its
## health floors at 1 and refills). Grey stand-in drawn in code; lane Y dresses it (group r58t_trainer, meta kind = hollow; signal struck).

signal struck(by: Node)

const W: float = 18.0
const H: float = 44.0
const BODY: Color = Color("4a4a5a")
const EYE: Color = Color("8a9a7a")

var health: Health = Health.new()
var hurtbox: Hurtbox = Hurtbox.new()
var hits: int = 0
var _rock_f: int = 0


func _ready() -> void:
	add_to_group(&"r58t_trainer")
	add_to_group(&"r58t_grey")
	set_meta(&"kind", "hollow")
	set_meta(&"id", String(name))
	collision_layer = 0
	collision_mask = 0
	health.max_hp = 99
	health.refill_after_f = 30
	health.floor_hp = 1
	health.name = "Health"
	add_child(health)
	hurtbox.name = "Hurtbox"
	hurtbox.team = &"enemy"
	hurtbox.rect = Rect2(-W * 0.5, -H, W, H)
	hurtbox.layer_bit = Actor.L_ENEMY_HURT
	hurtbox.actor = self
	hurtbox.on_hit = _on_hit
	add_child(hurtbox)


func _on_hit(info: HitInfo) -> bool:
	if info.team != &"hero":
		return false
	hits += 1
	_rock_f = 8
	struck.emit(info.attacker)
	queue_redraw()
	return true


func _physics_process(_d: float) -> void:
	if _rock_f > 0:
		_rock_f -= 1
		queue_redraw()


func _draw() -> void:
	var lean: float = 1.0 if _rock_f > 4 else 0.0
	draw_rect(Rect2(-W * 0.5 + lean, -H, W, H), BODY)
	draw_rect(Rect2(-4.0 + lean, -H + 8.0, 2.0, 2.0), EYE)
	draw_rect(Rect2(2.0 + lean, -H + 8.0, 2.0, 2.0), EYE)
