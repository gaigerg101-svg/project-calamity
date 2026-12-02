class_name LookLayers
extends RefCounted
## Run 36 lane L item 2 (docs/goal36/LIGHT_RULES.md L5): the Forest's and the Deep's front band. F2 WORLD > R36 LAYERS (ON): the foreground strip (the layer
## that scrolls at 1.5 and passes in front of the hero) is art/arenas/forest/fg_r36.png: dark leaf blades and hanging vines along the top of the view with
## gaps of 260-520 px between clumps, a thin strand now and then that reaches the hero's head (a moment, never a wall), made by tools/r36/l_make_fg.py.
## Run 30's clean-up left fg_r30.png empty, so the Forest had no front band at all. OFF = Run 35 (the empty strip).

const ROW: StringName = &"r36l_layers"
const FG_PATH: String = "res://art/arenas/forest/fg_r36.png"


static func register_f2() -> void:
	if F2Tunables.has(ROW):
		return
	F2Tunables.add_toggle("WORLD", ROW, "R36 LAYERS",
		"ON (Run 36 L, GG 19 Nov: 'layering everywhere'): the Forest and the Deep get a front band: dark leaf blades and hanging vines along the top of the view that scroll faster than the hero and sometimes pass in front of him (never a wall, a thin strand at his head height now and then). OFF: Run 35 (the front strip was empty)", true)


static func on() -> bool:
	return F2Tunables.has(ROW) and F2Tunables.get_b(ROW, true)


const ROAD_FG_PATH: String = "res://art/arenas/road/fg_r36.png"


## The picture a story space's layer uses: the Gorge Road's front band (a 2176 px plate = a 1.2x parallax in its 1920 px room) while the row is on, else `path` unchanged.
static func story_override(space_id: String, layer: String, path: String) -> String:
	if space_id == "road" and layer == "fg" and on() and ResourceLoader.exists(ROAD_FG_PATH):
		return ROAD_FG_PATH
	return path


## The picture a resident strip uses: the new front band for "fg" while the row is on, else `path` unchanged.
static func fg_override(id: String, path: String) -> String:
	if id == "fg" and on() and ResourceLoader.exists(FG_PATH):
		return FG_PATH
	return path
