class_name R61Skip
extends RefCounted
## Run 61 F (N9, STORY > R61 MENU, asked only by R61Menu's Esc rows): Esc > SKIP ROOM, "it will just open the next room no matter what".
## Where he is decides the seam (data/r61_skip.json is the route's order):
##   the yard (tutorial58)       its own r61_skip() (lane O: the next lesson, the spar's end, the last lesson's end); else the next room
##   a story step (home, town...) Story.next (the step after this one, as its own end calls it)
##   a route place or boss arena  the next JUMP TO beat of the route ahead of him (a boss arena: the beat after its boss, the result
##                                "skipped": no Kill / Spare); his own purse, level, kit, bought nodes, name, class and boss results are KEPT
##                                (a jump starts a fresh BEGIN under them); CONTINUE is written at the new place when it is a CONTINUE place
##   the final boss's arena       R59Route.end (the corridor's END OF CHAPTER 1)
## Never offered: outside a BEGIN chain, under a closing ink or veil, on the title, in the finale / the Hall / an ending, on the Cairnspire card
## (a cut of a few seconds), and never a way into the Hall (the card is on the route only with R59 FINAL BOSS ON).

const DATA: String = "res://data/r61_skip.json"
const END: String = "END"
const YARD: String = "res://rooms/story/tutorial58/tutorial58.tscn"
const SKIPPED: StringName = &"skipped"
const AHEAD_PX: float = 48.0  ## a beat counts as ahead of him past this

static var log: Array[String] = []  ## tests, the walk: "yard", "story home", "beat forest_wake", "end"
static var jump_handler: Callable = Callable()  ## tests: called with the beat id instead of JumpTo.go
static var end_handler: Callable = Callable()  ## tests: called instead of R59Route.end
static var _data: Dictionary = {}
static var last_to: String = ""  ## the beat the last skip opened, and its scene: a skip never goes back from there
static var last_scene: String = ""


static func data() -> Dictionary:
	if _data.is_empty() and FileAccess.file_exists(DATA):
		var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA))
		_data = v as Dictionary if v is Dictionary else {}
	return _data


## A "needs" word of the data: true when that part of the route is on.
static func needs_ok(word: String) -> bool:
	match word:
		"":
			return true
		"final_boss":
			return R59Scope.final_boss()
		"r57":
			return R57Scope.boss_on()  # the swap point's own question (EyeArena.take): wasteland_boss() is true only INSIDE the arena (my chain probe went to the Eye)
		"eye":
			return not R57Scope.boss_on()
	return false


## The route's entries that are on now, in order: [{beat, boss?, needs?}], the last is END.
static func route() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for v: Variant in (data().get("route", []) as Array):
		var e: Dictionary = v as Dictionary
		if not needs_ok(String(e.get("needs", ""))):
			continue
		if String(e["beat"]) != END and JumpTo.beat(String(e["beat"])).is_empty():
			continue  # a beat the jump list no longer has (a cut room)
		out.append(e)
	return out


## The scenes a route beat stands in (a boss arena: every arena that boss has had on the route).
static func scenes_of(beat_id: String) -> Array[String]:
	var b: Dictionary = JumpTo.beat(beat_id)
	match String(b.get("kind", "")):
		"forest":
			return [ForestRoute.SCENE]
		"deep":
			return [DeepForest.SCENE]
		"sapheart":
			return [ForestRoute.BOSS_SCENE]
		"join":
			return [ShowcaseRoute.JOIN_SCENE]
		"card":
			return [ForestRoute.CARD_SCENE]
		"snow":
			if String(b.get("scene", "")).begins_with("boss"):
				return [SnowJump.SCENES["boss"], SnowJump.SCENES["boss46"], SnowJump.SCENES["boss49"]]
			return [SnowJump.scene_for(b)]
		"wasteland":
			if b.has("scene"):
				return [String(b["scene"])]
			return [WastelandRoom.PLACE_SCENE, WastelandRoom.PLACE44_SCENE]
	return []


