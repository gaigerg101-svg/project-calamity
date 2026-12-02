class_name CinemaBackdrop
extends RefCounted
## Run 19 lane B (the lead, B1: "build your shots so the backdrop is a swappable layer set, and switch to C's layers as they land"): a
## drawn shot's backdrop as a SET OF LAYERS from a folder, painted by lane C (art/arenas/...). When the folder has no layers the shot keeps
## its own drawn sky (the fallback). Contract (docs/goal19/ITER_B.md, "backdrop layers"):
##   * every PNG in the folder is a layer, drawn back to front in file-name order (00_sky.png, 10_far.png, 20_mid.png ...);
##   * optional layers.json: {"layers": [{"file": "10_far.png", "parallax": 0.2, "x": 0, "y": 0, "tile_x": true, "drift": 0.0,
##     "rise": 0.0}]}: parallax 1.0 moves with the stage (the ground), 0 is fixed to the screen; x / y = its top-left in the stage's frame
##     at parallax 1 (the Bottom: bottom.png's frame, the shore at y 562); tile_x repeats it sideways; drift = px a tick it slides on its
##     own (clouds); rise = how much of the shot's rise (the ride's plunge) moves it up;
##   * without layers.json: parallax 0.1 + 0.2 per layer in order, x = y = 0, tiled sideways, no drift.
## Whole pixels only, no scale (the 2x smash is the stage's own; screen-space layers here do not scale with it).

var layers: Array[Dictionary] = []
var folder: String = ""


## The first of `folders` that has at least one PNG layer (null when none has).
static func load_first(folders: Array[String]) -> CinemaBackdrop:
	for f: String in folders:
		var b: CinemaBackdrop = CinemaBackdrop.new()
		if b.load_folder(f):
			return b
	return null


func load_folder(path: String) -> bool:
	if not DirAccess.dir_exists_absolute(path):
		return false
	folder = path
	var conf: Dictionary = {}
	if FileAccess.file_exists(path.path_join("layers.json")):
		var p: Variant = JSON.parse_string(FileAccess.get_file_as_string(path.path_join("layers.json")))
		if p is Dictionary:
			for l: Variant in ((p as Dictionary).get("layers", []) as Array):
				conf[String((l as Dictionary).get("file", ""))] = l
	var files: Array[String] = []
	for f: String in DirAccess.get_files_at(path):
		if f.ends_with(".png"):
			files.append(f)
	files.sort()
	var i: int = 0
	for f: String in files:
		var tex: Texture2D = load(path.path_join(f)) as Texture2D
		if tex == null:
			continue
		var c: Dictionary = conf.get(f, {}) as Dictionary
		layers.append({"file": f, "tex": tex, "par": float(c.get("parallax", 0.1 + 0.2 * float(i))), "x": float(c.get("x", 0.0)),
			"y": float(c.get("y", 0.0)), "tile": bool(c.get("tile_x", true)), "drift": float(c.get("drift", 0.0)), "rise": float(c.get("rise", 0.0))})
		i += 1
	return not layers.is_empty()


## Sprites for the parallax-1 layers (the ground the fighters stand on), placed in the stage's frame, to add to a shot's stage.
func stage_sprites() -> Array[Sprite2D]:
	var out: Array[Sprite2D] = []
	for L: Dictionary in layers:
		if float(L["par"]) < 0.999:
			continue
		var sp: Sprite2D = Sprite2D.new()
		sp.texture = L["tex"] as Texture2D
		sp.centered = false
		sp.position = Vector2(float(L["x"]), float(L["y"]))
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sp.name = String(L["file"]).get_basename()
		out.append(sp)
	return out


## Take a layer out of the set by its file-name prefix (a shot animates it itself: the entrance's door leaves). {} when none.
func take(prefix: String) -> Dictionary:
	for i: int in layers.size():
		if String(layers[i].get("file", "")).begins_with(prefix):
			var L: Dictionary = layers[i]
			layers.remove_at(i)
			return L
	return {}


## Draw every layer on `c` (screen space) for a view centred on `cam` (stage coords), `t` ticks in, `rise` px of the shot's own rise.
## `stream` = px the shot has travelled (tiled layers only, by their parallax). `ref` is the stage point the layers' frame is pinned to at parallax 1 (the screen's middle shows `cam`).
func draw(c: CanvasItem, cam: Vector2, t: int, rise: float = 0.0, w: int = 640, h: int = 360, drift_sign: float = 1.0,
		sky_mod: Color = Color.WHITE, upto: String = "", from: String = "", skip_stage: bool = false, stream: float = 0.0) -> void:
	for li: int in layers.size():
		var L: Dictionary = layers[li]
		if skip_stage and float(L["par"]) >= 0.999:
			continue  # a parallax-1 layer lives on the shot's stage (it takes the 2x smash with the fighters)
		var fname: String = String(L.get("file", ""))
		if upto != "" and fname >= upto:
			continue  # only the layers before `upto` (file-name order): a shot draws something between two layers
		if from != "" and fname < from:
			continue
		var tex: Texture2D = L["tex"] as Texture2D
		var par: float = float(L["par"])
		var pos: Vector2 = Vector2(float(L["x"]), float(L["y"])) - cam * par + Vector2(float(w) * 0.5, float(h) * 0.5) * par
		pos.x += float(L["drift"]) * float(t) * drift_sign
		if bool(L["tile"]):
			pos.x -= stream * par  # Run 19 B: a shot's own travel (the ride streams the sea past them); only a tiled layer can scroll for ever
		pos.y -= float(L["rise"]) * rise
		pos = pos.round()
		if bool(L["tile"]) and tex.get_width() > 0:
			var tw: float = float(tex.get_width())
			var x: float = fposmod(pos.x, tw) - tw
			while x < float(w):
				c.draw_texture(tex, Vector2(x, pos.y), sky_mod if li == 0 else Color.WHITE)
				x += tw
		else:
			c.draw_texture(tex, pos, sky_mod if li == 0 else Color.WHITE)
