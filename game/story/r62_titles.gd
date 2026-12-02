class_name R62Titles
extends RefCounted
## Run 62 T (D2, GG 1 Dec ~16:00: "i wnat big titles in new areas"): WORLD > R62 TITLES (R62Scope.titles()). The first time he enters one of
## the route's six AREAS in a game (HOME VALLEY, THE ICHOR FOREST, THE DEEP, THE SNOW, THE WASTELAND, CAIRNSPIRE: lane M's data/map/route.json
## names, read through R62Map by path), a BIG title stands in the upper third: the area's own lettering (lane D's art/ui/r62/titles/<id>.png;
## the 16 px body font until it lands), a 1 px rule under it, revealed and taken away by a column wipe (opaque pixels only), 2.2 s in all.
## Once per area per game (the seen list is saved, so CONTINUE and a death's retry never show it again; a new game clears it). Never over a
## fight's first second: it waits while a foe is near him (up to WAIT_MAX_F) and closes at once when he is hurt. Never in the finale or a
## scene in no area. With the row ON the small place names (PlaceNames) of scenes inside an area are not shown (one name system); the
## Hall's own name (no area) stays.
##   R62Titles.begin(tree)  R62Titles.watch(tree)  R62Titles.area_of(path)  R62Titles.shown

const MAP_SCRIPT: String = "res://game/ui/map/r62_map.gd"  ## lane M's R62Map (by path: either lane may land first)
const ROUTE_JSON: String = "res://data/map/route.json"  ## its data (the fallback reader when R62Map has no area_id_of yet)
const ART: String = "res://art/ui/r62/titles/%s.png"
const WATCH_NAME: String = "R62TitlesWatch"
## Cards on black are not an area's first entry (the title waits for the room after them): "CHAPTER 1" and "two weeks later".
const CARDS: Array[String] = ["res://rooms/story/chapter_card.tscn", "res://rooms/story/card.tscn"]
const DELAY_F: int = 24  ## after the room's first frames (its own fade in)
const IN_F: int = 16  ## the wipe in
const HOLD_F: int = 100
const OUT_F: int = 16  ## the wipe out: 132 ticks = 2.2 s in all
const TOP_Y: int = 64  ## the lettering's top (upper third, clear of the HUD's 0-40 band and the goal plate)
const NEAR_PX: float = 220.0  ## a foe this near holds the title back (never over a fight's first second)
const WAIT_MAX_F: int = 600  ## at most 10 s of holding back; then the title is skipped for this entry (marked seen: never mid-fight)

static var seen_path: String = "user://r62_titles_seen.cfg"  ## tests point it at user://tests/
static var route_path: String = ROUTE_JSON  ## tests point it at a fixture
static var shown: Array[String] = []  ## every area title shown, in order (tests, the walk)
static var skipped: Array[String] = []  ## an area whose title gave way to a fight (tests, the walk)
static var watch_always: bool = false  ## tests: the watcher runs outside a BEGIN run
static var _seen: Dictionary = {}
static var _loaded: bool = false
static var _route: Array = []
static var _watcher: Node = null
static var _banner: Node = null  ## the title on screen (up())


static func on() -> bool:
	return R62Scope.titles()


## The area id ("home" .. "cairnspire") of a scene path, "" for none (the title, the lab, the Hall, the finale, the Trials).
static func area_of(scene_path: String) -> String:
	if scene_path == "" or scene_path.begins_with("res://rooms/finale/") or scene_path in CARDS:
		return ""
	if route_path == ROUTE_JSON and ResourceLoader.exists(MAP_SCRIPT):
		var sc: Script = load(MAP_SCRIPT) as Script
		if sc != null and sc.has_method(&"area_id_of"):
			return String(sc.call(&"area_id_of", scene_path))
	var best: String = ""
	var best_n: int = 0
	for a: Variant in _areas():
		for p: Variant in ((a as Dictionary).get("scenes", []) as Array):
			var pre: String = String(p)
			if scene_path.begins_with(pre) and pre.length() > best_n:
				best_n = pre.length()
				best = String((a as Dictionary).get("id", ""))
	return best


## The area's name as the map spells it ("" for none).
static func name_of(id: String) -> String:
	for a: Variant in _areas():
		if String((a as Dictionary).get("id", "")) == id:
			return String((a as Dictionary).get("name", "")).to_upper()
	return ""


static func _areas() -> Array:
	if _route.is_empty() and FileAccess.file_exists(route_path):
		var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(route_path))
		if v is Dictionary:
			_route = (v as Dictionary).get("areas", []) as Array
	return _route


