class_name Story
extends RefCounted
## Run 27 T: the story around BEGIN (docs/goal27/STORY_SLICE.md). BEGIN -> the name (on the title's own sky) -> the stills -> home -> the
## street (lane S's spar room: the awakening and the class pick, it emits spar_done(class_key)) -> "Two weeks later" -> the cliff -> the
## existing fall (steering only: the lessons and the awakening moved to the spar; his eye already lit) -> the hand catch -> the Yard.
## The chain (rooms/showcase/chain.gd) calls begin() instead of the opening when the story is ON; every story scene calls next() when it is done.
## F2 STORY > R27 STORY (ON): OFF = Run 26's BEGIN exactly (the controls card, then the fall with its lessons).
## The name is saved (name_path: tests point it at user://tests/); the chain's checkpoint carries the name and the class (CONTINUE).

const F2_ROW: StringName = &"r27_story"
const SECTION: String = "story"
const STEPS: Array[StringName] = [&"stills", &"home", &"street", &"card", &"cliff"]
const SCENES: Dictionary[StringName, String] = {
	&"stills": "res://rooms/story/stills.tscn",
	&"home": "res://rooms/story/home.tscn",
	&"street": "res://rooms/story/street.tscn",
	&"card": "res://rooms/story/card.tscn",
	&"cliff": "res://rooms/story/cliff.tscn",
}
## Run 28 O (docs/goal28/OPENING.md): F2 STORY > R28 ROUTE (ON): the shots, a playable home, the town and its spar (empty-handed), the
## evening, "Two weeks later", the road and the bridge, the fall = the awakening (Desire's old design, the pick), then lane W's Forest.
## OFF: Run 27's BEGIN exactly (STEPS above).
const F2_ROUTE: StringName = &"r28_route"
const STEPS_R28: Array[StringName] = [&"shots", &"home", &"town", &"evening", &"card", &"road", &"awakening"]
const SCENES_R28: Dictionary[StringName, String] = {
	&"shots": "res://rooms/story/stills.tscn",
	&"home": "res://rooms/story/home28.tscn",
	&"town": "res://rooms/story/town.tscn",
	&"evening": "res://rooms/story/evening.tscn",
	&"card": "res://rooms/story/card.tscn",
	&"road": "res://rooms/story/road.tscn",
	&"awakening": "res://rooms/story/awakening.tscn",
}
## Run 30 S (docs/goal30/BEATS.md): F2 STORY > R30 FIRST ACT (ON): the town is a walk (residents, Seren ahead), the lessons move to their own
## training ground at the town's edge (rooms/story/training.tscn on lane A's space), then the evening. OFF: Run 29's R28 route exactly.
const F2_ROUTE30: StringName = &"r30_first_act"
const STEPS_R30: Array[StringName] = [&"shots", &"home", &"town", &"training", &"evening", &"card", &"road", &"awakening"]
# R57S begin
## Run 57 S (GG 29 Nov: "remove the fall during the tutorial where the person is caught by desire"; R57Scope.no_fall()): STEPS_R30 without
## the awakening (the fall and Desire's catch): the waking and the class pick happen at the end of the spar in the yard (rooms/story/training.gd).
const STEPS_R57: Array[StringName] = [&"shots", &"home", &"town", &"training", &"evening", &"card", &"road"]
# R57S end
# R62T begin
## Run 62 T (D1; the lead 16:55: the evening is four lines and nothing else, "TWO WEEKS LATER" is story time): STEPS_R57 without the evening and
## the card; the waking's pick fades straight onto the road. A CONTINUE saved at either step goes on to the road (next()).
const STEPS_R62: Array[StringName] = [&"shots", &"home", &"town", &"training", &"road"]
# R62T end
const TRAINING: String = "res://rooms/story/training.tscn"
# R58T begin
const TUTORIAL58: String = "res://rooms/story/tutorial58/tutorial58.tscn"  ## lane T's tutorial (docs/goal58/TUTORIAL_DESIGN.md)
# R58T end
const F2_AWAKE29: StringName = &"r29_awakening"  ## Run 29 D: the new awakening (a new look: OFF until judged)
const AWAKE29: String = "res://rooms/story/awakening29.tscn"
const F2_EVENING: StringName = &"r28_evening"  ## a new look (the evening's own nightfall street): OFF until judged
const F2_SHOTS: StringName = &"r28_shots"  ## a new look (the opening's shots 2-7 painted): OFF until judged (placeholders then)
const F2_SCALE: StringName = &"r28_scale"  ## a new look (SCALE.md: contact shadows, the home's props to size): OFF until judged
const F2_SEREN: StringName = &"r28_seren"  ## a new look: OFF until judged
const F2_CORVIN: StringName = &"r28_corvin"  ## a new look: OFF until the lead's blind judge keeps it (LANE_RULES "the loop")
const FOREST: String = "res://rooms/forest/forest.tscn"  ## lane W's Forest (its LandSpot): the awakening lands him there
const FOREST_ROUTE: String = "res://game/world/forest/forest_route.gd"  ## lane W's ForestRoute.enter(tree) (by path: either lane lands first)
const STREET_STUB: String = "res://game/story/spar_stub.tscn"  ## until lane S's spar room lands (a placeholder that picks by the tape / a key)
const CLASS_PICK: String = "res://game/story/class_pick.gd"  ## lane S's static API (ClassPick), called by path so either lane can land first
const WEAPON_OF: Dictionary[StringName, StringName] = {&"sword": &"ferrum", &"magic": &"arcanum", &"bow": &"sagitta"}

