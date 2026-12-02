class_name SnowPass
extends RefCounted
## Run 37 W: the Snow in BEGIN's route (F2 WORLD > R37 SNOW PASS, ON by default since Run 41: the lead flipped it; GG's saved file follows through F2Tunables.MIGRATIONS version 3): after THE CLIMB OUT, before the Cairnspire card:
##   climb out -> trail (S1+S2) -> falls (S3) -> ridge (S4+S5) -> mountain (S6) -> Rimefang's Shaft (E: rooms/snow/boss/rimefang_arena.tscn) -> the Rib Gate (join) -> the card.
## OFF = Run 36's route exactly (ShowcaseRoute.join_done goes to the card). One hook: the first lines of ShowcaseRoute.join_done call take(); the Rib Gate's far edge calls
## done(), which gives join_done back to the original body. Every scene change goes through ForestRoute.go (the seam tests catch with scene_handler).

const ROW: StringName = &"r37_snow_pass"
const FIRST: String = "res://rooms/snow/trail.tscn"
const JOIN: String = "res://rooms/snow/join.tscn"
const BOSS: String = "res://rooms/snow/boss/rimefang_arena.tscn"

static var passed: bool = false  ## the Snow was walked this run: join_done is the original again
static var log: Array[String] = []  ## tests: "enter", "boss", "done"


static func register_f2() -> void:
	F2Tunables.add_toggle("WORLD", ROW, "R37 SNOW PASS", "ON (Run 37): BEGIN goes from the climb out through the Snow: the Fir Line and the Cairn Trail (the hook shrine gives the grapple), the Frozen Falls, the Waystation and the Aurora Ridge, the Hollow Mountain, Rimefang's Shaft, the Rib Gate, then the Cairnspire card. OFF: Run 36's route (the climb out -> the card)", true)


static func on() -> bool:
	return F2Tunables.get_b(ROW, false) and ResourceLoader.exists(FIRST)


## ShowcaseRoute.join_done's first line: true when the Snow took the route (the climb out's far edge walks into it); false once he has been through (or with the row OFF).
static func take(tree: SceneTree) -> bool:
	if passed:
		passed = false
		return false
	if not on():
		return false
	passed = true
	log.append("enter")
	SnowRoom.entry = Vector2.INF
	SnowRoom.killed.clear()
	if ForestRoute.scene_handler.is_valid() or tree == null:
		ForestRoute.go(tree, FIRST)
	else:
		StoryInk.close(tree, 40, func() -> void: ForestRoute.go(tree, FIRST), 30)
	return true


## The mountain's door: Rimefang's Shaft when its scene is in, else straight to the Rib Gate (a build without the boss still walks through).
static func to_boss(tree: SceneTree) -> void:
	if not ResourceLoader.exists(BOSS):
		to_join(tree)
		return
	log.append("boss")
	if ForestRoute.scene_handler.is_valid() or tree == null:
		ForestRoute.go(tree, boss_scene())
		return
	StoryInk.close(tree, 40, func() -> void: _enter_boss(tree), 30)


## Run 46 R (the chain's hook): the new frozen shaft when F's SNOW BOSS > R46 NEW FIGHT is ON, else Run 45's shaft exactly.
static func boss_scene() -> String:
# R49 begin
	if Arena46.chain_on() and F2Tunables.get_b(&"r49_den", false) and ResourceLoader.exists("res://rooms/snow/boss49/arena49.tscn"):
		return "res://rooms/snow/boss49/arena49.tscn"  # Run 49 A: F2 SNOW BOSS > R49 DEN ON: the route's boss room is the big den (and F's fight in it)
# R49 end
	return Arena46.SCENE if Arena46.chain_on() else BOSS


static func _enter_boss(tree: SceneTree) -> void:
	ForestRoute.go(tree, boss_scene())
	_watch_boss(tree)


## After the fight (the arena's `on_done`, called 150 ticks after the choice) the Rib Gate.
static func to_join(tree: SceneTree) -> void:
	SnowRoom.entry = Vector2.INF
	if ForestRoute.scene_handler.is_valid() or tree == null:
		ForestRoute.go(tree, JOIN)
		return
	StoryInk.close(tree, 40, func() -> void: ForestRoute.go(tree, JOIN), 30)


## The Rib Gate's far edge: the route goes on as it did before the Snow (the card).
static func done(tree: SceneTree) -> void:
	if WastelandPass.take(tree):  # Run 41 B (A agreed, one line): the Wasteland takes the route when F2 R41 WASTELAND PASS is ON
		return
	log.append("done")
	passed = true
	ShowcaseRoute.join_done(tree)


## The arena scene is the current scene a frame or two after the change: its `on_done` is ours.
static func _watch_boss(tree: SceneTree) -> void:
	if tree == null:
		return
	await tree.process_frame
	await tree.process_frame
	var sc: Node = tree.current_scene
	if sc != null and "on_done" in sc:
		sc.set(&"on_done", func() -> void: to_join(tree))


static func reset_for_test() -> void:
	passed = false
	log.clear()
