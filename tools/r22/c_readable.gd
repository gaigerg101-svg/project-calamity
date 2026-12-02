extends Node
## Run 22 lane C (copied from tools/r21/a_readable.gd): the same probe in the Trials' rooms. (Run 21 lane A, P1, "readable on every background"): how well the hero reads against what is behind him, in the 8 places the player
## meets him: the opening's 3 sky lessons (drift, attack, parry), the landing room, the Hall, the Cloister, the Fall and the ride.
## Numbers first (lean): per place, from the frame as drawn (640x360, windowed, sRGB), with his drawn body pixels read exactly
## (DrawnOverlap._drawn_mask: his body sprites' opaque pixels, no weapon, eye or wing layers):
##   edge   the mean luminance gap across his silhouette edge: each body pixel on his outline vs the screen pixel just outside it
##   body   |mean luminance of his body pixels - mean luminance of the 8 px ring round them| (dark on dark = small)
##   score  (edge + body) / 2, the one number the acceptance compares (every place >= the Hall's Run 20 score)
## Luminance = Rec.709 on sRGB 0..255. Three samples per place (10 ticks apart), averaged. Desire is frozen where it stands.
##   python tools/r21/a_readable.py [--label=x] [--stills] [--f2=row=value ...]   (runs this scene through godot_slot)
##   scene args: -- --out=<abs json> [--stills=<abs dir>] [--f2=row=value] [--only=hall,fall]
## Never writes GG's user:// (godot_slot gives the run its own).

const FINALE: String = "res://rooms/finale/finale.tscn"
const OPENING: String = "res://rooms/finale/opening.tscn"
const LANDING: String = "res://rooms/showcase/landing.tscn"
const TRIALS_ROOM: String = "res://rooms/trials/trials_room.tscn"
## place -> [room index, hero x, hero y (0 = the floor)]
const SPOTS: Dictionary[String, Array] = {
	"yard_floor": [0, 330, 0], "yard_floor_b": [0, 760, 0], "yard_ledge": [0, 600, 246], "yard_column": [0, 336, 284],
	"gallery_floor": [1, 330, 0], "gallery_floor_b": [1, 780, 0], "gallery_balcony": [1, 390, 224], "gallery_top": [1, 584, 176],
	"cistern_floor": [2, 330, 0], "cistern_floor_b": [2, 900, 0], "cistern_slab": [2, 706, 272], "cistern_top": [2, 878, 226],
	"loft_floor": [3, 300, 0], "loft_floor_b": [3, 800, 0], "loft_beam": [3, 394, 214], "loft_top": [3, 560, 160],
	"chapel_floor": [4, 330, 0], "chapel_floor_b": [4, 1000, 0], "chapel_tribune": [4, 481, 214], "chapel_tribune_b": [4, 1271, 262],
	"processional_floor": [5, 300, 0], "processional_floor_b": [5, 700, 0],
}
const PLACES: Array[String] = ["yard_floor", "yard_floor_b", "yard_ledge", "yard_column", "gallery_floor", "gallery_floor_b", "gallery_balcony", "gallery_top", "cistern_floor", "cistern_floor_b", "cistern_slab", "cistern_top", "loft_floor", "loft_floor_b", "loft_beam", "loft_top",
	"chapel_floor", "chapel_floor_b", "chapel_tribune", "chapel_tribune_b", "processional_floor", "processional_floor_b"]
const RING: int = 8
const SAMPLES: int = 3

var out_path: String = ""
var stills_dir: String = ""
var only: Array[String] = []
var results: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Loadout.persist = false
	Loadout.save_path = ""
	F2Tunables.persist = false
	SkillNodes.persist = false
	Beats.persist = false
	HeroHud.card_seen = true
	var f2: Array[String] = []
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_path = a.substr(6)
		elif a.begins_with("--stills="):
			stills_dir = a.substr(9)
		elif a.begins_with("--f2="):
			f2.append(a.substr(5))
		elif a.begins_with("--only="):
			for s: String in a.substr(7).split(",", false):
				only.append(s)
	if out_path == "":
		out_path = ProjectSettings.globalize_path("res://proofs/r22/c/readable_now.json")
	DirAccess.make_dir_recursive_absolute(out_path.get_base_dir())
	if stills_dir != "":
		DirAccess.make_dir_recursive_absolute(stills_dir)
	await get_tree().process_frame
	F2Tunables.set_value(CheatsPage.GOD, true)
	for kv: String in f2:
		var p: PackedStringArray = kv.split("=", false, 1)
		if p.size() == 2:
			F2Tunables.set_value(StringName(p[0]), _val(p[1]))
	for place: String in PLACES:
		if not only.is_empty() and not only.has(place):
			continue
		var r: Dictionary = await _place(place)
		results[place] = r
		print("R22C readable %-10s score %5.1f  edge %5.1f  body %5.1f  hero L %5.1f  ring L %5.1f  px %d" % [place, float(r.get("score", -1.0)),
			float(r.get("edge", -1.0)), float(r.get("body", -1.0)), float(r.get("hero_l", -1.0)), float(r.get("ring_l", -1.0)), int(r.get("px", 0))])
	var f: FileAccess = FileAccess.open(out_path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(results, " "))
		f.close()
	get_tree().quit(0)


