class_name R63Beacons
extends RefCounted
## Run 63 W (W2, WORLD > R63 BEACONS; GG 1 Dec ~22:00: "its hard to tell after tutorial where to go so end of the area should light up or have
## another indicator this applied to other areas outside of tutorial"). ONE in-world light at every route room's way on, in the area's own colour
## (never gold), dim while a foe stands near it or a boss lives, bright when the room is clear. The watcher (started with the area titles') finds
## each new scene's way on: its exit_x (or room_w) on the right, the floor under it found by a ray down from his own height when he comes within
## 900 px (so a canopy or a ledge above never takes it); a story scene names its door spot; the Cairnspire hall with STORY > R63 LAST FIGHT ON
## lights its side door (lane Z's note). Lane A draws art/world/r63/beacon_<area>_{dim,lit}.png (24 x 48, standing on its bottom row); until a
## file exists the beacon is drawn here (a stone post and a lamp in the area's colour, a dithered halo when bright). OFF = nothing is added.

const WATCH_NAME: String = "R63BeaconWatch"
const ART: String = "res://art/world/r63/beacon_%s_%s.png"
const SHAFT_ART: String = "res://art/world/r63/beacon_shaft_%s_%s.png"  ## lane A's shaft (24 x 112), else the code's own
const NEAR_FOE_PX: float = 360.0  ## a living foe this close to the beacon keeps it dim
const PLACE_PX: float = 900.0  ## he comes this close (x) to the way on: the beacon finds its floor and stands
const SHAFT_H: int = 120  ## the light shaft over a beacon (the lead: >= 96 px, unmissable on the dark screens)
const INSET_PX: float = 60.0  ## from the room's right end: the beacon and its shaft stand inside the screen
## The area's own light (A's palette words, 00:20): never gold (#ffc934), never the parry's.
const COLORS: Dictionary = {"home": Color("e8823a"), "forest": Color("2ed0be"), "deep": Color("6aa8ff"), "snow": Color("b5d0ff"),
	"wasteland": Color("ff7a3a"), "cairnspire": Color("8f80f0")}  ## lane A's bright steps (the drawings' own; A's R63 LIGHT reads glow_color)
const SKIP_SCENES: Array[String] = ["res://rooms/story/tutorial58/tutorial58.tscn"]  ## the yard's gates are its way on (their lamps)

static var on_override: int = -1
static var placed: Array[String] = []  ## tests / probes: "<area> <scene> <x> <y>" per beacon placed
static var _watcher: Node = null


static func on() -> bool:
	if on_override >= 0:
		return on_override == 1
	return R63Scope.beacons()


static func watch(tree: SceneTree) -> void:
	if tree == null or tree.root.get_node_or_null(NodePath(WATCH_NAME)) != null:
		return
	if _watcher != null and is_instance_valid(_watcher) and not _watcher.is_queued_for_deletion():
		return
	var w: _Watch = _Watch.new()
	w.name = WATCH_NAME
	_watcher = w
	tree.root.add_child.call_deferred(w)


static func colour(area: String) -> Color:
	return COLORS.get(area, Color("cfe6ff")) as Color


## The way on of a scene's root (world x, a reference y or NAN), or Vector2.INF when it has none known.
static func way_on(root: Node) -> Vector2:
	if root == null:
		return Vector2.INF
	# lane Z's note: with STORY > R63 LAST FIGHT ON the Headmaster's hall leads on through its side door
	if R63Scope.last_fight() and root.get(&"door_rect") is Rect2:
		var dr: Rect2 = root.get(&"door_rect") as Rect2
		if dr.size.x > 0.0:
			return Vector2(dr.position.x + dr.size.x * 0.5, dr.end.y)
	if root.has_method(&"spot") and root.get(&"floor_y") != null and String(root.scene_file_path).begins_with("res://rooms/story/home"):
		return root.call(&"spot", "Door", Vector2.INF) as Vector2  # the home's way out is its door
	var ex: Variant = root.get(&"exit_x")
	if ex is float and float(ex) > 0.0:
		return Vector2(float(ex) - INSET_PX, NAN)
	var rw: Variant = root.get(&"room_w")
	if rw is float and float(rw) > 640.0:
		return Vector2(float(rw) - INSET_PX, NAN)
	return Vector2.INF


