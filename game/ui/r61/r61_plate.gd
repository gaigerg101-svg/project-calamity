class_name R61Plate
extends CanvasLayer
## Run 61 F polish (the lead, GG live 13:36): a one-second plate in the top band that says where he is now, after SAVE GAME ("SAVED")
## and after a SKIP ROOM lands (it waits for the new room). UI words; the place's name is the game's own (data/story/places.json),
## else "NEXT ROOM" / "HERE". Lives on the tree's root so a scene change does not take it. STORY > R61 MENU only (its callers ask).

const SHOW_F: int = 60  ## one second
const WAIT_MAX_F: int = 240  ## a skip that never changed the scene (the yard moves him inside one scene): shown after 0.5 s anyway
const Y: float = 60.0  ## under a place's own name card and the goal plate (their band is 20-55)

static var current: R61Plate = null
static var last_text: String = ""  ## tests, probes

var head: String = ""
var wait: bool = false
var f: int = 0
var text: String = ""
var _scene_id: int = 0
var same_ok: bool = false  ## the yard: the next lesson is in the same scene
var _face: Control


## "SAVED: <where>" now.
static func saved(tree: SceneTree) -> void:
	_open(tree, "SAVED", false)


## "<where>" once the skip's room is up.
static func landed(tree: SceneTree) -> void:
	_open(tree, "", true)


static func where(tree: SceneTree) -> String:
	if tree == null or tree.current_scene == null:
		return ""
	var p: Dictionary = PlaceNames.place_of(tree.current_scene.scene_file_path)
	return String(p.get("name", "")).to_upper()


static func _open(tree: SceneTree, h: String, w: bool) -> void:
	if tree == null or tree.root == null:
		return
	if current != null and is_instance_valid(current):
		current.queue_free()
	var pl: R61Plate = R61Plate.new()
	pl.name = "R61Plate"
	pl.head = h
	pl.wait = w
	pl._scene_id = tree.current_scene.get_instance_id() if tree.current_scene != null else 0
	pl.same_ok = tree.current_scene != null and tree.current_scene.scene_file_path == R61Skip.YARD
	if not w:
		pl.text = _compose(tree, h)
	tree.root.add_child(pl)
	current = pl


static func _compose(tree: SceneTree, h: String) -> String:
	var at: String = where(tree)
	var s: String = ("%s: %s" % [h, at]) if (h != "" and at != "") else (h if h != "" else (at if at != "" else "NEXT ROOM"))
	last_text = s
	return s


func _ready() -> void:
	layer = 98  # over the HUD (50) and a place's name card; under the death screen (99)
	process_mode = Node.PROCESS_MODE_ALWAYS
	_face = Control.new()
	_face.size = Vector2(640.0, 360.0)
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face.draw.connect(_draw_face)
	add_child(_face)


func _exit_tree() -> void:
	if current == self:
		current = null


func _physics_process(_d: float) -> void:
	f += 1
	if wait:
		var sc: Node = get_tree().current_scene
		var hero_up: bool = get_tree().get_first_node_in_group(&"hero") != null
		var moved: bool = sc != null and sc.get_instance_id() != _scene_id and hero_up
		if f > WAIT_MAX_F or (sc != null and sc.get_instance_id() != _scene_id and not hero_up and sc.scene_file_path.contains("credits")):
			queue_free()  # the route's end (the credits) or a room that never came: no plate
			return
		if (moved and f > 20) or (same_ok and f > 30 and not get_tree().paused):
			wait = false
			text = _compose(get_tree(), head)
			f = 0
		return
	if f > SHOW_F:
		queue_free()
	_face.queue_redraw()


func _draw_face() -> void:
	if wait or text == "":
		return
	var w: float = float(UiStyle.width(text)) + 20.0
	var r: Rect2 = Rect2(Vector2(floorf(320.0 - w * 0.5), Y), Vector2(w, 15.0))
	if f < 3 or f > SHOW_F - 3:  # it opens and closes as a thin rule (no alpha)
		_face.draw_rect(Rect2(r.position.x, r.position.y + 7.0, r.size.x, 1.0), UiStyle.DIM)
		return
	UiStyle.panel_dark(_face, r)
	UiStyle.text_mid(_face, Vector2(320.0, Y + 3.0), text, UiStyle.CREAM)
