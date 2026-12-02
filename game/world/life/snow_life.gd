class_name SnowLife
extends Node2D
## Run 37 lane E (lead 04:10, reserve item 2): the Snow's AMBIENT LIFE, three small things, all silent, all drawn in code on whole pixels, nothing scaled, behind the hero:
##   MOTHS   2-4 ice moths (1-2 px) circling each rest lantern, fire and brazier, brightest near the source (a three-step colour by distance: warm, pale, dim);
##   CROWS   a few ash-crows drifting high over the trail's S1/S2 (a flock every ~2000 px ahead of him): they glide on a slow wing and SCATTER (fast wings, away and up, off the screen) when he comes near;
##   PRINTS  footprints in the snow under him on S1 / S2 / S5 ground that fill in behind him over ~4 s (3 px, 2 px, 1 px, gone; a 1 px heap of kicked snow at the heel that goes first).
## One node each (Moths, Crows, Prints), each one _draw, culled to the camera, nothing but a few rects: the whole thing is far under 0.3 ms. F2 WORLD > R37 SNOW LIFE turns the three off.
## Built by SnowLook (one line) for every Snow piece, and by the Rimefang arena for its braziers. Numbers are consts here (the F2 row is the one switch).

const ROW: StringName = &"r37e_snow_life"
const DEFAULT_ON: bool = true  ## ON since Run 41 (the lead saw it at 1x: the moths at the lanterns; the footprints are cut); F2 WORLD > R37 SNOW LIFE turns it off; GG's saved file follows through F2Tunables.MIGRATIONS version 3
const Z_MOTHS: int = -1  ## behind the hero (0), over the lamp's own drawing when they overlap
const Z_CROWS: int = -70  ## over the far bands (-92..-75), behind the play pictures (-40)
const Z_PRINTS: int = -39  ## on the play picture (-40), behind the hero
const LAMP_UP_PX: float = 38.0  ## SnowLantern: the lamp's centre is this far above its foot
const BRAZIER_UP_PX: float = 34.0  ## the arena's braziers: the flame's centre above the bowl's base

# colours: palette-near whole-pixel colours, never gold, never crimson
const MOTH_WARM: Color = Color("f2e0c0")
const MOTH_PALE: Color = Color("c4d0f4")
const MOTH_DIM: Color = Color("8493c4")
const CROW_ASH: Color = Color("232842")  ## darker than the dusk sky behind them: a silhouette
const CROW_TIP: Color = Color("4a557c")  ## the wing tips catch a little of the aurora
const PRINT_PIT: Color = Color("263058")
const PRINT_HEAP: Color = Color("9ac4cc")

const CROW_FLOCK_GAP_PX: float = 2000.0
const CROW_NEAR_PX: float = 150.0  ## he comes this near (x) and they scatter
const CROW_MAX: int = 9
const PRINT_STEP_PX: float = 15.0
const PRINT_LIFE_F: int = 240
const PRINT_MAX: int = 80

var room: Node2D = null
var cam: Camera2D = null
var scene_id: String = "trail"
var moths: Moths = null
var crows: Crows = null
var prints: Prints = null
var hero_ref: Hero = null


static func register_f2() -> void:
	if F2Tunables.has(ROW):
		return
	F2Tunables.add_toggle("WORLD", ROW, "R37 SNOW LIFE",
		"ON (Run 37 E; ON by default since Run 41): ice moths circle the rest lanterns, fires and braziers; ash-crows drift high over the trail and scatter when you come near; All silent, all behind you (the footprints were cut in Run 41). OFF: none of it", DEFAULT_ON)


static func on() -> bool:
	return F2Tunables.has(ROW) and F2Tunables.get_b(ROW, DEFAULT_ON)


## `host` is a SnowRoom or the Rimefang arena; `scene` is its id ("trail", "ridge", "falls", "mountain", "boss"). Registers the F2 row (room setup, never lazily).
static func build(host: Node2D, camera: Camera2D, scene: String) -> SnowLife:
	register_f2()
	if host == null or not on():
		return null
	var l: SnowLife = SnowLife.new()
	l.name = "SnowLife"
	l.room = host
	l.cam = camera
	l.scene_id = scene
	host.add_child(l)
	return l


