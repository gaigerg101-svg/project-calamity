class_name R60Goal
extends CanvasLayer
## Run 60 O (STORY > R60 OPENING; the brief's M9: "at 5:00 the screen carries one goal (a plate in the opal rim ...): UI words, not story
## text"; the baseline's readers: "nobody knew the GOAL at any checkpoint"). One small plate at the top of the screen, in an opal rim (the
## eye's cycle; never gold), one direction in UI words: on the road FOLLOW THE ROAD, in the Forest until the shrine is touched (Kit "tab")
## FIND THE SHRINE. It stands at the top of the screen while the goal holds (the readers are asked "what next?" on any frame); never over a
## line of talk, never in a fight (an enemy within 200 px). A tree-level watcher (R60Goal.watch(tree), called by the road with the row ON) follows the scene
## changes and frees itself when the goal is reached or the route leaves the Forest. No row of its own: it exists only with R60 OPENING ON.

const SHOW_F: int = 240
const IDLE_F: int = 480
const OPAL: Array[Color] = [Color("eef4ff"), Color("8fe8ff"), Color("b89cff"), Color("ffb3d6")]
const BOARD: Color = Color("1c1a26")
const IVORY: Color = Color("f2ead8")
const ROAD: String = "FOLLOW THE ROAD"
const FOREST: String = "FIND THE SHRINE"
const LIGHTS: String = "FOLLOW THE LIGHTS"  ## after the shrine, along the way-lights (the readers b1 at 5:00: "nothing tells me")
static var way_end_x: float = -INF  ## the last way-light's x: past it (+ 200) the Forest's goal ends

static var watcher: R60Goal = null
var text: String = ""
var left: int = 0
var idle: int = 0
var _font: Font = null
var _plate: Control = null
var _scene: Node = null
var _t: int = 0


static func watch(tree: SceneTree) -> void:
	if tree == null or (watcher != null and is_instance_valid(watcher)):
		return
	watcher = R60Goal.new()
	watcher.name = "R60Goal"
	watcher.layer = 46
	tree.root.add_child.call_deferred(watcher)


func _ready() -> void:
	_font = DamageNumber.pixel_font()
	_plate = _Plate.new()
	_plate.name = "Plate"
	(_plate as _Plate).goal = self
	_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_plate)
	add_to_group(&"r60o_goal")


func _want(scene: Node) -> String:
	if scene == null or not R60Scope.opening():
		return ""
	var p: String = scene.scene_file_path
	# R62T begin
	if R62Lines.no_dialogue():
		var w62: String = r62_want(scene)  # Run 62 T (D1, the blind readers 19:50: the home and the yard's rooms had no goal): the plate is the only voice
		if w62 != "":
			return w62
	# R62T end
	if p == "res://rooms/story/road.tscn":
		return ROAD
	if p.begins_with("res://rooms/forest/") and not Kit.has(&"tab"):
		return FOREST
	if p.begins_with("res://rooms/forest/") and is_finite(way_end_x):
		var h: Node2D = get_tree().get_first_node_in_group(&"hero") as Node2D
		if h != null and h.global_position.x < way_end_x + 800.0:  # through s4: a slower or a faster person still has it at 5:00
			return LIGHTS
	return ""


# R62T begin
## Run 62 T (D1, STORY > R62 NO DIALOGUE): what a line used to say, as UI words (<= 4 words): the home and the town (the way on), each yard
## lesson room (what opens its gate: the MOVE room's three pads, the lamps elsewhere), the spar (whose bar, what for).
const R62_HOME: String = "GO OUTSIDE"
const R62_TOWN: String = "GO TO THE YARD"
const R62_ROOMS: Dictionary = {"move": "STAND ON 3 PADS", "spar": "SPAR: EMPTY HER BAR"}
const R62_LAMPS: String = "LIGHT THE LAMPS"