static var name_path: String = "user://story.cfg"  ## tests point it at user://tests/
static var active: bool = false  ## the story part of a BEGIN is under way (name .. cliff)
static var ran: bool = false  ## the story ran before this opening: the fall is steering only, his eye lit (OpeningFall reads it)
static var step: StringName = &""
static var drop_at: Vector2 = Vector2.INF  ## the cliff's last frame: where he was on screen (the fall puts him there), INF = the fall's own start
static var drop_v: Vector2 = Vector2.ZERO
static var picked: StringName = &""
static var awake: bool = false  ## his eye has lit (the spar's ignite): before it, the story's scenes keep it dark  ## &"sword" | &"magic" | &"bow" (the spar's pick; &"" = none = the sword)
static var marks: Array[String] = []  ## a join inside a scene (a still's dissolve, the spar's hush): the walk's join strips read it
static var log: Array[String] = []  ## every step, in order (tests, the walk): "begin", "stills", "home", ..., "opening"
static var start_step: StringName = &""  ## Run 28 O: a walk can begin the R28 story at a later step (--story_from=: the joins walks fit 5 min)
static var bot_walk: bool = false  ## Run 28 O: the walkthrough plays (the playable story scenes walk him by scene_move_x, as a tape does)
static var bot_reads_all: bool = false  ## Run 31 S: the reader walk (--reader) talks to every resident until each has said all its lines
static var skip_chapter_card: bool = false  ## Run 34 T: JumpTo sets it for the one chapter_then of its jump (test mode only)
static var bot_class: StringName = &""  ## the walkthrough's pick for the spar (--class=, or its rotation); &"" = a person picks
static var scene_handler: Callable = Callable()  ## tests: called with the scene path instead of changing the scene
static var _name: String = ""
static var _name_loaded: bool = false
static var preloaded: Dictionary = {}


const R31_PLACES: String = "res://game/fx/r31_places.gd"  ## lane A's R31Places (F2 WORLD > R31 FIRST ACT PLACES), looked up by path


## Run 31 S: lane A's space id for a story space (home28 -> home31, training -> training31 with its row ON); the id itself without it.
static func place_id(id: String) -> String:
	if not ResourceLoader.exists(R31_PLACES):
		return id
	var sc: Script = load(R31_PLACES) as Script
	if sc == null or not sc.has_method(&"space_id"):
		return id
	var v: Variant = sc.call(&"space_id", id)
	var out: String = str(v) if v != null else id
	return out if ResourceLoader.exists(StoryScene.SPACES % out) else id