func _ready() -> void:
	add_to_group(&"snow_life")
	top_level = true  # world coordinates: every child draws in world px
	global_position = Vector2.ZERO
	moths = Moths.new()
	moths.name = "Moths"
	moths.life = self
	moths.z_index = Z_MOTHS
	add_child(moths)
	crows = Crows.new()
	crows.name = "Crows"
	crows.life = self
	crows.z_index = Z_CROWS
	crows.enabled = scene_id == "trail"
	add_child(crows)
	prints = Prints.new()
	prints.name = "Prints"
	prints.life = self
	prints.z_index = Z_PRINTS
	add_child(prints)
	moths.start()


## The hero (a SnowRoom has one; a test host sets hero_ref).
func hero() -> Hero:
	if hero_ref != null and is_instance_valid(hero_ref):
		return hero_ref
	var h: Variant = room.get(&"hero") if room != null else null
	if h is Hero:
		hero_ref = h as Hero
		return hero_ref
	hero_ref = get_tree().get_first_node_in_group(&"hero") as Hero
	return hero_ref


## A source of light the moths circle (a world point, the flame's or lamp's centre) and how many.
func add_source(at: Vector2, n: int = 3) -> void:
	if moths != null:
		moths.add_source("m%d_%d" % [roundi(at.x), roundi(at.y)], at, n)


## The sub-area under him ("s1" ...), "" when the host has none (the arena).
func sub_id() -> String:
	var s: Variant = room.get(&"sub") if room != null else null
	return String(s) if s != null else ""


func in_view(p: Vector2, margin: float = 60.0) -> bool:
	if cam == null or not is_instance_valid(cam):
		return true
	var c: Vector2 = cam.get_screen_center_position()
	return absf(p.x - c.x) <= 320.0 + margin and absf(p.y - c.y) <= 180.0 + margin


# ================================================================== MOTHS
class Moths extends Node2D:
	var life: SnowLife = null
	var sources: Dictionary[String, Dictionary] = {}  ## key -> {pos, n, seed, node}
	var t: int = 0
	var visible_moths: int = 0  ## drawn last frame (tests)

	func start() -> void:
		var rd: Variant = life.room.get(&"rd") if life.room != null else null
		if rd is Dictionary:
			for lv: Variant in ((rd as Dictionary).get("lights", []) as Array):
				var l: Dictionary = lv as Dictionary
				var kind: String = String(l.get("kind", ""))
				if kind == "fire":
					add_source("d%d_%d" % [int(l.get("x", 0)), int(l.get("y", 0))], Vector2(float(l.get("x", 0)), float(l.get("y", 0))), 4)
				elif kind == "brazier":
					add_source("d%d_%d" % [int(l.get("x", 0)), int(l.get("y", 0))], Vector2(float(l.get("x", 0)), float(l.get("y", 0))), 3)
		_scan()

	func add_source(key: String, at: Vector2, n: int, node: Node = null) -> void:
		if sources.has(key):
			return
		var r: RandomNumberGenerator = RandomNumberGenerator.new()
		r.seed = int(hash(key))
		var list: Array[Dictionary] = []
		for i: int in clampi(n, 2, 4):
			var dir: float = -1.0 if r.randf() < 0.5 else 1.0
			list.append({"rx": r.randf_range(8.0, 19.0), "ry": r.randf_range(5.0, 12.0), "w": dir * r.randf_range(0.7, 1.5), "ph": r.randf() * TAU, "wob": r.randf() * TAU, "flap": r.randi_range(0, 7)})
		sources[key] = {"pos": at, "moths": list, "node": node}

	func _scan() -> void:
		for n: Node in get_tree().get_nodes_in_group(&"snow_lantern"):
			if n is Node2D and (n as Node2D).is_inside_tree():
				var p: Vector2 = (n as Node2D).global_position + Vector2(0.0, -SnowLife.LAMP_UP_PX)
				add_source("l%d_%d" % [roundi(p.x), roundi(p.y)], p, 3, n)
		for k: String in sources.keys():  # a lantern whose chunk streamed out takes its moths with it
			var nd: Variant = sources[k].get("node")
			if nd != null and not is_instance_valid(nd):
				sources.erase(k)

	## A moth's world position at tick `tk` (tests read it too).
	static func moth_at(src: Vector2, m: Dictionary, tk: int) -> Vector2:
		var a: float = float(m["ph"]) + float(m["w"]) * float(tk) / 60.0
		var x: float = src.x + cos(a) * float(m["rx"]) + sin(float(tk) * 0.11 + float(m["wob"])) * 2.0
		var y: float = src.y + sin(a * 1.3) * float(m["ry"]) + cos(float(tk) * 0.17 + float(m["wob"])) * 1.5
		return Vector2(roundf(x), roundf(y))

	func _physics_process(_d: float) -> void:
		t += 1
		if t % 45 == 0:
			_scan()
		queue_redraw()

	func _draw() -> void:
		visible_moths = 0
		for k: String in sources.keys():
			var s: Dictionary = sources[k]
			var src: Vector2 = s["pos"] as Vector2
			if not life.in_view(src, 40.0):
				continue
			for m: Dictionary in (s["moths"] as Array):
				var p: Vector2 = moth_at(src, m, t)
				var d: float = p.distance_to(src)
				var col: Color = SnowLife.MOTH_WARM if d < 9.0 else (SnowLife.MOTH_PALE if d < 16.0 else SnowLife.MOTH_DIM)
				# Run 41 A (1x look: the 1-2 px specks were 2-10 changed pixels a screen, invisible): a 2 px body, two wings that flick up and down, a dim spark behind it. Positions are unchanged.
				var dir: float = 1.0 if float(m["w"]) > 0.0 else -1.0
				var up: bool = ((t + int(m["flap"])) / 4) % 2 == 0
				draw_rect(Rect2(p.x, p.y, 2, 1), col)
				draw_rect(Rect2(p.x - 1.0, p.y + (-1.0 if up else 1.0), 1, 1), col)
				draw_rect(Rect2(p.x + 2.0, p.y + (-1.0 if up else 1.0), 1, 1), SnowLife.MOTH_DIM)
				draw_rect(Rect2(p.x - 2.0 * dir, p.y, 1, 1), SnowLife.MOTH_DIM)
				visible_moths += 1


