class_name ForestRoute
extends RefCounted
## Run 28 W: the BEGIN chain from the Forest's first screen to the "Cairnspire" card and on to the Yard (the R28 route; lane O's awakening
## calls ForestRoute.enter at its end). The old sky fall and the hand are skipped on this route: the awakening already happened.
##   enter(tree)       the Forest (rooms/forest/forest.tscn): he lands at its LandSpot
##   leave(tree)       the Forest's far edge: the ink closes, the Cairnspire card stands
##   after_card(tree)  the card is done: the chain's rooms from the Yard (Chain.start_rooms), or the title outside a chain

const SCENE: String = "res://rooms/forest/forest.tscn"
const CARD_SCENE: String = "res://rooms/forest/cairnspire_card.tscn"
const TITLE_SCENE: String = "res://rooms/showcase/title.tscn"

static var scene_handler: Callable = Callable()  ## tests: called with the scene path instead of changing the scene
static var log: Array[String] = []  ## tests: "forest", "card", "rooms"
static var leaving: bool = false


## The Forest's heavy part loaded off the main thread ahead of the scene change (the probe: a cold Forest took ~1.5-1.9 s to set up in one
## frame). Lane O calls it when the awakening starts; enter() calls it too (a no-op when already warm). Requests the scene, its first
## chunks and every resident strip; the scene change then finds them in the cache.
static func warm() -> void:
	if _warmed:
		return
	_warmed = true
	# R52 begin
	RoomWarm.warm("forest")  # J-07: every Forest kind's drawings built on worker threads from the awakening on (R52 FOREST ROOMS), not in the room's first 20 ticks
	# R52 end
	var paths: Array[String] = [SCENE, BOSS_SCRIPT, CARD_SCENE]  # the boss check at the far edge loads a script: warm it too
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://rooms/forest/forest.json")) if FileAccess.file_exists("res://rooms/forest/forest.json") else null
	if v is Dictionary:
		for lv: Variant in ((v as Dictionary).get("layers", []) as Array):
			paths.append(String((lv as Dictionary).get("path", "")))
		var cs: Array = (v as Dictionary).get("chunks", []) as Array
		for k: int in mini(2, cs.size()):
			paths.append(String((cs[k] as Dictionary).get("path", "")))
	for p: String in paths:
		if p != "" and ResourceLoader.exists(p):
			ResourceLoader.load_threaded_request(p, "", true)
			_held.append(p)


## Takes the warmed resources out of the loader (so they stay cached by reference until the Forest is up).
static func _collect() -> void:
	for p: String in _held:
		if ResourceLoader.load_threaded_get_status(p) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			_keep.append(ResourceLoader.load_threaded_get(p))
	_held.clear()


static var _warmed: bool = false
static var _held: Array[String] = []
static var _keep: Array[Resource] = []


static func enter(tree: SceneTree) -> void:
	warm()
	_collect()
	leaving = false
	log.append("forest")
	if Chain.active:
		Chain.where = &"forest"
		Chain.log.append("forest")
	_go(tree, SCENE)


const BOSS_SCENE: String = "res://rooms/boss/forest_boss.tscn"
const BOSS_SCRIPT: String = "res://game/bosses/forest/sapheart.gd"


## Lane B's Forest boss (the Sapheart) when its F2 row is on: the Forest's far edge walks into its arena; the arena's exit calls
## to_card(tree) after the kill or the spare. Read by path (B's class lives on B's branch until it merges).
static func boss_on() -> bool:
	if not ResourceLoader.exists(BOSS_SCRIPT) or not ResourceLoader.exists(BOSS_SCENE):
		return false
	var scr: GDScript = load(BOSS_SCRIPT) as GDScript
	return scr != null and scr.has_method(&"enabled") and bool(scr.call(&"enabled"))


static func leave(tree: SceneTree) -> void:
	if leaving:
		return
	_keep.clear()
	_warmed = false
	if boss_on():
		log.append("boss")
		GameState.last_room = ""
		_go(tree, BOSS_SCENE)
		return
	to_card(tree)


