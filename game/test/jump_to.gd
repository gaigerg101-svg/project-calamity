class_name JumpTo
extends RefCounted
## Run 34 lane T (GG: "a fast way to replay and record any part of the game"): JUMP TO. Esc > JUMP TO (test mode) and the launch flag
## `--jump=<id>` load any beat of BEGIN as if it had been played up to there: the kit the story gives by then, the class pick, the level bar and
## the purse, the flags the Forest keeps, the screens behind him put down. Every beat is a row of data/test/jumps.json; a jump never invents a
## second way into a room: it sets the state on top of Chain.begin_setup (the BEGIN start, shared with Chain.start) and changes the scene through
## the same seams the game uses (Story.go, ForestRoute, Chain.rooms_done, FinaleRoom's checkpoints).
##   JumpTo.go(tree, id)      load the beat (true when it exists)
##   JumpTo.restart(tree)     the same beat again (F6 / Esc > JUMP TO > RESTART BEAT)
##   JumpTo.beats() / ids()   the data, in order; rows() is the Esc page's rows
## Seren and Corvin are placed by the story scenes themselves (a jump starts the scene at its start); the Forest's Seren is a voice from above.
## Nothing here is text: no story line changes.

const DATA: String = "res://data/test/jumps.json"
const END_TAPES: Dictionary[String, String] = {
	"killed": "res://data/test/tapes/end_kill.json",
	"spared": "res://data/test/tapes/end_spare.json",
}

static var data_path: String = DATA  ## tests may point it at a fixture
static var scene_handler: Callable = Callable()  ## tests: called with the scene path instead of changing the scene
static var last: String = ""  ## the id of the last jump (F6 restarts it)
static var from_scene: int = 0  ## the instance id of the scene the last jump left (TestTools waits for a different one)
static var log: Array[String] = []  ## every jump, in order (tests)
static var _data: Dictionary = {}


static func data() -> Dictionary:
	if _data.is_empty():
		var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(data_path)) if FileAccess.file_exists(data_path) else null
		_data = v as Dictionary if v is Dictionary else {}
	return _data


static func reload() -> void:
	_data = {}


static func beats() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for b: Variant in (data().get("beats", []) as Array):
		out.append(b as Dictionary)
	return out


static func ids() -> Array[String]:
	var out: Array[String] = []
	for b: Dictionary in beats():
		out.append(String(b.get("id", "")))
	return out


static func beat(id: String) -> Dictionary:
	for b: Dictionary in beats():
		if String(b.get("id", "")) == id:
			return b
	return {}


## The Esc page's rows: id "jump:<beat>", the label, a short line (6 words at most) for the footer.
static func rows() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for b: Dictionary in beats():
		out.append({"id": StringName("jump:" + String(b.get("id", ""))), "kind": &"action", "label": String(b.get("label", "")), "desc": String(b.get("desc", ""))})
	return out


## The kit keys a beat owns, bundles expanded (weapon = weapon + mana + glow; dash = dash + run_trail).
static func kit_keys(b: Dictionary) -> Array[StringName]:
	var out: Array[StringName] = []
	for k: Variant in (b.get("kit", []) as Array):
		var key: StringName = StringName(String(k))
		for bk: Variant in (Kit.BUNDLES.get(key, [key]) as Array):
			var sk: StringName = StringName(String(bk))
			if not out.has(sk):
				out.append(sk)
	# R61B begin
	if R61Scope.route() and out.has(&"double_jump") and not out.has(&"grapple"):
		out.append(&"grapple")  # Run 61 B (N17, WORLD > R61 ROUTE): the grapple comes with the Rot Serpent's death, so every beat past it owns it
	# R61B end
	return out


## Test mode only (Esc > CHEATS > TEST MODE): the menu row, the restart key.
static func available() -> bool:
	return Loadout.test_mode


static func restart(tree: SceneTree) -> bool:
	return last != "" and go(tree, last)


