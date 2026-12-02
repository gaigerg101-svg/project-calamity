extends "res://tools/r46f/bot_base.gd"
## Run 46 lane F: the BUTTON MASHER (the brief: "the masher must lose"). It walks at the leopard and holds attack, jumps now and then; it never dashes, never hooks,
## never parries, never reads a tell. If it wins, the fight is spam-able: that is a failed bar.


func _physics_process(_d: float) -> void:
	if not alive():
		return
	var b: Vector2 = boss.global_position
	hero.input.mouse_override = b + Vector2(0.0, -40.0)
	if boss.state == &"plea":
		walk_to(b.x - 40.0)
		press(&"attack_a", 2)
		apply_input()
		return
	walk_to(b.x, 20.0)
	press(&"attack_a", 2)
	if rng.randi() % 70 == 0 and hero.is_on_floor():
		press(&"jump", 12)
	apply_input()
