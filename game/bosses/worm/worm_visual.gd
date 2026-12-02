class_name WormVisual
extends Node2D
## Draws the Veinwyrm (Run 04B C-s1 rebuild): the tail, the segments from the back forward, the head last. Every part is a drawing baked offline at
## 32 angles with RotSprite (tools/boss_art/worm_art2.py): the angle is a different drawing, nothing here is scaled or rotated, every part sits on
## a whole pixel. The head has five key poses (closed, open, bite, roar, hurt); the segments come in six size classes (neck to tail) so the body
## tapers. A segment inside a solid tile is not drawn (it is under the floor). The gold veins and amber crest are a separate overlay drawn with an
## HDR modulate: a soft glow always, a hard one on a lit (ripe) segment: the only glow. The node is top_level (room coordinates).

const DIR: String = "res://assets/approved/bosses/worm/"
const N_ANG: int = 32
const SEG_CELL: int = 32
const HEAD_CELL: int = 64
const TAIL_CELL: int = 32
const SEG_CLASSES: int = 6
const POSES: Array[StringName] = [&"closed", &"open", &"bite", &"roar", &"hurt"]
const VEIN: Color = Color(1.3, 0.62, 0.3, 1.0)  # the veins always glow a little (Run 13 lane D, gold audit: Ichor is deep amber; gold means parry only)
const GLOW: Color = Color(2.6, 1.15, 0.45, 1.0)  # a lit segment glows hard, amber
const FLASH: Color = Color(1.7, 1.7, 1.7, 1.0)

static var _tex: Dictionary[String, Texture2D] = {}
static var _meta: Dictionary = {}

var worm: Veinwyrm = null


static func texture(file: String) -> Texture2D:
	if _tex.has(file):
		return _tex[file]
	var path: String = DIR + file
	var t: Texture2D = null
	if ResourceLoader.exists(path):
		t = load(path) as Texture2D
	if t == null and FileAccess.file_exists(path):
		var img: Image = Image.load_from_file(ProjectSettings.globalize_path(path))
		if img != null:
			t = ImageTexture.create_from_image(img)
	if t != null:
		_tex[file] = t
	return t


static func meta() -> Dictionary:
	if _meta.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DIR + "worm_meta.json"))
		_meta = parsed if parsed is Dictionary else {}
	return _meta


## Angle index 0..31 (11.25 degrees each, clockwise on screen, 0 = pointing right) of a direction.
static func angle_index(dir: Vector2) -> int:
	if dir.length_squared() < 0.0001:
		return 0
	return posmod(roundi(rad_to_deg(dir.angle()) / (360.0 / float(N_ANG))), N_ANG)


## Where a point of the head's drawing (eye, mouth, throat) is, in px from the head's centre, for a pose and an angle.
static func head_point(what: String, pose: StringName, angle: int) -> Vector2:
	var pts: Dictionary = (meta().get("points", {}) as Dictionary).get(String(pose), {})
	var arr: Array = pts.get(what, [])
	if arr.size() <= angle:
		return Vector2.ZERO
	var p: Array = arr[angle]
	return Vector2(float(p[0]), float(p[1]))


## The size class (0 = neck .. 5 = tail end) of body node i of `n` segments.
static func seg_class(i: int, n: int) -> int:
	return clampi(int(float(i - 1) * float(SEG_CLASSES) / float(maxi(1, n))), 0, SEG_CLASSES - 1)


func _ready() -> void:
	top_level = true
	global_position = Vector2.ZERO
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_index = -1  # behind the floor tiles: the worm breaks out of the ground and dives back into it


func _draw() -> void:
	if worm == null:
		return
	var seg_t: Texture2D = texture("worm_seg.png")
	var seg_d: Texture2D = texture("worm_seg_dark.png")
	var seg_g: Texture2D = texture("worm_seg_glow.png")
	var head_t: Texture2D = texture("worm_head.png")
	var head_d: Texture2D = texture("worm_head_dark.png")
	var head_g: Texture2D = texture("worm_head_glow.png")
	var tail_t: Texture2D = texture("worm_tail.png")
	if seg_t == null or head_t == null or tail_t == null or seg_d == null or head_d == null or seg_g == null or head_g == null:
		return
	var n: int = worm.pts.size()
	var n_seg: int = n - 2
	var pose: int = maxi(0, POSES.find(worm.head_pose()))
	var pulse: bool = (worm._frame_n / 6) % 2 == 0
	for k: int in n:
		var i: int = n - 1 - k  # the tail first, the head last
		if worm.hidden(i) and i != 0:
			continue
		var at: Vector2 = worm.pts[i].round()
		var a: int = worm.angle_of(i)
		var dark: bool = worm.is_dark(i)
		var tint: Color = FLASH if worm.flash_f > 0 and worm.flash_i == i else Color.WHITE
		var glow: Color = GLOW if (worm.lit[i] and pulse) else (Color(1.9, 0.85, 0.36, 1.0) if worm.lit[i] else VEIN)
		if i == 0:
			var dst: Rect2 = Rect2(at - Vector2(HEAD_CELL, HEAD_CELL) * 0.5, Vector2(HEAD_CELL, HEAD_CELL))
			var src: Rect2 = Rect2(float(a * HEAD_CELL), float(pose * HEAD_CELL), HEAD_CELL, HEAD_CELL)
			draw_texture_rect_region(head_d if dark else head_t, dst, src, tint)
			if not dark:
				draw_texture_rect_region(head_g, dst, src, glow)
		elif i == n - 1:
			var dst_t: Rect2 = Rect2(at - Vector2(TAIL_CELL, TAIL_CELL) * 0.5, Vector2(TAIL_CELL, TAIL_CELL))
			draw_texture_rect_region(tail_t, dst_t, Rect2(float(a * TAIL_CELL), float((1 if dark else 0) * TAIL_CELL), TAIL_CELL, TAIL_CELL), tint)
			if not dark:
				draw_texture_rect_region(tail_t, dst_t, Rect2(float(a * TAIL_CELL), float(2 * TAIL_CELL), TAIL_CELL, TAIL_CELL), glow)
		else:
			var cls: int = seg_class(i, n_seg)
			var dst_s: Rect2 = Rect2(at - Vector2(SEG_CELL, SEG_CELL) * 0.5, Vector2(SEG_CELL, SEG_CELL))
			var src_s: Rect2 = Rect2(float(a * SEG_CELL), float(cls * SEG_CELL), SEG_CELL, SEG_CELL)
			draw_texture_rect_region(seg_d if dark else seg_t, dst_s, src_s, tint)
			if not dark:
				draw_texture_rect_region(seg_g, dst_s, src_s, glow)
