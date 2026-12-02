class_name R38Wings
extends RefCounted
## Run 38 lane U, item 3 (GG 20 Nov: "why do wings look so bad and clip into ground"): F2 AIR > R38 WINGS. The Seraph wings as TWO wings that read as wings (a wider feather fan, the far wing
## opened as a V), the joint at the shoulder blades, and the FOLD TUCKED UP behind the shoulders (Run 36's fold hung straight down and its tip went through the floor; so did the landing
## drawing). Drawn by tools/r38u/wings.py into assets/gear_r38/seraph_wings_pale_r38.png + data/anim/hero_pl/gear/<sprite>_r38.json (the same cells as Run 36's: rise, spread, land,
## dash, fold, glide; 10 flap drawings). PaperDoll stashes the sheet beside Run 36's and Run 35's and swaps it when the row is ON. Flight numbers are untouched (CLAUDE.md "Movement").
## ON needs R36 WINGS ON too (the beat, the body pull and the light are Run 36's). OFF = Run 37 exactly.

const ROW: StringName = &"r38u_wings"


static func register_f2() -> void:
	if F2Tunables.has(ROW):
		return
	F2Tunables.add_toggle("AIR", ROW, "R38 WINGS",
		"ON (Run 38, GG 20 Nov: \"why do wings look so bad and clip into ground\"): the Seraph wings are two wings (a wider feather fan, the far wing opened as a V) joined at the shoulder blades; on the ground, running and after a landing they are folded and tucked UP behind his shoulders, never through the floor. The beat, the glide and the flight numbers are Run 36's (needs R36 WINGS ON). OFF: Run 37's wings", true)


static func on() -> bool:
	return F2Tunables.has(ROW) and F2Tunables.get_b(ROW, true) and R36Kit.wings_on()


## PaperDoll's hook: puts the r38 sheet beside the r35 / r36 ones in the layer (L["r38"]); a sheet that does not exist leaves the layer as it was.
static func stash(L: Dictionary, spr_name: String) -> void:
	var path: String = PaperDoll.GEAR_DIR + spr_name + "_r38.json"
	if not FileAccess.file_exists(path):
		return
	var info: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not info is Dictionary:
		return
	var d: Dictionary = info as Dictionary
	var tex: Texture2D = load(String(d.get("png", ""))) as Texture2D
	if tex == null:
		return
	var cell: Array = d.get("cell", [tex.get_width(), tex.get_height()]) as Array
	var root: Array = d.get("root", [0, 0]) as Array
	var an: Dictionary = (d.get("anims", {}) as Dictionary).duplicate(true)
	an["cells"] = d.get("cells", {})
	var so: Array = d.get("socket_offset", [0, 0]) as Array
	L["r38"] = {"tex": tex, "cell": Vector2i(int(cell[0]), int(cell[1])), "root": Vector2i(int(root[0]), int(root[1])), "anims": an, "bob": d.get("bob", []), "so": Vector2(float(so[0]), float(so[1]))}


## The lowest opaque row of drawing `cell_i` of a layer (px from the cell's top, -1 = none): the test reads it against the feet line.
static func lowest_row(tex: Texture2D, cell: Vector2i, cell_i: int) -> int:
	var img: Image = tex.get_image()
	var low: int = -1
	for y: int in cell.y:
		for x: int in cell.x:
			if img.get_pixel(cell_i * cell.x + x, y).a > 0.0:
				low = y
	return low
