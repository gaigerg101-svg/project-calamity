class_name Health
extends Node
## Hit points for anything that can be killed. Lab dummies use `refill_after_f` so they never die.

signal damaged(amount: int, hp_left: int)
signal died()

@export var max_hp: int = 10
@export var refill_after_f: int = 0  ## > 0: back to full this many ticks after the last hit (lab dummies)
var hp: int = 10
var total_damage: int = 0
var last_hit_tick: int = -1
var invulnerable: bool = false
@export var floor_hp: int = 0  ## 1 = can never be killed (lab dummies)

var _ticks: int = 0


func _ready() -> void:
	hp = max_hp


func _physics_process(_delta: float) -> void:
	_ticks += 1
	if refill_after_f > 0 and hp < max_hp and last_hit_tick >= 0 and _ticks - last_hit_tick >= refill_after_f:
		hp = max_hp


func is_dead() -> bool:
	return hp <= 0


## Returns the damage actually taken (0 when invulnerable or already dead).
func take(amount: int) -> int:
	if invulnerable or hp <= 0 or amount <= 0:
		return 0
	var dealt: int = mini(amount, hp - floor_hp)
	if dealt <= 0:
		return 0
	hp -= dealt
	total_damage += dealt
	last_hit_tick = _ticks
	damaged.emit(dealt, hp)
	if hp <= 0:
		died.emit()
	return dealt


func heal(amount: int) -> void:
	hp = mini(max_hp, hp + amount)
