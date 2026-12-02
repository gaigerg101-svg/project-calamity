class_name R59Route
extends RefCounted
## Run 59 lane H (N18 + N19, GG 30 Nov: "the transition from the rusty boss to final carnspire fight ... the desire is a secret boss"): the route's
## last fight at Cairnspire, behind BOSSES > R59 FINAL BOSS (`R59Scope.final_boss()`, OFF by default).
##   ON:  the Wasteland boss's end -> the road out -> the Cairnspire card -> Chain.rooms_done -> take() -> the arena (rooms/boss/cairnspire_r59.tscn)
##        -> the fight -> Kill / Spare -> the corridor: the far edge = the route's end (end()); the side door = the Hall (side_door(): data/story/paths.json).
##   OFF: take() answers false at once and adds nothing: Chain.rooms_done runs its own body (the Hall's entrance exactly as before).
## The hand-over is ONE `# R59H` hunk in ForestRoute.after_card's card_then_hall branch (the Cairnspire card's end on the story route, only when
## Chain.active and Story.on(): the critic's finding 5; JUMP TO > THE HALL and the TRIALS chain's end call Chain.rooms_done directly and never come
## here), and one `# R59H` hunk in lane F's Chain.continue_run (continue_from, by path). Everything else is here.

const SCENE: String = "res://rooms/boss/cairnspire_r59.tscn"
const STEP: String = "cairnspire"  ## the chain checkpoint's step while he is at Cairnspire (CONTINUE returns to the arena's mouth)
const TITLE_SCENE: String = "res://rooms/showcase/title.tscn"

static var result: StringName = &""  ## killed / spared: the fight at Cairnspire this run (&"" until it ends)
static var final_done: bool = false  ## the fight at Cairnspire ended this run: the corridor's doors follow paths.json
static var scene_handler: Callable = Callable()  ## tests: catch the scene change instead of doing it
static var log: Array[String] = []


## The row (BOSSES > R59 FINAL BOSS) through the lead's scope, never the row itself.
static func on() -> bool:
	return R59Scope.final_boss() and ResourceLoader.exists(SCENE)


## ForestRoute.after_card's # R59H hunk (the card that ends the route's climb, Chain.active and Story.on()): true when the last fight took the
## route (the row ON); false with the row OFF, adding nothing (the Hall's entrance exactly as before).
static func take(tree: SceneTree) -> bool:
	if not on():
		return false
	Trials.active = false
	Trials.chain = false
	Trials.stage = &""
	Trials.room_index = -1
	Chain.where = StringName(STEP)
	Chain.log.append(STEP)
	Chain.save_checkpoint({"step": STEP})
	result = &""
	final_done = false
	log.append("take")
	R59Arena.result_memory = &""
	R59Arena.from_death = false
	_go(tree, SCENE)
	return true


## Chain.continue_run (F's # R59H hunk, before the finale's own step): a checkpoint written at Cairnspire. Row ON: the arena's mouth, the fight
## from its entrance; row OFF (he turned it off after saving there): the Hall's entrance, as the route without the row goes on. Any other step: false.
static func continue_from(tree: SceneTree, cp: Dictionary) -> bool:
	if String(cp.get("step", "")) != STEP:
		return false
	log.append("continue")
	if on():
		Chain.where = StringName(STEP)
		var saved: StringName = StringName(String(cp.get("result", "")))
		result = saved if saved in [&"killed", &"spared"] else &""
		final_done = result != &""
		# R63Z begin
		R63ZLast.from_cairnspire(cp)  # Z1: the HP he had when the Headmaster died comes back with CONTINUE (the door never gives more)
		# R63Z end
		R59Arena.result_memory = result  # Run 60 B (C3 / X10): a checkpoint written after the fight: the hall open at the mouth, he walks to the corridor
		R59Arena.from_death = false
		_go(tree, SCENE)
		return true
	Chain.rooms_done(tree)
	return true


## The arena's fight ended (the boss's fight_ended): the result is kept for the corridor's doors and handed to lane F's record (by name).
static func fight_ended(res: StringName) -> void:
	result = res
	final_done = true
	log.append("ended_%s" % String(res))
	var gs: Node = Engine.get_main_loop().root.get_node_or_null(^"GameState") if Engine.get_main_loop() is SceneTree else null
	if gs != null and gs.has_method(&"record_boss"):
		gs.call(&"record_boss", &"r59_boss", res)  # lane F (N17): every boss's Kill / Spare in GameState and the save
	if Chain.active and on():
		# R63Z begin
		var tree: SceneTree = Engine.get_main_loop() as SceneTree
		R63ZLast.note_fight_end(tree.get_first_node_in_group(&"hero") if tree != null else null)  # Z1: his HP at the death (no quit heals at the door)
		Chain.save_checkpoint(R63ZLast.cairnspire_extra({"step": STEP, "result": String(res)}))  # Run 60 B (C3 / X10): saved at once (the path section with it); CONTINUE lands with the hall open
		# R63Z end
		log.append("saved_%s" % String(res))


## The corridor's far edge: the route's end. In a BEGIN chain: its ending (END OF CHAPTER 1, then the title), as after the finale today; else the title.
static func end(tree: SceneTree) -> void:
	log.append("end")
	# R63Z begin
	if R63ZLast.far_edge_is_door() and Showcase.begin_run:  # Run 63 Z (Z1, STORY > R63 LAST FIGHT): the door is the only way on: the far edge takes it too
		R63ZLast.note("far_edge_door")
		side_door(tree, tree.get_first_node_in_group(&"hero") as Node2D if tree != null else null)
		return
	# R63Z end
	if Chain.active and Showcase.begin_run:
		if scene_handler.is_valid():
			scene_handler.call("ending")
			return
		Showcase.ending_done(tree, result)
		return
	_go(tree, TITLE_SCENE)


## The side door (paths.json "hall"): its empty story hook, then the Hall's entrance through Chain's own body (untouched).
static func side_door(tree: SceneTree, hero: Node2D = null) -> void:
	log.append("side_door")
	# R63Z begin
	R63ZLast.at_door(hero)  # Z1 (row ON): the HP he goes in with (no heal; a floor of 3); OFF: nothing
	# R63Z end
	var hk: StringName = R59Paths.hook("hall")
	if hk != &"" and hero != null:
		StoryHook.fire(hk, hero)
	if scene_handler.is_valid():
		scene_handler.call("hall")
		return
	Chain.rooms_done(tree)


static func _go(tree: SceneTree, path: String) -> void:
	if scene_handler.is_valid():
		scene_handler.call(path)
		return
	if Chain.scene_handler.is_valid():
		Chain.scene_handler.call(path)
		return
	ForestRoute.go(tree, path)  # the route's own seam: lane F's fade (N12, FEEL > R59 FADES) when it is ON, a plain change when OFF


static func reset_for_test() -> void:
	result = &""
	final_done = false
	scene_handler = Callable()
	log.clear()
