class_name StorySpace
extends Node2D
## Run 27 lane W: one story space (the home, the street, the cliff top). S's spar room and T's story scenes instance it at (0, 0) and read its
## Marker2D children (HeroSpot, SerenSpot, CorvinSpot, Door, Edge, CamLeft, CamRight, CamDrop, FloorY: world px; Cam* = camera CENTRES).
## It builds, from art/arenas/<space_id>/: the pictures (far, mid: parallax on the camera's left edge, as the Trials rooms; play: 1:1 with the
## world), the emissive layer over them (a flame or a lit window: above 1.0 through self_modulate, so only a painted source glows), the floor
## and the two side walls (`Floor`, Actor.L_WORLD), and for the cliff the opening's storm sky, screen-fixed at the fall's first frame.
## The light of a space is painted on its surfaces (lit faces, no halo, no floor oval: GG_TASTE items 2-3); nothing here adds a Light2D.

const ART_DIR: String = "res://art/arenas/%s/%s.png"
const SKY_DIR: String = "res://art/arenas/opening/r21/"
const FALL_SKY: Color = Color("100d18")  ## the opening's dark sky (data/fall/opening.json sky_color)

@export var space_id: String = "home"
@export var room_w: int = 640
@export var floor_y: int = 320
@export var emit_gain: float = 1.6  ## the emissive layer's self_modulate (> 1.0 = true glow)
@export var fixed_sky: bool = false  ## the cliff: the opening's sky on a screen-fixed layer (the cut into the fall is pixel-identical)
@export var rain_front: float = 0.0  ## the cliff: a near rain IN FRONT of the rock (screen-fixed FallSky, rain only), this much of its drops
@export var rain_tilt: int = 1  ## the wind: px a tick the near rain leans (T's far rain behind uses the same)
@export var floor_gaps: Array[Vector2] = []  ## Run 31 A: holes in the floor, each (x_from, x_to) in world px (the yard's pits); a catch floor lies 120 px under them

var layers: Dictionary[StringName, Sprite2D] = {}  ## far, mid, play and their _emit layers (tests, the frames tool)
var plates: Dictionary[StringName, int] = {}  ## layer -> plate width
var floor_body: StaticBody2D = null


func _ready() -> void:
	set_meta(&"floor_y", floor_y)
	set_meta(&"room_w", room_w)
	if fixed_sky:
		_build_sky()
	for n: String in ["sky", "far", "far_emit", "mid", "mid_emit", "near", "near_emit", "play", "play_emit", "fg"]:  # Run 28 W: + sky, near, fg (when their PNGs exist)
		var path: String = ART_DIR % [space_id, n]
		if not ResourceLoader.exists(path):
			continue
		LookLayers.register_f2()  # Run 36 L (F2 WORLD > R36 LAYERS): the road's front band
		path = LookLayers.story_override(space_id, n, path)
		var base: String = n.get_slice("_", 0)
		var sp: Sprite2D = Sprite2D.new()
		sp.name = "Art_" + n
		sp.centered = false
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sp.texture = load(path) as Texture2D
		sp.z_index = int({"sky": -24, "far": -20, "mid": -15, "near": -12, "play": -10, "fg": 30}[base]) + (1 if n.ends_with("_emit") else 0)
		if n.ends_with("_emit"):
			sp.self_modulate = Color(emit_gain, emit_gain, emit_gain, 1.0)
		add_child(sp)
		move_child(sp, 0)
		layers[StringName(n)] = sp
		plates[StringName(n)] = sp.texture.get_width()
	_build_floor()
	_place_layers()
	if rain_front > 0.0:
		_build_rain()
	if space_id == "road":  # Run 36 L (F2 WORLD > R36 ATMOSPHERE): ground mist + dusk motes on the Gorge Road (the lead's weakest #1)
		LookAtmosphere.register_f2()
		LookAtmosphere.build(self, null, "road")


## The near rain: in front of the rock and the fighters (canvas layer 1), thin (rain_front of the drops), leaning with the wind.
func _build_rain() -> void:
	var l: CanvasLayer = CanvasLayer.new()
	l.name = "RainFront"
	l.layer = 1
	add_child(l)
	var fs: FallSky = FallSky.new()
	fs.name = "Rain"
	fs.bands_on = false
	fs.ground_mode = true
	fs.rain = rain_front
	fs.tilt = rain_tilt
	l.add_child(fs)