## Run 35 U (the trailer): the launch flag `--class=sword|magic|bow` (after `--`) overrides the beat's awakening pick ("" when none): the same beat shot with each weapon.
static func class_override() -> String:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--class="):
			return a.trim_prefix("--class=")
	return ""


## The launch flag `--jump=<id>` (after `--`): "" when none.
static func cmdline_id() -> String:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--jump="):
			return a.trim_prefix("--jump=")
	return ""


static func go(tree: SceneTree, id: String) -> bool:
	var b: Dictionary = beat(id)
	if b.is_empty():
		push_warning("JumpTo: no beat '%s' (data/test/jumps.json)" % id)
		return false
	last = id
	log.append(id)
	from_scene = tree.current_scene.get_instance_id() if tree != null and tree.current_scene != null else 0
	_clean(tree)
	match String(b.get("kind", "")):
		"story":
			_story(tree, b)
		"forest", "deep":
			_forest(tree, b)
		"sapheart":
			_sapheart(tree, b)
		"join":
			_join(tree, b)
		"snow":
			SnowJump.go(tree, b)  # Run 37 W: the Snow's beats (game/world/snow/snow_jump.gd)
		"wasteland":
			WastelandJump.go(tree, b)  # Run 41 B: the rebuilt Wasteland's beats (game/world/wasteland/wasteland_jump.gd)
		"card":
			_card(tree, b)
		"hall":
			_hall(tree, b)
		"finale", "ending":
			_finale(tree, b)
		_:
			return false
	return true


# ------------------------------------------------------------------ the shared start
## What a jump leaves behind: the speed-up, a pause, an old placer, a veil, the Forest's put-down list.
static func _clean(tree: SceneTree) -> void:
	Engine.time_scale = 1.0
	R35Move.new_road()  # Run 35 M: a jump starts a road
	if tree != null:
		tree.paused = false
		var old: Node = tree.root.get_node_or_null(^"JumpPlacer")
		if old != null:
			old.queue_free()
	if ChainVeil.current != null and is_instance_valid(ChainVeil.current):
		ChainVeil.current.set_level(0)
	ForestRoom.killed.clear()
	ForestRoute.leaving = false
	ShowcaseRoute.card_then_hall = false
	StoryLines.current = null
	Story.skip_chapter_card = false
	Story.start_step = &""
	Bridge.stop()
	Bridge.cancel_recording()  # a take is the play from ONE beat's start


## A fresh BEGIN chain with the beat's own state on top: the class pick, the kit, the level bar, the purse.
static func _begin(tree: SceneTree, b: Dictionary, story_over: bool) -> void:
	Chain.begin_setup(tree)
	var cls: String = class_override() if class_override() != "" else String(b.get("class", String(data().get("default_class", "sword"))))
	if story_over:
		Story.from_checkpoint({"name": Story.hero_name(), "class": cls})  # the pick: ClassPick.picked and the weapon in hand
		Story.awake = true
		Story.active = false
		Story.ran = true
		Story.step = &"forest"
		Lore.watch(tree)
		PlaceNames.begin(tree)  # a new game's places: each name shows the first time he enters its place
		StoryDoorLine.said_rooms.clear()
		HeroHud.card_seen = true
		give_kit(kit_keys(b))
	Loadout.xp = int(b.get("xp", 0))
	Chain._set_purse(int(b.get("ichor", 0)))


## The keys are owned quietly (no teaching cap, no line): he learned them on the way here.
static func give_kit(keys: Array[StringName]) -> void:
	for k: StringName in keys:
		if not Kit._owned.has(k):
			Kit._owned[k] = true
			Kit.log.append("unlock:" + String(k))
	# R61B begin
	if R61Scope.route() and keys.has(&"grapple") and Chain.gates():
		Chain.grant(&"grapple")  # Run 61 B (N17): the chain's step with the key (Grapple.enabled asks Chain.owns in the chain), as the Rot Serpent's gift does
	# R61B end


