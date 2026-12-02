extends Node
## Run 64 R (the release's second start): on a COPY of his user folder (release.py start ... gg copies it; here godot_slot's own user folder
## holds the copy), what the game reads at launch: the f2 file's version, SAVE_VERSION, the migrated rows, the two R64 rows and how many R63
## rows are ON, the weapon in his loadout. Windowed (headless runs never read the f2 file). Prints R64R_SAVE lines, quits.
##   python tools/godot_slot.py --timeout 120 -- --path . --audio-driver Dummy --windowed --resolution 640x360 res://tools/r64r/save_probe.tscn

var _t: int = 0


func _process(_d: float) -> void:
	_t += 1
	if _t != 30:
		return
	print("R64R_SAVE loaded_version=%d SAVE_VERSION=%d migrated=%d" % [F2Tunables.loaded_version, F2Tunables.SAVE_VERSION, F2Tunables.migrated.size()])
	for r: StringName in R64Scope.ROWS:
		print("R64R_SAVE row %s = %s (default %s)" % [r, str(F2Tunables.value(r)), str(F2Tunables.row(r).get("default", "?"))])
	var on: int = 0
	for r3: StringName in R63Scope.ROWS:
		var v: Variant = F2Tunables.value(r3)
		if v is bool and v:
			on += 1
	print("R64R_SAVE r63_rows_on=%d of %d" % [on, R63Scope.ROWS.size()])
	print("R64R_SAVE loadout_weapon=%s" % str(Loadout.weapon))
	get_tree().quit()
