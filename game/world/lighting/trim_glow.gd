class_name TrimGlow
extends Node2D
## Run 13 lane D (GG: "the hero's armour ... should genuinely glow"; K8: "wearing gear must not make him give off a huge glow"): the trim of the armour he
## wears, marked above 1.0 pixel by pixel. The pixels come from the paper doll's own masks (region "trim", data/anim/hero_pl/sockets/regions.json), on the
## drawing on screen: no new drawing, no light, no pool. It sits right after the body in draw order, so a weapon in front still covers it.
## The colour is the top of the armour's coat ramp; Ichor armour is amber. Plain robes have no trim glow. F2 LIGHT > TRIM GLOW.

const ROW: StringName = &"r13d_trim_glow"
const GAIN: float = 1.36  ## "may glow a little" (and over PostGrade's own_thr, 1.3: only marked trim glows on him)
## Run 13 (critic b1: "a red-orange smear at chest and hand, more wound than trim"): the trim is the LINE round his coat: every coat pixel with an
## empty pixel beside it (the silhouette's edge), not the mask's trim blobs. One pixel wide, it reads as an edge.
const RAMP_TONE: int = 2

static var _masks: Dictionary = {}  ## mask path -> Image
static var _pixels: Dictionary = {}  ## "<strip>|<region rect>" -> PackedVector2Array (cell px)

var visual: Node = null
var body: AnimatedSprite2D = null
var color: Color = Color.WHITE
var count: int = 0  ## trim pixels drawn last (tests)
var _key: String = ""
var _strip_for: String = ""
var _tex: AtlasTexture = null


static func register_f2() -> void:
	pass  # Run 22: its F2 rows retired (RETIRE_LIST R22-L*)


static func on() -> bool:
	return true


## The trim colour of a dye ramp, or transparent when this armour has no glow worth showing.
static func color_for(ramp_name: String) -> Color:
	var base: String = ramp_name.split("@")[0]
	if base == "":
		return Color(0, 0, 0, 0)
	if base == "ichor":
		var a: Color = Color("ffc890").srgb_to_linear()  # critic b1 ("more wound than trim"): the pale end of the amber family, not a red
		var ka: float = GAIN / maxf(a.r, 0.05)
		return Color(a.r * ka, a.g * ka, a.b * ka, 1.0)
	var r: Array[Color] = PaperDoll.ramp(base)
	if r.is_empty():
		return Color(0, 0, 0, 0)
	var c: Color = r[mini(RAMP_TONE, r.size() - 1)].srgb_to_linear()
	var m: float = maxf(c.r, maxf(c.g, c.b))
	var k: float = GAIN / maxf(m, 0.05)
	return Color(c.r * k, c.g * k, c.b * k, 1.0)


## The hero's trim glow (made once, right after his upper body in draw order).
static func attach(v: Node, spr: AnimatedSprite2D) -> TrimGlow:
	var t: TrimGlow = spr.get_parent().get_node_or_null(^"TrimGlow") as TrimGlow
	if t == null:
		t = TrimGlow.new()
		t.name = "TrimGlow"
		t.visual = v
		t.body = spr
		t.material = LightRoom.emissive_material()
		spr.get_parent().add_child(t)
		spr.get_parent().move_child(t, spr.get_index() + 1)
	return t


## Called every tick by LightRig with the coat ramp he wears ("" = none).
func refresh(ramp_name: String, doll: PaperDoll) -> void:
	color = color_for(ramp_name) if on() else Color(0, 0, 0, 0)
	if color.a < 0.5 or body == null or not body.is_visible_in_tree() or body.sprite_frames == null:
		if _key != "":
			_key = ""
			count = 0
			queue_redraw()
		return
	var tex: AtlasTexture = body.sprite_frames.get_frame_texture(body.animation, body.frame) as AtlasTexture
	if tex == null:
		return
	var key: String = "%s|%d|%d|%s|%s|%s" % [String(body.animation), body.frame, int(body.flip_h), body.position, body.offset, color.to_html()]
	if key == _key:
		return
	_key = key
	_strip_for = _source(tex, doll)
	_tex = tex
	queue_redraw()


func _source(tex: AtlasTexture, doll: PaperDoll) -> String:
	var a: Texture2D = doll._orig.get(tex, tex.atlas) as Texture2D if doll != null else tex.atlas
	return a.resource_path if a != null else ""


static func trim_pixels(strip: String, region: Rect2i) -> PackedVector2Array:
	var key: String = "%s|%s" % [strip, region]
	if _pixels.has(key):
		return _pixels[key] as PackedVector2Array
	var out: PackedVector2Array = PackedVector2Array()
	PaperDoll.load_index()
	var e: Dictionary = PaperDoll._index.get(strip, {}) as Dictionary
	var path: String = String(e.get("mask", ""))
	if path != "" and ResourceLoader.exists(path):
		if not _masks.has(path):
			var img: Image = (load(path) as Texture2D).get_image()
			if img.is_compressed():
				img.decompress()
			img.convert(Image.FORMAT_RGBA8)
			_masks[path] = img
		var m: Image = _masks[path] as Image
		var rc: Color = PaperDoll._region_col.get("coat", Color(0, 0, 0, 0)) as Color
		for y: int in region.size.y:
			for x: int in region.size.x:
				var c: Color = m.get_pixel(region.position.x + x, region.position.y + y)
				if c.a < 0.5 or c.r8 != rc.r8 or c.g8 != rc.g8 or c.b8 != rc.b8:
					continue
				var edge: bool = false
				for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var q: Vector2i = Vector2i(x, y) + d
					if q.x < 0 or q.y < 0 or q.x >= region.size.x or q.y >= region.size.y or m.get_pixel(region.position.x + q.x, region.position.y + q.y).a < 0.5:
						edge = true
				if edge:
					out.append(Vector2(x, y))
	_pixels[key] = out
	return out


func _draw() -> void:
	count = 0
	if _key == "" or _tex == null or _strip_for == "":
		return
	var region: Rect2i = Rect2i(_tex.region)
	var size: Vector2 = _tex.get_size()
	var tl: Vector2 = body.position + body.offset - (size * 0.5 if body.centered else Vector2.ZERO)
	for p: Vector2 in trim_pixels(_strip_for, region):
		var x: float = size.x - 1.0 - p.x if body.flip_h else p.x
		draw_rect(Rect2(tl.x + x, tl.y + p.y, 1.0, 1.0), color)
		count += 1
