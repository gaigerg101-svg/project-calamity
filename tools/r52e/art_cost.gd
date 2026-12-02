extends SceneTree
## Run 52 lane E: the first-use cost of every Snow / Forest enemy sheet: EnemyArt.get_for(id) timed with the R52 rows OFF (Run 51's sheet) and ON (the R52 sheet).
##   python tools/godot_slot.py --timeout 200 -- --headless --path . -s res://tools/r52e/art_cost.gd
## Prints: id  off_ms  on_ms  drawings_off  drawings_on. (The build is GDScript per-pixel work: _flash_of + _aura_of per drawing, so cost follows pixels.)

func _initialize() -> void:
	F2Tunables.persist = false
	F2Tunables.register_r52()
	var ids: Array[String] = []
	for f: String in DirAccess.get_files_at("res://data/enemies"):
		if f.begins_with("snow_") and f.ends_with(".json"):
			ids.append(f.get_basename())
	for f2: String in DirAccess.get_files_at("res://game/enemies/forest"):
		if f2.begins_with("forest_") and f2.ends_with(".json"):
			ids.append(f2.get_basename())
	ids.sort()
	for id: String in ids:
		var row: StringName = F2Tunables.R52_SNOW_ENEMIES if id.begins_with("snow_") else F2Tunables.R52_FOREST_ENEMIES
		var res: Array = []
		for on: bool in [false, true]:
			F2Tunables.set_value(row, on)
			EnemyArt._cache.clear()
			EnemyArt._r52_has.clear()
			var t0: int = Time.get_ticks_usec()
			var art: EnemyArt = EnemyArt.get_for(StringName(id), Color.WHITE)
			var ms: float = float(Time.get_ticks_usec() - t0) / 1000.0
			var n: int = 0
			for c: Variant in art.clips.values():
				n += ((c as Dictionary)["frames"] as Array).size()
			res.append([ms, n])
		print("ART_COST %-22s off %6.1f ms %3d dr   on %6.1f ms %3d dr" % [id, res[0][0], res[0][1], res[1][0], res[1][1]])
	quit()