## Where the beat puts him in `scene` (its x), INF when it has none.
static func x_of(beat_id: String, scene: String) -> float:
	var b: Dictionary = JumpTo.beat(beat_id)
	if String(b.get("kind", "")) == "snow" and SnowRoom.whole_on() and b.has("x_r38"):
		return float(b["x_r38"])
	if scene == WastelandRoom.PLACE44_SCENE and b.has("x44"):
		return float(b["x44"])
	return float(b.get("x", INF)) if b.has("x") else INF


## The route entry he is skipping TO from `scene` at x `hero_x`; {} when this scene is not on the route. A boss arena's own entry is
## returned as "from" in `out_from` (the result "skipped" is recorded for its boss).
static func next_entry(scene: String, hero_x: float, out_from: Dictionary = {}) -> Dictionary:
	var r: Array[Dictionary] = route()
	var first: int = -1
	for i: int in r.size():
		if String(r[i]["beat"]) != END and scenes_of(String(r[i]["beat"])).has(scene):
			first = i
			break
	if first < 0:
		return {}
	var here: int = first
	for i2: int in range(first, r.size()):
		var bid: String = String(r[i2]["beat"])
		if bid == END or not scenes_of(bid).has(scene):
			break
		if x_of(bid, scene) <= hero_x + AHEAD_PX or x_of(bid, scene) == INF:
			here = i2
	# B's skip walk (11:34): in the Deep Forest a jump's placer leaves him short of the beat's x, so the pick by x went BACK (s3 -> s1 -> s3
	# forever). A skip never goes back: in the scene the last skip opened, "here" is at least that beat.
	if last_scene == scene:
		for i3: int in range(first, r.size()):
			if String(r[i3]["beat"]) == last_to:
				here = maxi(here, i3)
				break
	out_from.merge(r[here], true)
	if here + 1 >= r.size():
		return {}
	return r[here + 1]


# ------------------------------------------------------------------ the menu's two calls
static func ok(tree: SceneTree) -> bool:
	if tree == null or tree.current_scene == null or not Chain.active or R60Frame.cut_pending():
		return false
	var sc: Node = tree.current_scene
	var path: String = sc.scene_file_path
	# R63Z begin
	if R63ZLast.skip_ok(sc):  # Z1 (the lead, 00:40; row ON): the last fight is on the route: SKIP ROOM -> its next phase, from the Fall the chapter's end
		return true
	# R63Z end
	if path == "" or path.begins_with("res://rooms/finale/") or sc is ShowcaseTitle or path == ForestRoute.CARD_SCENE:
		return false
	if path == YARD:
		if sc.has_method(&"r61_skip_ok"):
			return bool(sc.call(&"r61_skip_ok"))
		return StringName(String(sc.get(&"t58"))) != &"end"
	if _story_scene(path):
		return true
	return not next_entry(path, _hero_x(tree)).is_empty()


static func skip(tree: SceneTree) -> void:
	if not ok(tree):
		log.append("refused")
		return
	var sc: Node = tree.current_scene
	var path: String = sc.scene_file_path
	# R63Z begin
	if R63ZLast.skip_ok(sc):  # Z1: the next phase at his HP (floored), or from the Fall END OF CHAPTER 1 (result "skipped")
		log.append("r63z_phase")
		R63ZLast.skip_phase(tree)
		return
	# R63Z end
	if path == YARD or _story_scene(path):
		last_to = ""  # a new road: the floor of the last skip is forgotten
		last_scene = ""
	if path == YARD:
		_skip_yard(sc)
		return
	if _story_scene(path):
		log.append("story %s" % String(Story.step))
		Story.next(tree, Story.step)
		return
	skip_route(tree, path, _hero_x(tree))


