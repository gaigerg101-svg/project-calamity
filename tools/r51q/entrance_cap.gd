extends Node
## Run 51 lane Q: the den's ENTRANCE cutscene per tick (the fight runner skips Beats, so the audit's other captures never saw it). JUMP TO snow_boss49 the
## game's way (JumpTo with a scene handler, as tools/r46f/r46f_fight.gd does), Beats NOT skipped, the R50 rows ON (as shipped), the hero left alone;
## the sibling Rec node (tools/r51q/audit_rec.gd, --audit_from=0) writes one shot and one log line per tick. Quits after --max_s seconds.
##   python tools/godot_slot.py --timeout 280 -- --fixed-fps 60 --path . res://tools/r51q/entrance_cap.tscn -- --max_s=32 --audit_dir=<abs dir> --audit_from=0

var max_s: float = 32.0


func _ready() -> void:
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	SkillNodes.persist = false
	Beats.persist = false
	HeroHud.card_seen = true
	var flags: Dictionary = {}
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--max_s="):
			max_s = float(a.substr(8))
		elif a.begins_with("--f2.") and a.contains("="):
			var kv: PackedStringArray = a.substr(5).split("=")
			flags[StringName(kv[0])] = kv[1] in ["on", "true", "1"]
	await get_tree().process_frame
	GameState.reset()
	F2Tunables.clear_for_test()
	F2Tunables.set_value(&"hero_body_new", DisplayServer.get_name() != "headless")
	Rimefang.register_f2()
	RimefangR46.register_r46()
	F2Tunables.set_value(RimefangR46.NEW_FIGHT_ROW, true)
	F2Tunables.set_value(RimefangR45.NEW_ROW, true)
	F2Tunables.register_r49()
	F2Tunables.set_value(F2Tunables.R49_DEN, true)
	F2Tunables.set_value(F2Tunables.R49_RIG_ANIM, F2Tunables.R49_RIG_ANIM_DEFAULT)
	F2Tunables.register_r50()
	F2Tunables.register_r51()
	for k: StringName in [F2Tunables.R50_TELEGRAPHS, F2Tunables.R50_FRAMES, F2Tunables.R50_NEW_ATTACKS]:
		F2Tunables.set_value(k, true)
	for k: StringName in flags.keys():
		F2Tunables.set_value(k, bool(flags[k]))
	F2Tunables.set_value(BossDeath.ROW, true)
	Rimefang.result_memory = &""
	Kit.force_active = 1
	Kit.reset_story()
	for k: StringName in [&"weapon", &"parry", &"ichor", &"tab", &"dash", &"double_jump", &"grapple"]:
		Kit.unlock(k)
	WalkFirst.force = -1
	(load("res://rooms/snow/boss46/arena46.gd") as GDScript).call(&"fresh_visit")
	JumpTo.scene_handler = func(path: String) -> void:
		var w: Node2D = (load(path) as PackedScene).instantiate() as Node2D
		w.name = "World"
		get_tree().root.add_child(w)
		get_tree().current_scene = w
	JumpTo.go(get_tree(), "snow_boss49")
	JumpTo.scene_handler = Callable()
	print("R51Q ENTRANCE jumped; beats playing=%s" % str(Beats.is_playing()))
	var n: int = int(max_s * 60.0)
	for i: int in n:
		await get_tree().physics_frame
		if i % 300 == 0:
			print("R51Q ENTRANCE t=%d beats=%s" % [i, str(Beats.is_playing())])
	get_tree().quit(0)
