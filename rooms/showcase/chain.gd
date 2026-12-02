class_name Chain
extends RefCounted
## Run 24 lane B: BEGIN is the whole game, one chain: the title -> the opening fall -> the Trials rooms in file order (the Yard, the Gallery,
## the Cistern, the Loft, then the chain_only rooms) -> the Hall's door -> the finale -> its ending -> the title. Built from what exists:
## the opening is rooms/finale/opening.tscn, the rooms are rooms/trials/ (Trials runs them with `Trials.chain` set), the finale is Showcase's.
##   start(tree)            the title's BEGIN (Showcase.start_chain): a fresh chain from the opening
##   has_checkpoint()       the title's CONTINUE shows when a chain was left in a room or the finale (user://chain.cfg)
##   continue_run(tree)     CONTINUE: back at the saved room's door (or the finale, which keeps its own checkpoint: FinaleRoom.start_checkpoint)
##   gates() / owns(key)    the chain's own progression: while it runs, FREE MODE (and test mode, SHOWCASE OPEN) are ignored; the start set is
##                          data/chain.json "start", the shrines give the rest (Progression.grant -> grant(key) here; lane A's moment plays)
##   arrival level          the Ichor earned in the chain carries into the finale as stats (Loadout.level_stat; no card there: story_off)
## The chain's level bar and purse are its own: start() keeps the player's outside xp and purse in the file and leave() puts them back.
## No F2 switch: the chain is the game.

const DATA_PATH: String = "res://data/chain.json"
const SECTION: String = "chain"
const OUTSIDE: String = "outside"

static var chain_path: String = "user://chain.cfg"  ## tests point it at user://tests/
static var active: bool = false  ## a chain is under way (the opening, a room or the finale)
static var where: StringName = &""  ## &"opening", &"room", &"finale" (tests, the walk)
static var granted: Dictionary = {}  ## step key -> true: what the chain's shrines have given
static var log: Array[String] = []  ## every step of the chain, in order (tests): "opening", "room:yard", "finale", "restart:yard", "grant:grapple"
static var restarts: int = 0  ## rooms restarted after a death (tests)
static var scene_handler: Callable = Callable()  ## tests: called with the scene path instead of changing the scene
static var _data: Dictionary = {}
static var _restart_gen: int = 0


static func data() -> Dictionary:
	if _data.is_empty():
		var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH)) if FileAccess.file_exists(DATA_PATH) else null
		_data = v as Dictionary if v is Dictionary else {}
	return _data


static func num(key: String, d: float) -> float:
	return float(data().get(key, d))


# ------------------------------------------------------------------ start, continue, leave
## BEGIN: a fresh chain. The old checkpoint is dropped (CONTINUE was the other entry), the player's own xp and purse are kept aside.
static func start(tree: SceneTree) -> void:
	begin_setup(tree)
	if Story.on():
		Story.begin(tree)  # Run 27 T: the story first (stills, home, the spar, the card, the cliff); its cliff drops him into the opening
		return
	_go(tree, Showcase.SCENES[&"opening"])


## Run 34 T (JUMP TO, game/test/jump_to.gd): everything start() does before the first scene: a fresh chain, the old checkpoint dropped, the
## purse and xp at their start, the prebakes, walk first, the empty kit. A jump then sets the beat's own state on top and changes the scene.
static func begin_setup(tree: SceneTree) -> void:
	_begin_common()
	clear_checkpoint()
	# R60F begin
	R60Upgrades.reset_run()  # Run 60 F (U7): a new game announces each affordable node once again (a static list; nothing else reads it)
	# R60F end
	# R59F begin
	if R59Scope.path():  # Run 59 F (N17): a new game starts with no boss met
		GameState.boss_results = {}
	# R59F end
	_keep_outside()
	Loadout.xp = 0
	_set_purse(int(num("start_ichor", 0.0)))
	_sword_if_locked()
	Loadout.save()
	where = &"opening"
	log.append("opening")
	if tree != null and tree.root.get_node_or_null(^"ChainPrebake") == null:
		var pb: _Prebake = _Prebake.new()
		pb.name = "ChainPrebake"
		tree.root.add_child.call_deferred(pb)
		warm_desire_start()  # Run 28 F: Desire's outline-flash sheet starts on a worker thread at BEGIN
		warm_route_art()
	FinaleRoom.start_checkpoint = 1
	FinaleRoom.skip_beats = false
	GameState.door_arrival = &""
	Story.ran = false
	Story.picked = &""
	Story.class_call(&"reset")
	WalkFirst.leave()
	if Story.on():
		WalkFirst.begin()  # Run 31 S: walk first in BEGIN's story and the Forest (F2 FEEL > R31 WALK FIRST)
	if Story.on() and Story.route28():
		Kit.reset_story()  # Run 30 S: BEGIN's story starts with nothing (F2 STORY > R30 START WITH NOTHING)


## The opening's end card has stood: on to the first room (the Lullaby fades out as the Yard comes in).
static func after_opening(tree: SceneTree) -> void:
	if not active or where != &"opening":
		return
	Story.ran = false  # Run 27 T: the story's fall is over (a later OPENING from the title is the full one again)
	Story.drop_at = Vector2.INF
	_drop_next = bool(data().get("drop_in", true))  # he falls into the Yard from the top (the critic: a cut read as standing there)
	Music.conductor_fade_out(num("lullaby_fade_s", 1.5))
	start_rooms(tree, 0)


static func start_rooms(tree: SceneTree, from: int) -> void:
	where = &"room"
	if scene_handler.is_valid():
		Trials.scene_handler = scene_handler
	Trials.start_chain(tree, from)


## The last room's door: the Hall's entrance (the finale from its first checkpoint with its entrance cutscene; Desire's theme starts there).
static func rooms_done(tree: SceneTree) -> void:
	Trials.active = false
	Trials.chain = false
	Trials.stage = &""
	Trials.room_index = -1
	where = &"finale"
	log.append("finale")
	# R63Z begin
	save_checkpoint(R63ZLast.checkpoint_extra({"step": "finale"}))  # Z1 (row ON): the HP he went through the door with, the phase and its HP ride in the checkpoint
	# R63Z end
	FinaleRoom.start_checkpoint = 1
	FinaleRoom.skip_beats = false
	Showcase.begin_run = true
	GameState.door_arrival = &""
	_go(tree, Showcase.SCENES[&"finale"])


