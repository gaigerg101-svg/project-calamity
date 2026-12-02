extends Node
## Night 02 A5 proof run (windowed, Movie Maker): the combat lab with a ceiling block over the hero. The wings' glide (jump held while falling),
## the grapple swing (hook the ceiling up and to the side, pump left and right, let go), then the daggers' dash-through and dive stab.
## Everything is injected input at known frames; nothing is saved. python tools/hero_art/a5_proof.py picks the stills.

var _lab: Node
var _hero: Hero
var _f: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	F2Tunables.persist = false
	HeroHud.enabled = false
	_lab = (load("res://rooms/combat/combat_lab.tscn") as PackedScene).instantiate()
	add_child(_lab)
	_hero = _lab.get_node("Hero") as Hero
	(_lab.get("turret") as TurretDummy).enabled = false
	_lab.call("apply_tape", {"walker": false, "straw_a_x": 150.0, "straw_b_x": 400.0, "dummy_hp": 100000})
	_lab.call("_block", Rect2(0, 174, 320, 16), false)  # a ceiling: its underside is the hook's anchor (y 190)
	_hero.position = Vector2(60.0, 320.0)
	HeroCombat.showcase_only = false
	F2Tunables.set_value(&"mana_regen", 60.0)
	_hero.relics.set_from(["wings", "line"])
	_hero.combat.set_slot(&"a", &"umbra")


func _press(a: StringName, frames: int) -> void:
	Input.action_press(a)
	get_tree().create_timer(float(frames) / 60.0).timeout.connect(func() -> void: Input.action_release(a))


func _physics_process(_delta: float) -> void:
	_f += 1
	var sp: Vector2 = _hero.get_global_transform_with_canvas().origin
	print("HEROPOS %d %.1f %.1f" % [_f, sp.x, sp.y])
	_hero.input.mouse_override = _hero.global_position + InputSampler.CHEST + Vector2(110.0, -20.0)
	match _f:
		20:  # the glide: up in the air, falling, jump held after the coyote window
			_hero.global_position = Vector2(40.0, 130.0)
			_hero.velocity = Vector2.ZERO
			_hero.set_state(&"air")
		45:
			Input.action_press(&"jump")
			Input.action_press(&"move_right")
		170:
			Input.action_release(&"jump")
			Input.action_release(&"move_right")
		260:  # the swing: stand under the ceiling, hook up and to the right
			_hero.global_position = Vector2(100.0, 320.0)
			_hero.velocity = Vector2.ZERO
			_hero.set_state(&"idle")
			_hero.grapple.aim_point = Vector2(170.0, 192.0)
		270:
			_press(&"grapple", 2)
		330:
			Input.action_press(&"move_right")  # pump
		370:
			Input.action_release(&"move_right")
			Input.action_press(&"move_left")
		410:
			Input.action_release(&"move_left")
			Input.action_press(&"move_right")
		450:
			Input.action_release(&"move_right")
			_press(&"jump", 2)  # let go
		520:  # the daggers' dash-through
			_hero.global_position = Vector2(40.0, 320.0)
			_hero.velocity = Vector2.ZERO
			_hero.set_state(&"idle")
			Input.action_press(&"move_right")
		530:
			_press(&"dash", 2)
		533:
			_press(&"attack_a", 2)
		580:
			Input.action_release(&"move_right")
		600:  # the dive stab onto the dummy
			_hero.global_position = Vector2(150.0, 96.0)
			_hero.velocity = Vector2(0.0, 300.0)
			_hero.set_state(&"air")
			Input.action_press(&"move_down")
		602:
			_press(&"attack_a", 2)
		640:
			Input.action_release(&"move_down")
		680:
			get_tree().quit()
