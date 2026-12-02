extends Node
## Run 03 A1 proof run (windowed, Movie Maker): the combat lab, Morcant with the Bottled Sigh and the Ichor wings. Scripted input at known
## frames: a jump (leaning forward) with a double jump, the glide, a dive, the dash with each F2 DASH FX variant (on the ground, then
## in the air), then the awakening stages 0 to 6 on the F2 slider and the flash when the game's awakening grows.
## Nothing is saved. python tools/hero_art/r3a1_proof.py picks the stills.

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
	_lab.call("apply_tape", {"walker": false, "straw_a_x": 450.0, "straw_b_x": 560.0, "dummy_hp": 100000})
	_hero.position = Vector2(60.0, 320.0)
	HeroCombat.showcase_only = false
	_hero.awakened = false  # the lab starts him awakened: the proof starts at stage 0
	_hero.relics.set_from(["sigh", "wings"])
	_hero.combat.set_slot(&"a", &"ferrum")


func _press(a: StringName, frames: int) -> void:
	Input.action_press(a)
	get_tree().create_timer(float(frames) / 60.0).timeout.connect(func() -> void: Input.action_release(a))


func _stand(x: float, y: float) -> void:
	_hero.global_position = Vector2(x, y)
	_hero.velocity = Vector2.ZERO
	_hero.set_state(&"idle" if y > 300.0 else &"air")


func _physics_process(_delta: float) -> void:
	_f += 1
	var sp: Vector2 = _hero.get_global_transform_with_canvas().origin
	print("HEROPOS %d %.1f %.1f" % [_f, sp.x, sp.y])
	if _f % 60 == 1:
		var rv: HeroRigVisual = _hero.visual as HeroRigVisual
		print("STAGE %d look %d awakened %s awakening %d f2 %s" % [_f, rv.look_stage, str(_hero.awakened), GameState.awakening, str(F2Tunables.get_f(&"r3_awaken", -1.0))])
	_hero.input.mouse_override = _hero.global_position + InputSampler.CHEST + Vector2(110.0, -20.0)
	match _f:
		# ---- the jump: forward lean, a double jump at the top, the glide, the dive
		20:
			Input.action_press(&"jump")
			Input.action_press(&"move_right")
		40:
			Input.action_release(&"jump")
		50:
			_press(&"jump", 2)  # the double jump
		84:
			Input.action_press(&"jump")  # held while falling: the glide
		150:
			Input.action_release(&"jump")
			Input.action_release(&"move_right")
		170:
			_stand(200.0, 120.0)
			Input.action_press(&"move_down")  # the dive
		215:
			Input.action_release(&"move_down")
		# ---- the dash, variant 1, 2, 3 on the ground, then variant 1 and 3 in the air
		240:
			F2Tunables.set_value(&"r3_dash_fx", 1)
			_stand(40.0, 320.0)
			Input.action_press(&"move_right")
		246:
			_press(&"dash", 2)
		270:
			Input.action_release(&"move_right")
		300:
			F2Tunables.set_value(&"r3_dash_fx", 2)
			_stand(40.0, 320.0)
			Input.action_press(&"move_right")
		306:
			_press(&"dash", 2)
		330:
			Input.action_release(&"move_right")
		360:
			F2Tunables.set_value(&"r3_dash_fx", 3)
			_stand(40.0, 320.0)
			Input.action_press(&"move_right")
		366:
			_press(&"dash", 2)
		390:
			Input.action_release(&"move_right")
		420:
			F2Tunables.set_value(&"r3_dash_fx", 1)
			_stand(40.0, 200.0)
			Input.action_press(&"move_right")
		426:
			_press(&"dash", 2)
		450:
			Input.action_release(&"move_right")
		# ---- the awakening: the slider 0..6 on the idle hero, then the game's awakening grows (the flash and the halo)
		480:
			_stand(220.0, 320.0)
			F2Tunables.set_value(&"r3_dash_fx", 0)
		490:
			F2Tunables.set_value(&"r3_awaken", 1.0)
		550:
			F2Tunables.set_value(&"r3_awaken", 2.0)
		610:
			F2Tunables.set_value(&"r3_awaken", 3.0)
		670:
			F2Tunables.set_value(&"r3_awaken", 4.0)
		730:
			F2Tunables.set_value(&"r3_awaken", 5.0)
		790:
			F2Tunables.set_value(&"r3_awaken", 6.0)
		850:
			F2Tunables.set_value(&"r3_awaken", 0.0)
			GameState.awakening = 3
		880:
			GameState.awaken(1)
		940:
			GameState.awakening = 0
		# ---- an air swing over the new air legs: the legs keep following the jump, the upper body swings at the mouse
		950:
			_stand(200.0, 320.0)
			Input.action_press(&"jump")
		972:
			Input.action_release(&"jump")
		986:
			_press(&"attack_a", 3)
		1060:
			get_tree().quit()