## A saved chain to go back to (the title's CONTINUE).
static func has_checkpoint() -> bool:
	return not load_checkpoint().is_empty()


## CONTINUE: the saved room from its door (its weapons, level and purse as they were when he walked in), or the finale.
static func continue_run(tree: SceneTree) -> bool:
	var cp: Dictionary = load_checkpoint()
	if cp.is_empty():
		return false
	_begin_common()
	_keep_outside()
	for k: Variant in (cp.get("granted", []) as Array):
		granted[StringName(String(k))] = true
	Loadout.xp = int(cp.get("xp", 0))
	_set_purse(int(cp.get("ichor", 0)))
	Story.from_checkpoint(cp)  # Run 27 T: the name and the class pick (the pick's weapon in hand)
	# R59F begin
	if R59Scope.path():  # Run 59 F (N17): the bosses' Kill / Spare ends come back with CONTINUE
		GameState.boss_results = r59_load_path()
	# R59F end
	Kit.from_checkpoint(cp)  # Run 30 S: a checkpoint before the card keeps its earned keys; an older one is the full kit
	if Story.on() and String(cp.get("step", "")) != "finale":
		WalkFirst.begin()  # Run 31 S: CONTINUE into the story/Forest keeps walk first
		Lore.watch(tree)  # Run 31 S: and its lore objects
		PlaceNames.watch(tree)  # Run 33 S: and the place names not yet seen
	_sword_if_locked()
	backfill_rewards(cp)
	Loadout.save()
	log.append("continue")
	prebake_rewards_async()  # Run 28 F: no story to bake under: the rewards' dyes bake on a thread while the room loads and fights
	# R59H begin
	if _r59h_call(&"continue_from", [tree, cp]):  # Run 59 H: a checkpoint written at Cairnspire (step "cairnspire": only with BOSSES > R59 FINAL BOSS ON); row OFF later -> the Hall
		return true
	# R59H end
	# R60F begin
	if R60Checkpoint.continue_from(tree, cp):  # Run 60 F (U2): a story step, a yard lesson or a route place (written only with STORY > R60 CHECKPOINTS ON)
		return true
	# R60F end
	if String(cp.get("step", "")) == "finale":
		where = &"finale"
		log.append("finale")
		# R63Z begin
		var r63z_phase: int = R63ZLast.from_checkpoint(cp)  # Z1: CONTINUE into the last fight: the saved phase at its entry HP (an older checkpoint: 0, today's rule)
		if r63z_phase > 0:
			FinaleRoom.start_checkpoint = r63z_phase
		# R63Z end
		GameState.door_arrival = &""
		# the finale's own checkpoint (FinaleRoom.start_checkpoint) stands as the finale left it; a cold start begins at the Hall's entrance
		FinaleRoom.skip_beats = FinaleRoom.start_checkpoint > 1
		_go(tree, Showcase.SCENES[&"finale"])
		return true
	# R58F begin
	if R58Flow.continue_from_lantern(tree, cp):  # Run 58 F: a Snow / Wasteland lantern's checkpoint (written only with FEEL > R58 FLOW ON)
		return true
	# R58F end
	start_rooms(tree, room_index_of(String(cp.get("room_id", "")), int(cp.get("room", 0))))
	return true


## The chain is over or left (the title again, a cheat, TRIALS / OPENING / THE HALL chosen): the player's own xp and purse come back.
static func leave() -> void:
	if not active:
		return
	active = false
	where = &""
	Kit.leave()  # Run 30 S: outside BEGIN the full kit
	WalkFirst.leave()  # Run 31 S: outside BEGIN's story Run 30's feel
	_restart_gen += 1
	_restart_pending = false
	Trials.chain = false
	if Trials.active:
		Trials.abandon()
	_strip_rewards()
	restore_outside()


## The ending was reached: the chain is finished, so CONTINUE goes away.
static func finished() -> void:
	# R63Z begin
	r63_before_finished()  # the ONE call before the chain's end clears anything (lane G's FINISHED snapshot)
	# R63Z end
	clear_checkpoint()
	leave()
# R63Z begin


## Run 63 Z (for lane G, G4 FINISHED profile): called once at the top of finished(), BEFORE the checkpoint and its [path] section are cleared and
## leave() puts the outside xp and purse back: the place to snapshot the finished run. Lane G replaces the body with its one call (its hunk).
static func r63_before_finished() -> void:
	R63Profile.snapshot()  # lane G (G4, STORY > R63 PROFILE): the finished run kept (reads, never clears); OFF: nothing
# R63Z end


static func _begin_common() -> void:
	leave()
	# R63Z begin
	R63ZLast.reset()  # a new chain (BEGIN, CONTINUE, JUMP TO) has not come through the Headmaster's door yet
	# R63Z end
	active = true
	granted.clear()
	rewarded.clear()
	restarts = 0
	_restart_gen += 1
	_restart_pending = false
	_drop_next = false
	Showcase.begin_run = true
	Showcase.opening_run = false
	Music.conductor_stop()


# ------------------------------------------------------------------ rooms (Trials' seam calls these)
static func room_id(i: int) -> String:
	return String(Trials.room(i).get("id", ""))


## The index of a saved room in today's list (by id; the saved index when the id is gone).
static func room_index_of(id: String, fallback: int) -> int:
	var rs: Array = Trials.rooms() if Trials.chain_mode() else _chain_rooms()
	for i: int in rs.size():
		if String((rs[i] as Dictionary).get("id", "")) == id:
			return i
	return clampi(fallback, 0, maxi(rs.size() - 1, 0))


static func _chain_rooms() -> Array:
	var was_a: bool = Trials.active
	var was_c: bool = Trials.chain
	Trials.active = true
	Trials.chain = true
	var rs: Array = Trials.rooms()
	Trials.active = was_a
	Trials.chain = was_c
	return rs


