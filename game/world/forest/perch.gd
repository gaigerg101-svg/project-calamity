class_name Perch
extends Node2D
## Run 45 W (GG 22 Nov: "a crow just floating on nothing", "why is there like a floating beehive"): a DRAWN dead tree for a crow to sit on or a sac to hang from. It stands on the floor (or a
## walkway) and its top is where the bird's feet go; its side stub is where the hive's cord ends. Nothing about it floats: the trunk is rebuilt from one PixelLab drawing (tools/r45w/snag_prep.py:
## the top piece once, the plain middle band repeated, the root flare once) down to `to` (the world y of the surface it stands on), the bottom of the root flare is read by the float check.
## The node's origin = the bird's feet (a crow's spawn x / y). Colliders (the world's own surface, one-way: the hero can land on them from above, the float check finds feet and cord on them):
## a slab across the broken top and one along the stub.
##   rooms/forest/perches.json: {"images": {id: {file, size, stand: [col, row], flat: [c0, c1], stub: {c0, c1, r0, r1}, slices: {top: [0, t], mid: [m0, m1], bot: [b, h]}}},
##   "perches": [{id, room: "forest" | "deep", x, y, to, image, flip, hang: true | false}]}   (stand = the sprite pixel under a bird's feet)
## F2 WORLD > R45 PERCHES: ON = the snags and the crows on them; OFF = Run 44 (the crow and the sac on air).

const DATA_PATH: String = "res://rooms/forest/perches.json"
const ROW: StringName = &"r45w_perches"
const GROUP: StringName = &"perches"
const SLAB_THICK: float = 6.0

var perch_id: String = ""
var tex: Texture2D = null
var flip: bool = false
var img: Dictionary = {}
var to_y: float = 320.0  ## world y of the surface the root flare stands on
var bottom_sprite: Sprite2D = null  ## the root flare (what the float check reads)
var top_slab: StaticBody2D = null
var stub_slab: StaticBody2D = null
var stub_tip: Vector2 = Vector2.ZERO  ## local px of the stub's underside at its tip (the hive's cord ends here)


static func register_f2() -> void:
	if F2Tunables.has(ROW):
		return
	F2Tunables.add_toggle("WORLD", ROW, "R45 PERCHES",
		"ON (Run 45, GG 22 Nov: \"a crow just floating on nothing\", \"a floating beehive\"): every Forest crow starts sitting on a drawn dead tree standing on the floor, and the hanging husk's cord ends on one's side stub. OFF: Run 44 (the crow and the sac on air)", true)


static func on() -> bool:
	return F2Tunables.has(ROW) and F2Tunables.get_b(ROW, true)


## The rows of rooms/forest/perches.json that belong to `room_key` ("forest" | "deep"), built into `host` (a ForestRoom). Returns the nodes (tests).
static func build(host: Node2D, room_key: String, path: String = DATA_PATH) -> Array[Perch]:
	var out: Array[Perch] = []
	if not on() or not FileAccess.file_exists(path):
		return out
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not d is Dictionary:
		return out
	var images: Dictionary = (d as Dictionary).get("images", {}) as Dictionary
	for v: Variant in ((d as Dictionary).get("perches", []) as Array):
		var row: Dictionary = v as Dictionary
		if String(row.get("room", "")) != room_key:
			continue
		var im: Dictionary = images.get(String(row.get("image", "")), {}) as Dictionary
		if im.is_empty():
			push_error("Perch %s: no image row %s" % [row.get("id", "?"), row.get("image", "?")])
			continue
		var p: Perch = Perch.new()
		p.name = "Perch_" + String(row.get("id", ""))
		p.perch_id = String(row.get("id", ""))
		p.img = im
		p.tex = load(String(im.get("file", ""))) as Texture2D
		p.flip = bool(row.get("flip", false))
		p.to_y = float(row.get("to", 320.0))
		p.position = Vector2(float(row.get("x", 0.0)), float(row.get("y", 0.0))).round()
		host.add_child(p)
		out.append(p)
	return out