static func _change(tree: SceneTree, path: String) -> void:
	if scene_handler.is_valid():
		scene_handler.call(path)
		return
	if tree != null:
		tree.change_scene_to_file.call_deferred(path)


# ------------------------------------------------------------------ the kinds
## A story step: the scene's own start with the kit the story gives by then (empty-handed: the awakening is the first gift).
static func _story(tree: SceneTree, b: Dictionary) -> void:
	Chain.begin_setup(tree)
	Loadout.xp = int(b.get("xp", 0))
	Chain._set_purse(int(b.get("ichor", 0)))
	Story.start_step = StringName(String(b.get("step", "home")))
	Story.skip_chapter_card = true
	Story.begin(tree)  # the same call BEGIN makes: its name, Lore, the places, the quiet intro; it goes straight to `step`
	Story.start_step = &""
	Story.skip_chapter_card = false


static func _forest(tree: SceneTree, b: Dictionary) -> void:
	_begin(tree, b, true)
	if String(b.get("kind", "")) == "deep":
		ForestRoute.log.append("deep")
		ForestRoute._go(tree, DeepForest.SCENE)
	else:
		ForestRoute.enter(tree)
	JumpPlacer.arm(tree, b)


static func _sapheart(tree: SceneTree, b: Dictionary) -> void:
	_begin(tree, b, true)
	if ForestRoute.boss_on():
		ForestRoute.log.append("boss")
		GameState.last_room = ""
		ForestRoute._go(tree, ForestRoute.BOSS_SCENE)
	else:
		_card(tree, b)  # the boss row is off: the Forest's far edge goes to the card, as it does for a player


static func _join(tree: SceneTree, b: Dictionary) -> void:
	_begin(tree, b, true)
	Chain.where = &"forest"
	ForestRoute.log.append("join")
	ForestRoute.go(tree, ShowcaseRoute.JOIN_SCENE)


static func _card(tree: SceneTree, b: Dictionary) -> void:
	_begin(tree, b, true)
	ShowcaseRoute.give_skipped()
	ShowcaseRoute.card_then_hall = true
	ForestRoute.log.append("card")
	ForestRoute.go(tree, ForestRoute.CARD_SCENE)  # its _ready gives the rest of the kit; after it, the Hall's entrance


static func _full_kit(tree: SceneTree, b: Dictionary) -> void:
	_begin(tree, b, true)
	ShowcaseRoute.give_skipped()  # the weapons the skipped rooms' shrines held, and the grapple
	Kit.unlock_rest()  # "weeks of training": every key, the tuned bar


static func _hall(tree: SceneTree, b: Dictionary) -> void:
	_full_kit(tree, b)
	Chain.rooms_done(tree)  # the finale from its first checkpoint, with its entrance cutscene (the same call the climb out ends with)


## Desire's checkpoints (the same calls Esc > CHEATS > FINALE makes) and the endings (a scripted take of the dive and the choice).
static func _finale(tree: SceneTree, b: Dictionary) -> void:
	_full_kit(tree, b)
	Chain.where = &"finale"
	Showcase.begin_run = true
	GameState.door_arrival = &""
	var ending: bool = String(b.get("kind", "")) == "ending"
	FinaleRoom.start_checkpoint = 3 if ending else int(b.get("cp", 1))
	FinaleRoom.skip_beats = true if ending else bool(b.get("skip_beats", true))
	if ending:
		var tp: String = String(END_TAPES.get(String(b.get("result", "")), ""))
		var t: Dictionary = Bridge.load_tape(tp) if tp != "" else {}
		if not t.is_empty():
			Bridge.play(t)  # before the scene: the finale reads the tape's checkpoint and "spent" in its _ready
	_change(tree, Showcase.SCENES[&"finale"])


## The jumps whose scene a player reaches by one more press of the game's own flow need nothing more; tests read this.
static func reset_for_test() -> void:
	last = ""
	from_scene = 0
	log.clear()
	scene_handler = Callable()
	data_path = DATA
	_data = {}