## A room is built: the checkpoint (the room, his level, the purse, the chain's weapons), then the join's look: the room's name on a card,
## his run carried through the door (the speed and the facing he left the last room with), and the next room's enemies warmed once this one is clear.
static func room_entered(i: int, room: Node) -> void:
	where = &"room"
	warm_desire_start()  # Run 28 F: Desire's outline-flash sheet starts building on a thread (no-op once started or loaded)
	log.append("room:" + room_id(i))
	save_checkpoint({"step": "room", "room": i, "room_id": room_id(i)})
	if room == null or not room.is_inside_tree():
		return
	ChainRoomCard.show_on(room, String(Trials.room(i).get("title", room_id(i).to_upper())))
	var h: Hero = room.get(&"hero") as Hero
	if h != null and _carry_v != 0.0 and not _restart_pending:
		h.velocity.x = _carry_v
		h.facing = 1 if _carry_v > 0.0 else -1
	_carry_v = 0.0
	if _drop_next:
		_drop_next = false
		_Drop.start(room, h)
	if Story.on() and not _restart_pending:
		StoryDoorLine.attach(room, h, room_id(i))  # Run 27 T: Desire speaks once at each room's door (lines.json trials_doors), escalating
	var w: _Warm = _Warm.new()
	w.name = "ChainWarm"
	w.room = room
	w.next_i = i + 1
	room.add_child(w)


static var _carry_v: float = 0.0  ## his run speed through the last door (the next room starts him at it)
static var _drop_next: bool = false  ## the next room entered is the Yard after the opening: he drops in from the top


## True when room `id`'s door is a threshold of ink (data/chain.json "veil_doors").
static func veils(id: String) -> bool:
	return (data().get("veil_doors", []) as Array).has(id)


## The Yard after the opening: he comes in falling from above the top of the screen (his own air pose), a soft landing (the fall is held
## under the hard-landing speed and time, so no squash and no dust: GG's soft landings), the camera on him from the first frame.
class _Drop extends Node:
	var hero: Hero = null
	var room: Node = null
	var f: int = 0

	static func start(r: Node, h: Hero) -> void:
		if h == null:
			return
		h.global_position = Vector2(h.global_position.x + 24.0, -28.0)
		h.velocity = Vector2(0.0, 60.0)
		var d: _Drop = _Drop.new()
		d.name = "ChainDrop"
		d.hero = h
		d.room = r
		d.process_physics_priority = 101  # after the hero moved
		r.add_child(d)
		var cam: Node = r.get(&"cam") as Node
		if cam != null and cam.has_method(&"reset"):
			cam.call(&"reset")

	func _physics_process(_d: float) -> void:
		f += 1
		if hero == null or not is_instance_valid(hero) or f > 240:
			queue_free()
			return
		if hero.is_on_floor() and f > 2:
			queue_free()
			return
		hero.velocity.y = minf(hero.velocity.y, Chain.num("drop_max_fall", 420.0))
		var vis: Object = hero.visual
		if vis != null and vis.get(&"_fall_t") != null:
			vis.set(&"_fall_t", 0)  # the visual reads a long fall as a hard landing: this one is a soft one (no squash, no dust)


## The enemy types room `i` of the chain plays (its waves and its elite).
static func room_types(i: int) -> Array[StringName]:
	var rs: Array = Trials.rooms() if Trials.chain_mode() else _chain_rooms()
	var out: Array[StringName] = []
	if i < 0 or i >= rs.size():
		return out
	var rd: Dictionary = rs[i] as Dictionary
	for w: Variant in (rd.get("waves", []) as Array):
		for row: Variant in ((w as Dictionary).get("spawn", []) as Array):
			var id: StringName = StringName(String((row as Array)[0]))
			if id == &"mote_swarm":
				id = &"mote_moth"
			if not out.has(id):
				out.append(id)
	var er: Array = rd.get("elite", []) as Array
	if not er.is_empty() and not out.has(StringName(String(er[0]))):
		out.append(StringName(String(er[0])))
	return out


## Warms one enemy type of room `i` (its scene loaded, its drawings built: EnemyArt's first build is 20-130 ms) so the room's first frame
## does not pay it. Returns false when every type is warm.
static func warm_step(i: int) -> bool:
	for id: StringName in room_types(i):
		if _warmed.has(id):
			continue
		_warmed[id] = true
		if TrialsRoom.ENEMY_SCENES.has(id):
			_keep.append(load(TrialsRoom.ENEMY_SCENES[id]))
		EnemyArt.get_for(id, Color.WHITE)
		return true
	return false


static var _warmed: Dictionary = {}
static var _keep: Array[Resource] = []
static var _shafts_warmed: Dictionary = {}
static var _shafts_async: bool = false  # R52


## The Hall's one-time pictures (FinaleLight builds every lean of the window's light shaft on its first load: ~430 ms in one frame at the
## Hall's door). One picture a call, made before (the title's Preloader, the last room's walk to its door). False when all are made.
static func warm_finale_step() -> bool:
	# R52 begin
	if JoinInk.row_on("forest") and DisplayServer.get_name() != "headless":  # J-08 (R52 FOREST ROOMS): the 17 shaft pictures' pixel loops run on worker threads, one upload a step
		if not _shafts_async:
			_shafts_async = true
			for lean: int in range(-64, 65, FinaleLight.LEAN_STEP):
				SkyShaft.warm_async(FinaleLight.SHAFT_DROP, 10, 34, lean)
		if SkyShaft.land_one():
			return true
		for lean: int in range(-64, 65, FinaleLight.LEAN_STEP):
			_shafts_warmed[lean] = true
	# R52 end
	for lean: int in range(-64, 65, FinaleLight.LEAN_STEP):
		if _shafts_warmed.has(lean):
			continue
		_shafts_warmed[lean] = true
		SkyShaft.shaft_texture(FinaleLight.SHAFT_DROP, 10, 34, lean)
		return true
	if not _drawn_warmed:
		if not warm_desire_step():
			return true  # Run 28 F: Desire's sheets still building on their thread: the drawn reads wait for them
		_drawn_warmed = true
		_warm_drawn_reads()
		return true
	return false


## Run 28 F (the R28 route's 2 s frame in the Processional): DesireVisual.load_assets() builds the outline-flash sheet pixel by pixel on the
## CPU (~2 s). The Run 27 route did it under the opening's catch; the R28 route skips the opening, so the last room's warm (above) built it
## in one frame. Now it is built on a worker thread, started at every room's entry (once), and handed to DesireVisual's own cache when done.
static var _desire_task: int = -1
static var _desire_body: Texture2D = null
static var _desire_flash: Texture2D = null


