class_name HeroWarmup
extends SubViewport
## Run 10 lane A (lane B's real-time probe: "the first run start of a session hitches 20-55 ms", the first GPU draw of the run sheets). Draws every
## strip texture the hero's body uses once, at full alpha, into a small off-screen SubViewport (rendered once, never shown), on the frame the
## body is built, then frees itself. The textures and the 2D texture draw path are then warm before he first runs, jumps or skids. Nothing is
## drawn on screen; no scale, no rotation, no translucency.

var textures: Array[Texture2D] = []
var _frames_left: int = 3

## Run 11 lane D (the pacing probe, tools/r11d_hitch_probe.gd): HeroPLVisual measures each drawing the first time it is shown (_frame_stats,
## _plant_boot_x: the opaque pixels of the drawing). AtlasTexture.get_image() copies the WHOLE sheet back from the GPU for every drawing:
## 18-25 ms ticks every 2-3 ticks whenever new drawings appear (run start, turn, jump, dash, idle). frame_image() reads each sheet once per
## session and cuts the drawing out of that copy. F2 BODY > R11 SHEET CACHE OFF = the old per-drawing get_image().
static var _sheet_images: Dictionary = {}  ## sheet key (its resource path, else its RID) -> its Image (decompressed); a room reload reuses it
static var sheet_reads: int = 0  ## sheets read from the GPU (tests, the probe)
static var prefetch_ms: float = 0.0  ## the last load-time read of the body sheets (the probe prints it)
static var prefetch_sheets: int = 0
const CACHE_ID: StringName = &"r11d_sheet_cache"


static func cache_on() -> bool:
	if not F2Tunables.has(CACHE_ID):
		F2Tunables.add_toggle("BODY", CACHE_ID, "R11 SHEET CACHE", "ON (Run 11 D): a drawing's pixels are cut from one cached copy of its sheet (no 20 ms tick when a new drawing first shows). OFF: each drawing reads its whole sheet back (Run 10)", true)
	return F2Tunables.get_b(CACHE_ID, true)


static func sheet_key(t: Texture2D) -> Variant:
	return t.resource_path if t.resource_path != "" else t.get_rid()


## The pixels of one drawing (an AtlasTexture region of a sheet, or a plain texture), as AtlasTexture.get_image() gives them.
static func frame_image(tex: Texture2D) -> Image:
	if tex == null:
		return null
	var at: AtlasTexture = tex as AtlasTexture
	if at == null or at.atlas == null or not cache_on():
		return tex.get_image()
	var rid: Variant = sheet_key(at.atlas)
	var img: Image = _sheet_images.get(rid, null) as Image
	if img == null:
		img = at.atlas.get_image()
		if img == null:
			return tex.get_image()
		if img.is_compressed():
			img.decompress()
		_sheet_images[rid] = img
		sheet_reads += 1
	var r: Rect2i = Rect2i(at.region).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
	return img.get_region(r)


class Drawer extends Node2D:
	var textures: Array[Texture2D] = []

	func _draw() -> void:
		for t: Texture2D in textures:
			draw_texture(t, Vector2.ZERO)


static func attach(parent: Node, sprite_sets: Array[SpriteFrames], extra: Array[Texture2D]) -> HeroWarmup:
	var w: HeroWarmup = HeroWarmup.new()
	w.name = "Warmup"
	var seen: Dictionary = {}
	for sf: SpriteFrames in sprite_sets:
		if sf == null:
			continue
		for anim: StringName in sf.get_animation_names():
			for i: int in sf.get_frame_count(anim):
				var t: Texture2D = sf.get_frame_texture(anim, i)
				var at: AtlasTexture = t as AtlasTexture
				var base: Texture2D = at.atlas if at != null else t
				if base != null and not seen.has(base.get_rid()):
					seen[base.get_rid()] = true
					w.textures.append(base)
	# Run 11 D: read every body sheet once now (the room is loading), so no drawing pays for its sheet in play
	if cache_on():
		var t0: int = Time.get_ticks_usec()
		var n0: int = sheet_reads
		for bt: Texture2D in w.textures:
			if not _sheet_images.has(sheet_key(bt)):
				var im: Image = bt.get_image()
				if im != null:
					if im.is_compressed():
						im.decompress()
					_sheet_images[sheet_key(bt)] = im
					sheet_reads += 1
		prefetch_ms = float(Time.get_ticks_usec() - t0) / 1000.0
		prefetch_sheets = sheet_reads - n0
	for t: Texture2D in extra:
		if t != null and not seen.has(t.get_rid()):
			seen[t.get_rid()] = true
			w.textures.append(t)
	parent.add_child(w)
	return w


func _ready() -> void:
	size = Vector2i(64, 64)
	transparent_bg = true
	disable_3d = true
	render_target_update_mode = SubViewport.UPDATE_ONCE
	var d: Drawer = Drawer.new()
	d.textures = textures
	add_child(d)
	d.queue_redraw()


func _process(_d: float) -> void:
	_frames_left -= 1
	if _frames_left <= 0:
		queue_free()