static func r62_want(scene: Node) -> String:
	var p: String = scene.scene_file_path
	if p.begins_with("res://rooms/story/home"):
		return R62_HOME
	if p == "res://rooms/story/town.tscn":
		return R62_TOWN
	if p == Story.TUTORIAL58 and scene.has_method(&"room_id"):
		var i: int = int(scene.get(&"cur_room"))
		if i < 0:
			return ""
		var id: String = String(scene.call(&"room_id", i))
		if scene.get(&"r57_waking") == true:
			return ""  # the waking: the pick's own PRESS 1, 2 OR 3 speaks
		var w: String = String(R62_ROOMS.get(id, R62_LAMPS))
		var gates: Variant = scene.get(&"gates")
		if id != "spar" and gates is Array and i < (gates as Array).size() and (gates as Array)[i] is R58Gate:
			var g: R58Gate = (gates as Array)[i] as R58Gate
			w += "  %d / %d" % [mini(g.reps_done, g.reps_needed), g.reps_needed]  # the readers (round 2): "nothing shows my progress"
		return w
	return ""
# R62T end


func _physics_process(_d: float) -> void:
	_t += 1
	var scene: Node = get_tree().current_scene
	var want: String = _want(scene)
	if scene != _scene:
		_scene = scene
		if scene != null and scene.scene_file_path.begins_with("res://rooms/forest/") and R60Scope.opening():
			_add_way(scene)
			want = _want(scene)
		if want == "" and scene != null and not scene.scene_file_path.begins_with("res://rooms/story/") and scene.scene_file_path != "":
			# R62T begin
			if not scene.scene_file_path.begins_with("res://rooms/forest/") and not (R62Lines.no_dialogue() and Story.active):  # started at BEGIN on the title (the home's plate): it lives through the story's scenes
			# R62T end
				watcher = null
				queue_free()  # the route has left the road and the Forest: the watcher's work is done
				return
		text = want
		left = SHOW_F if want != "" else 0
		idle = 0
	elif want != text:
		text = want
		left = 0
	if _t % 30 == 0 and scene != null and scene.scene_file_path.begins_with("res://rooms/forest/") and R60Scope.opening() and scene.get_node_or_null(^"R60WayLights") != null:
		_add_rims(scene)  # the chunks stream in as he walks: each new one of the first four gets its rim
	var h: Hero = get_tree().get_first_node_in_group(&"hero") as Hero
	var moving: bool = h != null and (absf(h.velocity.x) > 10.0 or not h.is_on_floor())
	idle = 0 if moving else idle + 1
	if text != "" and idle >= IDLE_F and left <= 0:
		left = SHOW_F
		idle = 0
	if left > 0:
		left -= 1
	var busy: bool = StoryLines.busy()  # the readers (b1): at 5:00 it must stand (it hid near the Forest's foes): only a line of talk hides it
	# R62T begin
	if R62Titles.up():
		busy = true  # Run 62 T (D2, the lead: one idea a screen): the goal plate waits until the area title has gone
	# R62T end
	# R62F begin
	if R62Scope.concise() and R60Upgrades.cue_up():
		busy = true  # Run 62 F (D5): the Tab cue takes the goal plate's place for its 3 s (one plate at a time)
	# R62F end
	# R63K begin
	if R63Tips.up():
		busy = true  # Run 63 K (C6): a tip takes the plate's place for its 3 s (one plate at a time); false with both K rows OFF (no tip node)
	# R63K end
	var on: bool = text != "" and not busy
	set_meta(&"text", text)
	_plate.visible = on
	visible = on
	if on:
		_plate.queue_redraw()


func _fight_near(h: Hero) -> bool:
	if h == null:
		return false
	for e: Node in get_tree().get_nodes_in_group(&"enemies"):
		if e is Node2D and not bool(e.get(&"dead")) and (e as Node2D).global_position.distance_to(h.global_position) < 200.0:
			return true
	return false


