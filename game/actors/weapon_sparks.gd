class_name WeaponSparks
extends Node2D
## Run 09 A4 (lead, 9 Nov): the tier-6+ particle of a drawn weapon. A few small sparks (a 3 px plus that shrinks to 1 px) born ON an edge pixel of
## the weapon on screen, drifting at most MAX_DRIFT px off it, at most 3 alive (5 at tier 8), short life. Colours = the tier look's two brightest
## (data/weapon_looks.json): palette colours, alpha 1, drawn as whole pixels (no texture, no scale). Deterministic per physics tick (tapes match).
## Drawn behind the hero (the node sits before the body sprite).

const MAX_DRIFT: float = 8.0
const LIFE_F: int = 14
const SPAWN_EVERY_F: int = 5

var source: Sprite2D = null  ## the weapon layer (sword or bow)
var weapon: StringName = &"ferrum"
var tier: int = 1
var _sparks: Array[Dictionary] = []  ## {p: Vector2 (local to this node's parent), v: Vector2, age: int, c0: Color, c1: Color}
var _edge_cache: Dictionary = {}  ## "texture id|region" -> PackedVector2Array of edge pixels (cell px)


func max_alive() -> int:
	return 5 if tier >= 8 else 3


func alive() -> int:
	return _sparks.size()


func sparks() -> Array[Dictionary]:
	return _sparks


func _edges() -> PackedVector2Array:
	if source == null or source.texture == null:
		return PackedVector2Array()
	var key: String = "%d|%s" % [source.texture.get_instance_id(), str(source.region_rect)]
	if _edge_cache.has(key):
		return _edge_cache[key] as PackedVector2Array
	var img: Image = source.texture.get_image().get_region(Rect2i(source.region_rect))
	var out: PackedVector2Array = PackedVector2Array()
	var w: int = img.get_width()
	var h: int = img.get_height()
	for y: int in range(1, h - 1):
		for x: int in range(1, w - 1):
			if img.get_pixel(x, y).a < 0.5:
				continue
			if img.get_pixel(x + 1, y).a < 0.5 or img.get_pixel(x - 1, y).a < 0.5 or img.get_pixel(x, y + 1).a < 0.5 or img.get_pixel(x, y - 1).a < 0.5:
				out.append(Vector2(x, y))
	if _edge_cache.size() > 64:
		_edge_cache.clear()
	_edge_cache[key] = out
	return out


## One physics tick: age the sparks, spawn one on the weapon edge every SPAWN_EVERY_F ticks while the weapon shows at tier 6+.
func step(tick: int, on: bool) -> void:
	for s: Dictionary in _sparks:
		s["age"] = int(s["age"]) + 1
		var d: Vector2 = (s["p"] as Vector2) + (s["v"] as Vector2) - (s["o"] as Vector2)
		if d.length() <= MAX_DRIFT:
			s["p"] = (s["p"] as Vector2) + (s["v"] as Vector2)
	var keep: Array[Dictionary] = []
	for s: Dictionary in _sparks:
		if int(s["age"]) < LIFE_F:
			keep.append(s)
	_sparks = keep
	var lk: Dictionary = WeaponLook.look(weapon, tier)
	if on and tier >= 6 and bool(lk.get("particle", false)) and source != null and source.visible and _sparks.size() < max_alive() and tick % (3 if tier >= 8 else SPAWN_EVERY_F) == 0:
		var e: PackedVector2Array = _edges()
		if not e.is_empty():
			var rng: RandomNumberGenerator = RandomNumberGenerator.new()
			rng.seed = hash(tick * 7919 + int(weapon.hash()))
			var px: Vector2 = e[rng.randi_range(0, e.size() - 1)]
			var cell: float = source.region_rect.size.x
			var local: Vector2 = Vector2((cell - 1.0 - px.x) if source.flip_h else px.x, px.y)
			var at: Vector2 = (source.position + local).round()
			var to: Array = lk.get("to", []) as Array
			var c0: Color = Color(String(to[to.size() - 1])) if not to.is_empty() else Color.WHITE
			var g: String = String(lk.get("glow", lk.get("spark2", "")))
			if g == "":
				g = String(lk.get("spark2", ""))
			var c1: Color = Color(g) if g != "" else c0
			var v: Vector2 = Vector2(rng.randf_range(-0.4, 0.4), rng.randf_range(-0.6, -0.2))
			_sparks.append({"p": at, "o": at, "v": v, "age": 0, "c0": c0, "c1": c1})
	queue_redraw()


func _draw() -> void:
	for s: Dictionary in _sparks:
		var p: Vector2 = (s["p"] as Vector2).round() - position
		var age: int = int(s["age"])
		var c0: Color = s["c0"]
		var c1: Color = s["c1"]
		draw_rect(Rect2(p, Vector2.ONE), c0)
		if age < 5:  # the plus: 3 px across, its arms in the second colour
			for d: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
				draw_rect(Rect2(p + d, Vector2.ONE), c1)
