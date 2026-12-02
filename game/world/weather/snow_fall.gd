class_name SnowFall
extends Node2D
## Run 37 lane A item 2 (docs/goal37/SNOW_LOOK_RULES.md S4; GG 19 Nov: "really good ... snowfall"): the Snow's snowfall at THREE DEPTHS on whole pixels, one node, three draws.
##   far   1 px, slow, dense, behind the mid / near bands            (z -90)  (dim: it is far)
##   mid   2 px, between the near band and the play layer            (z -70)
##   near  3 px, fast, sparse, in front of the play layer, never over the hero (z 25): a box round him is skipped (a dithered 4 px edge)
## The WIND drives it (the room's `wind` -1..1, + blows right): every depth drifts by wind x its own factor in whole pixels, the near layer streaks sideways in a gust (a 1 px tall
## dash, never a rotated sprite). A GUST (the room's `gust` 0..1, the whiteout) thickens it: more flakes are drawn (`gust_x` times the base count), the wind's push grows.
## A rooms without those two numbers (a viewer) gets a calm self-simulated wind and an occasional gust. Camera motion shifts each depth by its parallax factor, so near flakes
## sweep past and far ones hang. No sprite, no alpha, no scale: flakes are 1 / 2 / 3 px squares (draw_rect on a whole pixel), colours from the belltower blues, none brighter than
## luma 146 (the hero's rim is #b5b4d0). Numbers: data/config.json `r37a_snow`. F2 WORLD > R37 SNOWFALL. Build with SnowFall.build(room, camera); SnowLook does it.

const ROW: StringName = &"r37a_snowfall"
const SECTION: String = "r37a_snow"
const DEFAULT_ON: bool = true  ## the Snow itself is behind R37 SNOW PASS (off); this row only turns the fall off inside it (the lead flips this one line)
const WIN_W: float = 704.0  ## the wrap window: the view (640) + 32 px each side
const WIN_H: float = 400.0
const Z: Array[int] = [-90, -70, 25]
const NAMES: Array[String] = ["FallFar", "FallMid", "FallNear"]

var cam: Camera2D = null
var room: Node = null
var hero: Node2D = null
var cfg: Dictionary = {}
var gust: float = 0.0  ## the effective whiteout level now (the room's, else simulated)
var wind: float = 0.0  ## the effective wind now
var active: PackedInt32Array = PackedInt32Array([0, 0, 0])  ## flakes drawn per depth this tick (tests, the head message)
var _lay: Array[Dictionary] = []  ## {node, n, pos, spd, drift, size, col, par, fall, wind_k, clear}
var _t: int = 0
var _left: float = 0.0
var _top: float = 0.0
var _last_cam: Vector2 = Vector2.INF
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


static func register_f2() -> void:
	if F2Tunables.has(ROW):
		return
	F2Tunables.add_toggle("WORLD", ROW, "R37 SNOWFALL",
		"ON (Run 37 A, GG 19 Nov: 'snowfall'): the Snow's snow at three depths on whole pixels: far 1 px slow and dense, mid 2 px, near 3 px fast and sparse (never over the hero), driven by the wind, thicker in a whiteout gust. Numbers: data/config.json r37a_snow. OFF: no fall", DEFAULT_ON)


static func on() -> bool:
	return F2Tunables.has(ROW) and F2Tunables.get_b(ROW, DEFAULT_ON)


## The fall of `room` (a SnowRoom or any Node2D), or null while the row is off.
static func build(host: Node2D, camera: Camera2D, scene: String = "") -> SnowFall:
	if host == null or not on():
		return null
	if (CombatConfig.section(SECTION).get("off_scenes", []) as Array).has(scene):
		return null  # inside the mountain nothing falls
	var f: SnowFall = SnowFall.new()
	f.name = "SnowFall"
	f.cam = camera
	f.room = host
	host.add_child(f)
	return f


func _ready() -> void:
	add_to_group(&"snow_fall")
	cfg = CombatConfig.section(SECTION)
	_rng.seed = 3737
	var depths: Array = cfg.get("depths", []) as Array
	for i: int in 3:
		var d: Dictionary = (depths[i] if i < depths.size() else {}) as Dictionary
		var n: int = int(d.get("n", [150, 70, 26][i]))
		var pool: int = int(ceilf(float(n) * (1.0 + float(cfg.get("gust_x", 2.0)))))  # the pool a whiteout gust can draw from
		var node: Node2D = Node2D.new()
		node.name = NAMES[i]
		node.z_index = Z[i]
		node.z_as_relative = false
		node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(node)
		var pos: PackedVector2Array = PackedVector2Array()
		var spd: PackedFloat32Array = PackedFloat32Array()
		var drift: PackedFloat32Array = PackedFloat32Array()
		for k: int in pool:
			pos.append(Vector2(_rng.randf() * WIN_W, _rng.randf() * WIN_H))
			spd.append(0.75 + _rng.randf() * 0.5)  # each flake falls at 0.75..1.25 of the depth's speed
			drift.append(_rng.randf() * TAU)
		var lay: Dictionary = {"node": node, "n": n, "pool": pool, "pos": pos, "spd": spd, "drift": drift, "size": int(d.get("size", [1, 2, 3][i])),
			"col": Color(str(d.get("colour", ["4a577f", "767f9e", "8f8aa0"][i]))), "par": float(d.get("parallax", [0.10, 0.35, 0.70][i])),
			"fall": float(d.get("fall", [0.28, 0.70, 1.60][i])), "wind_k": float(d.get("wind", [0.5, 1.4, 3.0][i])), "clear": i == 2}
		_lay.append(lay)
		node.draw.connect(_draw_depth.bind(i))
	process_priority = 30


