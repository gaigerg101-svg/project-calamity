class_name ReadRim
extends Node2D
## Run 21 lane A (P1, "readable on every background"; tools/r21/a_readable.py measures it): a 1 px rim of cool light on the LIT side of
## his drawing only (his up-facing edges, plus the upper edge on the side the room's key light comes from), so he separates from a dark
## or mid-grey ground without an outline round him and without any glow (no body aura: GG). Whole pixels, alpha 0/255, nothing scaled.
## For every body drawing on screen (BodyLegs + Sprite) one rim image is baked once (cached per drawing, flip and side) and shown on a
## Sprite2D that copies that layer's place, offset and flip, right in front of it (behind the bow, the fist and the sword).
## The rim pixel = his own pixel lifted toward `color` by `k` (data/feel.json "readable"), so his own colours still show through.
## Always on since Run 22 (RETIRE_LIST R22-A1: F2 FEEL > R21 READABLE RIM and its OFF side are retired).

var hero: Hero = null
var _pairs: Array[Array] = []  ## [source AnimatedSprite2D, overlay Sprite2D]
static var _cache: Dictionary = {}  ## "rid:region:flip:side" -> ImageTexture (or null: no rim pixels)
static var baked: int = 0  ## tests: rim images baked


static func attach(h: Hero) -> ReadRim:
	var r: ReadRim = ReadRim.new()
	r.name = "ReadRim"
	r.hero = h
	h.add_child(r)
	return r


func _ready() -> void:
	process_priority = 100  # after the visual has picked this frame's drawings


func _process(_delta: float) -> void:
	refresh()


## Show the rim on every body layer drawn this frame.
func refresh() -> void:
	if hero == null or hero.visual == null or not hero.visual.has_method(&"body_sprites"):
		return
	var srcs: Array = hero.visual.call(&"body_sprites") as Array
	for s: Variant in srcs:
		if s is AnimatedSprite2D and _pair_of(s as AnimatedSprite2D).is_empty():
			_add_pair(s as AnimatedSprite2D)
	for p: Array in _pairs:
		if not is_instance_valid(p[0]) or not is_instance_valid(p[1]):  # Run 25 gate: check before the cast (casting a freed drawing errors every frame)
			if is_instance_valid(p[1]):
				(p[1] as Sprite2D).visible = false
			continue
		var src: AnimatedSprite2D = p[0] as AnimatedSprite2D
		var ov: Sprite2D = p[1] as Sprite2D
		var tex: Texture2D = null
		if src.is_visible_in_tree() and srcs.has(src) and src.sprite_frames != null and src.sprite_frames.has_animation(src.animation):
			tex = src.sprite_frames.get_frame_texture(src.animation, src.frame)
		var rim: Texture2D = rim_of(tex, src.flip_h, side()) if tex != null and Kit.has(&"glow") else null  # Run 30 S: no rim before the awakening
		ov.visible = rim != null
		if rim == null:
			continue
		ov.texture = rim
		ov.set_meta(&"rim_source", ((tex as AtlasTexture).atlas.resource_path if tex is AtlasTexture and (tex as AtlasTexture).atlas != null else tex.resource_path))  # tests: the PixelLab strip it is drawn from
		var par: Node = src.get_parent()
		if ov.get_parent() == par and ov.get_index() != src.get_index() + 1:
			par.move_child(ov, src.get_index() + 1)  # right on its layer: the sword / bow the visual put in front of the body stay in front of the rim
		ov.position = src.position
		ov.offset = src.offset
		ov.centered = src.centered
		ov.flip_h = src.flip_h
		ov.flip_v = src.flip_v
		ov.self_modulate = src.self_modulate
		ov.use_parent_material = src.use_parent_material


func _pair_of(src: AnimatedSprite2D) -> Array:
	for p: Array in _pairs:
		if p[0] == src:
			return p
	return []


func _add_pair(src: AnimatedSprite2D) -> void:
	var ov: Sprite2D = Sprite2D.new()
	ov.name = "ReadRim_" + String(src.name)
	ov.use_parent_material = src.use_parent_material  # the same light as the layer it sits on: the rim lifts his pixel BEFORE the room's light, so it never darkens what the room drew
	ov.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ov.visible = false
	var par: Node = src.get_parent()
	par.add_child(ov)
	par.move_child(ov, src.get_index() + 1)  # right in front of its layer: under the upper body (legs), under the bow, fist and sword
	_pairs.append([src, ov])