class _Plate extends Control:
	var goal: R60Goal = null

	func _draw() -> void:
		if goal == null or goal._font == null or goal.text == "":
			return
		var fs: int = OpeningKeyPrompt.FONT_SIZE
		var tw: int = int(goal._font.get_string_size(goal.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)
		var w: int = tw + 26
		var h: int = 15
		var x0: int = 320 - w / 2
		var y0: int = 40  # under the place name's line (PlaceNames draws at the top: the head-2 still at 4:00 had them overlapping)
		var rim: Color = R60Goal.OPAL[(goal._t / 24) % R60Goal.OPAL.size()]
		draw_rect(Rect2(x0 - 1, y0 - 1, w + 2, h + 2), rim)
		draw_rect(Rect2(x0, y0, w, h), R60Goal.BOARD)
		draw_string(goal._font, Vector2(x0 + 8, y0 + 11), goal.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, R60Goal.IVORY)
		var ax: int = x0 + w - 12  # a small arrow: the way on (right)
		for k: int in 4:
			draw_rect(Rect2(ax + k, y0 + 4 + k, 1, 7 - 2 * k), rim)


# ------------------------------------------------------------------ the way-lights (the readers b1: "the screen is almost black and blue, I
## can't tell platforms from trunks"): lane D's opal wisp (assets/world/tutorial58/r60o_waylight_wisp.png, 4 frames of 16 x 16, PixelLab in context)
## with a small stepped light under each, at the points of a person's walked route through the Forest's first rooms (data/story/r60_waylights.json,
## written by tools/r60o/waylights.py from a film's path notes). Added to the Forest's scene as one overlay node; gone with the scene.
const WAY_DATA: String = "res://data/story/r60_waylights.json"
const WISP: String = "res://assets/world/tutorial58/r60o_waylight_wisp.png"
const WISP_F: int = 8
const WAY_LIGHT: Color = Color("bfe9ff")


func _add_way(scene: Node) -> void:
	if scene == null or not (scene is Node2D) or scene.get_node_or_null(^"R60WayLights") != null or not ResourceLoader.exists(WAY_DATA) or not ResourceLoader.exists(WISP):
		return
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(WAY_DATA))
	if not (d is Dictionary):
		return
	var host: Node2D = Node2D.new()
	host.name = "R60WayLights"
	host.z_index = 2
	scene.add_child(host)
	_add_rims(scene)
	var tex: Texture2D = load(WISP) as Texture2D
	for pt: Variant in (d as Dictionary).get("points", []) as Array:
		var a: Array = pt as Array
		way_end_x = maxf(way_end_x, float(a[0]))
		var w: _Wisp = _Wisp.new()
		w.tex = tex
		w.phase = randi_range(0, 31)
		w.position = Vector2(float(a[0]), float(a[1])).round()
		host.add_child(w)
		var l: BandedLight = BandedLight.make(40, 3, WAY_LIGHT, 0.7)
		l.position = Vector2(0.0, -2.0)
		w.add_child(l)


class _Wisp extends Node2D:
	var tex: Texture2D = null
	var phase: int = 0
	var f: int = 0

	func _physics_process(_d: float) -> void:
		f += 1
		if (f + phase) % R60Goal.WISP_F == 0:
			queue_redraw()

	func _draw() -> void:
		if tex == null:
			return
		var k: int = ((f + phase) / R60Goal.WISP_F) % 4
		draw_texture_rect_region(tex, Rect2(-8.0, -8.0, 16.0, 16.0), Rect2(float(k) * 16.0, 0.0, 16.0, 16.0))


## Lane D's lit moss rim (assets/world/tutorial58/r60o_forest_rim.png, 128 x 9, seamless, row 2 the bright line) along every walkable top of the
## Forest's first four chunks (ForestChunk.block_rects: the ground, the walls' tops and the trunk shelves): the readers' "I can't tell platforms
## from trunks". Drawn after the chunk's own art (a child of the chunk), cropped at each top's ends.
const RIM: String = "res://assets/world/tutorial58/r60o_forest_rim.png"
const RIM_CHUNKS_X: float = 2560.0  ## s0-s3 (640 px each from x 0)


func _add_rims(scene: Node) -> void:
	if not ResourceLoader.exists(RIM):
		return
	var tex: Texture2D = load(RIM) as Texture2D
	for c: Node in scene.find_children("*", "ForestChunk", true, false):
		var ch: ForestChunk = c as ForestChunk
		if ch == null or ch.global_position.x >= RIM_CHUNKS_X or ch.get_node_or_null(^"R60Rim") != null:
			continue
		var r: _Rim = _Rim.new()
		r.name = "R60Rim"
		r.tex = tex
		r.tops.assign(ch.block_rects)
		ch.add_child(r)


class _Rim extends Node2D:
	var tex: Texture2D = null
	var tops: Array[Rect2] = []

	func _draw() -> void:
		if tex == null:
			return
		for t: Rect2 in tops:
			var x: float = t.position.x
			while x < t.end.x:
				var w: float = minf(128.0, t.end.x - x)
				draw_texture_rect_region(tex, Rect2(x, t.position.y - 2.0, w, 9.0), Rect2(0.0, 0.0, w, 9.0))
				x += w
