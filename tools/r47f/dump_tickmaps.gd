extends Node
## Run 47 lane F: what the GAME plays. For every contract move (DesireMoves.moves()) and three tempos, the drawing of every tick as DesireFinale.move_tickmap lays it
## out (the stretch / cut / ext rule included, with the F2 DESIRE > R47 FLUID rows as the command line sets them: `-- --f2.r47f_fluid_hall=on ...`), its hitbox rects
## and its segments. tools/r47f/clip_check.py reads this file as `--tickmaps=`; the lead's census reads the walk's own log instead.
##   godot ... res://tools/r47f/dump_tickmaps.tscn -- --out=<file.json>
## Tempos: "base" (the contract as drawn), "long" (a held pose a beat longer: extra_w 14), "cut" (the recovery cut to a 10 tick link).

const TEMPOS: Dictionary = {"base": [-1, -1, 0], "long": [-1, -1, 14], "cut": [10, -1, 0]}


func _ready() -> void:
	var out_path: String = "user://tests/r47_tickmaps.json"
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_path = a.trim_prefix("--out=")
		elif a.begins_with("--r47dir="):
			DesireVisual.r47_dir = a.trim_prefix("--r47dir=")  # a fixture extension for the tool's own test
	DesireVisual.load_assets()
	DesireVisual.r47_refresh()
	var f: DesireFinale = DesireFinale.new()
	var rows: Dictionary = {}
	for id: StringName in DesireMoves.moves():
		for tempo: String in TEMPOS:
			var t: Array = TEMPOS[tempo] as Array
			var mv: Dictionary = DesireMoves.resolve(id, int(t[0]), int(t[1]), int(t[2]))
			if mv.is_empty() or not mv.has("segs"):
				continue
			var map: PackedInt32Array = f.move_tickmap(mv)
			var rects: Array = []
			for r_var: Variant in (mv.get("rects", []) as Array):
				var r: Dictionary = r_var
				var rc: Rect2 = r["rect"] as Rect2
				rects.append({"from": int(r["from"]), "to": int(r["to"]), "rect": [rc.position.x, rc.position.y, rc.size.x, rc.size.y]})
			var segs: Array = []
			for s_var: Variant in (mv["segs"] as Array):
				var s: Dictionary = s_var
				segs.append({"clip": String(s["clip"]), "ticks": int(s["ticks"]), "base_ticks": int(s["base_ticks"]), "hold_from": int(s["hold_from"]), "hold_to": int(s["hold_to"])})
			rows["%s/%s" % [String(id), tempo]] = {"total": int(mv["total"]), "map": Array(map), "rects": rects, "segs": segs, "hit_on": int(mv.get("hit_on", -1)), "hit_off": int(mv.get("hit_off", -1))}
	var meta: Dictionary = DesireVisual.meta()
	var res: Dictionary = {"base": 910, "phases": DesireVisual.x_phases, "frames": (meta.get("frame_names", []) as Array).size(), "rows": rows}
	DirAccess.make_dir_recursive_absolute(out_path.get_base_dir())
	var fa: FileAccess = FileAccess.open(out_path, FileAccess.WRITE)
	fa.store_string(JSON.stringify(res))
	fa.close()
	print("DUMP_TICKMAPS ", rows.size(), " rows -> ", out_path)
	f.free()
	get_tree().quit()