static func register_f2() -> void:
	# R57 begin
	R57Scope.register_story()  # Run 57 lead: STORY > R57 NO FALL at setup, OFF
	# R57 end
	Kit.register_f2()  # Run 30 S: F2 STORY > R30 START WITH NOTHING
	WalkFirst.register_f2()  # Run 31 S: F2 FEEL > R31 WALK FIRST
	Blip.register_f2()  # Run 31 S: F2 SOUND > R31 BLIPS
	Lore.register_f2()  # Run 31 S: F2 STORY > R31 LORE
	HintTable.register_f2()  # Run 34 U: F2 FEEL > R34 SHORT HINTS (the hint table, the floor, the cut cards)
	HomeCamera.register_f2()  # Run 34 U: F2 FEEL > R34 HOME CAMERA FOLLOW
	SimpleTab.register_f2()  # Run 34 U: F2 FEEL > R34 SIMPLE TAB
	R35Hud.register_f2()  # Run 35 U: F2 SKILLS > R35 WEAPON HUD (the weapon in hand as one big picture; the two slots are its OFF side)
	F2Tunables.add_toggle("STORY", F2_PLAY_FIRST, "R32 PLAY FIRST", "ON (Run 32, GG 18 Nov: \"the first minute and a half is not fun\"): BEGIN -> the name -> the home with control at once; the opening shots (Corvin's bedtime story) are skipped, their lines kept unsaid, the world told in the home and the town. OFF: Run 31 exactly (the shots play first)", true)
	StoryLines.band_by_word()  # Run 31 S: F2 STORY > R31 BAND BY WORD
	if ResourceLoader.exists("res://rooms/story/home28.gd"):
		(load("res://rooms/story/home28.gd") as Script).call(&"lesson_on")  # Run 31 S: F2 STORY > R31 HOME LESSON
	if ResourceLoader.exists("res://rooms/story/awakening29.gd"):
		(load("res://rooms/story/awakening29.gd") as Script).call(&"pick_waits")  # Run 31 S: F2 STORY > R31 PICK WAITS
		(load("res://rooms/story/awakening29.gd") as Script).call(&"calm31")  # Run 31 S: F2 STORY > R31 AWAKENING CALM
	StoryScene.leaves_on()  # Run 31 S: F2 STORY > R31 SEREN LEAVES (registered here, never lazily)
	F2Tunables.add_toggle("STORY", F2_ROUTE30, "R30 FIRST ACT", "ON (Run 30, GG notes 2-3): the town is a walk you can talk your way through, Seren ahead; her lessons (move, jump, punch-punch-kick, air kick, then a short spar) happen in their own training ground at the town's edge; then the evening. OFF: Run 29 (the spar in the town square)", true)
	F2Tunables.add_toggle("STORY", F2_AWAKE29, "R29 AWAKENING", "Run 29 (lane D; a new look: OFF until a fresh critic scores it >= 4): the awakening rebuilt around Desire's new drawing: the fall down the painted gorge, it catches him by the wrist, time stops, the three weapons come out of its palm and he picks by pressing toward one (or 1/2/3), the ignite, then the Forest. Run 30 (GG decision 5): ON, take 3 on the R30 route (the whisper paid off, the offer and mana explained, colour leaving). OFF: Run 28's awakening exactly", true)
	F2Tunables.add_toggle("STORY", F2_STILLS, "R27 STILLS", "ON (Run 27): after the name, the stills about the world (data/story/lines.json \"stills\": the ones the judge kept), one line each over a slow drift. OFF: the name goes straight to home (the home's lines carry the world)", true)
	F2Tunables.add_toggle("STORY", F2_ROUTE, "R28 ROUTE", "ON (Run 28, GG 16 Nov: the first 5 minutes must be the best part): the 60-90 s opening shots, a playable home (Corvin, three things to look at), the town at dusk and the empty-handed spar with Seren, the evening, Two weeks later, the road and the old bridge, the fall as the awakening (Desire's old design catches him, the pick), then the Ichor Forest. OFF: Run 27's BEGIN exactly", true)
	F2Tunables.add_toggle("STORY", F2_EVENING, "R28 EVENING", "ON (Run 28 look, kept by the lead 17 Nov): the evening on its own street at nightfall (lane W's town regraded darker and cooler, a few stars, the windows lit), Seren sitting on their doorstep. OFF: the town as it is at the arrival", true)
	F2Tunables.add_toggle("STORY", F2_SHOTS, "R28 SHOTS ART", "ON (Run 28 look, after the judge): the opening's shots 2-7 painted (the gods walking, the fall, the land of their bodies, the rotting gorge, Cairnspire, the hometown at dusk), each with a foreground, a drift and ambient motion. OFF: tinted placeholders (the world still stays)", false)
	F2Tunables.add_toggle("STORY", F2_SCALE, "R28 SCALE", "ON (Run 28 look, kept by the judge 17 Nov: preferred in both orders; docs/goal28/SCALE.md): every standing figure in the story casts a 2 px contact shadow on its floor line, and the home is rebuilt at the 48 px hero's scale (two rooms, roofs). OFF: Run 27's look", true)
	F2Tunables.add_toggle("STORY", F2_SEREN, "R28 SEREN", "ON (Run 28 look, kept by the judge 17 Nov): Seren's ponytail cut to about 10 px from its tie and a readable hand on her hilt (the Run 27 judge's two notes). OFF: Run 27's Seren", true)
	F2Tunables.add_toggle("STORY", F2_CORVIN, "R28 CORVIN", "ON (Run 28 look, kept by the judge 17 Nov: \"reads as a grieving adult\"): Corvin redrawn at the hero's scale (51 px standing, 36 px seated on his stool). OFF: Run 27's small seated Corvin", true)
	F2Tunables.add_toggle("STORY", F2_ROW, "R27 STORY", "ON (Run 27, GG's partner's story, cut short): BEGIN asks a name, then the stills, home with Seren and Corvin, the spar with Seren (the tutorial), the awakening and the class pick, \"Two weeks later\", the cliff, then the fall (steering only) and the hand catch. OFF: Run 26's BEGIN exactly (the controls card, then the fall with its three lessons)", true)


