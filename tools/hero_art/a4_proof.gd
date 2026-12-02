extends Node
## Night 02 A4 proof run (windowed, Movie Maker): the combat lab, each new weapon in turn with the pointer aimed up and ahead: the bow (tap, the
## charged plasma shot), the magic (tap, the charged beam), the daggers (the 3-hit string, the blink strike), the sword's dash slash, then the
## bow and dagger parries. Everything is injected input at known frames; nothing is saved. python tools/hero_art/a4_proof.py picks the stills.

var _lab: Node
var _hero: Hero
var _f: int = 0
var _aim: Vector2 = Vector2(110.0, -30.0)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.test_mode = true  # Run 59 flip: UI > R59 TITLE ON by default puts F1 / F2 / F3 behind TEST MODE; this tool presses them
	HeroHud.enabled = false  # before the hero exists: no key card over the stills
	_lab = (load("res://rooms/combat/combat_lab.tscn") as PackedScene).instantiate()
	add_child(_lab)
	_hero = _lab.get_node("Hero") as Hero
	(_lab.get("turret") as TurretDummy).enabled = false
	_lab.call("apply_tape", {"walker": false, "straw_a_x": 118.0, "straw_b_x": 180.0, "dummy_hp": 100000})
	_hero.position = Vector2(60.0, 320.0)
	HeroCombat.showcase_only = false
	F2Tunables.set_value(&"mana_regen", 60.0)


func _press(a: StringName, frames: int) -> void:
	Input.action_press(a)
	get_tree().create_timer(float(frames) / 60.0).timeout.connect(func() -> void: Input.action_release(a))


func _blow(dmg: int) -> void:
	var info: HitInfo = HitInfo.new()
	info.damage = dmg
	info.kind = &"gold"
	info.parryable = true
	info.source_pos = _hero.global_position + Vector2(30.0, 0.0)
	info.contact = _hero.global_position + Vector2(14.0, -26.0)
	_hero.combat.hurtbox.receive(info)


func _physics_process(_delta: float) -> void:
	_f += 1
	var sp: Vector2 = _hero.get_global_transform_with_canvas().origin  # where he is on screen (the camera follows him): the stills crop around it
	print("HEROPOS %d %.1f %.1f" % [_f, sp.x, sp.y])
	_hero.input.mouse_override = _hero.global_position + InputSampler.CHEST + _aim
	match _f:
		10:
			_hero.combat.set_slot(&"a", &"sagitta")
		20:
			_press(&"attack_a", 2)  # a bow tap: raise, draw, loose
		70:
			_press(&"attack_b", 40)  # the charged plasma shot: charge motes, then the release
		140:
			_hero.combat.set_slot(&"a", &"arcanum")
		150:
			_press(&"attack_a", 2)
		190:
			_press(&"attack_b", 40)  # the charged beam
		260:
			_hero.combat.set_slot(&"a", &"umbra")
			_aim = Vector2(40.0, -6.0)
		270:
			_press(&"attack_a", 60)  # the 3-hit string
		370:
			_aim = Vector2(120.0, -10.0)
		375:
			_press(&"attack_b", 2)  # the blink strike
		440:
			_hero.combat.set_slot(&"a", &"ferrum")
		445:
			_press(&"dash", 2)
		448:
			_press(&"attack_b", 2)  # the sword's right click: dash and cut
		520:
			_hero.combat.set_slot(&"a", &"sagitta")
			_hero.position = Vector2(60.0, 320.0)
		530:
			_press(&"parry", 2)
		533:
			_blow(1)  # a perfect parry with the bow
		590:
			_hero.combat.set_slot(&"a", &"umbra")
		600:
			_press(&"parry", 2)
		603:
			_blow(1)  # a perfect parry with the daggers
		660:  # the weapon put away while he moves, then attacks over the legs: run, jump and fall with each weapon
			_hero.global_position = Vector2(40.0, 320.0)
			_hero.velocity = Vector2.ZERO
			_hero.combat.set_slot(&"a", &"sagitta")
			_aim = Vector2(100.0, -50.0)
			Input.action_press(&"move_right")
		700:
			_press(&"attack_a", 30)  # shooting while running
		760:
			Input.action_release(&"move_right")
			_press(&"jump", 20)
		770:
			_press(&"attack_a", 2)  # in the air: rise, apex, fall
		800:
			_hero.global_position = Vector2(40.0, 320.0)
			_hero.combat.set_slot(&"a", &"umbra")
			Input.action_press(&"move_right")
		830:
			_press(&"attack_a", 40)  # daggers while running
		890:
			Input.action_release(&"move_right")
			_press(&"jump", 20)
		900:
			_press(&"attack_a", 30)  # daggers in the air
		960:
			_hero.global_position = Vector2(40.0, 320.0)
			_hero.combat.set_slot(&"a", &"arcanum")
			Input.action_press(&"move_right")
		990:
			_press(&"attack_a", 40)  # magic while running
		1050:
			Input.action_release(&"move_right")
		1060:
			_hero.global_position = Vector2(60.0, 320.0)
			_hero.velocity = Vector2.ZERO
			_hero.combat.set_slot(&"a", &"arcanum")
			_aim = Vector2(100.0, -10.0)
		1080:
			_press(&"parry", 2)
		1083:
			_blow(1)  # a perfect parry with the magic: the gold-edged ward
		1140:  # the F2 menu on the SPECIALS tab (the new rows)
			var k: InputEventKey = InputEventKey.new()
			k.physical_keycode = KEY_F2
			k.keycode = KEY_F2
			k.pressed = true
			Input.parse_input_event(k)
		1150:
			var k2: InputEventKey = InputEventKey.new()
			k2.physical_keycode = KEY_Q  # previous tab: the last registered tab is the SPECIALS one
			k2.keycode = KEY_Q
			k2.pressed = true
			Input.parse_input_event(k2)
		1190:
			get_tree().quit()
