class_name Trials
extends RefCounted
## Run 22 lane C: the TRIALS, a short replayable combat run that is neither the story nor a boss: three hand-made rooms (the yard, the gallery,
## the bell loft), every enemy type at least once, Ichor, a shrine between rooms (the Grimoire), a results card, then the title again.
## Names and numbers only: no story text anywhere in it.
##
## The title calls `Trials.start(tree)` (one call; the TRIALS entry is the lead's). `Trials.enabled()` says whether the title should show
## the entry (F2 WORLD > TRIALS; default ON). The run state is static so it lives across the scene changes, like Showcase's.
##   rooms        data/trials.json (the layout and the waves; tools/r22/c_rooms.py draws the same layout)
##   room_index   the room being played (0..2), -1 outside a run
##   stats        {kills, ichor, deaths, time_s, rooms} of the run so far (the results card reads it)
## Each room calls `Trials.room_done(tree)` when its last wave is down and the hero walks through the way on; the last one ends in the card.

const DATA_PATH: String = "res://data/trials.json"
const ROOM_SCENE: String = "res://rooms/trials/trials_room.tscn"
const RESULTS_SCENE: String = "res://rooms/trials/results.tscn"
const TITLE_SCENE: String = "res://rooms/showcase/title.tscn"
const ROW: StringName = &"r22c_trials"
const VARY_ROW: StringName = &"r22c_trials_vary"
const AIR_ROW: StringName = &"r22c_trials_air"
const ROOM4_ROW: StringName = &"r22c_trials_room4"
const ROOM4_DEFAULT: bool = false  ## the first build and its walk are three rooms: the lead turns the cistern on when the walk plays four

static var active: bool = false
static var room_index: int = -1
## What the run is doing right now, for the walkthrough bot to poll without knowing the code: &"" (no run), &"room" (fighting, or walking on),
## &"shrine" (the Grimoire is open at a shrine), &"results" (the card), &"done" (the card went back to the title; stays until the next run).
static var stage: StringName = &""
static var stats: Dictionary = {}
static var runs_finished: int = 0  ## runs that reached the title again (the walkthrough and the test read it)
static var run_no: int = 0  ## 0, 1, 2 ...: the second visit varies (F2 WORLD > TRIALS: EACH RUN VARIES)
static var scene_handler: Callable = Callable()  ## tests: called with the scene path instead of changing the scene
static var _data: Dictionary = {}
static var _t0_ms: int = 0
## Run 24 lane B: this run of rooms is the chain's middle act (BEGIN: rooms/showcase/chain.gd), not the TRIALS entry. Set by start_chain,
## cleared by abandon / back_to_title / Chain.leave. In the chain: every room plays (the Cistern whatever its F2 row, the chain_only rooms
## too), the room shows its name only, no results card (the last room's door leads to the Hall), a death restarts the room.
static var chain: bool = false


static func register_f2() -> void:
	F2Tunables.add_toggle("WORLD", ROW, "TRIALS", "Run 22 C: the title's TRIALS entry (a short combat run: three rooms, every enemy type, a shrine, a results card). OFF hides the entry", true)
	F2Tunables.add_toggle("WORLD", ROOM4_ROW, "TRIALS: THE CISTERN", "Run 22 C: a fourth Trials room between the gallery and the bell loft: a flooded cistern with a gap in the floor (a jump, a dash or the slabs over the water). OFF: the three rooms of the first build", ROOM4_DEFAULT)
	F2Tunables.add_toggle("WORLD", AIR_ROW, "TRIALS: AIR MOTES", "Run 22 C: the Trials' rooms have their own air (the yard's night dust, the gallery's candle sparks, the loft's dust in the storm light: the ambient motes system). OFF: still air", true)
	F2Tunables.add_toggle("WORLD", VARY_ROW, "TRIALS: EACH RUN VARIES", "Run 22 C: the second and later runs shuffle each room's waves (the first wave of a room stays first) and one room gets an elite. OFF: the same waves every run", true)


static func room4_on() -> bool:
	return F2Tunables.get_b(ROOM4_ROW, ROOM4_DEFAULT)


static func air_on() -> bool:
	return F2Tunables.get_b(AIR_ROW, true)


static func enabled() -> bool:
	return F2Tunables.get_b(ROW, true)


static func vary() -> bool:
	return F2Tunables.get_b(VARY_ROW, true)