func _val(s: String) -> Variant:
	if s == "true" or s == "on":
		return true
	if s == "false" or s == "off":
		return false
	if s.is_valid_float():
		return float(s)
	return s


func _phys(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _place(place: String) -> Dictionary:
	Beats.reset_for_test()
	var spot: Array = SPOTS[place]
	Trials.active = true  # Run 24 C: the room index is the chain's (all six rooms; the checkpoint to a test path, no scene change)
	Trials.chain = true
	Chain.chain_path = "user://tests/c_readable_chain.cfg"
	Chain.scene_handler = func(_p: String) -> void: pass
	Trials.scene_handler = func(_p: String) -> void: pass
	Trials.room_index = int(spot[0])
	var r: Node = _add(TRIALS_ROOM)
	r.set(&"wave", 99)  # no enemies
	await _phys(4)
	var h: Hero = r.get_node(^"Hero") as Hero
	var y: float = float(spot[2]) if float(spot[2]) > 0.0 else 320.0
	h.global_position = Vector2(float(spot[1]), y)
	h.velocity = Vector2.ZERO
	var cam: PixelCamera = r.get(&"cam") as PixelCamera
	if cam != null:
		cam.reset()
	await _phys(40)
	var res: Dictionary = await _measure(place, h, h)
	await _close(r)
	return res


func _add(path: String) -> Node:
	var r: Node = (load(path) as PackedScene).instantiate()
	r.name = "World"
	get_tree().root.add_child(r)
	get_tree().current_scene = r
	return r


func _finale(cp: int) -> FinaleRoom:
	ArenaStack.register_f2()
	FinaleRoom.start_checkpoint = cp
	FinaleRoom.skip_beats = true
	GameState.door_arrival = &""
	var room: FinaleRoom = _add(FINALE) as FinaleRoom
	await _phys(30)
	if room.desire != null:
		room.desire.process_mode = Node.PROCESS_MODE_DISABLED
	return room


## The opening: the awakening off (straight to the first lesson); each lesson measured LESSON_AT ticks in (a player is in it about that long),
## then finished by hand, so the backdrop has scrolled as far as in play. One load gives all three lessons.
const LESSON_AT: int = 60
var _opening_res: Dictionary = {}


func _opening(i: int) -> Dictionary:
	if i > 0:
		return _opening_res.get(PLACES[i], {"error": "opening not run"}) as Dictionary
	F2Tunables.set_value(OpeningFall.AWAKEN_ROW, false)
	var room: OpeningFall = _add(OPENING) as OpeningFall
	var h: Hero = room.get_node(^"Hero") as Hero
	for k: int in 3:
		var guard: int = 0
		while not (room.stage == &"lesson" and room.lesson == k) and guard < 900:
			await _phys(1)
			guard += 1
		await _phys(LESSON_AT)
		var res: Dictionary = await _measure(PLACES[k], h, h)
		res["guard"] = guard
		res["stage"] = "%s:%d" % [room.stage, room.lesson]
		_opening_res[PLACES[k]] = res
		if k < 2:
			room.reps_done = 99
			room.call(&"_finish", true)
	await _close(room)
	return _opening_res[PLACES[0]] as Dictionary


func _close(room: Node) -> void:
	get_tree().paused = false
	Beats.clear()
	if room.get_parent() != null:
		room.get_parent().remove_child(room)
	room.queue_free()
	await _phys(6)


static func lum(c: Color) -> float:
	return (0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b) * 255.0


func _grab() -> Image:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	img.linear_to_srgb()
	img.convert(Image.FORMAT_RGB8)
	return img


## SAMPLES frames 10 ticks apart; each frozen (the tree paused) while it is read.
func _measure(place: String, body_root: Node2D, at: Node2D) -> Dictionary:
	var acc: Dictionary = {"edge": 0.0, "body": 0.0, "hero_l": 0.0, "ring_l": 0.0, "px": 0}
	var n: int = 0
	for s: int in SAMPLES:
		if s > 0:
			await _phys(10)
		get_tree().paused = true
		await get_tree().process_frame
		var img: Image = await _grab()
		var m: Dictionary = measure_image(img, body_root, at)
		get_tree().paused = false
		if int(m.get("px", 0)) < 40:
			continue
		n += 1
		for k: String in ["edge", "body", "hero_l", "ring_l"]:
			acc[k] = float(acc[k]) + float(m[k])
		acc["px"] = int(acc["px"]) + int(m["px"])
		if stills_dir != "" and s == 0:
			var bb: Rect2i = m["bbox"] as Rect2i
			var c: Rect2i = Rect2i(bb.get_center() - Vector2i(48, 48), Vector2i(96, 96)).intersection(Rect2i(0, 0, img.get_width(), img.get_height()))
			var crop: Image = img.get_region(c)
			crop.resize(c.size.x * 3, c.size.y * 3, Image.INTERPOLATE_NEAREST)
			crop.save_png(stills_dir.path_join("%s.png" % place))
	if n == 0:
		return {"error": "no body pixels", "px": 0}
	var out: Dictionary = {}
	for k2: String in ["edge", "body", "hero_l", "ring_l"]:
		out[k2] = snappedf(float(acc[k2]) / float(n), 0.1)
	out["px"] = int(acc["px"]) / n
	out["score"] = snappedf((float(out["edge"]) + float(out["body"])) * 0.5, 0.1)
	out["samples"] = n
	return out


## The numbers for one frame: his drawn body pixels (world) to screen through his canvas transform, then edge / body gaps.
static func measure_image(img: Image, body_root: Node2D, at: Node2D) -> Dictionary:
	var box: Rect2 = Rect2(at.global_position + Vector2(-64.0, -96.0), Vector2(128.0, 128.0))
	var wm: Dictionary = DrawnOverlap._drawn_mask(body_root, box, body_root is Hero)
	var xf: Transform2D = at.get_global_transform_with_canvas() * at.get_global_transform().affine_inverse()
	var mask: Dictionary = {}
	var lo: Vector2i = Vector2i(100000, 100000)
	var hi: Vector2i = Vector2i(-100000, -100000)
	var w: int = img.get_width()
	var h: int = img.get_height()
	for k: Variant in wm.keys():
		var wp: Vector2i = k as Vector2i
		var sp: Vector2 = xf * (Vector2(wp) + Vector2(0.5, 0.5))
		var p: Vector2i = Vector2i(floori(sp.x), floori(sp.y))
		if p.x < 0 or p.y < 0 or p.x >= w or p.y >= h:
			continue
		mask[p] = true
		lo = Vector2i(mini(lo.x, p.x), mini(lo.y, p.y))
		hi = Vector2i(maxi(hi.x, p.x), maxi(hi.y, p.y))
	if mask.size() < 40:
		return {"px": mask.size()}
	var edge_sum: float = 0.0
	var edge_n: int = 0
	var hero_sum: float = 0.0
	for k2: Variant in mask.keys():
		var p2: Vector2i = k2 as Vector2i
		var lp: float = lum(img.get_pixelv(p2))
		hero_sum += lp
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var q: Vector2i = p2 + d
			if mask.has(q) or q.x < 0 or q.y < 0 or q.x >= w or q.y >= h:
				continue
			edge_sum += absf(lp - lum(img.get_pixelv(q)))
			edge_n += 1
	# the ring: every screen pixel within RING px (Chebyshev) of his body, not on it
	var ring_sum: float = 0.0
	var ring_n: int = 0
	for y: int in range(maxi(0, lo.y - RING), mini(h, hi.y + RING + 1)):
		for x: int in range(maxi(0, lo.x - RING), mini(w, hi.x + RING + 1)):
			var p3: Vector2i = Vector2i(x, y)
			if mask.has(p3):
				continue
			var near: bool = false
			for dy: int in range(-RING, RING + 1, 2):
				for dx: int in range(-RING, RING + 1, 2):
					if mask.has(p3 + Vector2i(dx, dy)):
						near = true
						break
				if near:
					break
			if near:
				ring_sum += lum(img.get_pixelv(p3))
				ring_n += 1
	var hero_l: float = hero_sum / float(mask.size())
	var ring_l: float = ring_sum / float(maxi(ring_n, 1))
	return {"px": mask.size(), "edge": edge_sum / float(maxi(edge_n, 1)), "body": absf(hero_l - ring_l), "hero_l": hero_l, "ring_l": ring_l,
		"bbox": Rect2i(lo, hi - lo + Vector2i.ONE)}
