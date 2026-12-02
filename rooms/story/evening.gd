extends StoryScene
## Run 28 O, beat 5 (docs/goal28/OPENING.md): the evening. Seren and the hero on the home's step as the lamps are lit; why they leave
## (eve_1, eve_2: Cairnspire, a second chance). A cutscene (input locked, Esc skips), then ink into "Two weeks later".
## Its space: rooms/story/spaces/evening.tscn when it lands (HeroSpot, SerenSpot, CamLeft), else the town's or Run 27's street.

var seren: Node2D = null
var done: bool = false
var beats: Array[String] = []


func _ready() -> void:
	var sid: String = "evening"
	for id: String in (["evening", "town", "street"] if Story.evening28() else ["town", "street"]):
		if ResourceLoader.exists(SPACES % id):
			sid = id
			break
	build_space(sid)
	var door: Vector2 = spot("Door", Vector2(290.0, floor_y))  # the town's home door (lane W's marker): they sit by their own step
	var hs: Vector2 = spot("StepHero", Vector2(door.x + 14.0, floor_y))
	build_hero(hs, -1)  # he stands by her, facing her
	hide_hud(hero)
	seren = build_npc("seren", spot("StepSeren", hs + Vector2(26.0, 0.0)) + (Vector2(0.0, -3.0) if Story.evening28() else Vector2.ZERO), 1)  # on the 3 px doorstep
	npc_play(seren, &"sit")  # she sits on their doorstep (the critic: nothing in the still said evening)
	build_camera(Vector2(clampf(hs.x + 13.0, 320.0, room_w - 320.0), 180.0))
	# R56 begin
	R56Places.apply(self, "evening")  # Run 56 lead: the evening's sky (lane B: the town's new far picture toned to night), only while R56Scope.backgrounds(); no beat or timing changes here
	# R56 end
	_play()


func _play() -> void:
	await ink_clear(30)
	var r30: bool = Story.route30()
	if r30:
		await on_bar()  # each of her lines lands on the Lullaby's bar
	beats.append("eve_1")
	await line("eve_1", seren)
	await wait_f(24)
	if r30:
		await on_bar()
	beats.append("eve_2")
	await line("eve_2", seren)
	if r30:
		await wait_f(30)
		await on_bar()
		beats.append("eve_3")
		await line("eve_3", seren)  # the leaving made real, with a joke
		await wait_f(36)
		await on_bar(180)  # Corvin's line waits for a bar of silence-ish: the longest gap
		beats.append("eve_corvin")
		await line("eve_corvin", _corvin_voice())  # from inside, through the lit window: his goodbye without the word
	await wait_f(40)
	_leave()


## Corvin is inside: his words come from the doorway behind them (an empty anchor at the door, at a standing head's height).
func _corvin_voice() -> Node2D:
	var n: Node2D = Node2D.new()
	n.name = "CorvinVoice"
	add_child(n)
	n.global_position = spot("Door", Vector2(290.0, floor_y)) + Vector2(0.0, 6.0)
	return n


func _physics_process(d: float) -> void:
	super(d)
	hide_hud(hero)
	if f == 30:
		Story.preload_step(&"card")
	if skipping and not done:
		_leave()


func _leave() -> void:
	if done:
		return
	done = true
	beats.append("leave")
	var tree: SceneTree = get_tree()
	StoryInk.focus_close = hero_screen()  # on him, on the step
	StoryInk.close(tree, 40, func() -> void: Story.next(tree, &"evening"), 40)