## The story is ON by its F2 row; a headless run (the unit tests) keeps Run 26's BEGIN unless a test opts in (headless_on) or a tape/bot
## plays (the walks): the old suites pin Run 26's flow and stay as they are (Loadout.xp_in_headless is the same idea).
static var headless_on: bool = false


const F2_STILLS: StringName = &"r27_stills"


static func stills_on() -> bool:
	return F2Tunables.get_b(F2_STILLS, true) and not StoryStills.ids().is_empty()


## Run 29 D: the new awakening (rooms/story/awakening29) on the R28 route, F2 STORY > R29 AWAKENING (OFF until judged).
static func awakening29() -> bool:
	return F2Tunables.get_b(F2_AWAKE29, true) and route28()  # Run 30 (GG decision 5): ON


const F2_PLAY_FIRST: StringName = &"r32s_play_first"


## Run 32 S: F2 STORY > R32 PLAY FIRST (ON): BEGIN starts in the home with control; the opening shots are skipped.
static func play_first() -> bool:
	return F2Tunables.get_b(F2_PLAY_FIRST, true)


## The R28 route: the story ON and F2 STORY > R28 ROUTE ON.
static func route28() -> bool:
	return on() and F2Tunables.get_b(F2_ROUTE, true)


## The steps of this BEGIN, in order (R30 FIRST ACT: the training ground after the town; R28 ROUTE: Run 28's; else Run 27's).
static func steps() -> Array[StringName]:
	if route30():
		# R57S begin
		if R57Scope.no_fall():
			# R62T begin
			if R62Lines.no_dialogue():
				return STEPS_R62  # Run 62 T (D1, STORY > R62 NO DIALOGUE): the evening (four lines) and the "two weeks later" card are not shown
			# R62T end
			return STEPS_R57  # Run 57 S (STORY > R57 NO FALL): no fall, no catch: Desire wakes at the spar's end; the road walks into the Forest
		# R57S end
		return STEPS_R30
	return STEPS_R28 if route28() else STEPS


## Run 30 S: the R28 route with F2 STORY > R30 FIRST ACT ON.
static func route30() -> bool:
	return route28() and F2Tunables.get_b(F2_ROUTE30, true)


## The step after `id` (&"" when it is the last).
static func after(id: StringName) -> StringName:
	var st: Array[StringName] = steps()
	var i: int = st.find(id)
	return st[i + 1] if i >= 0 and i + 1 < st.size() else &""


## The evening's nightfall street (R28 EVENING) on the R28 route.
static func evening28() -> bool:
	return F2Tunables.get_b(F2_EVENING, true) and route28()


## The opening's painted shots (R28 SHOTS ART) on the R28 route.
static func shots_art() -> bool:
	return F2Tunables.get_b(F2_SHOTS, false) and route28()


## The scale look (contact shadows, the home's props to size) on the R28 route.
static func scale28() -> bool:
	return F2Tunables.get_b(F2_SCALE, true) and route28()


## Seren's fixed drawing (R28 SEREN, on the R28 route only: R28 ROUTE OFF is Run 27 exactly).
static func seren28() -> bool:
	return F2Tunables.get_b(F2_SEREN, true) and route28()


## Corvin's drawing on the R28 route (the new one once judged).
static func corvin_id() -> String:
	return "corvin28" if F2Tunables.get_b(F2_CORVIN, true) else "corvin"


## A bot walks the story (a tape or the walkthrough): the playable scenes move him themselves.
static func botting() -> bool:
	return bot_walk or Bridge.playing


## Before the awakening on the R28 route he has only his hands (lane F's empty-handed kit reads this): no weapon, no mana.
static func unarmed() -> bool:
	# R57S begin
	if R57Scope.no_fall() and active and route28() and R57_SHEATHED.has(step):
		return true  # Run 57 S (R57 NO FALL): the weapon he picked at the spar is put away through the evening, the card and the road (scenes authored unarmed); the Forest hands it back
	# R57S end
	return active and not awake and route28()


