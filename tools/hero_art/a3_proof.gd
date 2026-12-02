extends Node
## Night 02 A3 proof run (windowed, Movie Maker): the combat lab, the sword parry (a perfect one with the catch and the counter, then a
## whiff), then the magic parry (perfect, then a late one). The blows are delivered by code at known frames. Nothing is saved.
## python tools/hero_art/a3_proof.py  picks the stills out of the frames.

var _lab: Node
var _hero: Hero
var _f: int = 0
var _dummy: StrawDummy


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # the F2 menu pauses the tree; the script still counts frames
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.test_mode = true  # Run 59 flip: UI > R59 TITLE ON by default puts F1 / F2 / F3 behind TEST MODE; this tool presses them
	_lab = (load("res://rooms/combat/combat_lab.tscn") as PackedScene).instantiate()
	add_child(_lab)
	_hero = _lab.get_node("Hero") as Hero
	(_lab.get("turret") as TurretDummy).enabled = false
	_hero.combat.set_slot(&"a", &"ferrum")
	HeroHud.enabled = false


func _blow(kind: StringName, dmg: int) -> void:
	var info: HitInfo = HitInfo.new()
	info.damage = dmg
	info.kind = kind
	info.parryable = kind == &"gold"
	info.source_pos = _hero.global_position + Vector2(30.0, 0.0)
	info.contact = _hero.global_position + Vector2(14.0, -26.0)
	_hero.combat.hurtbox.receive(info)


func _tap(a: StringName) -> void:
	Input.action_press(a)
	get_tree().create_timer(0.02).timeout.connect(func() -> void: Input.action_release(a))


func _physics_process(_delta: float) -> void:
	_f += 1
	if _dummy == null:
		_dummy = StrawDummy.new()
		_dummy.position = _hero.position + Vector2(34.0, 0.0)
		_lab.add_child(_dummy)
	match _f:
		30:
			_tap(&"parry")
		33:
			_blow(&"gold", 1)  # perfect: guard frame 2
		50:
			_tap(&"attack_a")  # the counter
		120:
			_tap(&"parry")  # a whiff: guard-up, hold, lowering
		200:
			_hero.combat.set_slot(&"a", &"arcanum")
		210:
			_tap(&"parry")
		213:
			_blow(&"gold", 1)  # perfect: the ward, the catch
		260:
			_tap(&"parry")
		269:
			_blow(&"gold", 2)  # late: guard frame 9
		300:  # the F2 menu: the PARRY tab and the two-row tab strip
			var k: InputEventKey = InputEventKey.new()
			k.physical_keycode = KEY_F2
			k.keycode = KEY_F2
			k.pressed = true
			Input.parse_input_event(k)
		310:
			var k2: InputEventKey = InputEventKey.new()
			k2.physical_keycode = KEY_E  # next tab
			k2.keycode = KEY_E
			k2.pressed = true
			for i: int in 5:
				Input.parse_input_event(k2)
		350:
			get_tree().quit()