static func data() -> Dictionary:
	if _data.is_empty():
		var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
		_data = v as Dictionary if v is Dictionary else {}
	return _data


## The rooms of the run in order; a room marked "optional" in the data is in only while its F2 row is on (WORLD > TRIALS: THE CISTERN).
## Run 24 B: a room marked "chain_only" never plays in TRIALS; the chain (chain_mode) plays every room in file order, the Cistern included.
static func rooms() -> Array:
	var out: Array = []
	var in_chain: bool = chain_mode()
	for r: Variant in data().get("rooms", []) as Array:
		var rd: Dictionary = r as Dictionary
		if not in_chain and bool(rd.get("chain_only", false)):
			continue
		if not in_chain and bool(rd.get("optional", false)) and not room4_on():
			continue
		if in_chain and not ShowcaseRoute.keeps(rd):
			continue  # Run 29 W: BEGIN's showcase route plays only its own rooms (the Hall's gate)
		out.append(r)
	return out


# ------------------------------------------------------------------ Run 24 lane B: the seam with the rooms (trials_room.gd only calls these)
## True while the rooms are the chain's middle act (BEGIN), false in TRIALS and everywhere else.
static func chain_mode() -> bool:
	return active and chain


## The chain plays the rooms from room `from` (0 = the Yard; CONTINUE passes the saved one). Chain.start_rooms calls it.
static func start_chain(tree: SceneTree, from: int = 0) -> void:
	active = true
	chain = true
	room_index = from - 1
	_t0_ms = Time.get_ticks_msec()
	stage = &"room"
	stats = {"kills": 0, "ichor": 0, "dropped": 0, "deaths": 0, "time_s": 0.0, "rooms": 0, "level_start": level_now(), "xp_start": Loadout.xp}
	next_room(tree)


## TrialsRoom._ready, once the room is built: in the chain this is the checkpoint (room, level, Ichor, weapons to user://chain.cfg).
static func on_room_entered(room: Node) -> void:
	if chain_mode():
		Chain.room_entered(room_index, room)


## Q at a lit shrine. In the chain the first press gives the room's step (grapple / magic / bow: Progression.grant, lane A's moment plays) and
## returns true: the Grimoire does NOT open on that press (the next press opens it). Outside the chain: false, the Grimoire opens as before.
static func on_shrine_used(room: Node) -> bool:
	return chain_mode() and Chain.shrine_used(room_index, room)


## The room's line at the top of the screen. TRIALS: "THE YARD   WAVE 2 / 4"; the chain: the room's name only (no wave count).
static func hint_text(title: String, wave: int, waves: int, exit_open: bool) -> String:
	if exit_open:
		return "%s   THE WAY ON IS OPEN  >" % title
	if chain_mode():
		return "" if ChainRoomCard.up() else title  # Run 25 lead (Run 24 critic: the name twice at once): the top bar waits while the centre card shows it
	return "%s   WAVE %d / %d" % [title, wave, waves]


static func room_count() -> int:
	return rooms().size()


static func room(i: int) -> Dictionary:
	var rs: Array = rooms()
	return rs[clampi(i, 0, maxi(rs.size() - 1, 0))] as Dictionary if not rs.is_empty() else {}


## The title's TRIALS entry (and tests): a fresh run from the first room.
static func start(tree: SceneTree) -> void:
	active = true
	chain = false
	room_index = -1
	_t0_ms = Time.get_ticks_msec()
	stage = &"room"
	stats = {"kills": 0, "ichor": 0, "dropped": 0, "deaths": 0, "time_s": 0.0, "rooms": 0, "level_start": level_now(), "xp_start": Loadout.xp}
	Music.conductor_stop()
	next_room(tree)


## The next room, or the results card after the last one.
static func next_room(tree: SceneTree) -> void:
	if not active:
		return
	room_index += 1
	if room_index >= room_count():
		if chain_mode():
			Chain.rooms_done(tree)  # Run 24 B: no results card in the chain: the last room's door leads to the Hall
			return
		finish(tree)
		return
	GameState.door_arrival = &""
	_go(tree, ROOM_SCENE)


## A room is finished (its last wave is down and the hero is through the way on).
static func room_done(tree: SceneTree) -> void:
	if not active:
		return
	stats["rooms"] = int(stats.get("rooms", 0)) + 1
	if chain_mode():
		Chain.room_left(room_index)
	next_room(tree)


