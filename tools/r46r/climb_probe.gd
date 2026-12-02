extends Node
## Run 46 lane R: a capture-free probe of the walk's climb through the frozen shaft (Run 22 lesson 3): headless, the hero invulnerable, the room's own
## bot_tick driving (the fight bot while he stands in the fight's segment, the climber when the phase is above him). The phases are forced on a clock
## (phase 2 at --p2 ticks, 3 at --p3) as F's breaks would; prints one line per event and a summary: reached ticks, assists, falls, the collapses.
##   python tools/godot_slot.py --timeout 200 -- --headless --path . res://tools/r46r/climb_probe.tscn -- [--p2=240] [--p3=1500] [--max=3000]

var p2: int = 240
var p3: int = 1500
var max_t: int = 3000
var _room: Arena46 = null
var _t: int = 0
var _reach: Dictionary = {}
var _falls: int = 0
var _last_hp: int = -1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	SkillNodes.persist = false
	Beats.persist = false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--p2="):
			p2 = int(a.substr(5))
		elif a.begins_with("--p3="):
			p3 = int(a.substr(5))
		elif a.begins_with("--max="):
			max_t = int(a.substr(6))
	await get_tree().process_frame
	HeroHud.card_seen = true
	Arena46.fresh_visit()
	if get_tree().current_scene == self:
		get_tree().current_scene = null
	JumpTo.go(get_tree(), "snow_boss46")  # the same seam as the walk's and GG's JUMP TO: the kit, the grapple's gates, the scene
	for _i: int in 10:
		await get_tree().process_frame
		if get_tree().current_scene is Arena46:
			break
	_room = get_tree().current_scene as Arena46
	if _room != null:
		SkillTree.unlock_relic(&"line")  # the Leviathan Line, as a player at the Snow boss owns it (the walk's save has it; a bare probe does not)
		_room.hero.relics.set_on(&"line", true)
		print("probe: grapple enabled %s, relics %s, unlocked %s, kit %s, chain gates %s, free %s" % [str(_room.hero.grapple.enabled()), str(_room.hero.relics), str(Progression.unlocked(&"grapple")), str(Kit.has(&"grapple")), str(Chain.gates()), str(Progression.free_mode())])
	Events.hero_hazard.connect(func(_p: Vector2, _d: int) -> void:
		_falls += 1
		print("t=%d FALL (hazard) at reached %d phase %d" % [_t, _room.reached, _room.phase]))


func _physics_process(_d: float) -> void:
	if _room == null or not is_instance_valid(_room):
		return
	_t += 1
	_room.hero.invulnerable = true
	_room.bot_tick(null)
	if _t == p2:
		_room.set_phase(2)
		print("t=%d set_phase(2)" % _t)
	if _t == p3:
		_room.set_phase(3)
		print("t=%d set_phase(3)" % _t)
	if not _reach.has(_room.reached):
		_reach[_room.reached] = _t
		print("t=%d reached %d at (%d, %d)" % [_t, _room.reached, int(_room.hero.global_position.x), int(_room.hero.global_position.y)])
	if _t >= max_t or _room.reached >= 3 and _t > p3 + 200:
		var cb: Node = _room.get(&"_climber") as Node
		var assists: int = int(cb.get(&"assists")) if cb != null else -1
		var clog: Array = cb.get(&"log") as Array if cb != null else []
		print("CLIMB PROBE: reached %s, assists %d, falls %d, broken %s, climber log %s" % [str(_reach), assists, _falls, str(_room.broken.keys()), str(clog)])
		for a: StringName in [&"move_left", &"move_right", &"jump", &"grapple", &"dash", &"attack_a"]:
			Input.action_release(a)
		get_tree().quit(0)
