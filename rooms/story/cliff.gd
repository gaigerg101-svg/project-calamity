extends StoryScene
## Run 27 T, beat 6: Cairnspire's Edge at night in the rain, the academy across the gap. Seren's two lines; the hero walks to the Edge and
## steps off; the camera eases down with him (CamDrop) into the opening's sky, which is the same picture (lane W's cliff carries the fall's own
## sky layers at the fall's first-frame offsets), so the scene change to the fall is not seen. A cutscene: input locked, lines skippable.

var seren: Node2D = null
var rain: FallSky = null
var done: bool = false
var stepped: bool = false
var beats: Array[String] = []


func _ready() -> void:
	build_space("cliff")
	if placeholder:
		_placeholder_sky()
	var l: CanvasLayer = CanvasLayer.new()
	l.name = "RainLayer"
	l.layer = -80  # over the space's own sky (-90), under the world: the rain falls behind him and the rock
	add_child(l)
	rain = FallSky.new()
	rain.name = "Rain"
	rain.bands_on = false
	rain.ground_mode = true
	if &"tilt" in rain:
		rain.set(&"tilt", 1)  # the same wind as the space's near rain (lane W)
	l.add_child(rain)
	build_hero(spot("HeroSpot", Vector2(250.0, floor_y)), 1)
	seren = build_npc("seren", spot("SerenSpot", Vector2(190.0, floor_y)), 1)
	build_camera(spot("CamLeft", Vector2(320.0, 180.0)))
	Story.preload_step(&"opening")
	if not Showcase.preloaded.has(Showcase.SCENES[&"opening"]):
		Showcase.preloaded[Showcase.SCENES[&"opening"]] = load(Showcase.SCENES[&"opening"])
	_play()


func _placeholder_sky() -> void:
	var l: CanvasLayer = CanvasLayer.new()
	l.layer = -90
	add_child(l)
	var dark: ColorRect = ColorRect.new()
	dark.color = Color("100d18")
	dark.size = Vector2(640.0, 360.0)
	dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_child(dark)
	var bd: IntroBackdrop = IntroBackdrop.make("res://art/arenas/opening/sky.png", &"opening")
	bd.z_index = 1
	l.add_child(bd)


func edge_x() -> float:
	return spot("Edge", Vector2(420.0, floor_y)).x


func _play() -> void:
	await ink_clear(30)  # the line never types before the iris has opened
	beats.append("seren_1")
	await line("cliff_seren_1", seren)
	await wait_f(10)
	beats.append("seren_2")
	await line("cliff_seren_2", seren)
	await wait_f(16)
	beats.append("walk")
	await walk_to(hero, edge_x() + 2.0, 300)
	_step_off()


func _step_off() -> void:
	if stepped:
		return
	stepped = true
	beats.append("step_off")
	hero.global_position.x = maxf(hero.global_position.x, edge_x() + 2.0)
	hero.input.scene_move_x = 0.25  # a small drift out over the gap
	var drop: Vector2 = spot("CamDrop", Vector2(320.0, 420.0))
	_drop_n = clampi(int(absf(drop.y - cam.global_position.y) / 5.0), 60, 130)
	cam_ease(drop, _drop_n)  # one eased move down to the open sky (the fall's first frame)
	process_physics_priority = 10  # after his own tick: the scene holds him in the frame as the camera comes down


var _drop_n: int = 0
var _drop_f: int = 0
const HOLD_Y: float = 170.0  ## where he hangs on screen as the camera comes down with him (the fall's own start height)


func _physics_process(d: float) -> void:
	super(d)
	if skipping and not stepped:
		_step_off()
	if not stepped or done or cam == null:
		return
	_drop_f += 1
	# He falls under gravity at first; then the camera's ease carries him: his screen height eases to HOLD_Y and stays (no snap: the
	# critic, cliff__fall/0018), so the drop reads as one move and the fall takes over from the same picture.
	var screen_y: float = hero.global_position.y - (cam.global_position.y - 180.0)
	var want: float = lerpf(screen_y, HOLD_Y, clampf(float(_drop_f) / 40.0, 0.0, 1.0) * 0.2)
	if screen_y > HOLD_Y or _drop_f > 20:
		hero.global_position.y = roundf(cam.global_position.y - 180.0 + want)
		hero.velocity.y = minf(hero.velocity.y, 160.0)
	if not cam_moving():
		done = true
		var screen: Vector2 = hero.global_position - (cam.global_position - Vector2(320.0, 180.0))
		Story.drop_at = Vector2(clampf(screen.x, 60.0, 580.0), clampf(screen.y, 60.0, 200.0)).round()
		Story.drop_v = Vector2(hero.velocity.x * 0.5, minf(hero.velocity.y, 160.0))
		beats.append("drop")
		Story.next(get_tree(), &"cliff")