class _Watch extends Node:
	var _scene_id: int = 0
	var _beacon: Beacon = null

	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_PAUSABLE

	func _physics_process(_d: float) -> void:
		if not Chain.active and not Story.active:
			queue_free()
			R63Beacons._watcher = null
			return
		var cs: Node = get_tree().current_scene
		if cs == null:
			return
		if cs.get_instance_id() != _scene_id:
			_scene_id = cs.get_instance_id()
			_beacon = null
			if not R63Beacons.on() or SKIP_SCENES.has(cs.scene_file_path):
				return
			var area: String = R62Titles.area_of(cs.scene_file_path)
			if area == "":
				return
			var b: Beacon = Beacon.new()
			b.name = "R63Beacon"
			b.area = area
			b.root = cs
			cs.add_child(b)
			_beacon = b


## One way-on light. It waits (unseen) until he is within PLACE_PX of its x, then finds its floor under his line and stands there.
class Beacon extends Node2D:
	var area: String = ""
	var root: Node = null
	var at: Vector2 = Vector2.INF
	var stood: bool = false
	var bright: bool = false
	var f: int = 0
	var _dim_tex: Texture2D = null
	var _lit_tex: Texture2D = null
	var _shaft_dim: Texture2D = null
	var _shaft_lit: Texture2D = null
	var _tipped: bool = false
	var fixed_at: Vector2 = Vector2.INF  ## a beacon placed by its owner (an arena's exit): stands here at once
	var lit_override: int = -1  ## its owner says dim (0) / lit (1); -1 = the room's own clear rule
	var glow_color: Color = Color.WHITE  ## lane A's WORLD > R63 LIGHT (R63CharLight.sources, group r63_glow): it lights him as he passes
	var glow_on: bool = false

	func _ready() -> void:
		z_index = -2
		visible = false
		glow_color = R63Beacons.colour(area)
		add_to_group(&"r63_glow")
		var pd: String = R63Beacons.ART % [area, "dim"]
		var pl: String = R63Beacons.ART % [area, "lit"]
		_dim_tex = load(pd) as Texture2D if ResourceLoader.exists(pd) else null
		_lit_tex = load(pl) as Texture2D if ResourceLoader.exists(pl) else null
		var sd: String = R63Beacons.SHAFT_ART % [area, "dim"]
		var sl: String = R63Beacons.SHAFT_ART % [area, "lit"]
		_shaft_dim = load(sd) as Texture2D if ResourceLoader.exists(sd) else null
		_shaft_lit = load(sl) as Texture2D if ResourceLoader.exists(sl) else null

	func _physics_process(_d: float) -> void:
		f += 1
		var h: Node2D = get_tree().get_first_node_in_group(&"hero") as Node2D
		if h == null:
			return
		if not stood and fixed_at != Vector2.INF:
			global_position = fixed_at.round()
			stood = true
			visible = true
		if not stood:
			if f % 10 != 0:
				return
			at = R63Beacons.way_on(root)
			if at == Vector2.INF or absf(h.global_position.x - at.x) > R63Beacons.PLACE_PX:
				return
			var y: float = at.y if not is_nan(at.y) else _floor_under(at.x, h.global_position.y)
			if is_nan(y):
				return
			global_position = Vector2(roundf(at.x), roundf(y))
			stood = true
			visible = true
			R63Beacons.placed.append("%s %s %d %d" % [area, root.scene_file_path, int(global_position.x), int(global_position.y)])
			print("R63W BEACON %s at (%d, %d) in %s" % [area, int(global_position.x), int(global_position.y), root.scene_file_path])
		if f % 15 == 0:
			var b: bool = _clear() if lit_override < 0 else lit_override == 1
			if b != bright:
				bright = b
				if bright and stood and not _tipped and absf(h.global_position.x - global_position.x) <= 640.0:
					_tipped = true
					R63Tips.request(&"where")  # lane K's tip line (C6, K + W): FOLLOW THE LIGHT, at most 3 times a profile
			glow_on = bright and stood
			queue_redraw()

	## Where its light comes from (lane A's R63CharLight reads it): the lantern's glass, ~36 px over its foot.
	func glow_at() -> Vector2:
		return global_position + Vector2(0.0, -36.0)

	## The way-on shaft (the lead's readers, round 1: the Forest, the Deep, the Snow and the Wasteland exits read 0 sure; "this way" needs more
	## than a small lantern): a column of the area's light rising SHAFT_H px from the lamp, an ordered dither that thins with height and with the
	## distance from its 2 px core (alpha 0 / 255 only; no ring, no orb); dim (sparse, the colour darkened) while a foe is near or a boss lives,
	## full when the room is clear. Never gold.
	func _draw_shaft(c: Color, top_y: float) -> void:
		const B: Array = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]
		var col: Color = c if bright else c.darkened(0.45)
		var core: Color = c.lightened(0.55) if bright else c.darkened(0.2)
		var h: int = R63Beacons.SHAFT_H
		var half: int = 7
		var drift: int = (f / 20) % 4  # the dither crawls upward 1 px every 20 ticks (whole pixels)
		for yy: int in h:
			var y: float = top_y - float(yy)
			var up: float = float(yy) / float(h)  # 0 at the lamp, 1 at the top
			for xx: int in range(-half, half + 1):
				var ax: int = absi(xx)
				var dens: float = (1.0 - up) * (1.0 - float(ax) / float(half + 1))  # 0..1
				if not bright:
					dens *= 0.45
				if ax <= 0 and up < 0.85:
					draw_rect(Rect2(float(xx), y, 1.0, 1.0), core if up < 0.6 else col)
					continue
				var thr: float = float(int((B[posmod(yy + drift, 4)] as Array)[posmod(xx, 4)])) / 16.0
				if thr < dens:
					draw_rect(Rect2(float(xx), y, 1.0, 1.0), col)


	## The floor under x near his own height: a ray from 140 px above his feet down 520 px (the first solid it meets).
	func _floor_under(x: float, hy: float) -> float:
		var space: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
		var q: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(Vector2(x, hy - 140.0), Vector2(x, hy + 380.0), Actor.L_WORLD)
		var hit: Dictionary = space.intersect_ray(q)
		if hit.is_empty():
			return NAN
		return float((hit["position"] as Vector2).y)

	func _clear() -> bool:
		if not get_tree().get_nodes_in_group(&"bosses").is_empty():
			for bn: Node in get_tree().get_nodes_in_group(&"bosses"):
				if is_instance_valid(bn) and (bn as Node2D) != null and (bn as Node2D).is_visible_in_tree() and bn.get(&"dead") != true:
					return false
		for e: Node in get_tree().get_nodes_in_group(&"enemies"):
			var en: Node2D = e as Node2D
			if en != null and en.is_visible_in_tree() and en.global_position.distance_to(global_position) <= R63Beacons.NEAR_FOE_PX:
				return false
		return true

	func _draw() -> void:
		var c: Color = R63Beacons.colour(area)
		var tex: Texture2D = _lit_tex if bright else _dim_tex
		if tex != null:
			draw_texture(tex, Vector2(-roundf(float(tex.get_width()) * 0.5), -float(tex.get_height())))
		else:
			# the stand-in: a stone post 6 x 40 with a cap, a lamp 6 x 8 in the area's colour (dark when dim)
			var stone: Color = Color("4b4357")
			var edge: Color = Color("1d1b29")
			draw_rect(Rect2(-4.0, -42.0, 8.0, 42.0), edge)
			draw_rect(Rect2(-3.0, -41.0, 6.0, 41.0), stone)
			draw_rect(Rect2(-5.0, -44.0, 10.0, 3.0), edge)
			var lamp: Color = c if bright else c.darkened(0.55)
			draw_rect(Rect2(-3.0, -53.0, 6.0, 9.0), edge)
			draw_rect(Rect2(-2.0, -52.0, 4.0, 7.0), lamp)
			if bright:
				draw_rect(Rect2(-1.0, -51.0, 2.0, 3.0), Color(1.0, 1.0, 1.0))
		var shaft: Texture2D = _shaft_lit if bright else _shaft_dim
		if shaft != null and tex != null:  # lane A's drawn shaft: its bottom row on the cage's top (the lantern's y 4)
			draw_texture(shaft, Vector2(-roundf(float(shaft.get_width()) * 0.5), -float(tex.get_height()) + 4.0 - float(shaft.get_height())))
		else:
			_draw_shaft(c, -float(tex.get_height()) + 6.0 if tex != null else -50.0)
		if bright and tex == null:  # the stand-in's halo only (lane A's lit drawing carries its own; a ring round it read as an orb at 3x, Run 25 lesson 2): an ordered-dither ring (alpha 0 / 255 only), breathing 1 px every 30 ticks
			var r: float = (13.0 if tex == null else 17.0) + float((f / 30) % 2)
			var cy: float = -49.0 if tex == null else -float(tex.get_height()) + 13.0
			for yy: int in range(-int(r), int(r) + 1):
				for xx: int in range(-int(r), int(r) + 1):
					var d2: float = float(xx * xx + yy * yy)
					if d2 > r * r or d2 < (36.0 if tex == null else 100.0):
						continue
					if (xx + yy) % 2 == 0 and (absi(xx) + absi(yy * 2)) % 3 != 0:
						continue
					if d2 > (r - 4.0) * (r - 4.0) and (xx * 3 + yy) % 4 != 0:
						continue
					draw_rect(Rect2(float(xx), cy + float(yy), 1.0, 1.0), c)
