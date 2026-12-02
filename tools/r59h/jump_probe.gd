extends Node
## Run 59 lane H: a capture-free probe that JUMP TO > CAIRNSPIRE / CAIRNSPIRE HALL land in the arena as a player gets them (JumpTo.go, the real
## seam): the scene, his spot, the fight started (HALL) or the entrance waiting (mouth), 3 s of play with no SCRIPT ERROR (the wrapper greps).
##   python tools/godot_slot.py --timeout 120 -- --path . --resolution 640x360 --windowed --fixed-fps 60 --audio-driver Dummy res://tools/r59h/jump_probe.tscn -- --beat=cairnspire_r59_hall

var beat: String = "cairnspire_r59_hall"


func _ready() -> void:
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	SkillNodes.persist = false
	Beats.persist = false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--beat="):
			beat = a.substr(7)
	await get_tree().process_frame
	F2Tunables.clear_for_test()
	R59Arena.reset_for_test()
	R59Route.scene_handler = func(p: String) -> void: print("R59H JUMP scene -> %s" % p)
	get_tree().current_scene = null  # the probe is not the scene the jump replaces: it stays in the root and reads the arena after the change
	JumpTo.go(get_tree(), beat)
	for i: int in 200:
		await get_tree().physics_frame
	var sc: Node = get_tree().current_scene
	var room: R59Arena = sc as R59Arena
	if room == null:
		print("R59H JUMP FAIL %s: current scene %s" % [beat, sc.scene_file_path if sc != null else "none"])
		get_tree().quit(1)
		return
	print("R59H JUMP OK %s: scene %s, hero (%d, %d), boss started %s, west seal up %s, where %d" % [beat, room.scene_file_path, int(room.hero.global_position.x), int(room.hero.global_position.y), str(room.boss.started), str(room.west_up), R55Scope.where()])
	get_tree().quit(0)