func _ready() -> void:
	add_to_group(GROUP)
	add_to_group(&"float_checked")
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_index = -1  # in front of the painted trunks behind it, behind every body
	if tex == null:
		return
	var w: int = tex.get_width()
	var h: int = tex.get_height()
	var st: Array = img.get("stand", [0, 0]) as Array
	var stand_c: int = int(st[0])
	var stand_r: int = int(st[1])
	var col: int = (w - 1 - stand_c) if flip else stand_c  # the sprite column (after the flip) that lies on the origin
	var sl: Dictionary = img.get("slices", {}) as Dictionary
	var top: Array = sl.get("top", [0, h]) as Array
	var mid: Array = sl.get("mid", [0, 0]) as Array
	var bot: Array = sl.get("bot", [h, h]) as Array
	var left: float = -float(col)
	var y_top: float = -float(stand_r)  # the y (local) of sprite row 0
	var rel_ground: float = to_y - global_position.y
	var bot_h: int = h - int(bot[0])
	var bot_y: float = rel_ground - float(bot_h)
	_slice(0, int(top[1]), left, y_top, false)
	var y: float = y_top + float(top[1])
	var band: int = maxi(1, int(mid[1]) - int(mid[0]))
	while y < bot_y - 0.5:  # the plain middle band repeated, never mirrored (the trunk is not centred in its drawing; snag_prep picks a band whose top and bottom rows match, so the joins do not show)
		var rows: int = mini(band, int(bot_y - y))
		_slice(int(mid[0]), int(mid[0]) + rows, left, y, false)
		y += float(rows)
	bottom_sprite = _slice(int(bot[0]), h, left, bot_y, false)
	# the slab across the broken top: the trunk's columns at the standing row
	var fl: Array = img.get("flat", [stand_c - 6, stand_c + 6]) as Array
	var f0: int = (w - 1 - int(fl[1])) if flip else int(fl[0])
	var f1: int = (w - 1 - int(fl[0])) if flip else int(fl[1])
	top_slab = _slab(Vector2(float(f0 - col), 0.0), Vector2(float(f1 - f0 + 1), SLAB_THICK))
	var stub: Dictionary = img.get("stub", {}) as Dictionary
	if not stub.is_empty():
		var s0: int = (w - 1 - int(stub["c1"])) if flip else int(stub["c0"])
		var s1: int = (w - 1 - int(stub["c0"])) if flip else int(stub["c1"])
		var r0: float = float(int(stub["r0"]) - stand_r)
		var th: float = float(int(stub["r1"]) - int(stub["r0"]) + 1)
		stub_slab = _slab(Vector2(float(s0 - col), r0), Vector2(float(s1 - s0 + 1), th))
		var tip_c: int = (w - 1 - int(stub["c1"])) if flip else int(stub["c1"])
		stub_tip = Vector2(float(tip_c - col), r0 + th)


## One horizontal slice of the drawing (rows r0..r1 of the PNG), laid at local (x, y).
func _slice(r0: int, r1: int, x: float, y: float, mirror: bool) -> Sprite2D:
	var s: Sprite2D = Sprite2D.new()
	s.texture = tex
	s.centered = false
	s.region_enabled = true
	s.region_rect = Rect2(0.0, float(r0), float(tex.get_width()), float(r1 - r0))
	s.flip_h = flip != mirror
	s.position = Vector2(x, y)
	add_child(s)
	return s


## A one-way slab (the world layer the float check and the hero stand on) with its top-left at local `at`.
func _slab(at: Vector2, size: Vector2) -> StaticBody2D:
	var b: StaticBody2D = StaticBody2D.new()
	b.collision_layer = Actor.L_ONEWAY
	b.collision_mask = 0
	var cs: CollisionShape2D = CollisionShape2D.new()
	var r: RectangleShape2D = RectangleShape2D.new()
	r.size = size
	cs.shape = r
	cs.one_way_collision = true
	cs.position = at + size * 0.5
	b.add_child(cs)
	add_child(b)
	return b


## The float check (group float_checked): the root flare must stand on a surface (its own check, mode stand); a hive's anchor is held only when this does.
func float_sprite() -> Sprite2D:
	return bottom_sprite


func float_mode() -> StringName:
	return &"stand"


func float_anchor_supported() -> bool:
	if bottom_sprite == null or not is_inside_tree():
		return false
	var r: Dictionary = FloatProbe.rows(bottom_sprite)
	return bool(FloatProbe.stands(get_world_2d().direct_space_state, r)["ok"])
