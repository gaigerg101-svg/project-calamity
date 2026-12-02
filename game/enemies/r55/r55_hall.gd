class_name R55Hall
extends RefCounted
## Run 55 lane N: the new enemy types' Enemy Hall entries (rooms/enemies/enemy_hall.gd asks here, inside its # R55N hunks): which key spawns
## which kind, its scene, the legend line. Every answer is empty unless R55Scope.new_enemies() (F2 WORLD > R55 NEW ENEMIES): row OFF = the Hall
## of Run 54 exactly (tests/r55_off_test.gd: the Hall identical with every R55 row ON except this lane's entries, which need a key press).

## kind id -> [key, scene, legend name]
const KINDS: Dictionary = {
	&"fencer_r54": [KEY_B, "res://game/enemies/r54/rime_fencer_r54.tscn", "FENCER"],
	&"cantor_r55": [KEY_N, "res://game/enemies/r55/rime_cantor_r55.tscn", "CANTOR"],
	&"sapper_r55": [KEY_M, "res://game/enemies/r55/wire_sapper_r55.tscn", "SAPPER"],
}


static func on() -> bool:
	return R55Scope.new_enemies()


## The scene of a new kind ("" = not one of ours, or the row is OFF).
static func scene(id: StringName) -> String:
	if not on() or not KINDS.has(id):
		return ""
	return String((KINDS[id] as Array)[1])


## The kind a key spawns (&"" = none, or the row is OFF).
static func kind_for_key(keycode: int) -> StringName:
	if not on():
		return &""
	for id: StringName in KINDS.keys():
		if int((KINDS[id] as Array)[0]) == keycode:
			return id
	return &""


## The legend's extra line ("" with the row OFF).
static func legend() -> String:
	if not on():
		return ""
	var out: String = ""
	for id: StringName in KINDS.keys():  # one line per kind: three on one line ran off the screen's right edge (the Hall per tick, 03:35)
		var row: Array = KINDS[id]
		out += "\nR55 %s %s" % [OS.get_keycode_string(int(row[0])), String(row[2])]
	return out
