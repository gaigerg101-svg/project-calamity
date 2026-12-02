class_name ForestSetPiece
extends Sprite2D
## Run 45 W (the lead's reserve row: "the Forest's bare screens, one set piece each"; his BEGIN walk showed the Rot Serpent's arena as one flat empty floor under one repeated dark forest): a drawn landmark standing
## on the floor line, behind the hero and every body, in front of the painted trunks: a fallen hollow log, an overgrown grave marker with a lit lantern, a root arch. Rows in rooms/forest/set_pieces.json:
##   {"images": {id: {file, size, base: [x, y] (the sprite pixel on the floor line, centred on the piece), light: {at: [x, y], color, energy, radius}}},
##    "pieces": [{id, room: "forest" | "deep", x, y (the floor line), image, flip}]}
## Whole pixels, no collider (decor: the walk line is untouched). Owned by F2 WORLD > R45 PERCHES (the same switch: "the world holds together"; OFF = Run 44's empty arena). A piece with a `light` adds a small warm light
## (group light_sources) so a lantern lights its stone and the roots, not the room.

const DATA_PATH: String = "res://rooms/forest/set_pieces.json"
const GROUP: StringName = &"set_pieces"

var piece_id: String = ""
var img: Dictionary = {}


static func on() -> bool:
	return Perch.on()


## The rows of the file that belong to `room_key`, built into `host`. Returns the nodes (tests).
static func build(host: Node2D, room_key: String, path: String = DATA_PATH) -> Array[ForestSetPiece]:
	var out: Array[ForestSetPiece] = []
	if not on() or not FileAccess.file_exists(path):
		return out
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not d is Dictionary:
		return out
	var images: Dictionary = (d as Dictionary).get("images", {}) as Dictionary
	for v: Variant in ((d as Dictionary).get("pieces", []) as Array):
		var row: Dictionary = v as Dictionary
		if String(row.get("room", "")) != room_key:
			continue
		var im: Dictionary = images.get(String(row.get("image", "")), {}) as Dictionary
		if im.is_empty():
			push_error("ForestSetPiece %s: no image row %s" % [row.get("id", "?"), row.get("image", "?")])
			continue
		var p: ForestSetPiece = ForestSetPiece.new()
		p.name = "SetPiece_" + String(row.get("id", ""))
		p.piece_id = String(row.get("id", ""))
		p.img = im
		p.texture = load(String(im.get("file", ""))) as Texture2D
		p.flip_h = bool(row.get("flip", false))
		p.position = Vector2(float(row.get("x", 0.0)), float(row.get("y", 320.0))).round()
		host.add_child(p)
		out.append(p)
	return out


func _ready() -> void:
	add_to_group(GROUP)
	add_to_group(&"float_checked")
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_index = -1
	modulate = Color(0.84, 0.88, 0.92)  # a step into the fog: the pieces sit in the room, they do not hover over it (colour only: alpha stays 0 / 255)
	centered = false
	if texture == null:
		return
	var base: Array = img.get("base", [texture.get_width() / 2, texture.get_height()]) as Array
	var bx: int = int(base[0])
	if flip_h:
		bx = texture.get_width() - 1 - bx
	offset = Vector2(-float(bx), -float(int(base[1])))  # the base pixel lies on the origin (the floor line)
	var lt: Dictionary = img.get("light", {}) as Dictionary
	if not lt.is_empty():
		var g: _Glow = _Glow.new()
		g.name = "Glow"
		var at: Array = lt.get("at", [0, 0]) as Array
		var gx: float = float(int(at[0]) - int(base[0]))
		if flip_h:
			gx = -gx
		g.position = Vector2(gx, float(int(at[1]) - int(base[1])))
		g.light_color = Color(String(lt.get("color", "#dc9a64")))
		g.light_energy = float(lt.get("energy", 0.9))
		g.light_radius_px = int(lt.get("radius", 90))
		add_child(g)


## The float check reads a decor piece as a standing prop: its lowest opaque row must be on the floor line.
func float_sprite() -> Sprite2D:
	return self


func float_mode() -> StringName:
	return &"stand"


class _Glow extends Node2D:
	var light_color: Color = Color("#dc9a64")
	var light_energy: float = 0.9
	var light_radius_px: int = 90

	func _ready() -> void:
		add_to_group(&"light_sources")