## Run 28 F (the lead: the Forest's first Logroller 452 ms, the card -> Yard frame 588-648 ms): the drawings of the Forest's enemies and
## the Yard's are built on threads from BEGIN (EnemyArt.warm_async), the Yard's enemy scenes loaded on threads; the story and the Forest
## stand long enough for all of them.
const FOREST_ENEMIES: Array[StringName] = [&"forest_mawroot", &"forest_logroller", &"forest_rot_crow", &"forest_hanging_husk"]


static func warm_route_art() -> void:
	for id: StringName in FOREST_ENEMIES:
		EnemyArt.warm_async(id)
	# R52 begin
	RoomWarm.warm("forest")  # J-06 / J-07: every Forest and Snow kind's drawings on worker threads from BEGIN's start (the story is long enough), each behind its own R52 ROOMS row
	RoomWarm.warm("snow")
	# R52 end
	for id: StringName in room_types(0):
		EnemyArt.warm_async(id)
		var p: String = String(TrialsRoom.ENEMY_SCENES.get(id, ""))
		if p != "" and ResourceLoader.exists(p) and DisplayServer.get_name() != "headless" and ResourceLoader.load_threaded_request(p, "PackedScene", true) == OK:  # Run 36 P0: no threaded texture loads under the headless dummy renderer (it races)
			_route_scenes.append(p)


static var _route_scenes: Array[String] = []


## The Yard's enemy scenes taken out of the loader once loaded (held in _keep, so the cache keeps them). One a call.
static func collect_route_scenes() -> bool:
	for i: int in range(_route_scenes.size() - 1, -1, -1):
		var p: String = _route_scenes[i]
		var st: ResourceLoader.ThreadLoadStatus = ResourceLoader.load_threaded_get_status(p)
		if st == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			continue
		_route_scenes.remove_at(i)
		if st == ResourceLoader.THREAD_LOAD_LOADED:
			_keep.append(ResourceLoader.load_threaded_get(p))
		return true
	return not _route_scenes.is_empty()


static func warm_desire_start() -> void:
	if _desire_task >= 0 or not DesireVisual._meta.is_empty() or DisplayServer.get_name() == "headless":
		return  # headless (tests, bots): load_assets() builds it when first asked, as before
	DesireVisual.register_f2()
	var d: String = DesireVisual.dir()
	if not ResourceLoader.exists(d + "desire.png"):
		return
	_desire_body = load(d + "desire.png") as Texture2D
	if _desire_body == null:
		return
	var body: Texture2D = _desire_body
	_desire_task = WorkerThreadPool.add_task(func() -> void: _desire_flash = DesireVisual.outline_flash(body), false, "desire outline flash")
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree != null:
		var w: _DesireWait = _DesireWait.new()
		w.name = "ChainDesireWait"
		tree.root.add_child.call_deferred(w)


## Holds the game open for the thread: a quit while Desire's sheet is still building waits for it (a running GDScript thread at exit crashes).
class _DesireWait extends Node:
	func _process(_d: float) -> void:
		if Chain._desire_task < 0 or WorkerThreadPool.is_task_completed(Chain._desire_task):
			queue_free()

	func _exit_tree() -> void:
		if Chain._desire_task >= 0 and not WorkerThreadPool.is_task_completed(Chain._desire_task):
			WorkerThreadPool.wait_for_task_completion(Chain._desire_task)
			Chain._desire_task = -1


## True once DesireVisual's sheets are in its cache (built here off the main thread, or already loaded by anyone).
static func warm_desire_step() -> bool:
	if not DesireVisual._meta.is_empty():
		return true
	if _desire_task < 0:
		warm_desire_start()
		if _desire_task < 0:
			return true  # nothing to build: load_assets() does it as before
		return false
	if not WorkerThreadPool.is_task_completed(_desire_task):
		return false
	WorkerThreadPool.wait_for_task_completion(_desire_task)
	_desire_task = -1
	var d: String = DesireVisual.dir()
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(d + "desire.json"))
	DesireVisual._dir = d
	DesireVisual._body_tex = _desire_body
	DesireVisual._glow_tex = load(d + "desire_glow.png") as Texture2D
	DesireVisual._flash_tex = _desire_flash
	DesireVisual._meta = parsed if parsed is Dictionary else {}  # last: load_assets() reads a non-empty _meta as "loaded"
	return true


## Run 26 L (the Processional -> Hall join's worst frame, tools/r26/l_join_hitch.gd): on the Hall's first tick Desire's push-out read its
## body sheet back from the GPU twice (DesireFinale.body_span 47 ms, DrawnOverlap 41 ms) in the join's frame. Read once here, before the card,
## into the same caches (keyed by the sheet's RID: DesireVisual holds the sheet statically, so the Hall's Desire draws this very texture).
static var _drawn_warmed: bool = false


static func _warm_drawn_reads() -> void:
	DesireVisual.load_assets()
	var t: Texture2D = DesireVisual._body_tex
	if t == null:
		return
	var rid: RID = t.get_rid()
	var im: Image = t.get_image()
	if im == null:
		return
	if not DrawnOverlap._img_cache.has(rid):
		var a: Image = im
		if a.is_compressed():
			a = a.duplicate() as Image
			a.decompress()
		DrawnOverlap._img_cache[rid] = a
	if not DesireFinale._span_img.has(rid.get_id()):
		var b: Image = im.duplicate() as Image
		if b.is_compressed():
			b.decompress()
		DesireFinale._span_img[rid.get_id()] = b


## In a chain room: once the room is clear (the walk to the door), one enemy type of the next room a few ticks apart.
class _Warm extends Node:
	var room: Node = null
	var next_i: int = 0
	var _f: int = 0
	var _done: bool = false

	## A threshold door (data "veil_doors"): the last veil_px before it darken as he nears it; walking back lightens them.
	func _veil() -> void:
		if not Chain.veils(Chain.room_id(next_i - 1)):
			return
		var h: Hero = room.get(&"hero") as Hero
		if h == null:
			return
		var rd: Dictionary = room.get(&"rd") as Dictionary
		var ex: float = float(rd.get("exit_x", float(room.get(&"room_w")) - 44.0))
		var px: float = Chain.num("veil_px", 56.0)
		var dist: float = ex - h.global_position.x
		var k: int = 0 if dist >= px else clampi(int(ceilf((1.0 - maxf(dist, 0.0) / px) * 16.0)), 1, 16)
		if k > 0:
			ChainVeil.ensure(room.get_tree()).set_level(k)
		elif ChainVeil.current != null and is_instance_valid(ChainVeil.current):
			ChainVeil.current.set_level(0)

	func _physics_process(_d: float) -> void:
		if room == null or not bool(room.get(&"exit_open")):
			return
		_veil()
		if _done:
			return
		_f += 1
		if _f % 8 != 0:
			return
		if next_i >= Trials.room_count():
			_done = not Chain.warm_finale_step()  # the last room: the Hall's door is next
		elif not Chain.warm_step(next_i):
			_done = true