# ================================================================== CROWS
class Crows extends Node2D:
	var life: SnowLife = null
	var enabled: bool = true
	var birds: Array[Dictionary] = []  ## {p, v, face, state, t, delay, ph, f}
	var t: int = 0
	var next_flock_x: float = 600.0
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	var floor_ref: float = INF
	var scattered: int = 0  ## birds that took off (tests)
	# wing frames (dx, dy), facing right: 0 up (a V), 1 glide (a flat line), 2 down (a roof)
	const FRAMES: Array[Array] = [
		[Vector2i(-2, -2), Vector2i(-1, -1), Vector2i(0, 0), Vector2i(1, -1), Vector2i(2, -2), Vector2i(2, 0)],
		[Vector2i(-3, 0), Vector2i(-2, 0), Vector2i(-1, 0), Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0)],
		[Vector2i(-2, 1), Vector2i(-1, 0), Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 1), Vector2i(2, 0)],
	]

	func _ready() -> void:
		rng.seed = int(hash(life.scene_id)) + 17

	func _physics_process(_d: float) -> void:
		if not enabled:
			return
		t += 1
		var h: Hero = life.hero()
		if h == null:
			return
		if h.is_on_floor():
			floor_ref = h.global_position.y
		if t % 15 == 0 and floor_ref != INF and h.global_position.x > next_flock_x and birds.size() < SnowLife.CROW_MAX - 3:
			_spawn_flock(h.global_position.x + 520.0)
			next_flock_x = h.global_position.x + SnowLife.CROW_FLOCK_GAP_PX + rng.randf() * 700.0
		var hx: float = h.global_position.x
		for b: Dictionary in birds:
			var p: Vector2 = b["p"] as Vector2
			if b["state"] == &"drift":
				p.x += float(b["face"]) * 0.22
				p.y = float(b["y0"]) + sin(float(t) / 55.0 + float(b["ph"])) * 3.0
				if absf(p.x - hx) < SnowLife.CROW_NEAR_PX or int(b.get("alarm", 0)) > 0:
					b["alarm"] = int(b.get("alarm", 0)) + 1
					if int(b["alarm"]) > int(b["delay"]):
						b["state"] = &"flee"
						b["t"] = 0
						b["face"] = 1.0 if p.x >= hx else -1.0
						scattered += 1
						for o: Dictionary in birds:  # the flock goes together, a few ticks apart
							if o != b and o["state"] == &"drift" and absf((o["p"] as Vector2).x - p.x) < 120.0 and int(o.get("alarm", 0)) == 0:
								o["alarm"] = 1
			else:
				b["t"] = int(b["t"]) + 1
				p.x += float(b["face"]) * 1.7
				p.y -= 1.1 + minf(float(b["t"]) / 120.0, 0.8)
			b["p"] = p
		for i: int in range(birds.size() - 1, -1, -1):  # gone: far behind him, or a scattered bird high and far
			var bx: float = (birds[i]["p"] as Vector2).x
			var by: float = (birds[i]["p"] as Vector2).y
			if bx < hx - 900.0 or (birds[i]["state"] == &"flee" and (int(birds[i]["t"]) > 260 or by < floor_ref - 520.0)):
				birds.remove_at(i)
		queue_redraw()

	func _spawn_flock(x: float) -> void:
		var n: int = rng.randi_range(2, 4)
		var face: float = -1.0 if rng.randf() < 0.5 else 1.0
		var y0: float = floor_ref - rng.randf_range(125.0, 165.0)
		for i: int in n:
			birds.append({"p": Vector2(x + float(i) * rng.randf_range(16.0, 34.0), y0 + rng.randf_range(-16.0, 16.0)), "y0": y0 + rng.randf_range(-16.0, 16.0), "face": face, "state": &"drift", "t": 0,
				"delay": rng.randi_range(0, 14), "ph": rng.randf() * TAU, "f": rng.randi_range(0, 59)})

	func _draw() -> void:
		for b: Dictionary in birds:
			var p: Vector2 = b["p"] as Vector2
			if not life.in_view(p, 20.0):
				continue
			var fleeing: bool = b["state"] == &"flee"
			var tk: int = t + int(b["f"])
			var fr: int
			if fleeing:
				fr = [0, 1, 2, 1][(tk / 3) % 4]  # quick wings
			else:
				fr = [1, 1, 1, 1, 1, 1, 0, 1, 1, 2, 1, 1][(tk / 9) % 12]  # a long glide, a slow beat
			var face: float = float(b["face"])
			var px: int = roundi(p.x)
			var py: int = roundi(p.y)
			for c: Vector2i in (FRAMES[fr] as Array):
				var wing_tip: bool = absi(c.x) >= 2
				draw_rect(Rect2(px + int(face) * c.x, py + c.y, 1, 1), SnowLife.CROW_TIP if wing_tip and fr != 1 else SnowLife.CROW_ASH)


