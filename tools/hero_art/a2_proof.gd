extends Node
## Night 02 A2 proof run (windowed, Movie Maker): the combat lab with the HUD, the first-room key card, a right-click special, a hold that
## runs the mana dry (the bar flashes), the skill tree screen and the F2 KEYS tab. Nothing is saved (F2Tunables.persist is off).
## python tools/hero_art/a2_proof.py  picks the stills out of the frames.

var _lab: Node
var _hero: Hero
var _hud: HeroHud
var _f: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # the skill screen and the F2 menu pause the tree; the script still counts frames
	F2Tunables.persist = false
	_lab = (load("res://rooms/combat/combat_lab.tscn") as PackedScene).instantiate()
	add_child(_lab)
	_hero = _lab.get_node("Hero") as Hero
	(_lab.get("turret") as TurretDummy).enabled = false
	_hero.combat.set_slot(&"a", &"ferrum")  # the saved playtest weapon may be anything
	_hero.combat.mana = 100.0


func _physics_process(_delta: float) -> void:
	_f += 1
	if _hud == null:
		_hud = _hero.get_node_or_null("HeroHud") as HeroHud
	match _f:
		200:  # any key closes the card after three seconds
			var k: InputEventKey = InputEventKey.new()
			k.physical_keycode = KEY_A
			k.pressed = true
			if _hud != null:
				_hud._input(k)
		215:
			_hero.facing = 1
			_hero.input.mouse_override = _hero.global_position + Vector2(120.0, -28.0)
			Input.action_press(&"attack_b")
		218:
			Input.action_release(&"attack_b")
		290:
			Input.action_press(&"attack_a")  # hold: three free swings, then each repeat costs
		300:
			_hero.combat.mana = 6.0  # nearly dry: the next paid repeat is refused and the bar flashes
		420:
			Input.action_release(&"attack_a")
		440:
			if _hud != null:
				F2Tunables.set_value(SkillTree.ALL_ID, false)
				SkillTree.unlock(&"grapple")
				SkillTree.unlock(&"ferrum_special")
				_hud.screen.open()
		600:
			if _hud != null:
				_hud.screen.close()
				F2Tunables.set_value(SkillTree.ALL_ID, true)
			var menu: PlaytestMenu = _lab.get_node("UI/PlaytestMenu") as PlaytestMenu
			if menu != null:
				menu.set_open(true)
				menu.set_tab(PlaytestMenu.REG_BASE + menu.registered_tabs().find("KEYS"))
		700:
			var menu2: PlaytestMenu = _lab.get_node("UI/PlaytestMenu") as PlaytestMenu
			if menu2 != null:
				menu2.set_tab(PlaytestMenu.REG_BASE + menu2.registered_tabs().find("MANA"))
		790:
			get_tree().quit()
