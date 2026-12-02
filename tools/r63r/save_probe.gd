extends Node
## Run 63 R (step 4): on a COPY of his user folder, what the game reads at launch: the f2 file's version, the 15 R63 rows, the weapon in his
## loadout and whether the three weapons are his (R63Weapons.owns). Windowed (headless runs never read the f2 file). Prints R63R_SAVE lines, quits.
##   python tools/godot_slot.py --timeout 120 -- --path . --audio-driver Dummy --windowed --resolution 640x360 res://tools/r63r/save_probe.tscn

var _t: int = 0


func _process(_d: float) -> void:
	_t += 1
	if _t != 30:
		return
	print("R63R_SAVE loaded_version=%d SAVE_VERSION=%d migrated=%d" % [F2Tunables.loaded_version, F2Tunables.SAVE_VERSION, F2Tunables.migrated.size()])
	var on: int = 0
	for r: StringName in R63Scope.ROWS:
		var v: Variant = F2Tunables.value(r)
		print("R63R_SAVE row %s = %s" % [r, str(v)])
		if v is bool and v:
			on += 1
	print("R63R_SAVE rows_on=%d of %d" % [on, R63Scope.ROWS.size()])
	print("R63R_SAVE loadout_weapon=%s" % str(Loadout.weapon))
	for w: StringName in R63Weapons.WEAPONS:
		print("R63R_SAVE owns %s = %s (progression %s)" % [w, str(R63Weapons.owns(w)), str(Progression.unlocked(w))])
	get_tree().quit()
