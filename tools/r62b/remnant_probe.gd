extends RefCounted
## Run 62 B (BOSSES > R62 BOSS ENDS): a READ-ONLY walk probe (`walkthrough.py ... --probe=res://tools/r62b/remnant_probe.gd`, windowed) that films
## each remnant in game: 40 ticks after R62BRemnant leaves one, the whole 640x360 frame is saved (sRGB, 1x) as <R62B_OUT>/<boss>_1x.png, and one
## walk note "R62B REMNANT {...}" names where it lies. It never drives.

var walk: Node = null
var _seen: int = 0
var _due: int = -1
var _t: int = 0
var _out: String = ""


func attach(w: Node) -> void:
	walk = w
	_out = OS.get_environment("R62B_OUT")
	if _out == "":
		_out = "user://r62b_remnants"
	DirAccess.make_dir_recursive_absolute(_out)


func tick(_scene: Node) -> void:
	_t += 1
	if R62BRemnant.placed.size() > _seen:
		_seen = R62BRemnant.placed.size()
		_due = _t + 40
	if _due > 0 and _t >= _due:
		_due = -1
		var r: Dictionary = R62BRemnant.placed.back() as Dictionary
		var img: Image = walk.get_viewport().get_texture().get_image()
		if img != null:
			img.convert(Image.FORMAT_RGBA8)
			img.linear_to_srgb()  # the 2D buffer is linear (the walk's stills do the same)
			img.convert(Image.FORMAT_RGB8)
			img.save_png(_out.path_join("%s_1x.png" % String(r["boss"])))
		if walk.has_method(&"_note"):
			walk.call(&"_note", "R62B REMNANT " + JSON.stringify(r))