static func art(id: String) -> Texture2D:
	for p: String in [ART % (id + "_big"), ART % id]:  # the lead's pick (18:40): the BIG set (33 px capitals, 44 px canvas); the 22 px set as a fallback
		if ResourceLoader.exists(p):
			return load(p) as Texture2D
	return null


static func seen(id: String) -> bool:
	_load()
	return _seen.has(id)


static func mark_seen(id: String) -> void:
	_load()
	_seen[id] = true
	var c: ConfigFile = ConfigFile.new()
	for k: Variant in _seen.keys():
		c.set_value("seen", String(k), true)
	c.save(seen_path)


static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	var c: ConfigFile = ConfigFile.new()
	if c.load(seen_path) == OK and c.has_section("seen"):
		for k: String in c.get_section_keys("seen"):
			_seen[k] = true


## A new game: no area seen; the watcher on. (PlaceNames.begin calls it: every new-game path.)
static func begin(tree: SceneTree) -> void:
	_seen.clear()
	_loaded = true
	if FileAccess.file_exists(seen_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(seen_path))
	# R64R begin
	R64BossTitle.new_game()  # Run 64 R (P4): a new game has seen no boss title either (every new-game path comes here)
	# R64R end
	watch(tree)


## The watcher (PlaceNames.watch calls it: CONTINUE keeps what was seen). The row is read per scene, so F2 can turn it at any time.
static func watch(tree: SceneTree) -> void:
	# R63W begin: W2 (WORLD > R63 BEACONS): the way-on lights' watcher starts with the titles' (every new-game and CONTINUE path)
	R63Beacons.watch(tree)
	# R63W end
	if tree == null or tree.root.get_node_or_null(NodePath(WATCH_NAME)) != null:
		return
	if _watcher != null and is_instance_valid(_watcher) and not _watcher.is_queued_for_deletion():
		return  # one watcher: begin() and watch() in the same frame (the add is deferred) made two, and each showed the title
	var w: _Watch = _Watch.new()
	w.name = WATCH_NAME
	_watcher = w
	tree.root.add_child.call_deferred(w)


## A title is on screen (the goal plate waits until it has gone: one idea a screen).
static func up() -> bool:
	return _banner != null and is_instance_valid(_banner) and not _banner.is_queued_for_deletion()


static func reset_for_test() -> void:
	_seen.clear()
	_loaded = false
	shown.clear()
	skipped.clear()
	_route = []
	watch_always = false


## True when a foe stands within NEAR_PX of him (the title waits).
static func foe_near(tree: SceneTree) -> bool:
	var h: Node2D = tree.get_first_node_in_group(&"hero") as Node2D
	if h == null:
		return false
	for e: Node in tree.get_nodes_in_group(&"enemies"):
		if e is Node2D and (e as Node2D).is_visible_in_tree() and (e as Node2D).global_position.distance_to(h.global_position) <= NEAR_PX:
			return true
	return not tree.get_nodes_in_group(&"bosses").is_empty()


class _Watch extends Node:
	var _scene_id: int = 0
	var _pending: String = ""
	var _wait: int = 0
	var _held: int = 0

	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS

	func _physics_process(_d: float) -> void:
		if not Chain.active and not Story.active and not R62Titles.watch_always:
			queue_free()  # the game is over (the title, TRIALS, THE HALL: no titles)
			return
		var cs: Node = get_tree().current_scene
		if cs == null:
			return
		if cs.get_instance_id() != _scene_id:
			_scene_id = cs.get_instance_id()
			var id: String = R62Titles.area_of(cs.scene_file_path) if R62Titles.on() else ""
			_pending = id if id != "" and not R62Titles.seen(id) else ""
			_wait = R62Titles.DELAY_F
			_held = 0
		if _pending == "" or get_tree().paused:
			return
		if _wait > 0:
			_wait -= 1
			return
		if R62Titles.foe_near(get_tree()):
			_held += 1
			if _held >= R62Titles.WAIT_MAX_F:
				R62Titles.mark_seen(_pending)  # never over a fight: this entry's title gives way
				R62Titles.skipped.append(_pending)
				print("R62_TITLE %s skipped (a foe near for %d ticks)" % [_pending, _held])
				_pending = ""
			return
		var id2: String = _pending
		_pending = ""
		R62Titles.mark_seen(id2)
		R62Titles.shown.append(id2)
		print("R62_TITLE %s shown (%s)" % [id2, "art" if R62Titles.art(id2) != null else "font"])
		var b: Banner = Banner.new()
		b.area = id2
		b.text = R62Titles.name_of(id2)
		b.tex = R62Titles.art(id2)
		cs.add_child(b)  # dies with its room


