class_name PlaceNames
extends RefCounted
## Run 33 S (class note 22: "show a place's name at the top of the screen when you enter it"): the first time he enters a place in a BEGIN
## run, its name (data/story/places.json, DRAFT for Alex) stands at the top for SHOW_F ticks (2.5 s). It fades in and out by palette steps
## (ink -> lavender -> steel -> cream: opaque colours, no alpha), a 1 px steel rule under it. Story.begin starts the watcher and clears
## the seen list (a new game); CONTINUE keeps what was seen (seen_path: tests point it at user://tests/).

const DATA: String = "res://data/story/places.json"
const WATCH_NAME: String = "PlaceNamesWatch"
const SHOW_F: int = 150  ## 2.5 s
const DELAY_F: int = 30  ## after the room's first frames (the ink opening)
const STEP_F: int = 6  ## one palette step of the fade
const TOP_Y: int = 22  ## the capitals' top

static var seen_path: String = "user://places_seen.cfg"  ## tests point it at user://tests/
static var shown: Array[String] = []  ## every name shown, in order (tests, the walk)
static var watch_always: bool = false  ## tests: the watcher runs outside a BEGIN run
static var _seen: Dictionary = {}
static var _loaded: bool = false
static var _places: Array = []


static func places() -> Array:
	if _places.is_empty() and FileAccess.file_exists(DATA):
		var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA))
		if v is Dictionary:
			_places = (v as Dictionary).get("places", []) as Array
	return _places


# R61F begin
const R61_CLIMB_OUT: String = "res://rooms/forest/join_hall.tscn"  ## Run 61 F (NEXT 29): the climb out (join:s0), before the Snow
# R61F end


## The place for a scene path ({} = none).
static func place_of(scene_path: String) -> Dictionary:
	# R61F begin
	if R61Scope.menu() and scene_path == R61_CLIMB_OUT:  # Run 61 F (NEXT 29): the climb out of the Forest no longer prints CAIRNSPIRE (a stranger read it as a skip to the end); Cairnspire's own rooms keep it
		return {}
	# R61F end
	for p: Variant in places():
		if scene_path in ((p as Dictionary).get("scenes", []) as Array):
			return p as Dictionary
	return {}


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


## A new game: nothing seen; the watcher on.
static func begin(tree: SceneTree) -> void:
	_seen.clear()
	_loaded = true
	if FileAccess.file_exists(seen_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(seen_path))
	# R62T begin
	R62Titles.begin(tree)  # Run 62 T (D2, WORLD > R62 TITLES): a new game: no area title seen; its watcher on (it reads the row per scene)
	# R62T end
	# R63G begin
	if R63Grades.on():
		R63Grades.begin(tree)  # Run 63 G (G1, STORY > R63 GRADES): a new game: no area sheet (the bests stay); the score's watcher on
	# R63G end
	watch(tree)


static func watch(tree: SceneTree) -> void:
	# R62T begin
	R62Titles.watch(tree)  # Run 62 T (D2): every path that watches the place names (CONTINUE, JUMP TO) watches the area titles too
	if R62Lines.no_dialogue() and tree != null:
		R60Goal.watch(tree)  # Run 62 T (D1): the goal plate from the home's first control on (it was the road's alone)
	# R62T end
	# R63G begin
	R63Grades.watch(tree)  # Run 63 G (G1): every path that watches the place names (CONTINUE, JUMP TO) keeps the score (a no-op with the row OFF)
	# R63G end
	if tree == null or tree.root.get_node_or_null(NodePath(WATCH_NAME)) != null:
		return
	var w: _Watch = _Watch.new()
	w.name = WATCH_NAME
	tree.root.add_child.call_deferred(w)


static func reset_for_test() -> void:
	_seen.clear()
	_loaded = false
	shown.clear()
	_places = []
	watch_always = false


static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	var c: ConfigFile = ConfigFile.new()
	if c.load(seen_path) == OK and c.has_section("seen"):
		for k: String in c.get_section_keys("seen"):
			_seen[k] = true


## The fade colour at tick `t` of a SHOW_F banner (palette steps, opaque).
static func colour_at(t: int) -> Color:
	if t < 0 or t >= SHOW_F:
		return Color(0, 0, 0, 0)
	var ramp: Array[Color] = [UiStyle.DUSK, UiStyle.DIM, UiStyle.SOFT, UiStyle.CREAM]
	var k: int = mini(t / STEP_F, (SHOW_F - 1 - t) / STEP_F)
	return ramp[mini(k, ramp.size() - 1)]


