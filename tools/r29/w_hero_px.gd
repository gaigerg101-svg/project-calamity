class_name WHeroPx
extends RefCounted
## Run 29 W: where the hero's body is DRAWN on screen (his drawing's opaque pixels, not his origin: a swing or a run puts the drawing up to
## ~25 px off his origin, and the value check's 28 x 48 box then measured the painting). Returns the drawing's bottom-centre on screen and
## its rect; the frame tools write it as hero_screen / hero_rect. tl = the screen's top-left in world px.

static var _used: Dictionary = {}  ## texture RID id -> used rect (cached)


static func drawn(h: Hero, tl: Vector2) -> Dictionary:
	if h == null or h.visual == null or h.visual.sprite == null:
		return {}
	var s: AnimatedSprite2D = h.visual.sprite
	var tex: Texture2D = h.visual.current_texture()
	if tex == null:
		return {}
	var key: int = tex.get_rid().get_id()
	var used: Rect2i
	if _used.has(key):
		used = _used[key]
	else:
		var im: Image = tex.get_image()
		if im == null:
			return {}
		if im.is_compressed():
			im.decompress()
		used = im.get_used_rect()
		_used[key] = used
	var size: Vector2 = tex.get_size()
	var x0: float = float(used.position.x)
	if s.flip_h:
		x0 = size.x - float(used.position.x + used.size.x)
	var local: Vector2 = s.offset + Vector2(x0, float(used.position.y)) - (size * 0.5 if s.centered else Vector2.ZERO)
	var top_left: Vector2 = s.global_position + local - tl
	var r: Rect2 = Rect2(top_left.round(), Vector2(used.size))
	return {"feet": [int(r.position.x + r.size.x * 0.5), int(r.position.y + r.size.y)], "rect": [int(r.position.x), int(r.position.y), int(r.end.x), int(r.end.y)]}