## The Cairnspire card (the Forest's edge without the boss, or B's arena exit after the kill or the spare).
static func to_card(tree: SceneTree) -> void:
	if leaving:
		return
	leaving = true
	if ShowcaseRoute.on():  # Run 29 W: the showcase route climbs out of the Forest (the join) instead of the card
		leaving = false
		log.append("join")
		ShowcaseRoute.after_forest(tree)
		return
	log.append("card")
	if scene_handler.is_valid():
		scene_handler.call(CARD_SCENE)
		return
	if tree == null:
		return
	StoryInk.close(tree, 40, func() -> void: _go(tree, CARD_SCENE), 30)


# R58F begin
static var r58f_hall_warm: bool = true  ## Run 58 F: the card warms the Hall (a probe's A/B turns it off)


# R58F end
## The card stands ~3 s: the Yard (the Trials room scene and the Yard's pictures) loads on threads meanwhile, so the cut out of the card is
## not a cold load (the walk measured the card's last frame at 597 ms).
static func warm_yard() -> void:
	# R58F begin
	if r58f_hall_warm and ShowcaseRoute.card_then_hall and ResourceLoader.exists(Showcase.SCENES[&"finale"]):  # Run 58 F: this card opens on the Hall (BEGIN's route), not the Yard: warm the Hall's scene (its cut was 352-404 ms with the Yard warmed instead)
		ResourceLoader.load_threaded_request(Showcase.SCENES[&"finale"], "", true)
		_held.append(Showcase.SCENES[&"finale"])
		return
	# R58F end
	var paths: Array[String] = ["res://rooms/trials/trials_room.tscn"]
	var d: DirAccess = DirAccess.open("res://art/arenas/trials/yard")
	if d != null:
		for f: String in d.get_files():
			if f.ends_with(".png"):
				paths.append("res://art/arenas/trials/yard/" + f)
	for p: String in paths:
		if ResourceLoader.exists(p):
			ResourceLoader.load_threaded_request(p, "", true)
			_held.append(p)


static func after_card(tree: SceneTree) -> void:
	_collect()
	leaving = false
	log.append("rooms")
	if ShowcaseRoute.card_then_hall:  # Run 30 F (R30 HALL ARRIVAL): the card opens on the Hall's entrance, the Processional skipped
		ShowcaseRoute.card_then_hall = false
		# R59H begin
		if Chain.active and Story.on() and R59Route.take(tree):  # Run 59 H (BOSSES > R59 FINAL BOSS, OFF): the route's last fight at Cairnspire comes before the Hall's door; false with the row OFF (nothing added)
			return
		# R59H end
		ShowcaseRoute.log.append("hall_gate")
		Chain.rooms_done(tree)
		return
	if Chain.active:
		Chain.start_rooms(tree, 0)
		return
	_go(tree, TITLE_SCENE)


## Run 29 W: the showcase route's join (ShowcaseRoute) changes the scene through the same seam (tests: scene_handler).
static func go(tree: SceneTree, path: String) -> void:
	_go(tree, path)


static func _go(tree: SceneTree, path: String) -> void:
	# R60F begin
	if R60Scope.checkpoints():  # Run 60 F (U2, STORY > R60 CHECKPOINTS): every route cut with no lantern is a CONTINUE point (never Cairnspire's or the finale's)
		R60Checkpoint.mark_place(path)
	# R60F end
	if scene_handler.is_valid():
		scene_handler.call(path)
		return
	if tree == null:
		return
	# R52 begin
	if JoinInk.cut_to_ink(tree, path):  # a join Run 51 cut (the Forest -> the Deep Forest -> the Sapheart -> the climb out): a short ink, the next room warmed under it (R52 FOREST ROOMS)
		return
	# R52 end
	# R59F begin
	if R59Scope.fades() and not path.begins_with("res://rooms/finale/"):  # Run 59 F (N12): a join with no ink of its own fades through ChainVeil (never into the frozen finale)
		ChainVeil.fade_then(tree, func() -> void: tree.change_scene_to_file.call_deferred(path))
		return
	# R59F end
	tree.change_scene_to_file.call_deferred(path)
