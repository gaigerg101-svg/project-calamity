class_name R60Checkpoint
extends RefCounted
## Run 60 F (U2, STORY > R60 CHECKPOINTS, asked through R60Scope.checkpoints()): CONTINUE everywhere. A quit at any second after NEW GAME and
## CONTINUE returns to the start of the last story scene, yard lesson or route place. One writer for the three kinds, all through
## Chain.save_checkpoint (user://chain.cfg, tests user://tests/), which already keeps the purse, the level, the granted rewards, the name,
## the class, the earned kit keys and the R59 path. Everything is written AT THE MARK (the scene's start) and never again later (the critic's
## B6: a later save would put today's kit or purse against the old place):
##   mark_story(id)        Story.go: every story step (home, town, the yard, the evening, the card, the road)
##   mark_lesson(id, i)    lane O's yard (tutorial58.gd) on entering lesson room i through a gate, keyed by the room's ID (O's reorder keeps
##                         ids); only forward (a walk back through an open gate, a reload, never rewinds the save)
##   mark_place(path)      a PLACE the route enters cold (WHITELIST: the Forest, the Deep Forest, the Snow's places, the Wasteland's place):
##                         ForestRoute._go and SnowRoom.leave. Never a boss arena, a join, the Cairnspire card or the Rib Gate (their CONTINUE
##                         would need statics a cold start does not have: the critic's B1); those keep the place mark before them
## Never written: outside a BEGIN chain, over a saved "cairnspire" or "finale" step, or by a death reload (reload_current_scene).
## CONTINUE: Chain.continue_run calls continue_from(tree, cp) right after lane B's R59H call, whatever the row says (a file written with the
## row ON and read with it OFF lands where it was saved, never in room 0: the critic's H6). The yard asks take_start_lesson() once.

const STEP_STORY: String = "story"
const STEP_LESSON: String = "lesson"
const STEP_PLACE: String = "place"
const STEPS: Array[String] = [STEP_STORY, STEP_LESSON, STEP_PLACE]
const VERSION: int = 60  ## [chain] v: written by every checkpoint with the row ON; a file without it is a Run 59 (or older) save
const KNOWN_STEPS: Array[String] = ["room", "finale", "lantern", "cairnspire", STEP_STORY, STEP_LESSON, STEP_PLACE]  ## the steps a CONTINUE knows
const PROTECTED: Array[String] = ["cairnspire", "finale"]  ## a step these writers never overwrite (lane B's mouth, the finale)
const STORY_ORDER: Array[StringName] = [&"shots", &"home", &"town", &"training", &"evening", &"card", &"road"]  ## a saved step the route no longer has falls back to the one before it

static var log: Array[String] = []  ## tests, the walk: "story home", "lesson jump", "place forest.tscn", "continue lesson jump"
static var _start_lesson: String = ""


static func on() -> bool:
	return R60Scope.checkpoints()


## The scenes a CONTINUE can enter cold with the statics saved here (the critic's B1 whitelist).
static func place_ok(path: String) -> bool:
	if path == ForestRoute.SCENE or path == DeepForest.SCENE:
		return true
	if path == WastelandRoom.PLACE_SCENE or path == WastelandRoom.PLACE44_SCENE:
		return true
	return path.begins_with("res://rooms/snow/") and path.get_base_dir() == "res://rooms/snow" and path != SnowPass.JOIN and path.ends_with(".tscn")


## A story step begins (Story.go). `id` is the step (&"home", &"training", ...). The yard's own lessons are not overwritten by its step.
static func mark_story(id: StringName) -> void:
	if not _may_write():
		return
	var old: Dictionary = Chain.load_checkpoint()
	if id == &"training" and String(old.get("step", "")) == STEP_LESSON:
		return  # CONTINUE into a lesson goes through Story.go(training): the lesson stands (the critic's H1)
	_write({"step": STEP_STORY, "story": String(id)}, "story %s" % id)


## Lane O's yard: he entered lesson room `index` (`id` = its stable room id) through a gate. Only forward.
static func mark_lesson(id: String, index: int = 0) -> void:
	if not _may_write() or id == "":
		return
	var old: Dictionary = Chain.load_checkpoint()
	if String(old.get("step", "")) == STEP_LESSON and int(old.get("lesson_i", -1)) >= index:
		return
	_write({"step": STEP_LESSON, "lesson": id, "lesson_i": index}, "lesson %s" % id)


## A route cut into `path` (ForestRoute._go, SnowRoom.leave), with the statics the place reads at its start. Whitelisted places only.
static func mark_place(path: String) -> void:
	if not _may_write() or not place_ok(path):
		return
	var extra: Dictionary = {"step": STEP_PLACE, "place": path}
	if SnowRoom.entry != Vector2.INF:
		extra["snow_x"] = SnowRoom.entry.x
		extra["snow_y"] = SnowRoom.entry.y
	if WastelandRoom.entry != Vector2.INF:
		extra["wl_x"] = WastelandRoom.entry.x
		extra["wl_y"] = WastelandRoom.entry.y
	_write(extra, "place %s" % path.get_file())