# R57S begin
const R57_SHEATHED: Array[StringName] = [&"evening", &"card", &"road"]  ## Run 57 S: the story steps after the spar's pick where his hands stay empty (R57 NO FALL)


# R57S end
static func on() -> bool:
	if DisplayServer.get_name() == "headless" and not headless_on and not Bridge.playing:
		return false
	return F2Tunables.get_b(F2_ROW, true)


# ------------------------------------------------------------------ the name
static func default_name() -> String:
	return str(StoryLines.data().get("default_name", "Wren"))


static func name_max() -> int:
	return int(StoryLines.data().get("name_max", 12))


static func hero_name() -> String:
	if not _name_loaded:
		_name_loaded = true
		var cf: ConfigFile = ConfigFile.new()
		if cf.load(name_path) == OK:
			_name = str(cf.get_value(SECTION, "name", ""))
	return _name if _name != "" else default_name()


## Letters, digits, a space, an apostrophe or a hyphen; at most name_max(); an empty name is the default.
static func clean_name(s: String) -> String:
	var out: String = ""
	for i: int in s.length():
		var c: String = s[i]
		if name_char_ok(c) and out.length() < name_max():
			out += c
	out = out.strip_edges()
	return out if out != "" else default_name()


static func name_char_ok(c: String) -> bool:
	var u: int = c.unicode_at(0) if c.length() > 0 else 0
	return (u >= 65 and u <= 90) or (u >= 97 and u <= 122) or (u >= 48 and u <= 57) or c == " " or c == "'" or c == "-"


static func set_hero_name(s: String) -> void:
	_name = clean_name(s)
	_name_loaded = true
	var cf: ConfigFile = ConfigFile.new()
	cf.load(name_path)
	cf.set_value(SECTION, "name", _name)
	var dir: String = name_path.get_base_dir()
	if not DirAccess.dir_exists_absolute(dir):
		DirAccess.make_dir_recursive_absolute(dir)
	cf.save(name_path)


## Tests: forget the cached name (the file is read again).
static func reset_for_test() -> void:
	_name = ""
	_name_loaded = false
	active = false
	ran = false
	step = &""
	picked = &""
	log.clear()


# ------------------------------------------------------------------ the class pick (lane S's ClassPick, by path)
static func class_api() -> Script:
	return load(CLASS_PICK) as Script if ResourceLoader.exists(CLASS_PICK) else null


static func class_call(method: StringName, args: Array = []) -> Variant:
	var s: Script = class_api()
	if s == null:
		return null
	for m: Dictionary in s.get_script_method_list():
		if StringName(str(m.get("name", ""))) == method:
			return s.callv(method, args)
	return null


static func weapon_of(class_key: StringName) -> StringName:
	return WEAPON_OF.get(class_key, &"ferrum")


## The spar's pick: kept here and in ClassPick, the weapon in his hand at once.
static func pick(class_key: StringName) -> void:
	picked = class_key if WEAPON_OF.has(class_key) else &"sword"
	awake = true
	log.append("pick:" + String(picked))
	Kit.unlock(&"weapon")  # Run 30 S: the awakening gives the weapon, mana and the eye's light
	var s: Script = class_api()
	if s != null:
		s.set(&"picked", picked)  # ClassPick.picked (a no-op when the script has no such static)
	Loadout.set_value("weapon", weapon_of(picked))


## The checkpoint's story keys (merged into the chain's): the name and the class.
static func to_checkpoint() -> Dictionary:
	var out: Dictionary = {"name": hero_name()}
	if picked != &"":
		out["class"] = String(picked)
	out.merge(Kit.to_checkpoint(), true)  # Run 30 S: the earned keys
	var extra: Variant = class_call(&"to_checkpoint")
	if extra is Dictionary:
		out.merge(extra as Dictionary, true)
	return out


static func from_checkpoint(cp: Dictionary) -> void:
	if cp.has("name"):
		_name = str(cp["name"])
		_name_loaded = true
	picked = StringName(str(cp.get("class", "")))
	class_call(&"from_checkpoint", [cp])
	if picked != &"":
		Loadout.set_value("weapon", weapon_of(picked))