# ================================================================== PRINTS
class Prints extends Node2D:
	var life: SnowLife = null
	var marks: Array[Dictionary] = []  ## {x, y, t0, dir}
	var t: int = 0
	var last_x: float = INF
	var stamped: int = 0  ## prints made (tests)

	func active() -> bool:
		var sub: String = life.sub_id()
		# Run 41 A: CUT in the game (looked at 1x: 3 px dark dashes on the lip read as specks, and after a jump they floated); the test host keeps the mechanic alive
		return life.scene_id == "test"

	func _physics_process(_d: float) -> void:
		t += 1
		var h: Hero = life.hero()
		if h != null and active() and h.is_on_floor() and absf(h.velocity.x) > 24.0 and _snow_under(h):
			var x: float = h.global_position.x
			if last_x == INF or absf(x - last_x) >= SnowLife.PRINT_STEP_PX:
				last_x = x
				marks.append({"x": roundf(x), "y": roundf(h.global_position.y), "t0": t, "dir": 1 if h.velocity.x > 0.0 else -1})
				stamped += 1
				if marks.size() > SnowLife.PRINT_MAX:
					marks.remove_at(0)
		elif h != null and not h.is_on_floor():
			last_x = INF  # a jump breaks the trail: the next landing starts a new line
		while not marks.is_empty() and t - int(marks[0]["t0"]) >= SnowLife.PRINT_LIFE_F:
			marks.remove_at(0)
		queue_redraw()

	## Not on ice, a bridge or a crumbling slab: the snow itself.
	func _snow_under(h: Hero) -> bool:
		for i: int in h.get_slide_collision_count():
			var c: KinematicCollision2D = h.get_slide_collision(i)
			if c.get_normal().y < -0.7:
				var o: Object = c.get_collider()
				if o is SnowIce or o is SnowThinIce or o is SnowCrumble:
					return false
		return true

	func _draw() -> void:
		for m: Dictionary in marks:
			var p: Vector2 = Vector2(float(m["x"]), float(m["y"]))
			if not life.in_view(p, 8.0):
				continue
			var age: int = t - int(m["t0"])
			var w: int = 3 if age < 80 else (2 if age < 150 else 1)
			var x0: int = int(p.x) - 1
			if int(m["dir"]) < 0 and w < 3:
				x0 += 3 - w  # it fills in from the heel
			draw_rect(Rect2(x0, int(p.y), w, 1), SnowLife.PRINT_PIT)
			if age < 70:  # the kicked heap at the heel
				draw_rect(Rect2(int(p.x) - 2 * int(m["dir"]), int(p.y) - 1, 1, 1), SnowLife.PRINT_HEAP)
