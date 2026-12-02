extends StoryScene
## Run 27 T, beat 2 (docs/goal27/STORY_SLICE.md): home at dusk, one screen. Corvin seated, his line; the hero on the cot; Seren comes in the
## door, two lines; the hero stands; she walks out and he follows (a walk-cut on the doorframe into the street). A cutscene: input locked,
## every line skippable (Jump / Attack / Interact), Esc ends the scene. Lane W's space (rooms/story/spaces/home.tscn), lane S's figures.

var seren: Node2D = null
var corvin: Node2D = null
var done: bool = false
var beats: Array[String] = []  ## tests: the beats as they ran


func _ready() -> void:
	build_space("home")
	var hs: Vector2 = spot("HeroSpot", Vector2(200.0, floor_y))
	build_hero(hs, 1)
	corvin = build_npc("corvin", spot("CorvinSpot", Vector2(430.0, floor_y)), 1)  # seated, facing the lamp (right)
	npc_play(corvin, &"sit")
	build_camera(spot("CamLeft", Vector2(320.0, 180.0)))
	_play()


func _play() -> void:
	await ink_clear(30)
	beats.append("corvin")
	await line("home_corvin", corvin)
	await wait_f(20)
	var door: Vector2 = spot("Door", Vector2(600.0, floor_y))
	seren = build_npc("seren", door, -1)
	beats.append("seren_in")
	await walk_to(seren, spot("SerenSpot", Vector2(300.0, floor_y)).x, 200)
	if seren != null and seren.has_method(&"face"):
		seren.call(&"face", -1 if hero.global_position.x < seren.global_position.x else 1)
	await line("home_seren_1", seren)
	beats.append("stand")
	await wait_f(16)
	await line("home_seren_2", seren)
	beats.append("out")
	walk_to(seren, door.x + 40.0, 260)  # she goes first; he follows a beat later
	await wait_f(24)
	cam_ease(spot("CamRight", Vector2(320.0, 180.0)), 60)
	await walk_to(hero, door.x - 4.0, 300)
	_leave()


## At the door: a ragged iris of ink closes on him as he walks out (he keeps walking under it); the street opens out of it, him walking
## in from its left edge (lane S's room). The critic (home__street/0019): no hard cut mid-stride.
func _leave() -> void:
	if done:
		return
	done = true
	beats.append("leave")
	hero.input.scene_move_x = 0.55
	var tree: SceneTree = get_tree()
	StoryInk.close(tree, 30, func() -> void: Story.next(tree, &"home"), 40)


func _physics_process(d: float) -> void:
	super(d)
	if f == 30:
		Story.preload_step(&"street")
	if skipping and not done:
		_leave()