# ------------------------------------------------------------------ the steps
## The chain's BEGIN with the story ON: the stills first (the name was taken on the title).
static func begin(tree: SceneTree) -> void:
	active = true
	ran = false
	awake = false
	picked = &""
	log.append("begin")
	# R57S begin
	StoryHook.reset()  # Run 57 S: a new BEGIN: every once-only hook for the partner's words may fire again
	R57WastelandLines.reset()  # Run 57 S: and the Wasteland's written lines (R57 WASTELAND LINES) may be said again
	# R57S end
	# R62T begin
	R62Lines.reset()  # Run 62 T (D1): the line detector counts from a new BEGIN (prints R62_LINES ARMED once)
	# R62T end
	Lore.watch(tree)  # Run 31 S: the lore objects (Q) in every room from here on
	PlaceNames.begin(tree)  # Run 33 S: a new game: every place's name shows the first time he enters it
	StoryDoorLine.said_rooms.clear()
	HeroHud.card_seen = true  # no keys card in the story's BEGIN: the spar's key caps teach (it sat over the Yard's room card: UI on UI)
	class_call(&"reset")
	Music.conductor_stop()
	Music.loop_section(&"intro")  # the Lullaby's quiet intro under the stills, home and the spar; its first big hit waits for the ignite
	_watch(tree)
	if route28():
		var first: StringName = start_step if start_step in steps() else (&"home" if play_first() else &"shots")  # Run 32 S: R32 PLAY FIRST
		# R57S begin
		if R57Scope.no_fall() and start_step == &"awakening" and route30():
			first = &"training"  # Run 57 S (R57 NO FALL): no awakening step: JUMP TO AWAKENING opens the yard, where Desire wakes at the spar's end
		# R57S end
		if tree != null and not scene_handler.is_valid():  # the critic: the name card cut straight into the painting: a short ink close first
			StoryInk.close(tree, 18, func() -> void: Story.chapter_then(tree, first), 24)  # Run 33 S: "CHAPTER 1" on black, then the home
		else:
			chapter_then(tree, first)
		return
	chapter_then(tree, &"stills" if stills_on() else &"home")


## Run 33 S (class note 21): the "CHAPTER 1" card, then step `id`. Tests that stand in for scene changes go straight on (unless
## ChapterCard.in_tests).
static func chapter_then(tree: SceneTree, id: StringName) -> void:
	# R60F begin
	if R60Scope.frame():  # Run 60 F (M1): the first hero is built here, under the closed ink (the title's intro no longer pays for it)
		ShowcaseTitle.r60_warm_under_ink(tree)
	# R60F end
	if skip_chapter_card:  # Run 34 T: JUMP TO (test mode) goes straight to the beat, no "CHAPTER 1" card
		skip_chapter_card = false
		go(tree, id)
		return
	if scene_handler.is_valid() and not ChapterCard.in_tests:
		go(tree, id)
		return
	log.append("chapter_card")
	ChapterCard.open(tree, ChapterCard.START_TEXT, func() -> void: Story.go(tree, id))


## Scene `from` is over: the next step (after the cliff: the opening's fall, steering only).
static func next(tree: SceneTree, from: StringName) -> void:
	if not active:
		return
	var st: Array[StringName] = steps()
	var i: int = st.find(from)
	# R62T begin
	if i < 0 and (from == &"evening" or from == &"card") and st == STEPS_R62:
		go(tree, &"road")  # Run 62 T: a CONTINUE saved at the evening / the card (row OFF then) walks on to the road
		return
	# R62T end
	if i < 0 or i + 1 >= st.size():
		if route28():
			to_forest(tree)
		else:
			to_opening(tree)
		return
	go(tree, st[i + 1])


static func go(tree: SceneTree, id: StringName) -> void:
	step = id
	log.append(String(id))
	Chain.where = &"story"
	# R60F begin
	if R60Scope.checkpoints():  # Run 60 F (U2, STORY > R60 CHECKPOINTS): every story step is a CONTINUE point
		R60Checkpoint.mark_story(id)
	# R60F end
	var path: String = scene_path(id)
	if scene_handler.is_valid():
		scene_handler.call(path)
		return
	if tree == null:
		return
	# R59F begin
	if R59Scope.fades() and not StoryInk.up() and not _r59f_in_veil and not path.begins_with("res://rooms/finale/"):  # Run 59 F (N12): a step with no iris of its own cuts under ChainVeil's fade
		ChainVeil.fade_then(tree, func() -> void:
			_r59f_in_veil = true
			_r59f_change(tree, path)
			_r59f_in_veil = false)
		return
	# R59F end
	var ps: PackedScene = preloaded.get(path, null) as PackedScene
	if ps != null:
		tree.change_scene_to_packed.call_deferred(ps)
	else:
		tree.change_scene_to_file.call_deferred(path)


# R59F begin
static var _r59f_in_veil: bool = false


