class_name ColliderDump
extends RefCounted
## Run 30 lead: every static collider under a root, in world space, merged into `acc` (key = node path + shape index).
## A chunk streamed in later adds its colliders on the next call, so calling it every captured frame covers a streamed level.
## Actors (the hero, enemies, bosses: CharacterBody2D / RigidBody2D) and Area2D are skipped: only what stops a body is a "hitbox" here.


static func collect(root: Node, acc: Dictionary) -> void:
	if root == null:
		return
	for n: Node in root.find_children("*", "CollisionShape2D", true, false):
		_add_shape(n as CollisionShape2D, acc)
	for n: Node in root.find_children("*", "CollisionPolygon2D", true, false):
		_add_poly(n as CollisionPolygon2D, acc)


static func _body_ok(n: Node) -> bool:
	var p: Node = n.get_parent()
	return p is StaticBody2D or p is AnimatableBody2D


static func _add_shape(cs: CollisionShape2D, acc: Dictionary) -> void:
	if cs == null or cs.disabled or cs.shape == null or not _body_ok(cs):
		return
	var key: String = str(cs.get_path())
	if acc.has(key):
		return
	var t: Transform2D = cs.global_transform
	var pts: Array = []
	var sh: Shape2D = cs.shape
	if sh is RectangleShape2D:
		var h: Vector2 = (sh as RectangleShape2D).size * 0.5
		for c: Vector2 in [Vector2(-h.x, -h.y), Vector2(h.x, -h.y), Vector2(h.x, h.y), Vector2(-h.x, h.y)]:
			var q: Vector2 = t * c
			pts.append([roundi(q.x), roundi(q.y)])
	elif sh is SegmentShape2D:
		var s: SegmentShape2D = sh as SegmentShape2D
		for c: Vector2 in [s.a, s.b]:
			var q: Vector2 = t * c
			pts.append([roundi(q.x), roundi(q.y)])
	elif sh is WorldBoundaryShape2D:
		var w: WorldBoundaryShape2D = sh as WorldBoundaryShape2D
		var o: Vector2 = t * (w.normal * -w.distance)
		pts = [[-100000, roundi(o.y)], [100000, roundi(o.y)]]
	else:
		var r: Rect2 = sh.get_rect()
		for c: Vector2 in [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]:
			var q: Vector2 = t * c
			pts.append([roundi(q.x), roundi(q.y)])
	acc[key] = {"name": key, "pts": pts, "one_way": cs.one_way_collision, "kind": sh.get_class()}


static func _add_poly(cp: CollisionPolygon2D, acc: Dictionary) -> void:
	if cp == null or cp.disabled or not _body_ok(cp):
		return
	var key: String = str(cp.get_path())
	if acc.has(key):
		return
	var t: Transform2D = cp.global_transform
	var pts: Array = []
	for c: Vector2 in cp.polygon:
		var q: Vector2 = t * c
		pts.append([roundi(q.x), roundi(q.y)])
	acc[key] = {"name": key, "pts": pts, "one_way": cp.one_way_collision, "kind": "CollisionPolygon2D"}


static func write(out_dir: String, acc: Dictionary) -> void:
	var f: FileAccess = FileAccess.open(out_dir.path_join("colliders.json"), FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"colliders": acc.values()}, " "))
		f.close()


## Run 30: a linear float frame -> sRGB 8-bit, the curve applied in float (Image.linear_to_srgb() only takes RGB8/RGBA8 in 4.7.2, and
## converting to 8 bits first snaps the darks to 0/13/22: lane F's finding).
static func to_srgb8(img: Image) -> Image:
	img.convert(Image.FORMAT_RGBAF)
	var w: int = img.get_width()
	var h: int = img.get_height()
	for y: int in h:
		for x: int in w:
			var c: Color = img.get_pixel(x, y)
			var s: Color = c.linear_to_srgb()
			s.a = c.a
			img.set_pixel(x, y, s)
	img.convert(Image.FORMAT_RGBA8)
	return img
