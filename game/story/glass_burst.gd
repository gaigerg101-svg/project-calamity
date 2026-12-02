class_name GlassBurst
extends Node2D
## Run 20 C (R1, GG: the transformation's exit "shows the Hall's edge, covered by grey code-drawn shards"): where the wall breaks, the
## window's glass bursts OUT of the hole in the world (pixelfx's shatter, recoloured to the rose window's glass: assets/cutscenes/glass/,
## tools/r20/anim_glass.py) with the wall's own rubble pieces (art/arenas/ledge/pieces/rubble_*) tumbling out after it, falling to the
## deck below. Whole pixels, flip_h only, no fade: each piece is gone when it has landed. The view CUTS outside (finale_t1), so no pan
## crosses the Hall's edge and nothing has to cover it.

const ROW: StringName = &"r20c_exit_cut"
const SHEET: String = "res://assets/cutscenes/glass/glass_burst.png"
const META: String = "res://assets/cutscenes/glass/glass_burst.json"
const RUBBLE: Array[String] = ["res://art/arenas/ledge/pieces/rubble_a.png", "res://art/arenas/ledge/pieces/rubble_b.png",
	"res://art/arenas/ledge/pieces/rubble_c.png", "res://art/arenas/ledge/pieces/rubble_d.png"]
const STEP_F: int = 3  ## ticks a drawing of the shatter
const PANES: Array[Vector2] = [Vector2(60, -34), Vector2(96, -8), Vector2(44, 16), Vector2(120, 28)]  ## out in front of the hole (the cut frames the world right of the wall)  ## the panes' bursts around the hole

var t: int = 0
var dir: int = 1
var floor_y: float = 400.0
var _panes: Array[Sprite2D] = []
var _rocks: Array[Sprite2D] = []
var _vel: Array[Vector2] = []
var _landed: Array[int] = []
var _n: int = 10


static func register_f2() -> void:
	F2Tunables.add_toggle("FINALE", ROW, "TRANSFORMATION EXIT: CUT + GLASS", "ON (Run 20, R1): as it goes through the wall the view CUTS outside and the window's glass (pixelfx shatter, recoloured) and the wall's rubble burst out of the hole. OFF: Run 19's pan through the hole behind a screen of code-drawn chunks", true)


static func burst(parent: Node, at: Vector2, direction: int, deck_y: float) -> GlassBurst:
	if parent == null or not ResourceLoader.exists(SHEET):
		return null
	var g: GlassBurst = GlassBurst.new()
	g.dir = direction
	g.floor_y = deck_y
	g.position = at.round()  # the room sits at the origin: its space is the world
	g.z_index = 40
	parent.add_child(g)
	return g


func _ready() -> void:
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(META)) as Dictionary
	var cell: Array = meta.get("cell", [178, 70]) as Array
	var an: Array = meta.get("anchor", [89, 64]) as Array
	_n = int(meta.get("n", 10))
	var tex: Texture2D = load(SHEET) as Texture2D
	for i: int in PANES.size():
		var s: Sprite2D = CinemaShot.strip_sprite(tex, Vector2i(int(cell[0]), int(cell[1])), Vector2i(int(an[0]), int(an[1])))
		s.position = Vector2(PANES[i].x * float(dir), PANES[i].y)
		CinemaShot.show_cell(s, 0, (i % 2 == 1) != (dir < 0))
		add_child(s)
		_panes.append(s)
	for i: int in 9:
		var r: Sprite2D = Sprite2D.new()
		r.texture = load(RUBBLE[i % RUBBLE.size()]) as Texture2D
		r.centered = true
		r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		r.position = Vector2(float((i * 13) % 30 - 15), float((i * 29) % 50 - 30))
		add_child(r)
		_rocks.append(r)
		_vel.append(Vector2(float(dir) * (2.0 + float(i % 4) * 0.9), -2.2 - float(i % 3) * 0.8))
		_landed.append(-1)


func _physics_process(_delta: float) -> void:
	t += 1
	for i: int in _panes.size():
		var k: int = (t - i * 2) / STEP_F  # the panes go one after another
		_panes[i].visible = k >= 0 and k < _n
		if _panes[i].visible:
			CinemaShot.show_cell(_panes[i], k, _panes[i].flip_h)
	for i: int in _rocks.size():
		var r: Sprite2D = _rocks[i]
		if not r.visible:
			continue
		if _landed[i] >= 0:
			_landed[i] += 1
			if _landed[i] > 8:
				r.visible = false  # it has hit the deck and broken (its dust is the wall burst's)
			continue
		_vel[i].y += 0.32
		r.position = (r.position + _vel[i]).round()
		if (t / 6) % 2 == 0:
			r.flip_h = not r.flip_h  # it tumbles (flip only: no rotation in the game)
		if global_position.y + r.position.y >= floor_y - 8.0:
			r.position.y = floor_y - 8.0 - global_position.y
			_landed[i] = 0
	if t > _n * STEP_F + 8 + _panes.size() * 2 and _rocks.all(func(x: Sprite2D) -> bool: return not x.visible):
		queue_free()