## The floor (from 160 px outside each end down 80 px) and a wall at each end: the space's own solids.
func _build_floor() -> void:
	floor_body = StaticBody2D.new()
	floor_body.name = "Floor"
	floor_body.collision_layer = Actor.L_WORLD
	var w: float = float(room_w)
	var edge: Node2D = get_node_or_null(^"Edge") as Node2D
	_rect(Rect2(-32.0, -200.0, 32.0, float(floor_y) + 200.0))
	if edge != null:  # the cliff: the rock ends at the Edge, open sky beyond (no right wall: he steps off)
		_rect(Rect2(-160.0, float(floor_y), edge.position.x + 160.0, 200.0))
	elif not floor_gaps.is_empty():  # Run 31 A: the floor in pieces round the pits, and a catch floor under them (nothing falls forever)
		var x0: float = -160.0
		for g: Vector2 in floor_gaps:
			if g.x > x0:
				_rect(Rect2(x0, float(floor_y), g.x - x0, 80.0))
			x0 = maxf(x0, g.y)
			_rect(Rect2(g.x, float(floor_y) + 120.0, g.y - g.x, 40.0))
		_rect(Rect2(x0, float(floor_y), w + 160.0 - x0, 80.0))
		_rect(Rect2(w, -200.0, 32.0, float(floor_y) + 200.0))
	else:
		_rect(Rect2(-160.0, float(floor_y), w + 320.0, 80.0))
		_rect(Rect2(w, -200.0, 32.0, float(floor_y) + 200.0))
	add_child(floor_body)


func _rect(r: Rect2) -> void:
	var cs: CollisionShape2D = CollisionShape2D.new()
	var s: RectangleShape2D = RectangleShape2D.new()
	s.size = r.size
	cs.shape = s
	cs.position = r.position + r.size * 0.5
	floor_body.add_child(cs)


## The cliff: the opening's storm sky (far, mid, near at their first-frame offsets, over the fall's dark sky), on a canvas layer that does
## not move with the camera, exactly where the fall draws it (rooms/finale/opening.gd _build_storm_sky): the fall opens on the same picture.
func _build_sky() -> void:
	var l: CanvasLayer = CanvasLayer.new()
	l.name = "SkyLayer"
	l.layer = -90
	add_child(l)
	var dark: ColorRect = ColorRect.new()
	dark.name = "DarkSky"
	dark.color = FALL_SKY
	dark.size = Vector2(640.0, 360.0)
	dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dark.z_index = -60
	l.add_child(dark)
	var zs: Dictionary = {"far": -58, "mid": -57, "near": -56}
	for n: String in ["far", "mid", "near"]:
		if not ResourceLoader.exists(SKY_DIR + n + ".png"):
			continue
		var sp: Sprite2D = Sprite2D.new()
		sp.name = "Sky_" + n
		sp.centered = false
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sp.texture = load(SKY_DIR + n + ".png") as Texture2D
		sp.z_index = int(zs[n])
		l.add_child(sp)


func _process(_delta: float) -> void:
	_place_layers()


## Plate pixel p is on screen at world x = p + L * (1 - (plate_w - 640) / (room_w - 640)), L = the camera's left edge (the Trials rule;
## a one-screen space has no parallax). Whole pixels.
func _place_layers() -> void:
	if room_w <= 640:
		return
	var ct: Transform2D = get_viewport().get_canvas_transform()
	var left: float = (ct.affine_inverse() * Vector2.ZERO).x - global_position.x
	for n: StringName in [&"sky", &"far", &"far_emit", &"mid", &"mid_emit", &"near", &"near_emit", &"fg"]:  # fg: wider than the room, faster than it
		if not layers.has(n):
			continue
		var pw: float = float(plates[n])
		var k: float = 1.0 - (pw - 640.0) / (float(room_w) - 640.0)
		layers[n].position = Vector2(roundf(left * k), 0.0)


## A marker's world position (Vector2.ZERO when missing).
func spot(n: StringName) -> Vector2:
	var m: Node2D = get_node_or_null(NodePath(String(n))) as Node2D
	return m.global_position if m != null else Vector2.ZERO
