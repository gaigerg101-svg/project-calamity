class_name EntranceDoorsShot
extends CinemaShot
## Run 19 lane B (the brief's entrance, beats 1-2: "the hero reaches the academy's great doors in the rain; the doors open"): a drawn shot at
## the start of the entrance, on lane C's painted threshold (res://art/arenas/entrance/doors/: CinemaBackdrop layers 00_sky, 10_nave (seen
## through the doorway), 20_portal (the doorway cut x 292-349, y 172-301) and the two leaves 40_door_l / 41_door_r). He walks in through the
## rain, stops under the towering doors (held), the leaves slide outward into the jambs in 2 px steps every 6 ticks (drawn BEHIND the
## portal so the wall takes them; the warm nave appears), he steps into the doorway; the cut to the Hall lands on a beat. No rotation, no
## scale. Without the painted set the shot is not played (the entrance starts in the Hall).

const DIR: String = "res://art/arenas/entrance/doors"
const LENGTH: int = 300
const WALK_END: int = 120
const OPEN_AT: int = 130  ## the doors open over 90 ticks (15 steps of 2 px, 6 ticks each): >= 1.5 s
const OPEN_STEP: int = 6
const STEP_IN_AT: int = 225
const RAIN: Color = Color("766c98")
const RAIN_HI: Color = Color("9a8cb8")

var conf: Dictionary = {}
var hero: Sprite2D = null
var door_k: int = 0  ## the door drawing on screen (tests)
var _bd: CinemaBackdrop = null
var _doors: Array[Texture2D] = []
var _leaf_l: Dictionary = {}
var _leaf_r: Dictionary = {}
var open_px: int = 0  ## how far each leaf has slid into its jamb (tests)
var _walk: Texture2D = null
var _idle: Texture2D = null
var _meta: Dictionary = {}


static func available() -> bool:
	return DirAccess.dir_exists_absolute(DIR) and CinemaBackdrop.load_first([DIR] as Array[String]) != null


static func play(tree: SceneTree, ticks: int = LENGTH) -> EntranceDoorsShot:
	if not available():
		return null
	var s: EntranceDoorsShot = EntranceDoorsShot.new()
	s.id = &"entrance_doors"
	s.set_meta(&"len", ticks)
	tree.root.add_child.call_deferred(s)  # the entrance beat starts inside the room's _ready (the root is busy adding children)
	return s


func _build() -> void:
	shots = PackedInt32Array([int(get_meta(&"len", LENGTH))])
	bars = true
	_bd = CinemaBackdrop.load_first([DIR] as Array[String])
	conf = {"ground_y": 300, "door_at": [320, 172], "hero_from_x": -30, "hero_to_x": 300}
	if _bd != null:
		_leaf_l = _bd.take("40_door_l")
		_leaf_r = _bd.take("41_door_r")
	_meta = JSON.parse_string(FileAccess.get_file_as_string("res://assets/cutscenes/end/end.json")) as Dictionary
	_walk = load("res://assets/cutscenes/end/hero_walk.png") as Texture2D
	_idle = load("res://assets/cutscenes/end/hero_idle.png") as Texture2D
	hero = CinemaShot.strip_sprite(_walk, Vector2i(64, 64), Vector2i(28, 58))
	stage.add_child(hero)
	cam = Vector2(320.0, 180.0)


func _shot_tick(_n: int, s: int) -> void:
	var gy: float = float(conf.get("ground_y", 300))
	var from_x: float = float(conf.get("hero_from_x", -30))
	var to_x: float = float(conf.get("hero_to_x", 270))
	var door: Array = conf.get("door_at", [320, 120]) as Array
	var dx: float = float(door[0])
	if s < WALK_END:
		hero.texture = _walk
		hero.set_meta(&"anchor", Vector2i(28, 58))
		CinemaShot.show_cell(hero, (s / 9) % 8)
		hero.position = Vector2(roundf(lerpf(from_x, to_x, float(s) / float(WALK_END))), gy)
	elif s < STEP_IN_AT:
		hero.texture = _idle
		hero.set_meta(&"anchor", Vector2i(33, 59))
		CinemaShot.show_cell(hero, (s / 10) % 8)
		hero.position = Vector2(to_x, gy)
	else:
		hero.texture = _walk
		hero.set_meta(&"anchor", Vector2i(28, 58))
		CinemaShot.show_cell(hero, (s / 9) % 8)
		hero.position = Vector2(roundf(lerpf(to_x, dx, clampf(float(s - STEP_IN_AT) / 50.0, 0.0, 1.0))), gy)
	open_px = clampi(((s - OPEN_AT) / OPEN_STEP) * 2, 0, 30) if s >= OPEN_AT else 0
	# Run 20 C (GG live 11:03, R12: "the top of this sprite looks cut off"): the lead's taller facade (the gable, the rose, the tower bases
	# rising out of the frame) is in the portal now: a 1x shot that TILTS UP as he walks in, from the steps to the rose over the doorway
	# (eased, whole pixels): the view never ends on the old flat crenellation line
	smash = 1
	cam = Vector2(320.0, roundf(lerpf(186.0, 158.0, CinemaShot.ease_k(float(s), float(shots[0])))))


func _draw_back() -> void:
	if _bd == null:
		return
	back.draw_rect(Rect2(0.0, 0.0, float(W), float(H)), Color("1a1526"))  # Run 20 C: under everything (a 1-px transparent row in the portal showed the world through)
	_bd.draw(back, cam, t, 0.0, W, H, 1.0, Color.WHITE, "20_")  # the sky and the nave seen through the doorway
	# the leaves, behind the portal: they slide outward into the jambs (whole pixels)
	var off: Vector2 = Vector2(320.0, 180.0) - cam
	for pair: Array in [[_leaf_l, -1], [_leaf_r, 1]]:
		var L: Dictionary = pair[0] as Dictionary
		if L.is_empty():
			continue
		var p: Vector2 = Vector2(float(L["x"]) + float(int(pair[1]) * open_px), float(L["y"])) + off
		back.draw_texture(L["tex"] as Texture2D, p.round())
	_bd.draw(back, cam, t, 0.0, W, H, 1.0, Color.WHITE, "", "20_")  # the portal over them


func _draw_front() -> void:
	for r: int in 110:
		var rx: int = posmod(r * 97 + t * 4, W + 40) - 20
		var ry: int = posmod(r * 53 + t * 10, H + 20) - 10
		front.draw_line(Vector2(rx, ry), Vector2(rx - 3, ry + 9), RAIN_HI if r % 5 == 0 else RAIN)
