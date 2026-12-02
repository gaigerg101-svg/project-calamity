extends Node
## Run 28 F: the cost of EnemyArt.get_for (the frame / flash / aura textures built on first use) for the Forest's enemies and the Yard's.
##   python tools/godot_slot.py --timeout 90 -- --path . --windowed res://tools/r28/f_art_probe.tscn


func _ready() -> void:
	await get_tree().process_frame
	var ids: Array[StringName] = [&"forest_mawroot", &"forest_logroller", &"forest_rot_crow", &"forest_hanging_husk"]
	for id: StringName in Chain.room_types(0):
		ids.append(id)
	for id: StringName in ids:
		var t0: int = Time.get_ticks_usec()
		var a: EnemyArt = EnemyArt.get_for(id, Color.WHITE)
		var t1: int = Time.get_ticks_usec()
		var path: String = String(TrialsRoom.ENEMY_SCENES.get(id, ""))
		if path != "":
			load(path)
		print("R28F ART %s art=%.1f ms scene=%.1f ms ok=%s" % [id, (t1 - t0) / 1000.0, (Time.get_ticks_usec() - t1) / 1000.0, a.ok])
	get_tree().quit(0)
