class_name R56Kit
extends Node2D
## Run 56 lane P (REBUILD.md, GG live 16:45: "REBUILD TURTORIAL FROM SCRATCH NEW ASSETS NEW AREA"): the Mill Yard's PLAY LAYER KIT. One child node
## of lane T's space `rooms/story/spaces/training56.tscn` (added by T's R56Yard; it lays only while R56Scope.millyard() acts: F2 WORLD > R56 TUTORIAL; OFF =
## Run 55's yard, this file never runs). It lays, from data/world_r56/polish/story/training56.json, every kit piece as a Sprite2D at whole pixels:
## the ground strip pictures (the trodden path, the grass lip, the stone edging, the earth under it; baked offline per 640 px screen from the
## space's own floor_y / floor_gaps by tools/r56p/millyard_kit.py, so the path's top edge is exactly the collision's), the channels' lips and beds,
## the bank ends, the gate at the town's edge, the tally rail, the river bank, and the foreground elements (tufts, stones, reeds, grey ferns).
## Nothing here collides (the space owns the floor and the gaps; lane A's pieces own their own bodies). Style: docs/goal56/MILLYARD_STYLE.md (lane B).
## The data: {"_about": "...", "pieces": [{"id", "path", "x", "y", "z", ["flip"]}, ...]}: ONE piece per line (move one = edit its x / y; cut one =
## delete its line). z: < 0 behind the actors (ground -10 = the space's play layer, back props -11; near band is -12), > 0 in front (the foreground band, only below y 330).

const DATA_PATH: String = "res://data/world_r56/polish/story/training56.json"

static var data_path: String = DATA_PATH  ## tests point it at a fixture
static var force_on: bool = false  ## tools / tests: lay the kit in a bare scene (no story place); the game asks R56Scope.millyard()
static var log: Array[String] = []  ## tests: "<id>" per piece laid

var pieces: Array[Sprite2D] = []


func _ready() -> void:
	if not (force_on or R56Scope.millyard()) or not FileAccess.file_exists(data_path):
		return  # the Mill Yard is one place under F2 WORLD > R56 TUTORIAL alone (never R56 ASSETS, never R56 BACKGROUNDS)
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(data_path))
	if not (v is Dictionary):
		return
	for pv: Variant in ((v as Dictionary).get("pieces", []) as Array):
		if not (pv is Dictionary):
			continue
		var p: Dictionary = pv as Dictionary
		var path: String = String(p.get("path", ""))
		if not ResourceLoader.exists(path):
			continue
		var sp: Sprite2D = Sprite2D.new()
		sp.name = "Kit_%s" % String(p.get("id", "piece"))
		sp.texture = load(path) as Texture2D
		sp.centered = false
		sp.flip_h = bool(p.get("flip", false))
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sp.position = Vector2(roundf(float(p.get("x", 0.0))), roundf(float(p.get("y", 0.0))))
		sp.z_index = int(p.get("z", -10))
		sp.z_as_relative = false
		add_child(sp)
		pieces.append(sp)
		if log.size() < 512:
			log.append(String(p.get("id", "")))