static func finish(tree: SceneTree) -> void:
	stats["time_s"] = snappedf(float(Time.get_ticks_msec() - _t0_ms) / 1000.0, 0.1)
	stats["level"] = level_now()
	stats["ichor"] = maxi(0, Loadout.xp - int(stats.get("xp_start", Loadout.xp)))  # the Ichor the hero really took (lane B's level bar), not what fell
	stage = &"results"
	_go(tree, RESULTS_SCENE)


## The results card is dismissed: back to the title. Counts the run and leaves the state ready for the next one.
static func back_to_title(tree: SceneTree) -> void:
	stage = &"done"
	active = false
	chain = false
	room_index = -1
	runs_finished += 1
	run_no += 1
	if scene_handler.is_valid():
		scene_handler.call(TITLE_SCENE)
		return
	tree.change_scene_to_file.call_deferred(TITLE_SCENE)


## Leaves the run without the card (Esc > BACK TO LAB, a cheat that jumps elsewhere).
static func abandon() -> void:
	stage = &""
	active = false
	chain = false
	room_index = -1


## Enemies of the room still standing (the bot polls this to know a wave is over).
static func enemies_left() -> int:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree == null:
		return 0
	var n: int = 0
	for e: Node in tree.get_nodes_in_group(&"enemies"):
		var ie: IchorEnemy = e as IchorEnemy
		if ie != null and is_instance_valid(ie) and not ie.dead:
			n += 1
	return n


static func on_kill(ichor: int) -> void:
	if not active:
		return
	stats["kills"] = int(stats.get("kills", 0)) + 1
	stats["dropped"] = int(stats.get("dropped", 0)) + ichor


## TrialsRoom on Events.hero_died. Run 24 B: in the chain a death restarts the room (Chain.room_died: the same room reloads RESTART_AFTER_S
## later, full health, the Ichor and levels kept; lane A's fall-and-fade plays in that window).
static func on_death() -> void:
	if active:
		stats["deaths"] = int(stats.get("deaths", 0)) + 1
	if chain_mode():
		Chain.room_died(room_index)


## Lane B's level (Loadout.level(); 1 with levels off).
static func level_now() -> int:
	return Loadout.level()


static func _go(tree: SceneTree, path: String) -> void:
	if scene_handler.is_valid():
		scene_handler.call(path)
		return
	tree.change_scene_to_file.call_deferred(path)


## The waves a room plays this run. Run 0 (and the switch OFF): the data as written. Later runs: waves 2..n shuffled with a seed from the run
## number and the room, and the last room gets one elite. Returns copies (the data is never edited).
static func waves_for(room_i: int, run: int) -> Array:
	var base: Array = (room(room_i).get("waves", []) as Array).duplicate(true)
	if run <= 0 or not vary() or base.size() < 3:
		return base  # (the first run, or the switch OFF: the data as written)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash("trials-%d-%d" % [room_i, run])
	var head: Variant = base[0]
	var tail: Array = base.slice(1)
	for i: int in range(tail.size() - 1, 0, -1):  # a seeded Fisher-Yates; each wave keeps its own `at`, the positions follow the new order
		var j: int = rng.randi_range(0, i)
		var tmp: Variant = tail[i]
		tail[i] = tail[j]
		tail[j] = tmp
	var ats: Array = []
	for w: Variant in base.slice(1):
		ats.append((w as Dictionary).get("at", 0))
	for k: int in tail.size():
		var wd: Dictionary = tail[k] as Dictionary
		var shift: float = float(ats[k]) - float(wd.get("at", 0))
		wd["at"] = ats[k]  # the trigger positions stay in order, so the room still opens from left to right
		for row: Variant in (wd.get("spawn", []) as Array):  # Run 23 C: its ground spawns move with its new trigger (no far-off standoff on a later run);
			var ra: Array = row as Array  # a perched one (a row with a y: the Warden's ledge) keeps its spot
			if ra.size() < 3 or float(ra[2]) < 0.0:
				ra[1] = float(ra[1]) + shift
	var out: Array = [head]
	out.append_array(tail)
	var er: Array = room(room_i).get("elite", []) as Array
	if not er.is_empty() and (run - 1) % maxi(room_count(), 1) == room_i:  # one room a run has an elite in its last wave (run 1: the yard, 2: the gallery, 3: the loft ...)
		var last: Dictionary = out[out.size() - 1] as Dictionary
		(last["spawn"] as Array).append([er[0], er[1], -1, "elite"])
	return out