## The step this room's shrine gives (data/chain.json "grants": room id -> step key), &"" for none.
static func grant_of(i: int) -> StringName:
	var base: Dictionary = data().get("grants", {}) as Dictionary
	var v: Variant = Story.class_call(&"grant_of", [room_id(i), base])  # Run 27: lane S's class pick (the two weapons not picked)
	if v is String or v is StringName:
		return StringName(String(v))
	return StringName(String(base.get(room_id(i), "")))


## Q at the room's lit shrine: the room's step, once. True when it gave one (the Grimoire waits for the next press).
static func shrine_used(i: int, _room: Node) -> bool:
	var k: StringName = grant_of(i)
	if k == &"" or owns(k):
		return false
	Progression.grant(k)
	return true


## Through the room's door: a step its shrine still holds is given now (the chain never lacks a weapon the next room is built for).
static func room_left(i: int) -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var cs: Node = tree.current_scene if tree != null else null
	var h: Hero = cs.get(&"hero") as Hero if cs != null and is_instance_valid(cs) and not cs.is_queued_for_deletion() else null
	_carry_v = h.velocity.x if h != null else 0.0
	var k: StringName = grant_of(i)
	if k != &"" and not owns(k):
		Progression.grant(k)
	if reward_pending(i):
		give_reward(i, false)  # an altar walked past: the reward comes through the door with him (no moment: the next room is loading)


## The hero died in room `i`: the same room again from its door, RESTART_AFTER_S later (lane A's fall-and-fade plays in that window), at full
## health, his xp and purse as he walked in (the room's enemies come back and drop their Ichor again: a death never farms a level, and nothing
## from an earlier room is lost; RETIRE_LIST R24-B1). A second death in the window does not stack a second restart.
static func room_died(i: int) -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree == null or _restart_pending:
		return
	_restart_pending = true
	_restart_gen += 1
	var gen: int = _restart_gen
	var t: SceneTreeTimer = tree.create_timer(restart_after_s(), true, true)
	t.timeout.connect(func() -> void: _restart(tree, i, gen))


static var _restart_pending: bool = false


static func restart_after_s() -> float:
	return num("restart_after_s", 1.5)


static func _restart(tree: SceneTree, i: int, gen: int) -> void:
	_restart_pending = false
	if gen != _restart_gen or not Trials.chain_mode() or Trials.room_index != i:
		return
	restarts += 1
	log.append("restart:" + room_id(i))
	var cp: Dictionary = load_checkpoint()
	if String(cp.get("room_id", "")) == room_id(i):
		Loadout.xp = int(cp.get("xp", Loadout.xp))
		_set_purse(int(cp.get("ichor", Inventory.ichor())))
		Loadout.xp_changed.emit(Loadout.xp, Loadout.level())
	Trials.room_index = i - 1
	Trials.next_room(tree)


# ------------------------------------------------------------------ the chain's progression
## True while the chain decides what is unlocked (FREE MODE, test mode and SHOWCASE OPEN are ignored meanwhile).
static func gates() -> bool:
	return active


static func start_set() -> Array:
	var base: Array = data().get("start", ["ferrum", "jump", "dash", "parry", "double_jump", "float"]) as Array
	var v: Variant = Story.class_call(&"start_set", [base])  # Run 27: lane S's class pick swaps the sword for the picked weapon
	return v as Array if v is Array else base


static func owns(key: StringName) -> bool:
	if granted.has(key):
		return true
	return start_set().has(String(key))


## Progression.grant in the chain: true when it is new (the moment plays), false when the chain had it already.
static func grant(key: StringName) -> bool:
	if owns(key):
		return false
	granted[key] = true
	log.append("grant:" + String(key))
	return true


# ------------------------------------------------------------------ the arrival level in the finale
## Desire's health per level of the chain's hero (data/bosses/desire.json "level_hp_pct", percent per level over 1).
static func level_hp_pct(stage: StringName = &"") -> float:
	var per: Dictionary = DesireMoves.data().get("level_hp_pct_stage", {}) as Dictionary
	if stage != &"" and per.has(String(stage)):
		return float(per[String(stage)])
	return float(DesireMoves.data().get("level_hp_pct", 0.0))


## The level the chain's hero carries into the finale (1 outside the chain or with F2 SKILLS > R22 LEVELS off).
static func desire_level() -> int:
	if not active or not Loadout.levels_carried():
		return 1
	return Levels.level_for_xp(Loadout.xp)


## A stage's health in the chain: base x (1 + level_hp_pct / 100 x (level - 1)). Every stage-health site reads it (the one multiplier); a
## stage named in data "level_hp_pct_stage" (the Fall: &"sky") uses its own percent.
static func desire_hp(base: int, stage: StringName = &"") -> int:
	# R63Z begin
	base = R63ZLast.scale_hp(base, stage)  # Z1 (row ON, the last fight after the door): its health by data (paths.json last_fight hp_pct); OFF: base
	# R63Z end
	var lv: int = desire_level()
	if lv <= 1:
		return base
	return roundi(float(base) * (1.0 + level_hp_pct(stage) / 100.0 * float(lv - 1)))


# ------------------------------------------------------------------ Run 25 lane A: one reward per room (data/chain.json "rewards")
## Each BEGIN room gives one gear.json item at its altar (lane C places it: Chain.add_reward_altar). Walking over the lit altar takes it with
## the big moment (BigMoment); one not taken comes through the door. Worn at once in a free slot, else kept in the Grimoire (Tab). Only while
## the chain runs (TRIALS, FREE MODE and THE HALL never see them): leave() takes them back off and out of the bag; the checkpoint keeps the
## rooms whose reward was taken, and CONTINUE backfills every earlier room's (an old chain.cfg, GG's included, has none).