## Watches the current scene; on a new scene that is an unseen place, waits DELAY_F then shows its banner.
class _Watch extends Node:
	var _scene_id: int = 0
	var _pending: Dictionary = {}
	var _wait: int = 0

	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS

	func _physics_process(_d: float) -> void:
		if not Chain.active and not Story.active and not PlaceNames.watch_always:
			queue_free()  # the BEGIN run is over (the title, TRIALS, THE HALL: no names)
			return
		var cs: Node = get_tree().current_scene
		if cs == null:
			return
		if cs.get_instance_id() != _scene_id:
			_scene_id = cs.get_instance_id()
			var p: Dictionary = PlaceNames.place_of(cs.scene_file_path)
			_pending = p if not p.is_empty() and not PlaceNames.seen(String(p.get("id", ""))) else {}
			# R62T begin
			if R62Titles.on() and R62Titles.area_of(cs.scene_file_path) != "":
				_pending = {}  # Run 62 T (D2): inside an area the big area title is the one name shown (the Hall's own name stays)
			# R62T end
			_wait = PlaceNames.DELAY_F
		if _pending.is_empty() or get_tree().paused:
			return
		_wait -= 1
		if _wait > 0:
			return
		var id: String = String(_pending.get("id", ""))
		PlaceNames.mark_seen(id)
		PlaceNames.shown.append(id)
		var b: Banner = Banner.new()
		b.text = String(_pending.get("name", ""))
		cs.add_child(b)  # dies with its room
		_pending = {}


## The name at the top: the body pixel font at its native 16, palette-step fade, a 1 px rule under it.
class Banner extends CanvasLayer:
	var text: String = ""
	var t: int = 0
	var _c: Control = null

	func _ready() -> void:
		layer = 56  # over a drawn shot (51) and the beat bars (55): the Hall's name stands over its entrance
		name = "PlaceName"
		_c = Control.new()
		_c.size = Vector2(640.0, 360.0)
		_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_c.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_c.draw.connect(_draw_name)
		add_child(_c)

	func _physics_process(_d: float) -> void:
		t += 1
		if t >= PlaceNames.SHOW_F:
			queue_free()
			return
		_c.queue_redraw()

	func _draw_name() -> void:
		# R58F begin
		if R58Scope.flow():  # Run 58 F (AUDIT_FLOW defect 12, two readers: "breaks into a dithered mess as it fades"): the name types in and out by whole letters in cream, as the Cairnspire card does; no dark colour steps
			_r58f_draw()
			return
		# R58F end
		var col: Color = PlaceNames.colour_at(t)
		if col.a <= 0.0:
			return
		var font: Font = UiStyle.body()
		var w: int = UiStyle.width(text, font, UiStyle.TITLE_SIZE)
		var x0: int = 320 - w / 2
		UiStyle.text(_c, Vector2(x0, PlaceNames.TOP_Y), text, col, true, font, UiStyle.TITLE_SIZE)
		_c.draw_rect(Rect2(x0 - 6, PlaceNames.TOP_Y + 12, w + 12, 1), UiStyle.DIM if col != UiStyle.CREAM else UiStyle.SOFT)
	# R58F begin

	## Run 58 F: letters in (one every R58F_IN_F ticks), the name stands, letters out from the right (one a tick) in its last ticks; always
	## the cream of the card with its ink shadow; the rule under it grows and shrinks with the letters. Same place, same font, same time.
	const R58F_IN_F: int = 2
	const R58F_OUT_F: int = 1

	func r58f_letters() -> int:
		var n: int = text.length()
		var out_from: int = PlaceNames.SHOW_F - n * R58F_OUT_F
		if t >= out_from:
			return maxi(0, n - (t - out_from) / R58F_OUT_F)
		return mini(n, t / R58F_IN_F)

	func _r58f_draw() -> void:
		var n: int = r58f_letters()
		if n <= 0:
			return
		var font: Font = UiStyle.body()
		var w: int = UiStyle.width(text, font, UiStyle.TITLE_SIZE)
		var x0: int = 320 - w / 2
		UiStyle.text(_c, Vector2(x0, PlaceNames.TOP_Y), text.substr(0, n), UiStyle.CREAM, true, font, UiStyle.TITLE_SIZE)
		var run: int = UiStyle.width(text.substr(0, n), font, UiStyle.TITLE_SIZE) + 12
		_c.draw_rect(Rect2(x0 - 6, PlaceNames.TOP_Y + 12, run, 1), UiStyle.SOFT)
	# R58F end