## The pause menu's TITLE and QUIT: the checkpoint written at the last mark stands as it was written (never re-saved with today's state:
## the critic's B6). True when there is one to come back to.
static func save_now() -> bool:
	return on() and Chain.active and not Chain.load_checkpoint().is_empty()


static func _may_write() -> bool:
	if not on() or not Chain.active:
		return false
	var old: String = String(Chain.load_checkpoint().get("step", ""))
	return not PROTECTED.has(old)


static func _write(extra: Dictionary, what: String) -> void:
	Chain.save_checkpoint(extra)
	log.append(what)


## A Run 59 (or older) save loads exactly as before; a step nobody knows is said on the title instead of starting room 0.
static func step_known(cp: Dictionary) -> bool:
	return KNOWN_STEPS.has(String(cp.get("step", "")))


static func version_of(cp: Dictionary) -> int:
	return int(cp.get("v", 0))


# ------------------------------------------------------------------ CONTINUE
## The yard asks once (tutorial58.jump_room): the lesson room id CONTINUE wants ("" = from the start). It clears itself.
static func take_start_lesson() -> String:
	var id: String = _start_lesson
	_start_lesson = ""
	return id


static func peek_start_lesson() -> String:
	return _start_lesson


## Chain.continue_run's hook: true when `cp` is one of these steps (the scene is on its way); false = continue_run goes on as before.
static func continue_from(tree: SceneTree, cp: Dictionary) -> bool:
	var step: String = String(cp.get("step", ""))
	if not STEPS.has(step):
		return false
	match step:
		STEP_STORY:
			return _continue_story(tree, cp, _story_step(StringName(String(cp.get("story", "home")))))
		STEP_LESSON:
			_start_lesson = String(cp.get("lesson", ""))
			log.append("continue lesson %s" % _start_lesson)
			return _continue_story(tree, cp, &"training")
		STEP_PLACE:
			return _continue_place(tree, cp)
	return false


## A step the route no longer has (lane O may cut the town) falls back to the nearest one before it that exists, else the first.
static func _story_step(id: StringName) -> StringName:
	var have: Array[StringName] = Story.steps()
	if have.has(id):
		return id
	var i: int = STORY_ORDER.find(id)
	while i > 0:
		i -= 1
		if have.has(STORY_ORDER[i]):
			return STORY_ORDER[i]
	return have[0] if not have.is_empty() else &"home"


## The story from step `id`: the same Story.begin NEW GAME makes (Lore, the places, the hooks, HeroHud.card_seen, the quiet intro; the
## critic's H2), with no CHAPTER 1 card, then the pick and the kit as they were saved.
static func _continue_story(tree: SceneTree, cp: Dictionary, id: StringName) -> bool:
	log.append("continue story %s" % id)
	Chain.where = &"story"
	Story.start_step = id
	Story.skip_chapter_card = true  # chapter_then clears it when it goes on
	Story.begin(tree)
	Story.start_step = &""
	Story.from_checkpoint(cp)  # begin() forgot the pick: the class and its weapon in hand again
	Story.awake = Story.picked != &""
	Kit.from_checkpoint(cp)
	return true


## A place: JumpTo._begin's story-over block (the critic's H2) and the place's saved statics, then the cut.
static func _continue_place(tree: SceneTree, cp: Dictionary) -> bool:
	var path: String = String(cp.get("place", ""))
	if path == "" or not ResourceLoader.exists(path):
		return false
	log.append("continue place %s" % path.get_file())
	Story.awake = true
	Story.active = false
	Story.ran = true
	Story.step = &"forest"
	HeroHud.card_seen = true
	ForestRoute.leaving = false
	ShowcaseRoute.card_then_hall = false
	SnowRoom.entry = Vector2(float(cp["snow_x"]), float(cp["snow_y"])) if cp.has("snow_x") else Vector2.INF
	WastelandRoom.entry = Vector2(float(cp["wl_x"]), float(cp["wl_y"])) if cp.has("wl_x") else Vector2.INF
	SnowRoom.killed.clear()
	WastelandRoom.killed.clear()
	ForestRoom.killed.clear()
	Chain.where = &"forest"
	if (cp.get("kit", []) as Array).has("grapple"):
		Chain.grant(&"grapple")  # as SnowJump and the lantern do: the S2 shrine's step, or every hook fails
	Chain._go(tree, path)
	return true


# ------------------------------------------------------------------ the pause menu's TITLE (the critic's B4)
## What a TITLE from inside a BEGIN run resets beside Chain.leave(): the story's own statics, as JumpTo._clean / _begin do, so THE LAB,
## THE HALL or TRIALS afterwards are not run as an unarmed story.
static func end_story() -> void:
	Story.active = false
	Story.step = &""
	Story.awake = false
	Story.start_step = &""
	Story.skip_chapter_card = false
	StoryLines.current = null
	ForestRoute.leaving = false
	ShowcaseRoute.card_then_hall = false
	_start_lesson = ""