static var rewarded: Dictionary = {}  ## room id -> the item given in this chain
static var _reward_added: Array[StringName] = []  ## items the chain made his (not owned before it)
static var _reward_worn: Array[StringName] = []  ## items the chain put on
static var reward_lines: Array[String] = []  ## tests: "<room>:<item>:<worn|grimoire|kept>:<moment|quiet>"


static func reward_of_id(id: String) -> StringName:
	return StringName(String((data().get("rewards", {}) as Dictionary).get(id, "")))


static func reward_of(i: int) -> StringName:
	return reward_of_id(_room_id_any(i))


## The room id of chain room `i`, whether or not Trials is in chain mode yet (CONTINUE backfills before the rooms start).
static func _room_id_any(i: int) -> String:
	var rs: Array = Trials.rooms() if Trials.chain_mode() else _chain_rooms()
	if i < 0 or i >= rs.size():
		return ""
	return String((rs[i] as Dictionary).get("id", ""))


## Room `i`'s reward is still on its altar (false outside BEGIN, or once taken).
static func reward_pending(i: int) -> bool:
	if not active or not Trials.chain_mode():
		return false
	var id: String = _room_id_any(i)
	return id != "" and reward_of_id(id) != &"" and not rewarded.has(id)


## The altar's pickup: room `i`'s reward with its moment. True once.
static func take_reward(i: int, at: Vector2 = Vector2.INF) -> bool:
	if not reward_pending(i):
		return false
	return give_reward(i, true, at)


## Gives room `i`'s reward (moment = the big moment and its card; false = quietly: the door, a backfill).
static func give_reward(i: int, moment: bool, at: Vector2 = Vector2.INF) -> bool:
	var rid: String = _room_id_any(i)
	var item: StringName = reward_of_id(rid)
	if rid == "" or item == &"" or rewarded.has(rid) or Inventory.item(item).is_empty():
		return false
	rewarded[rid] = String(item)
	var how: StringName = _apply_reward(item)
	_save_rewards()
	reward_lines.append("%s:%s:%s:%s" % [rid, item, how, "moment" if moment else "quiet"])
	log.append("reward:" + String(item))
	if moment:
		var tree: SceneTree = Engine.get_main_loop() as SceneTree
		var cs: Node = tree.current_scene if tree != null else null
		var h: Node2D = cs.get(&"hero") as Node2D if cs != null and is_instance_valid(cs) else null
		BigMoment.reward(h, item, how, at)
	return true


## Owns the item and puts it on in a free slot: &"worn", &"grimoire" (its slot is full: it waits in the bag), &"kept" (a Well Stone: owned
## is worn; or already worn), &"form" (a weapon form: owned, worn only from the Grimoire).
static func _apply_reward(item: StringName) -> StringName:
	if Inventory.give(item):
		_reward_added.append(item)
	var slot: String = String(Inventory.item(item).get("slot", ""))
	if slot == "consumable" or Inventory.wears(item):
		_note_outside()
		return &"kept"
	if slot.begins_with("form_"):  # the lead (15 Nov): a weapon form is never put on for him (the locked sword pace); Tab wears it
		_note_outside()
		return &"form"
	var target: StringName = &""
	if slot == "acc":
		for a: StringName in [&"acc1", &"acc2", &"acc3"]:
			if Inventory.equipped_in(a) == &"" and not Inventory.slot_locked(a):
				target = a
				break
	elif Inventory.equipped_in(StringName(slot)) == &"":
		target = StringName(slot)
	if target == &"" or not Inventory.equip(item, target):
		_note_outside()
		return &"grimoire"
	_reward_worn.append(item)
	_note_outside()
	return &"worn"


## CONTINUE: every room before the saved one gives its reward (quietly), and the saved room's too if it was taken.
static func backfill_rewards(cp: Dictionary) -> void:
	var rs: Array = _chain_rooms()
	var upto: int = rs.size() if String(cp.get("step", "")) == "finale" else room_index_of(String(cp.get("room_id", "")), int(cp.get("room", 0)))
	var taken: Array = cp.get("rewards", []) as Array
	for j: int in rs.size():
		var rid: String = String((rs[j] as Dictionary).get("id", ""))
		if j < upto or taken.has(rid):
			give_reward(j, false)


## The chain is over: what it gave comes off and out of the bag (what he owned or wore before stays).
static func _strip_rewards() -> void:
	for id: StringName in _reward_worn:
		Inventory.unwear(id)
	for id: StringName in _reward_added:
		Inventory.take(id)
	_reward_worn.clear()
	_reward_added.clear()


static func _rewarded_rooms() -> Array[String]:
	var out: Array[String] = []
	for k: Variant in rewarded.keys():
		out.append(String(k))
	return out


## The taken rooms into the checkpoint as they happen (a game closed after a pickup keeps it).
static func _save_rewards() -> void:
	var cf: ConfigFile = ConfigFile.new()
	if cf.load(chain_path) != OK or not cf.has_section(SECTION):
		return
	cf.set_value(SECTION, "rewards", _rewarded_rooms())
	cf.save(chain_path)


## What the chain put on and gave, kept beside the player's own xp (a game closed mid-chain takes them back at the next start).
static func _note_outside() -> void:
	var cf: ConfigFile = ConfigFile.new()
	cf.load(chain_path)
	var w: Array[String] = []
	for id: StringName in _reward_worn:
		w.append(String(id))
	var a: Array[String] = []
	for id: StringName in _reward_added:
		a.append(String(id))
	cf.set_value(OUTSIDE, "reward_worn", w)
	cf.set_value(OUTSIDE, "reward_items", a)
	_ensure_dir()
	cf.save(chain_path)