## The big title: D's lettering (or the body font) and a 1 px rule. In: the rule draws outward from the centre (RULE_F ticks) while the letters
## come in by a 4x4 ordered dither in three steps (STEP_F ticks each); hold; out: the same backwards. Opaque pixels only (zero-mixel rule 3).
class Banner extends CanvasLayer:
	const RULE_F: int = 8
	const STEP_F: int = 4
	const BAYER: Array[int] = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
	var area: String = ""
	var text: String = ""
	var tex: Texture2D = null
	var t: int = 0
	var _c: Control = null
	var _steps: Array[Texture2D] = []  ## the lettering at 1/3 and 2/3 of its pixels (the dither steps), then tex

	func _ready() -> void:
		layer = 56  # as the place names: over a drawn shot (51) and the beat bars (55)
		name = "R62AreaTitle"
		R62Titles._banner = self
		_c = Control.new()
		_c.size = Vector2(640.0, 360.0)
		_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_c.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_c.draw.connect(_draw_title)
		add_child(_c)
		if tex != null:
			_steps = dither_steps(tex)
		if Events.has_signal(&"hero_hurt"):
			Events.hero_hurt.connect(_on_hurt)

	## The lettering kept at 1/3 and 2/3 of its pixels by a 4x4 ordered dither (art pixels, never screen pixels), then whole.
	static func dither_steps(src: Texture2D) -> Array[Texture2D]:
		var out: Array[Texture2D] = []
		var im: Image = src.get_image()
		if im == null:
			return out
		if im.is_compressed():
			im.decompress()
		for s: int in [1, 2]:
			var cut: int = s * 16 / 3  # 5, 10 of 16 cells kept
			var d: Image = im.duplicate() as Image
			for y: int in d.get_height():
				for x: int in d.get_width():
					if BAYER[(y % 4) * 4 + (x % 4)] >= cut:
						d.set_pixel(x, y, Color(0, 0, 0, 0))
			out.append(ImageTexture.create_from_image(d))
		out.append(src)
		return out

	func _on_hurt(_a: Variant = null, _b: Variant = null, _c2: Variant = null) -> void:
		t = maxi(t, R62Titles.IN_F + R62Titles.HOLD_F)  # hurt: the way out starts at once

	func total_f() -> int:
		return R62Titles.IN_F + R62Titles.HOLD_F + R62Titles.OUT_F

	## Ticks into the way in (0..IN_F) or, on the way out, ticks left (IN_F..0): the two are mirror images.
	func _phase() -> int:
		var out_at: int = R62Titles.IN_F + R62Titles.HOLD_F
		if t < R62Titles.IN_F:
			return t
		if t < out_at:
			return R62Titles.IN_F
		return maxi(0, total_f() - 1 - t)

	## The share of the rule drawn (0..1), outward from the centre.
	func rule_k() -> float:
		return clampf(float(_phase() + 1) / float(RULE_F), 0.0, 1.0)

	## The letters' dither step: 0 none, 1 a third, 2 two thirds, 3 whole.
	func letters_step() -> int:
		return clampi(_phase() / STEP_F, 0, 3)

	## Kept for the tests and the old reading: 0..1 of the title shown.
	func shown_k() -> float:
		return float(letters_step()) / 3.0

	func _physics_process(_d: float) -> void:
		t += 1
		if t >= total_f():
			queue_free()
			return
		_c.queue_redraw()

	func _draw_title() -> void:
		var w: int = tex.get_width() if tex != null else UiStyle.width(text, UiStyle.body(), UiStyle.TITLE_SIZE)
		var h: int = tex.get_height() if tex != null else 12
		var x0: int = 320 - w / 2
		var y0: int = R62Titles.TOP_Y
		var st: int = letters_step()
		if st > 0:
			if tex != null and _steps.size() == 3:
				_c.draw_texture(_steps[st - 1], Vector2(x0, y0))
			elif st >= 2:
				UiStyle.text(_c, Vector2(x0, y0), text, UiStyle.CREAM, true, UiStyle.body(), UiStyle.TITLE_SIZE)
		var rw: int = w + 24
		var half: int = roundi(float(rw) * 0.5 * rule_k())
		if half <= 0:
			return
		var ry: int = y0 + (16 if tex == null else (h - 2 if h <= 32 else h + 1))  # under the lettering's shadow (D: 94 for the 32 px set, 109 for the 44 px BIG set)
		_c.draw_rect(Rect2(320 - half, ry + 1, half * 2, 1), UiStyle.INK)
		_c.draw_rect(Rect2(320 - half, ry, half * 2, 1), UiStyle.CREAM)
