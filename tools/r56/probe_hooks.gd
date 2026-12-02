extends SceneTree
## Run 56 lead: do the place hooks fire when the REAL scenes are entered by a scene change, with the rows ON? (R56Scope reads the tree's
## current scene inside a room's _ready: this probe checks that the scene is already current there.) Prints one R56PROBE line per scene.
##   python tools/godot_slot.py --timeout 180 -- --headless --path . -s res://tools/r56/probe_hooks.gd

const SCENES: Array[String] = ["res://rooms/story/home28.tscn", "res://rooms/story/town.tscn", "res://rooms/story/training.tscn", "res://rooms/forest/forest.tscn"]
const ROWS: Array[StringName] = [&"r56_tutorial", &"r56_ghost", &"r56_recap", &"r56_backgrounds", &"r56_anim", &"r56_assets"]


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	F2Tunables.clear_for_test()
	F2Tunables.register_r48()
	for id: StringName in ROWS:
		F2Tunables.set_value(id, true)
	for s: String in SCENES:
		R56Places.log.clear()
		change_scene_to_file(s)
		for i: int in 40:
			await process_frame
		print("R56PROBE %s where=%d place='%s' log=%s" % [s, R56Scope.where(), R56Scope.place(), str(R56Places.log)])
	F2Tunables.end_test()
	quit()