## Run 25 A (the gate: the Anchor Greaves' dye baked every hero strip in the altar's frame, 2.4 s): the rewards that dye his drawings are baked
## ahead, ONE strip a call (PaperDoll.prebake_step, the same cache the equip reads): the title's Preloader calls it every frame while it
## stands, the opening every few frames (BEGIN pressed early). False when every reward dye is baked.
## Run 28 F: every reward's dye set handed to PaperDoll.prebake_async (CONTINUE: the Chapel's reward was one 2.5 s frame).
static func prebake_rewards_async() -> void:
	for v: Variant in (data().get("rewards", {}) as Dictionary).values():
		var look: Dictionary = Inventory.item(StringName(String(v))).get("look", {}) as Dictionary
		var dye: Dictionary = look.get("dye", {}) as Dictionary
		if look.has("dye_r22") and F2Tunables.get_b(PaperDoll.OFF_GOLD_ROW, true):
			dye = look["dye_r22"] as Dictionary
		var dyes: Dictionary = {}
		for r: Variant in dye.keys():
			dyes[String(r)] = String(dye[r])
		var glow: Dictionary = {}
		var gl: Dictionary = look.get("glow", {}) as Dictionary
		for r: Variant in gl.keys():
			glow[String(r)] = String(gl[r])
		PaperDoll.prebake_async(dyes, glow)


static func prebake_rewards_step() -> bool:
	for v: Variant in (data().get("rewards", {}) as Dictionary).values():
		var look: Dictionary = Inventory.item(StringName(String(v))).get("look", {}) as Dictionary
		var dye: Dictionary = look.get("dye", {}) as Dictionary
		if look.has("dye_r22") and F2Tunables.get_b(PaperDoll.OFF_GOLD_ROW, true):
			dye = look["dye_r22"] as Dictionary
		if dye.is_empty():
			continue
		var dyes: Dictionary = {}
		for r: Variant in dye.keys():
			dyes[String(r)] = String(dye[r])
		var glow: Dictionary = {}
		var gl: Dictionary = look.get("glow", {}) as Dictionary
		for r: Variant in gl.keys():
			glow[String(r)] = String(gl[r])
		if PaperDoll.prebake_step(dyes, glow):
			return true
	return false


## The opening's share: a strip every PREBAKE_EVERY_F frames while the chain is in the opening (the fall must not stutter).
class _Prebake extends Node:
	const PREBAKE_EVERY_F: int = 4
	var f: int = 0

	func _process(_d: float) -> void:
		f += 1
		if not Chain.active or not (Chain.where in [&"opening", &"story", &"forest"]):  # Run 28 F: the story (Story.go: "story") and the R28 Forest ("forest") come before the rooms too; it died at the first still, so the Chapel's reward baked 208 strips in one 1.1-2.5 s frame
			queue_free()
			return
		var scenes_busy: bool = Chain.collect_route_scenes()
		var desire_ready: bool = Chain.warm_desire_step() and not scenes_busy  # Run 28 F: Desire's flash sheet, built on its thread since BEGIN, lands here (the Run 27 opening's catch built it in a 1.8 s frame)
		if f % PREBAKE_EVERY_F == 0 and not Chain.prebake_rewards_step() and desire_ready:
			queue_free()


## Lane C's altar calls this once where it builds room `i`'s altar (`at` = its foot centre, world px; C draws the stone into play.png). The
## node draws the item's glyph floating over the altar once the room is clear (gone once taken) and fires the pickup when his feet are over it.
static func add_reward_altar(room: Node, i: int, at: Vector2) -> Node:
	var n: _Altar = _Altar.new()
	n.name = "RewardAltar"
	n.room = room
	n.index = i
	n.at = at
	n.item = reward_of(i)
	n.z_index = -8  # in front of the room's art (-10), behind every fighter
	room.add_child(n)
	n.global_position = at
	return n


class _Altar extends Node2D:
	const REACH_X: float = 14.0
	const REACH_Y: float = 24.0
	const FLOAT_PX: float = 36.0  ## the glyph's centre over the altar's foot: C's stone is 16 px tall; L's "reward" light anchor is at floor_y - 36
	var room: Node = null
	var index: int = 0
	var at: Vector2 = Vector2.ZERO
	var item: StringName = &""
	var fired: bool = false
	var drawn: bool = false  ## tests: the glyph was drawn on the last frame
	var _t: int = 0
	var _was_lit: bool = false

	func lit() -> bool:
		return room != null and bool(room.get(&"exit_open")) and Chain.reward_pending(index)

	func _physics_process(_d: float) -> void:
		_t += 1
		var on: bool = not fired and lit()
		if on != _was_lit or (on and _t % 15 == 0):
			queue_redraw()
		_was_lit = on
		if not on:
			return
		var h: Node2D = room.get(&"hero") as Node2D
		if h == null or not is_instance_valid(h):
			return
		var p: Vector2 = h.global_position
		if absf(p.x - at.x) <= REACH_X and absf(p.y - at.y) <= REACH_Y:
			fired = Chain.take_reward(index, at + Vector2(0.0, -FLOAT_PX))
			queue_redraw()

	## The item waiting over the lit altar: its glyph, a 1 px bob every half second, a small four-point glint in its light colour.
	func _draw() -> void:
		drawn = false
		if fired or not lit():
			return
		var tex: Texture2D = BigMoment.glyph(item, int(BigMoment.look()["rim"]))
		if tex == null:
			return
		var bob: float = 0.0 if (_t / 30) % 2 == 0 else -1.0
		var size: Vector2 = tex.get_size()
		var c: Vector2 = Vector2(0.0, -FLOAT_PX + bob)
		draw_texture(tex, (c - size * 0.5).round())
		var r: Array[Color] = BigMoment.ramp(item)
		var g: int = 2 + (_t / 15) % 3
		var top: Vector2 = (c - Vector2(0.0, size.y * 0.5 + 3.0)).round()
		for o: Vector2 in [Vector2(-g, 0), Vector2(g, 0), Vector2(0, -g), Vector2(0, g)]:
			draw_rect(Rect2(top + o, Vector2.ONE), r[3])
		draw_rect(Rect2(top, Vector2.ONE), r[4])
		drawn = true


