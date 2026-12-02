extends Node
## Run 28 B: a capture-free probe of the arena's walkthrough hook: GOD + DAMAGE x10, the fight entered from the route (last_room ""),
## F2 R28 FOREST BOSS ON, the scene's bot_tick every tick. Prints "R28B WALKPROBE result=<r> kill_s=<s> to_card=<bool>".
##   python tools/godot_slot.py --timeout 200 -- --headless --fixed-fps 60 --path . res://tools/r28/b_walkprobe.tscn

const SCENE: String = "res://rooms/boss/forest_boss.tscn"


func _ready() -> void:
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	SkillNodes.persist = false
	Beats.persist = false
	HeroHud.card_seen = true
	await get_tree().process_frame
	CheatsPage.register_f2()
	Sapheart.register_f2()
	F2Tunables.set_value(CheatsPage.GOD, true)
	F2Tunables.set_value(CheatsPage.DAMAGE_X, 10.0)
	F2Tunables.set_value(Sapheart.SWITCH_ROW, true)
	GameState.reset()
	GameState.last_room = ""
	ForestRoute.log.append("boss")  # as ForestRoute.leave does on the road
	var r: Node2D = (load(SCENE) as PackedScene).instantiate() as Node2D
	r.name = "World"
	get_tree().root.add_child(r)
	get_tree().current_scene = r
	var boss: Sapheart = r.get(&"boss") as Sapheart
	print("R28B WALKPROBE from_route=%s" % str(r.get(&"from_route")))
	var kill_f: int = -1
	var left_scene: bool = false
	for f: int in 60 * 90:
		await get_tree().physics_frame
		if not is_instance_valid(r) or get_tree().current_scene != r:
			left_scene = true
			break
		r.call(&"bot_tick", null)
		if kill_f < 0 and boss.state in [&"kill", &"spare"]:
			kill_f = f
	print("R28B WALKPROBE result=%s kill_s=%.1f left_scene=%s moves=%d" % [String(GameState.sapheart_result), float(kill_f) / 60.0, str(left_scene),
		boss.move_log.size() if is_instance_valid(boss) else -1])
	get_tree().quit(0)
