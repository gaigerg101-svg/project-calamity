extends "res://tools/r46r/entrance_probe.gd"
## Run 49 lane A: the entrance, watched, in the DEN (the shaft's probe, `_load` swapped for the den scene). Same arguments:
##   python tools/godot_slot.py --timeout 200 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r49a/den_entrance_probe.tscn -- --out=<abs dir> [--every=30] [--skip_at=300] [--retry=1]


func _load() -> void:
	_visit += 1
	Arena46.register_f2()
	if get_tree().current_scene == self:
		get_tree().current_scene = null
	_start_t = _t
	_room = null
	get_tree().change_scene_to_packed(load(Arena49.SCENE_DEN) as PackedScene)
	await get_tree().process_frame
	await get_tree().process_frame
	_room = get_tree().current_scene