# ------------------------------------------------------------------ the file
static func save_checkpoint(extra: Dictionary) -> void:
	var cf: ConfigFile = ConfigFile.new()
	cf.load(chain_path)  # keeps the [outside] section
	if cf.has_section(SECTION):
		cf.erase_section(SECTION)
	for k: Variant in extra.keys():
		cf.set_value(SECTION, String(k), extra[k])
	cf.set_value(SECTION, "xp", Loadout.xp)
	cf.set_value(SECTION, "ichor", Inventory.ichor())
	# R60F begin
	if R60Scope.checkpoints():  # Run 60 F (U2): the save's version (a file without it is Run 59's or older: it loads as before)
		cf.set_value(SECTION, "v", R60Checkpoint.VERSION)
	# R60F end
	var g: Array[String] = []
	for k: Variant in granted.keys():
		g.append(String(k))
	cf.set_value(SECTION, "granted", g)
	cf.set_value(SECTION, "rewards", _rewarded_rooms())
	var st: Dictionary = Story.to_checkpoint()  # Run 27 T: the name and the class
	for k: Variant in st.keys():
		cf.set_value(SECTION, String(k), st[k])
	# R59F begin
	if R59Scope.path():  # Run 59 F (N17): the bosses' Kill / Spare ends, saved with the checkpoint (never at the result: CONTINUE's place)
		if cf.has_section(R59_PATH_SECTION):
			cf.erase_section(R59_PATH_SECTION)
		for id: Variant in GameState.boss_results.keys():
			cf.set_value(R59_PATH_SECTION, String(id), String(GameState.boss_results[id]))
	# R59F end
	_ensure_dir()
	cf.save(chain_path)


static func load_checkpoint() -> Dictionary:
	var cf: ConfigFile = ConfigFile.new()
	if cf.load(chain_path) != OK or not cf.has_section(SECTION):
		return {}
	var out: Dictionary = {}
	for k: String in cf.get_section_keys(SECTION):
		out[k] = cf.get_value(SECTION, k)
	return out


static func clear_checkpoint() -> void:
	var cf: ConfigFile = ConfigFile.new()
	if cf.load(chain_path) != OK:
		return
	if cf.has_section(SECTION):
		cf.erase_section(SECTION)
	# R59F begin
	if R59Scope.path() and cf.has_section(R59_PATH_SECTION):  # Run 59 F (N17): a new game starts with no path
		cf.erase_section(R59_PATH_SECTION)
	# R59F end
	cf.save(chain_path)


## The player's own xp and purse, kept aside while a chain runs (in the file, so a game closed mid-chain gives them back at the next title).
static func _keep_outside() -> void:
	var cf: ConfigFile = ConfigFile.new()
	cf.load(chain_path)
	if cf.get_value(OUTSIDE, "pending", false):
		return  # already kept (a CONTINUE after a closed game): the first values are the player's
	cf.set_value(OUTSIDE, "xp", Loadout.xp)
	cf.set_value(OUTSIDE, "ichor", Inventory.ichor())
	cf.set_value(OUTSIDE, "pending", true)
	_ensure_dir()
	cf.save(chain_path)


## Puts the player's own xp and purse back (leave(), and the title's Preloader after a game closed mid-chain).
static func restore_outside() -> void:
	if active:
		return
	var cf: ConfigFile = ConfigFile.new()
	if cf.load(chain_path) != OK or not cf.get_value(OUTSIDE, "pending", false):
		return
	Loadout.xp = int(cf.get_value(OUTSIDE, "xp", Loadout.xp))
	_set_purse(int(cf.get_value(OUTSIDE, "ichor", Inventory.ichor())))
	for id: Variant in (cf.get_value(OUTSIDE, "reward_worn", []) as Array):  # Run 25 A: a game closed mid-chain: the rewards come off
		Inventory.unwear(StringName(String(id)))
	for id: Variant in (cf.get_value(OUTSIDE, "reward_items", []) as Array):
		Inventory.take(StringName(String(id)))
	cf.set_value(OUTSIDE, "reward_worn", [])
	cf.set_value(OUTSIDE, "reward_items", [])
	Loadout.save()
	cf.set_value(OUTSIDE, "pending", false)
	cf.save(chain_path)


## The weapon in hand from outside the chain (magic, the bow) is not his yet: the sword (as FREE MODE OFF does).
static func _sword_if_locked() -> void:
	if not Progression.unlocked(Loadout.weapon):
		Loadout.set_value("weapon", &"ferrum")


static func _set_purse(n: int) -> void:
	Inventory.add_ichor(n - Inventory.ichor())


static func _ensure_dir() -> void:
	var dir: String = chain_path.get_base_dir()
	if not DirAccess.dir_exists_absolute(dir):
		DirAccess.make_dir_recursive_absolute(dir)


static func _go(tree: SceneTree, path: String) -> void:
	if scene_handler.is_valid():
		scene_handler.call(path)
		return
	if tree == null:
		return
	# R59F begin
	if R59Scope.fades() and not _r59f_in_veil and not path.begins_with("res://rooms/finale/"):  # Run 59 F (N12; never into the frozen finale): the door's cut goes under ChainVeil's fade (one level a tick down, the change, one level a tick up)
		ChainVeil.fade_then(tree, func() -> void:
			_r59f_in_veil = true
			_go(tree, path)
			_r59f_in_veil = false)
		return
	# R59F end
	var ps: PackedScene = Showcase.preloaded.get(path, null) as PackedScene
	if ps != null:
		tree.change_scene_to_packed.call_deferred(ps)
	else:
		tree.change_scene_to_file.call_deferred(path)
# R59F begin


static var _r59f_in_veil: bool = false  ## Run 59 F: _go is running at full ink (the change itself, not a second fade)


# R59F end
# R59F begin
## Run 59 F (N17): the [path] section of the chain's file (boss id = &"killed" / &"spared"); {} when none (an older file).
const R59_PATH_SECTION: String = "path"


static func r59_load_path() -> Dictionary:
	var cf: ConfigFile = ConfigFile.new()
	var out: Dictionary = {}
	if cf.load(chain_path) != OK or not cf.has_section(R59_PATH_SECTION):
		return out
	for k: String in cf.get_section_keys(R59_PATH_SECTION):
		var v: StringName = StringName(str(cf.get_value(R59_PATH_SECTION, k, "")))
		if v == &"killed" or v == &"spared":
			out[StringName(k)] = v
	return out


# R59F end
# R59H begin
## Run 59 H: a static of lane H's R59Route (game/bosses/r59/r59_route.gd), by path: false when the file is not there or the call says no.
static func _r59h_call(method: StringName, args: Array) -> bool:
	if not ResourceLoader.exists("res://game/bosses/r59/r59_route.gd"):
		return false
	var s: Script = load("res://game/bosses/r59/r59_route.gd") as Script
	if s == null:
		return false
	for m: Dictionary in s.get_script_method_list():
		if StringName(str(m.get("name", ""))) == method:
			return bool(s.callv(method, args))
	return false
# R59H end