## The screen side the key light comes from: -1 left, 1 right, 0 straight above. From the room's character light on him (key_dir), else
## data/feel.json readable.side.
func side() -> int:
	var sm: ShaderMaterial = hero.material as ShaderMaterial if hero != null else null
	if sm != null and sm.shader != null:
		var kd: Variant = sm.get_shader_parameter(&"key_dir")
		if kd is Vector2:
			var x: float = (kd as Vector2).x
			return 0 if absf(x) < 0.25 else (1 if x > 0.0 else -1)
	return int(HeroFeel.cfg("readable", "side", 1))


## The rim image of one drawing, baked once. `flip` = the sprite's flip_h (the rim side is in SCREEN space).
static func rim_of(tex: Texture2D, flip: bool, s: int) -> Texture2D:
	var region: Rect2 = (tex as AtlasTexture).region if tex is AtlasTexture else Rect2()
	var base: Texture2D = (tex as AtlasTexture).atlas if tex is AtlasTexture else tex
	if base == null:
		return null
	var key: String = "%d:%s:%d:%d" % [base.get_rid().get_id(), str(region), int(flip), s]
	if _cache.has(key):
		return _cache[key] as Texture2D
	var img: Image = _sheet_image(base)  # its own sheet cache (HeroWarmup's would register its F2 row mid-play)
	var out: Texture2D = null
	if img != null:
		if tex is AtlasTexture:
			img = img.get_region(Rect2i(region))
		var r: Image = bake(img, s * (-1 if flip else 1), color(), k())
		out = ImageTexture.create_from_image(r) if r != null else null
	_cache[key] = out
	baked += 1
	return out


static var _sheets: Dictionary = {}  ## sheet rid -> Image (decompressed, RGBA8), read once


static func _sheet_image(t: Texture2D) -> Image:
	var k: int = t.get_rid().get_id()
	if not _sheets.has(k):
		var im: Image = t.get_image()
		if im != null:
			if im.is_compressed():
				im.decompress()
			im.convert(Image.FORMAT_RGBA8)
		_sheets[k] = im
	return _sheets[k] as Image


static func color() -> Color:
	return Color(String(HeroFeel.cfg("readable", "color", "#b5b4d0")))


static func k() -> float:
	return float(HeroFeel.cfg("readable", "k", 0.6))


## The rim pixels of one drawing (texture space; `tex_side` already mirrored for flip): an opaque pixel whose neighbour above is clear
## (up-facing), or, on the key side, whose neighbour that side AND the one above it are clear (the upper part of that side's edge).
## The outline pixel itself takes the light (the gap is read across his edge).
## Returns null when no pixel qualifies.
static func bake(img: Image, tex_side: int, c: Color, kk: float) -> Image:
	var w: int = img.get_width()
	var h: int = img.get_height()
	var out: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	var any: bool = false
	var up_only_below: float = float(HeroFeel.cfg("readable", "side_rows_k", 0.6))  ## the side rim reaches this far down his drawn height
	var top: int = -1
	var bot: int = -1
	for y: int in h:
		for x: int in w:
			if img.get_pixel(x, y).a > 0.5:
				if top < 0:
					top = y
				bot = y
				break
	if top < 0:
		return null
	var side_lim: int = top + int(float(bot - top + 1) * up_only_below)
	for y: int in h:
		for x: int in w:
			var p: Color = img.get_pixel(x, y)
			if p.a <= 0.5:
				continue
			var up_clear: bool = y == 0 or img.get_pixel(x, y - 1).a <= 0.5
			var lit: bool = up_clear
			if not lit and tex_side != 0 and y <= side_lim:
				var sx: int = x + tex_side
				lit = sx < 0 or sx >= w or img.get_pixel(sx, y).a <= 0.5
			if lit:
				var q: Color = p.lerp(c, kk)
				q.a = 1.0
				if q.get_luminance() <= p.get_luminance():
					continue  # a rim only ever lifts (a drawing's own lit edge stays)
				out.set_pixel(x, y, q)
				any = true
	return out if any else null
