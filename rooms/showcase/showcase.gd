class_name Showcase
extends RefCounted
## Run 15 lane D: the showcase chain in one press (Esc > CHEATS > SHOWCASE): the opening fall, then the landing room (a short room with the
## small Ichor enemies), then Desire's finale from the Chamber with its beats, which ends on its own ending (kill or spare).
## Each room calls Showcase.next(tree) when it is done; Esc > CHEATS > SHOWCASE: SKIP STEP jumps to the next step at any time (testing).
## The state is static (it lives across scene changes); a room that is not in the chain never calls it, so the lab and the old cheats are untouched.

## Run 18 C (GG: "the showcase does the fall, then you're at the school again. Why?"): SHOWCASE starts at the Hall's door (the entrance
## cutscene), then the three phases, then the ground: one place, top to bottom. The sky opening is its own cheat (Esc > CHEATS > OPENING)
## and stays playable; the landing room is no longer in the chain (the Dec 2 class showcase may still show the opening first, apart).
const STEPS: Array[StringName] = [&"finale"]
const SCENES: Dictionary[StringName, String] = {
	&"opening": "res://rooms/finale/opening.tscn",
	&"landing": "res://rooms/showcase/landing.tscn",
	&"finale": "res://rooms/finale/finale.tscn",
}

## Run 16 D: the wrapper in front of the chain (rooms/showcase/title.gd): a title card and a controls card, "Press any key" on each.
const TITLE_SCENE: String = "res://rooms/showcase/title.tscn"

static var active: bool = false
static var step: int = -1
static var log: Array[StringName] = []  ## every step started (tests)

## Run 19 lane C: BEGIN (the title's first entry; Esc > CHEATS > FINALE RUN): the whole fight in one go, no cheats, no menus: the entrance
## cutscene, the Hall, the transformation, the Cloister, the edge and the drag, the Fall, the ride, the choice, the kill or spare ending, a short
## end card, then back to the title. The finale scene plays every step itself (rooms/finale/finale.gd's stages); BeginRun (rooms/showcase/
## begin_run.gd, attached to the finale) drives GG's song by stage through the conductor and, in a BEGIN run, sends the game back to the title
## END_CARD_S seconds after the ending (or at once when lane B's ending calls Showcase.ending_done).
static var opening_run: bool = false  ## the title's OPENING was chosen: its end card goes back to the title (OpeningMusic)
static var begin_run: bool = false  ## a BEGIN run is under way (static: it lives across the finale's retry reloads)
static var runs_finished: int = 0  ## BEGIN runs that reached the title again (the walkthrough reads it)
static var last_result: StringName = &""  ## killed / spared: the last BEGIN run's ending
static var preloaded: Dictionary = {}  ## Run 19 C: scenes the title's Preloader loaded (held here so every later load of them is the cached one)
static var scene_handler: Callable = Callable()  ## tests: called with the scene path instead of changing the scene


static func current() -> StringName:
	return STEPS[step] if active and step >= 0 and step < STEPS.size() else &""


## Esc > CHEATS > SHOWCASE (Run 16 D): the title card first; its last "any key" calls start().
static func title(tree: SceneTree) -> void:
	stop()
	Chain.leave()  # Run 24 B: back at the title the chain is left (its checkpoint stays for CONTINUE)
	GameState.door_arrival = &""
	if scene_handler.is_valid():
		scene_handler.call(TITLE_SCENE)
		return
	tree.change_scene_to_file.call_deferred(TITLE_SCENE)


## The chain from the top (the title's last key press; tests and tools call it directly): Run 19, the BEGIN run.
static func start(tree: SceneTree) -> void:
	active = true
	step = -1
	begin_run = true
	Music.conductor_stop()  # the entrance starts the song from its first bar
	next(tree)


## Esc > CHEATS > FINALE RUN (Run 19): BEGIN without the title and the controls card.
static func begin(tree: SceneTree) -> void:
	start(tree)


## Run 24 lane B: the title's BEGIN: the whole game in one chain (rooms/showcase/chain.gd): the opening fall, the rooms, the Hall, the ending.
static func start_chain(tree: SceneTree) -> void:
	Chain.start(tree)


## Run 24 lane B: the title's THE HALL: the old BEGIN, straight to the Hall's door (the Dec 2 showcase's quick path). Never touches the chain.
static func start_hall(tree: SceneTree) -> void:
	Chain.leave()
	start(tree)


## The ending of a BEGIN run is over (BeginRun after the end card, or lane B's ending when its last shot has played): back to the title.
static func ending_done(tree: SceneTree, result: StringName = &"") -> void:
	if not begin_run:
		return
	begin_run = false
	runs_finished += 1
	if result != &"":
		last_result = result
	if Chain.active:
		Chain.finished()  # Run 24 B: the chain reached its ending: CONTINUE goes away, the player's own xp and purse come back
	if OS.get_cmdline_user_args().has("--sync-log") or OS.get_user_data_dir().contains("calamity-userdirs"):
		Music.write_sync_log("user://r19_sync_log.json")  # Run 19 C: the real beat-sync log of a TEST BEGIN run only (never into GG's own save folder)
	Music.conductor_stop()
	Music.stop_sounds()
	if tree != null and (not scene_handler.is_valid() or ChapterCard.in_tests):  # Run 33 S (class note 21): "END OF CHAPTER 1", then the title
		# R63Z begin
		var r63_card: R63Card = R63Grades.chapter_card(tree)  # lane G (G2, STORY > R63 GRADES): the chapter's results card once, before END OF CHAPTER 1 (null with its row OFF)
		if r63_card != null:
			await r63_card.tree_exited
		# R63Z end
		# R60F begin
		if R60Scope.frame():  # Run 60 F (U1): END OF CHAPTER 1, then the credits, then the title
			ChapterCard.open(tree, ChapterCard.END_TEXT, func() -> void: R60Credits.open(tree, func() -> void: Showcase.title(tree)), ChapterCard.END_HOLD_F)
			return
		# R60F end
		ChapterCard.open(tree, ChapterCard.END_TEXT, func() -> void: Showcase.title(tree), ChapterCard.END_HOLD_F)
		return
	title(tree)


## The room in the chain is done (or a skip): the next step, or the end of the chain after the finale.
static func next(tree: SceneTree) -> void:
	if not active:
		return
	step += 1
	if step >= STEPS.size():
		stop()
		return
	_go(tree, STEPS[step])


## Esc > CHEATS > SHOWCASE: SKIP STEP. Outside the chain it starts the chain at its second step (the opening counts as seen).
static func skip(tree: SceneTree) -> void:
	if not active:
		active = true
		step = 0
	next(tree)


static func stop() -> void:
	active = false
	step = -1


## Leaves a BEGIN run without the title (Esc > BACK TO LAB, a cheat that jumps elsewhere).
static func abandon_begin() -> void:
	begin_run = false
	Chain.leave()  # Run 24 B: TRIALS, OPENING or a cheat leaves the chain too (its checkpoint stays)


static func _go(tree: SceneTree, id: StringName) -> void:
	log.append(id)
	GameState.door_arrival = &""
	if id == &"finale":
		FinaleRoom.start_checkpoint = 1
		FinaleRoom.skip_beats = false
		stop()  # the last step: the finale runs to its own ending; nothing after it is the chain's
	if scene_handler.is_valid():
		scene_handler.call(SCENES[id])
		return
	tree.change_scene_to_file.call_deferred(SCENES[id])