## A route place or a boss arena at `path`, him at x `hero_x`: the next beat (tests call it with tree null and the two handlers set).
static func skip_route(tree: SceneTree, path: String, hero_x: float) -> void:
	var from: Dictionary = {}
	var to: Dictionary = next_entry(path, hero_x, from)
	if to.is_empty():
		log.append("refused")
		return
	if from.has("boss") and String(from.get("boss", "")) != "":
		GameState.boss_results[StringName(String(from["boss"]))] = SKIPPED  # no Kill / Spare: the path panel says SKIPPED, the lean ignores it
	if String(to.get("beat", "")) == END:
		log.append("end")
		R59Route.final_done = true
		if end_handler.is_valid():
			end_handler.call()
		else:
			R59Route.end(tree)
		return
	var scs: Array[String] = scenes_of(String(to["beat"]))
	last_to = String(to["beat"])
	last_scene = path if scs.has(path) else (scs[0] if not scs.is_empty() else "")
	if last_scene == WastelandRoom.PLACE_SCENE and WastelandRoom.hard_on():
		last_scene = WastelandRoom.PLACE44_SCENE  # the place a Wasteland beat really opens
	_jump(tree, String(to["beat"]))
	give_boss_powers(from)


## A skipped boss still gives the power its death gives ("gives"; "gives_route" with lane B's R61 ROUTE ON: the grapple at the Forest boss),
## as the next beat would have had it: the road after it may need it.
static func give_boss_powers(from: Dictionary) -> void:
	var keys: Array = (from.get("gives", []) as Array).duplicate()
	if R61Scope.route():
		keys.append_array(from.get("gives_route", []) as Array)
	for k: Variant in keys:
		var key: StringName = StringName(String(k))
		Kit._owned[key] = true
		if key == &"grapple":
			Chain.grant(&"grapple")  # the chain's step too (as SnowJump does for a beat past the shrine): Grapple.enabled() asks Chain.owns
		log.append("gives %s" % String(key))


static func _skip_yard(sc: Node) -> void:
	log.append("yard")
	if sc.has_method(&"r61_skip"):
		sc.call(&"r61_skip")
		return
	var cur: int = int(sc.get(&"cur_room"))
	var rooms: Array = sc.get(&"rooms") as Array
	if cur + 1 < rooms.size():
		sc.call(&"jump_to_room", cur + 1)
	else:
		sc.call(&"_finish_tutorial")


static func _story_scene(path: String) -> bool:
	return Story.active and Chain.where == &"story" and path != YARD and Story.scene_path(Story.step) == path


static func _hero_x(tree: SceneTree) -> float:
	var h: Node2D = tree.get_first_node_in_group(&"hero") as Node2D
	return h.global_position.x if h != null else 0.0


# ------------------------------------------------------------------ a jump that keeps what he has
static func snapshot() -> Dictionary:
	return {"xp": Loadout.xp, "purse": Inventory.ichor(), "kit": Kit._owned.duplicate(), "all": Kit._all, "nodes": SkillNodes.story_owned.duplicate(),
		"name": Story.hero_name(), "class": String(Story.picked), "results": GameState.boss_results.duplicate(), "granted": Chain.granted.duplicate()}


static func restore(s: Dictionary) -> void:
	Loadout.xp = int(s["xp"])
	Chain._set_purse(int(s["purse"]))
	for k: Variant in (s["kit"] as Dictionary).keys():
		Kit._owned[k] = true
	for n: Variant in (s["nodes"] as Dictionary).keys():
		SkillNodes.story_owned[n] = true
	if String(s["class"]) != "":
		Story.from_checkpoint({"name": String(s["name"]), "class": String(s["class"])})
	var res: Dictionary = (s["results"] as Dictionary).duplicate()
	for id: Variant in GameState.boss_results.keys():
		if not res.has(id):
			res[id] = GameState.boss_results[id]
	GameState.boss_results = res
	for g: Variant in (s["granted"] as Dictionary).keys():
		Chain.granted[g] = true
	if bool(s["all"]):
		Kit.unlock_rest()


static func _jump(tree: SceneTree, beat_id: String) -> void:
	log.append("beat %s" % beat_id)
	var s: Dictionary = snapshot()
	s["results"] = GameState.boss_results.duplicate()  # with this skip's "skipped"
	if jump_handler.is_valid():
		jump_handler.call(beat_id)
	else:
		JumpTo.go(tree, beat_id)
	restore(s)
	var scenes: Array[String] = scenes_of(beat_id)
	if not scenes.is_empty() and R60Checkpoint.place_ok(scenes[0]):
		R60Checkpoint.mark_place(scenes[0])  # CONTINUE comes back here (a jump starts with no checkpoint)