func _hero() -> Node2D:
	if hero != null and is_instance_valid(hero):
		return hero
	var h: Variant = room.get("hero") if room != null else null
	if h is Node2D:
		hero = h as Node2D
	return hero


func _read_weather() -> void:
	var rg: Variant = room.get("gust") if room != null else null
	var rw: Variant = room.get("wind") if room != null else null
	if rg != null and rw != null:
		gust = clampf(float(rg), 0.0, 1.0)
		wind = clampf(float(rw), -1.0, 1.0)
		return
	var sim: Dictionary = cfg.get("sim", {}) as Dictionary  # a viewer: a slow breeze and now and then a gust
	var period: int = int(sim.get("gust_period_f", 1500))
	var span: int = int(sim.get("gust_len_f", 540))
	var ph: int = _t % period
	var g: float = 0.0
	if ph < span:
		g = sin(float(ph) / float(span) * PI)
	gust = clampf(g, 0.0, 1.0)
	wind = clampf(float(sim.get("breeze", 0.22)) * sin(float(_t) / 310.0) + float(sim.get("gust_wind", 0.8)) * g, -1.0, 1.0)


func _physics_process(_d: float) -> void:
	_t += 1
	if cam == null or not is_instance_valid(cam):
		cam = get_viewport().get_camera_2d()
		if cam == null:
			return
	var c: Vector2 = cam.get_screen_center_position()
	_left = roundf(c.x - 320.0)
	_top = roundf(c.y - 180.0)
	var dc: Vector2 = Vector2.ZERO if _last_cam == Vector2.INF else Vector2(_left, _top) - _last_cam
	_last_cam = Vector2(_left, _top)
	_read_weather()
	var gx: float = float(cfg.get("gust_x", 2.0))
	var wmul: float = 1.0 + gust * float(cfg.get("gust_wind_x", 0.9))
	for i: int in 3:
		var lay: Dictionary = _lay[i]
		var node: Node2D = lay["node"] as Node2D
		node.global_position = Vector2(_left - 32.0, _top - 20.0)
		var n: int = int(lay["n"])
		var pool: int = int(lay["pool"])
		var pos: PackedVector2Array = lay["pos"] as PackedVector2Array
		var spd: PackedFloat32Array = lay["spd"] as PackedFloat32Array
		var drift: PackedFloat32Array = lay["drift"] as PackedFloat32Array
		var fall: float = float(lay["fall"])
		var wk: float = float(lay["wind_k"])
		var par: float = float(lay["par"])
		var vx: float = wind * wk * wmul
		for k: int in pool:
			var p: Vector2 = pos[k]
			p.y += fall * spd[k] * (1.0 + 0.25 * gust)
			p.x += vx * spd[k] + sin(float(_t) * 0.02 + drift[k]) * 0.06 * (i + 1) - dc.x * par
			p.y -= dc.y * par
			pos[k] = Vector2(fposmod(p.x, WIN_W), fposmod(p.y, WIN_H))
		lay["pos"] = pos
		active[i] = mini(pool, int(roundf(float(n) * (1.0 + gust * gx))))  # calm: n flakes; a full whiteout: n x (1 + gust_x)
		node.queue_redraw()


func _draw_depth(i: int) -> void:
	var lay: Dictionary = _lay[i]
	var node: Node2D = lay["node"] as Node2D
	var pos: PackedVector2Array = lay["pos"] as PackedVector2Array
	var col: Color = lay["col"] as Color
	var sz: int = int(lay["size"])
	var cnt: int = active[i]
	var streak: int = 0
	if i == 2:
		streak = int(roundf(gust * absf(wind) * float(cfg.get("streak_px", 3.0))))
	var box: Rect2 = Rect2()
	var use_box: bool = false
	if bool(lay["clear"]):
		var h: Node2D = _hero()
		if h != null:
			var hs: Vector2 = h.global_position - node.global_position + Vector2(0.0, -26.0)
			var bw: float = float(cfg.get("hero_box_w", 44.0))
			var bh: float = float(cfg.get("hero_box_h", 60.0))
			box = Rect2(hs - Vector2(bw, bh) * 0.5, Vector2(bw, bh))
			use_box = true
	var rim: float = 4.0
	for k: int in cnt:
		var p: Vector2 = pos[k]
		var x: float = floorf(p.x)
		var y: float = floorf(p.y)
		if use_box:
			if box.has_point(Vector2(x, y)):
				continue
			if box.grow(rim).has_point(Vector2(x, y)) and (int(x) + int(y)) % 2 == 0:
				continue
		if i == 2 and streak > 0:  # a gust streaks the near flakes sideways: a 1 px tall dash trailing the wind
			var xx: float = x - float(streak) if wind > 0.0 else x
			node.draw_rect(Rect2(xx, y, float(streak + 2), 1.0), col)
		else:
			node.draw_rect(Rect2(x, y, float(sz), float(sz)), col)