static func _r59f_change(tree: SceneTree, path: String) -> void:  # the same cut as go()'s own tail, at full ink
	var packed: PackedScene = preloaded.get(path, null) as PackedScene
	if packed == null:
		tree.change_scene_to_file.call_deferred(path)
		return
	tree.change_scene_to_packed.call_deferred(packed)


# R59F end
static func scene_path(id: StringName) -> String:
	if id == &"awakening" and awakening29() and ResourceLoader.exists(AWAKE29):
		return AWAKE29
	if id == &"training" and route30():
		# R58T begin
		if R58Scope.tutorial() and ResourceLoader.exists(TUTORIAL58):
			return TUTORIAL58  # Run 58 T (WORLD > R58 TUTORIAL): the yard's slot is the new gated tutorial; OFF = training.tscn exactly
		# R58T end
		return TRAINING
	if route28() and SCENES_R28.has(id):
		return SCENES_R28[id]
	var p: String = SCENES.get(id, "")
	if id == &"street" and not ResourceLoader.exists(p):
		return STREET_STUB
	return p


## Loads the next scenes while this one plays (no hitch at a join).
static func preload_step(id: StringName) -> void:
	var p: String = scene_path(id)
	if p != "" and not preloaded.has(p) and ResourceLoader.exists(p):
		preloaded[p] = load(p)
	var sid: String = place_id("home28" if id == &"home" and scale28() else String(id))  # R28: the home is home28 (the walk: its first frame 302 ms); R31: lane A's places
	var sp: String = StoryScene.SPACES % sid  # lane W's space for that step (its pictures), held in the cache
	if not preloaded.has(sp) and ResourceLoader.exists(sp):
		preloaded[sp] = load(sp)
	if id == &"forest" and not preloaded.has(FOREST) and ResourceLoader.exists(FOREST):
		preloaded[FOREST] = load(FOREST)


## The cliff's step off: the opening's fall from here (the chain's own opening step), steering only.
static func to_opening(tree: SceneTree) -> void:
	active = false
	ran = true
	step = &"opening"
	log.append("opening")
	Chain.where = &"opening"
	var path: String = Showcase.SCENES[&"opening"]
	if scene_handler.is_valid():
		scene_handler.call(path)
		return
	if tree == null:
		return
	_HoldFrame.over(tree)  # the critic (cliff__fall 0030): the fall's very first frame draws before its light is set; the cliff's last frame covers it
	var ps: PackedScene = (preloaded.get(path, null) if preloaded.has(path) else Showcase.preloaded.get(path, null)) as PackedScene
	if ps != null:
		tree.change_scene_to_packed.call_deferred(ps)
	else:
		tree.change_scene_to_file.call_deferred(path)


## The awakening is over (R28): the Forest's first screen (lane W's scene, he lands on its LandSpot), or, until it exists, the
## chain's rooms as after the old opening (the old sky fall and hand are skipped on this route: the awakening already happened).
static func to_forest(tree: SceneTree) -> void:
	active = false
	ran = true
	step = &"forest"
	log.append("forest")
	StoryInk.hud_after_open = true  # the critic: the HUD faded in while the iris was still opening
	if ResourceLoader.exists(FOREST):
		Chain.where = &"forest"
		var fr: Script = load(FOREST_ROUTE) as Script if ResourceLoader.exists(FOREST_ROUTE) else null
		if fr != null and not scene_handler.is_valid() and tree != null:
			for m: Dictionary in fr.get_script_method_list():
				if str(m.get("name", "")) == "enter":
					fr.call(&"enter", tree)  # lane W: Chain.where = &"forest", the Forest's scene, he drops in over its LandSpot
					return
		if scene_handler.is_valid():
			scene_handler.call(FOREST)
			return
		if tree == null:
			return
		var ps: PackedScene = preloaded.get(FOREST, null) as PackedScene
		if ps != null:
			tree.change_scene_to_packed.call_deferred(ps)
		else:
			tree.change_scene_to_file.call_deferred(FOREST)
		return
	forest_done(tree)


## Lane W's Forest is over (its "Cairnspire" card has stood): on to the chain's rooms (the Yard first), as after the old opening.
static func forest_done(tree: SceneTree) -> void:
	log.append("forest_done")
	Chain.where = &"opening"
	Chain.after_opening(tree)


