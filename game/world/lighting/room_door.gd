class_name RoomDoor
extends Node2D
## A door between test rooms. Stand in front of it and press interact (Q on the keyboard) to go through. The scene
## it leads to may not exist yet (the Rain and Pitch-black rooms come later tonight): then the door is drawn shut and does
## nothing. GameState.door_arrival tells the next room which door to put the hero at (its door_id).
## Drawn in code with master-palette colours, whole pixels only; the inside shows the mood of the room behind it
## (three flat bands, no gradient).

const W: int = 28
const H: int = 40
const REACH_PX: float = 22.0  ## the hero's feet must be this close (x) and on the same floor to use it
const PROMPT_KEY: String = "Q"  ## the interact key on the keyboard (project.godot "interact")
## Night 02 B5: the name plate over a door says where it goes, read from the room it leads to (so a "back" door that returns
## to wherever the hero came from is named after that room). The scene file name is the key.
const PLATES: Dictionary[String, String] = {
	"movement_lab": "LAB",
	"bright_room": "BRIGHT",
	"rain_room": "RAIN",
	"pitch_room": "DARK",
	"forest_boss": "FOREST",
	"desire_arena": "DESIRE",
	"worm_arena": "WORM",
	"beat_sampler": "BEATS",
	"rain_tower": "TOWER",
}

@export var door_id: StringName = &"door"
@export_file("*.tscn") var target_scene: String = ""
@export var target_door: StringName = &""  ## the door id in the next room the hero steps out of
@export var mood: Color = Color("ffc890")  ## the colour of the light behind the door
@export var title: String = ""
@export var plate_row: int = 0  ## 0 = the plate sits on the arch; 1 = one board higher on a post (so close doors never overlap plates)

var near: bool = false
var entered: int = 0  ## how many times enter() went through (tests)
var _hero: Hero = null
var _t: int = 0


func _ready() -> void:
	add_to_group(&"room_doors")
	z_index = -4  # Run 14 C: just behind what he wears behind him (the aura at -3, wings at -2): a door no longer hides them
	queue_redraw()


## The word on the plate over this door: the room it leads to (LAB, BRIGHT, RAIN, DARK, FOREST, DESIRE).
func plate_text() -> String:
	var key: String = target_scene.get_file().get_basename()
	if PLATES.has(key):
		return PLATES[key]
	return title.to_upper()


func is_open() -> bool:
	return target_scene != "" and ResourceLoader.exists(target_scene)


func _physics_process(_delta: float) -> void:
	_t += 1
	if _hero == null or not is_instance_valid(_hero):
		_hero = get_tree().get_first_node_in_group(&"hero") as Hero
		if _hero == null:
			return
	var close: bool = absf(_hero.global_position.x - global_position.x) <= REACH_PX and absf(_hero.global_position.y - global_position.y) <= 8.0
	if close != near:
		near = close
		queue_redraw()
	if near and _t % 8 == 0:
		queue_redraw()  # the arrow bobs
	if near and is_open() and _hero.input.enabled and _hero.input.pressed(&"interact"):
		enter()


## Go through (also the test / tape seam). Returns true when the other scene started loading.
func enter() -> bool:
	if not is_open():
		return false
	entered += 1
	GameState.door_arrival = target_door
	GameState.last_door = door_id
	var scene: Node = get_tree().current_scene
	GameState.last_room = scene.scene_file_path if scene != null else ""
	var tree: SceneTree = get_tree()
	var path: String = target_scene
	RoomIris.run(tree, func() -> void: tree.change_scene_to_file.call_deferred(path))  # Run 10: the iris (row 32) closes on him first
	return true


func _draw() -> void:
	var left: int = -W / 2
	var top: int = -H
	var ink: Color = Color("0b0912")
	var dusk: Color = Color("2e2742")
	var lav: Color = Color("766c98")
	# stone frame with an arched top (the corners are cut in steps)
	draw_rect(Rect2(left, top + 3, W, H - 3), ink)
	draw_rect(Rect2(left + 3, top, W - 6, 3), ink)
	draw_rect(Rect2(left + 1, top + 4, W - 2, H - 4), dusk)
	draw_rect(Rect2(left + 4, top + 1, W - 8, 3), dusk)
	draw_rect(Rect2(left + 1, top + 4, 1, H - 4), lav)
	draw_rect(Rect2(left + 4, top + 1, W - 8, 1), lav)
	# the way through: three flat bands of the room's mood, dimmer when the door is shut
	var open: bool = is_open()
	var c: Color = mood if open else mood.darkened(0.6)
	var ix: int = left + 5
	var iw: int = W - 10
	draw_rect(Rect2(ix, top + 6, iw, H - 6), c.darkened(0.45))
	draw_rect(Rect2(ix + 2, top + 8, iw - 4, H - 8), c.darkened(0.2))
	draw_rect(Rect2(ix + 4, top + 12, iw - 8, H - 12), c)
	if not open:
		draw_rect(Rect2(ix, top + 20, iw, 2), ink)  # a bar across a shut door
		draw_rect(Rect2(ix, top + 28, iw, 2), ink)
	var plate_top: int = _draw_plate(top, open)
	if near and open:
		# Run 10 lane E: the game's one prompt style (UiStyle.prompt, lane D): a cream key cap and the verb on the toast plate
		UiStyle.prompt(self, Vector2(0.0, float(plate_top - 2)), PROMPT_KEY, "ENTER")


## The plate: a dark board with an antique-gold rim hung over the arch, the word in the pixel font at its native size on whole
## pixels (a 1 px shadow under the letters). A shut door gets a dim plate. Returns the plate's top y (the arrow sits above it).
func _draw_plate(door_top: int, open: bool) -> int:
	var text: String = plate_text()
	if text == "":
		return door_top
	var tw: int = UiStyle.width(text)
	var ph: int = 12
	var pw: int = tw + 8
	var px: int = -pw / 2
	var py: int = door_top - ph - 3 - plate_row * (ph + 3)
	var ink: Color = Color("0b0912")
	var gold: Color = Color("b08d57") if open else Color("6b5a3c")
	var ivory: Color = Color("f4eee0") if open else Color("a8a290")
	draw_rect(Rect2(px, py, pw, ph), gold)
	draw_rect(Rect2(px + 1, py + 1, pw - 2, ph - 2), ink)
	if plate_row > 0:
		draw_rect(Rect2(0, py + ph, 1, door_top - py - ph), gold)  # the post it hangs on
	# the letters (Run 10 lane E: the HUD's m5x7 at its native size, UiStyle.text, so the plate and the HUD are one style)
	UiStyle.text(self, Vector2(float(px + 4), float(py + 2)), text, ivory)
	return py
