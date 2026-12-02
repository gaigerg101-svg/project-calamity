class_name GlowHalo
extends Node2D
## Run 11 lane E (E-1b): the soft halo round a bolt or an arrow in flight, drawn the pixel-art way: an ORDERED DITHER (4 x 4 Bayer)
## of two palette colours along the whole shot, from its tail to just past its head. Dense near the shot, sparse at the edge, and
## nothing at all within CORE_PX of the shot's line (the shot's own drawing is the bright core there). Every drawn pixel is a whole
## pixel of a palette colour, alpha 255: translucency by dither only (CLAUDE.md zero-mixel rule 3). The pattern is worked out in
## code at the shot's angle (never a rotated sprite) and redrawn only when the angle bucket or the size changes.
## LightRig owns a small pool and places one on each shot every tick, with the shot's capsule light.

const CORE_PX: float = 1.5     ## the shot's own line: left to its drawing
const BAYER: Array[int] = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]

var inner_col: Color = Color.WHITE  ## the denser, brighter ring (the light's ramp step)
var outer_col: Color = Color.WHITE  ## the sparse outer ring (one ramp step darker)
var dir: Vector2 = Vector2.RIGHT
var behind: int = 24  ## px of shot behind the head (its trail)
var ahead: int = 4    ## px of shot ahead of the head
var radius: int = 5   ## how far the halo reaches from the shot's line
var _key: String = ""
var _pts_inner: PackedVector2Array = PackedVector2Array()
var _pts_outer: PackedVector2Array = PackedVector2Array()


static var _unshaded: CanvasItemMaterial = null
static var _cache: Dictionary[String, Array] = {}  ## shape key -> [inner points, outer points]: each shape is worked out once per run


## Critic b1 (the rain room hid it): the halo IS light, so the room's darkness (its CanvasModulate) does not dim it.
func _init() -> void:
	if _unshaded == null:
		_unshaded = CanvasItemMaterial.new()
		_unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = _unshaded


## Points the halo at a shot. Returns true when its pattern changed (tests).
func setup(d: Vector2, back_px: int, front_px: int, r: int, inner: Color, outer: Color) -> bool:
	var ang: int = roundi(rad_to_deg(d.angle()) / 5.0)  # 5 degree buckets: the dither does not crawl as an arrow arcs
	var key: String = "%d|%d|%d|%d|%s|%s" % [ang, back_px, front_px, r, inner.to_html(), outer.to_html()]
	inner_col = inner
	outer_col = outer
	if key == _key:
		return false
	_key = key
	var a: float = deg_to_rad(float(ang) * 5.0)
	dir = Vector2(cos(a), sin(a))
	behind = back_px
	ahead = front_px
	radius = r
	var shape: String = "%d|%d|%d|%d" % [ang, back_px, front_px, r]
	if _cache.has(shape):
		_pts_inner = _cache[shape][0]
		_pts_outer = _cache[shape][1]
	else:
		_build()
		_cache[shape] = [_pts_inner, _pts_outer]
	queue_redraw()
	return true


## The pixels of the two rings: a pixel at distance t from the shot's line (the segment tail -> head) is drawn when the Bayer value
## of its (shot-local) position is under that ring's density. Inner ring: up to 45 % of the radius, half the pixels; outer: a quarter
## falling to an eighth at the edge.
func _build() -> void:
	_pts_inner = PackedVector2Array()
	_pts_outer = PackedVector2Array()
	var a: Vector2 = -dir * float(behind)
	var b: Vector2 = dir * float(ahead)
	var ext: int = maxi(behind, ahead) + radius + 1
	var ab: Vector2 = b - a
	var ab2: float = maxf(ab.length_squared(), 0.001)
	for y: int in range(-ext, ext + 1):
		for x: int in range(-ext, ext + 1):
			var p: Vector2 = Vector2(float(x) + 0.5, float(y) + 0.5)
			var t: float = clampf((p - a).dot(ab) / ab2, 0.0, 1.0)
			var dist: float = p.distance_to(a + ab * t)
			if dist <= CORE_PX or dist > float(radius):
				continue
			var bay: float = (float(BAYER[(y & 3) * 4 + (x & 3)]) + 0.5) / 16.0
			var u: float = dist / float(radius)
			if u <= 0.45:
				if bay < 0.5:
					_pts_inner.append(Vector2(x, y))
			elif bay < lerpf(0.25, 0.125, (u - 0.45) / 0.55):
				_pts_outer.append(Vector2(x, y))


func pixel_count() -> int:
	return _pts_inner.size() + _pts_outer.size()


func _draw() -> void:
	for p: Vector2 in _pts_outer:
		draw_rect(Rect2(p, Vector2.ONE), outer_col)
	for p: Vector2 in _pts_inner:
		draw_rect(Rect2(p, Vector2.ONE), inner_col)