## The spar is over (lane S's room emitted spar_done): the pick, then ink from the edges into the card.
static func spar_done(tree: SceneTree, class_key: StringName) -> void:
	if not active or step != &"street" or route28():
		return
	pick(class_key)
	log.append("spar_done")
	var cs: Node = tree.current_scene
	var pv: CanvasItem = cs.find_child("ClassPick", true, false) as CanvasItem if cs != null else null
	if pv != null:
		pv.visible = false  # the critic (awakening__card 0000-0011): the chosen silhouette hung in the sky through the hold
	var a: _AfterLine = _AfterLine.new()  # the critic (awakening__card/0009): the iris waited for nothing; now the line lands + 0.5 s first
	a.name = "StoryAfterLine"
	a.tree = tree
	a.process_mode = Node.PROCESS_MODE_ALWAYS  # the spar room may hold the tree paused after the pick
	tree.root.add_child(a)


## After the spar: wait for the line in hand to land (StoryLines.busy) + HOLD_F, hide his HUD (before the ink, never under it), then the
## iris closes on the pick into the card.
class _AfterLine extends Node:
	const HOLD_F: int = 30
	var tree: SceneTree = null
	var f: int = 0
	var quiet_f: int = 0

	func _physics_process(_d: float) -> void:
		f += 1
		quiet_f = 0 if StoryLines.busy() else quiet_f + 1
		if quiet_f < HOLD_F and f < 600:
			return
		StoryScene.hide_hud(tree.get_first_node_in_group(&"hero"))
		StoryInk.close(tree, 48, Story.next.bind(tree, &"street"))  # a static callable: a lambda here would die with this node
		queue_free()


## The awakening's marks from the spar room (hush / ignite / release / pick_open / picked): the Lullaby's first big hit on the ignite.
static func awaken_mark(mark: StringName) -> void:
	log.append("mark:" + String(mark))
	match mark:
		&"hush":
			marks.append("spar__awakening")
			Music.cue(&"awaken_hush")
		&"ignite":
			awake = true
			Kit.unlock(&"glow")  # Run 30 S: no glow before the awakening
			Music.cue(&"awaken_ignite")


# ------------------------------------------------------------------ the watcher: hooks lane S's spar room when it is current
static func _watch(tree: SceneTree) -> void:
	if tree == null or tree.root.get_node_or_null(^"StoryWatch") != null:
		return
	var w: _Watch = _Watch.new()
	w.name = "StoryWatch"
	tree.root.add_child.call_deferred(w)


class _Watch extends Node:
	var _hooked: int = 0

	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS

	func _physics_process(_d: float) -> void:
		if not Story.active:
			queue_free()
			return
		var cs: Node = get_tree().current_scene
		if cs == null or cs.get_instance_id() == _hooked:
			return
		if cs.has_signal(&"spar_done"):
			_hooked = cs.get_instance_id()
			var tree: SceneTree = get_tree()
			cs.connect(&"spar_done", func(k: StringName) -> void: Story.spar_done(tree, k))
			if cs.has_signal(&"awaken_mark"):
				cs.connect(&"awaken_mark", func(m: StringName) -> void: Story.awaken_mark(m))


## The last frame of a scene held on top for HOLD_F ticks of the next one (its own first frames: the light and the grade settle under it).
## The two pictures are the same by design (the cliff's open sky = the fall's first frame), so the hold is never seen as a freeze.
class _HoldFrame extends CanvasLayer:
	const HOLD_F: int = 3
	var f: int = 0
	var scene_id: int = 0

	static func over(tree: SceneTree) -> void:
		var img: Image = tree.root.get_texture().get_image()
		if img == null:
			return
		img.convert(Image.FORMAT_RGBA8)
		img.linear_to_srgb()  # the 2D buffer is linear (the walk's captures do the same)
		var h: _HoldFrame = _HoldFrame.new()
		h.name = "StoryHoldFrame"
		h.layer = 99
		h.process_mode = Node.PROCESS_MODE_ALWAYS
		h.scene_id = tree.current_scene.get_instance_id() if tree.current_scene != null else 0
		var r: TextureRect = TextureRect.new()
		r.texture = ImageTexture.create_from_image(img)
		r.size = Vector2(640.0, 360.0)
		if Story.route28():  # Run 28 O (the road -> fall strip): the root's canvas can be larger than 640x360 (the window): cover all of it
			r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			r.stretch_mode = TextureRect.STRETCH_SCALE
			r.size = tree.root.get_visible_rect().size
		r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(r)
		tree.root.add_child(h)

	func _physics_process(_d: float) -> void:
		var cs: Node = get_tree().current_scene
		if cs != null and cs.get_instance_id() != scene_id:
			f += 1
		if f >= HOLD_F or Engine.get_physics_frames() < 0:
			queue_free()
