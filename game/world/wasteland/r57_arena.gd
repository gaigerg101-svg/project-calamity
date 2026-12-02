class_name R57Arena
extends WastelandRoom
## Run 57 lane W: the new Wasteland boss's arena (rooms/boss/wasteland_r57.tscn, written by tools/r57w/arena_build.py; docs/goal57/BOSS_DESIGN.md section 2).
## A WastelandRoom (group wasteland_room: R55Scope.where() = 2 here; the hero, the camera, the ground, the lights), reached from EyeArena.take() when
## R57Scope.boss_on() (the ONE # R57W line there). The mouth (x 0-200), the WEST SEAL that rises behind him when the entrance starts, the trench (x 232-1512:
## two screens, three sandbag piles, the watch tower's two one-way planks), the EAST SEAL (a wall above the view's top) shut until the boss's fight_ended,
## the road out (x 1544-1920) whose far edge hands on to WastelandPass.done -> the Cairnspire card. A lid above the view closes the box (no climb over a seal).
## A death reloads the scene after RESTART_F; the fight then starts at once (no entrance). The boss is R57Boss (game/bosses/wasteland/r57/r57_boss.gd).

const RESTART_F: int = 110
const ENTRANCE_F: int = 180  ## the entrance, <= 4 s: the seal rises, the pan to the beast, its lamp, three steps, the pan home
const SEAL_RISE_F: int = 20
const SEAL_SINK_F: int = 40
const BAR_SCRIPT: String = "res://game/ui/r57_boss_bar.gd"  ## D's R57BossBar (extends BossBar)
const MUSIC_CUE: StringName = &"drone"  ## an existing named cue (data/music/cues.json "drone": the low bed); the call is made when the fight starts, the mute holds (Music.cue is silent unless MUSIC > PLACEHOLDER)

signal fight_ended(result: StringName)

static var skip_entrance: bool = false  ## the balance stage: the fight starts on the first tick
static var seed: int = -1  ## the balance stage: the boss's RNG seed (-1 = the data's)
static var hero_spawn: Vector2 = Vector2.INF  ## the balance stage: where he stands at the start (INF = the data's mouth / a JUMP TO spot)
static var result_memory: StringName = &""  ## killed / spared: a re-entry shows the same ending
static var from_death: bool = false  ## the reload a death makes is a retry: no entrance
static var no_auto_reload: bool = false  ## the balance stage: a death keeps the scene (the stage builds the next fight itself)
static var log: Array[String] = []

var arena: Dictionary = {}
var floor_y: float = 296.0
# R63H begin
const R63H_EMBER: String = "res://game/world/lighting/r63_ember.gd"  ## lane A's R63Ember (an oil drum, group r63_glow), by path
# R63H end
var trench: Vector2 = Vector2(232.0, 1512.0)
var boss: R57Boss = null
var piles: Array[EyePile] = []
var west_seal: StaticBody2D = null
var east_seal: StaticBody2D = null
var lid: StaticBody2D = null
var bar: BossBar = null
var entrance_f: int = -1
var seal_open_f: int = -1
var west_up: bool = false
var east_open: bool = false
var result: StringName = &""
var _dead_f: int = -1
var _seal_art: Array[Polygon2D] = []
var _start_now: bool = false


static func reset_for_test() -> void:
	EyeArena.passed = false
	skip_entrance = false
	seed = -1
	hero_spawn = Vector2.INF
	result_memory = &""
	from_death = false
	no_auto_reload = false
	log.clear()


## EyeArena.take()'s # R57W line: the route goes to this arena instead of the Eye's (the same hand-over the Eye's arena makes).
static func go(tree: SceneTree) -> bool:
	log.append("enter")
	result_memory = &""
	from_death = false
	if ForestRoute.scene_handler.is_valid() or tree == null:
		ForestRoute.go(tree, R57Scope.BOSS_SCENE)
	else:
		StoryInk.close(tree, 40, func() -> void: ForestRoute.go(tree, R57Scope.BOSS_SCENE), 30)
	return true


func _ready() -> void:
	var jumped: Vector2 = entry
	EyeArena.passed = true  # this arena IS the Wasteland's boss: its far edge hands on (WastelandPass.done -> EyeArena.take() -> false -> the card), also after a JUMP TO (W16: a JUMP TO walk fought it twice)
	if skip_entrance:
		result_memory = &""  # a stage never re-enters a finished fight
		from_death = false
	super._ready()
	add_to_group(&"r57_arena")
	arena = rd.get("arena", {}) as Dictionary
	floor_y = float(arena.get("floor_y", 296.0))
	var tr: Array = arena.get("trench", [232, 1512]) as Array
	trench = Vector2(float(tr[0]), float(tr[1]))
	if hero_spawn != Vector2.INF:
		hero.position = hero_spawn
	elif jumped != Vector2.INF:
		hero.position = jumped
	hero.last_safe_pos = hero.position
	cp_pos = hero.position
	cam.reset()
	_build_seals()
	_build_piles()
	_build_tower()
	_build_boss()
	_dress()
	_warm_shots()
	Events.hero_died.connect(_r57_on_died)
	var retry: bool = from_death
	from_death = false
	if result_memory != &"":
		boss.set_done(result_memory)
		_open_east(true)
		return
	if skip_entrance or retry or hero.position.x >= trench.x:
		_raise_west(true)
		_start_now = true  # the first tick begins the fight (a stage, a death's retry, a JUMP TO into the trench)


## The worst frames while in this arena (wall time between two _process calls) with what the fight was doing: printed once when the arena leaves the tree,
## so a walk's stdout says where its per-room worst frame came from (the brief: no frame over 33 ms in the arena).
var _perf_last_us: int = 0
var perf_top: Array[Dictionary] = []


func _process(d: float) -> void:
	super._process(d)
	var now: int = Time.get_ticks_usec()
	_read_pipes()  # first: the compilations of the render between the last frame and this one (the long frame's own interval)
	if _perf_last_us > 0:
		var ms: float = float(now - _perf_last_us) / 1000.0
		if perf_top.size() < 5 or ms > float(perf_top[perf_top.size() - 1]["ms"]):
			var what: String = "%s/%s/%s mt%d shots%d hero:%s hp%d par%d" % [String(boss.state), String(boss.move_id), String(boss.drawn_pose()), boss.move_t, boss._live_shots().size(), String(hero.state) if hero != null else "-", hero.hp if hero != null else -1, boss.parries] if boss != null and is_instance_valid(boss) else "-"
			what += " | pipe c%d d%d s%d m%d proc %.1f phys %.1f" % [_pipe_delta[0], _pipe_delta[1], _pipe_delta[2], _pipe_delta[3], Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0]
			perf_top.append({"ms": snappedf(ms, 0.1), "tick": ticks, "what": what})
			perf_top.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["ms"]) > float(b["ms"]))
			if perf_top.size() > 5:
				perf_top.resize(5)
	_perf_last_us = now


## The renderer's pipeline compilations since the last frame (canvas / at draw time / specialization / mesh): a first draw that compiles a pipeline is the usual
## cause of a one-off long frame (the 03:45 hunt: the hero's first landed blow).
var _pipe_last: Array[int] = [0, 0, 0, 0]
var _pipe_delta: Array[int] = [0, 0, 0, 0]


func _read_pipes() -> void:
	var ids: Array[int] = [RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_CANVAS, RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW,
		RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION, RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_MESH]
	for i: int in ids.size():
		var v: int = RenderingServer.get_rendering_info(ids[i] as RenderingServer.RenderingInfo)
		_pipe_delta[i] = v - _pipe_last[i]
		_pipe_last[i] = v


func _exit_tree() -> void:
	if not perf_top.is_empty():
		print("R57 PERF worst frames in the arena: %s" % JSON.stringify(perf_top))
		print("R57 PERF pipeline compilations in the run so far (canvas / draw / specialization / mesh): %s" % str(_pipe_last))
	super._exit_tree()
	if Events.hero_died.is_connected(_r57_on_died):
		Events.hero_died.disconnect(_r57_on_died)
	if hero != null and is_instance_valid(hero):
		hero.input.set_lock(&"r57_entrance", false)
	_exit_tree_bots()


## The view is fixed in y (the room is exactly one view tall); the camera follows x and the boss focus.
func _tick_view() -> void:
	return


# ------------------------------------------------------------------ the pieces
func _wall(name_: String, r: Rect2) -> StaticBody2D:
	var b: StaticBody2D = StaticBody2D.new()
	b.name = name_
	b.collision_layer = Actor.L_WORLD
	var cs: CollisionShape2D = CollisionShape2D.new()
	var sh: RectangleShape2D = RectangleShape2D.new()
	sh.size = r.size
	cs.shape = sh
	cs.position = r.position + r.size * 0.5
	b.add_child(cs)
	add_child(b)
	return b


func _seal_rect(key: String) -> Rect2:
	var xs: Array = arena.get(key, [0, 32]) as Array
	var lid_y: Array = arena.get("lid_y", [-48, -24]) as Array
	return Rect2(float(xs[0]), float(lid_y[0]), float(xs[1]) - float(xs[0]), floor_y - float(lid_y[0]))


func _build_seals() -> void:
	west_seal = _wall("WestSeal", _seal_rect("west_seal"))
	east_seal = _wall("EastSeal", _seal_rect("east_seal"))
	var lid_y: Array = arena.get("lid_y", [-48, -24]) as Array
	var ws: Array = arena.get("west_seal", [200, 232]) as Array
	var es: Array = arena.get("east_seal", [1512, 1544]) as Array
	lid = _wall("Lid", Rect2(float(ws[0]), float(lid_y[0]), float(es[1]) - float(ws[0]), float(lid_y[1]) - float(lid_y[0])))
	for b: StaticBody2D in [west_seal, east_seal]:
		var r: Rect2 = _seal_rect("west_seal" if b == west_seal else "east_seal")
		var p: Polygon2D = Polygon2D.new()
		p.name = "Art"
		p.color = Color("2e2a38")
		p.polygon = PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
		p.z_index = -3
		p.set_meta(&"r56_grey", true)  # the grey box (the walk counts it, never a fail: the row stays OFF while any grey shows, as Run 56's Mill Yard)
		b.add_child(p)
		_seal_art.append(p)
	west_seal.collision_layer = 0  # down in the floor until the entrance (or the first tick of a stage / a retry / a JUMP TO into the trench)
	west_seal.visible = false
	west_seal.position.y = floor_y - float((arena.get("lid_y", [-48, -24]) as Array)[0])


func _raise_west(instant: bool) -> void:
	if west_up:
		return
	west_up = true
	west_seal.collision_layer = Actor.L_WORLD
	west_seal.visible = true
	west_seal.position.y = 0.0 if instant else floor_y - float((arena.get("lid_y", [-48, -24]) as Array)[0])
	log.append("west_seal")


func _open_east(instant: bool) -> void:
	if east_open:
		return
	east_open = true
	seal_open_f = SEAL_SINK_F if instant else 0
	if instant:
		east_seal.collision_layer = 0
		east_seal.visible = false
	log.append("east_open")


func _build_piles() -> void:
	var i: int = 0
	for v: Variant in (arena.get("piles", []) as Array):
		var pd: Dictionary = v as Dictionary
		var xs: Array = pd.get("x", [0, 64]) as Array
		var pile: EyePile = EyePile.new()
		add_child(pile)
		pile.setup(String(pd.get("id", "p%d" % i)), float(xs[0]), float(xs[1]), floor_y, i % 2 == 1)
		piles.append(pile)
		i += 1


func _build_tower() -> void:
	var t: Dictionary = arena.get("tower", {}) as Dictionary
	var top: float = float((t.get("planks_y", [208, 128]) as Array)[1])
	for lx: Variant in (t.get("legs", []) as Array):
		var p: Polygon2D = Polygon2D.new()
		p.name = "TowerLeg"
		p.color = Color("4a4456")
		var x: float = float(lx)
		p.polygon = PackedVector2Array([Vector2(x - 3.0, top), Vector2(x + 3.0, top), Vector2(x + 3.0, floor_y), Vector2(x - 3.0, floor_y)])
		p.z_index = -6
		add_child(p)


## The first gold bolt cost a 137 ms frame in the walk (01:31: the pooled Projectile's first use); one shot taken from the pool and given back at setup warms it.
var _warm_hold: Array[Resource] = []  ## the tell sounds, held (ResourceLoader's cache lets go of an unreferenced load)
var _warm_shot: Projectile = null
var _warm_f: int = 0


## The hero's own first landed blow (the lead's Block C 3: 97 ms in a capture-free walk): the effects and sounds his sword's hits use, spawned / loaded once deep in
## the ground band at setup (the hero's own files untouched: the same FxSpawner ids and sfx files his MoveRunner picks on contact, read from his AttackData).
const HERO_HIT_ATTACKS: Array[String] = ["ferrum_slash_1", "ferrum_slash_2", "ferrum_slash_3", "ferrum_air_slash"]


func _warm_hero_hit() -> void:
	var at: Vector2 = Vector2(hero.global_position.x, floor_y + 48.0)
	var seen: Dictionary = {}
	for aid: String in HERO_HIT_ATTACKS:
		var path: String = "res://data/attacks/%s.tres" % aid
		if not ResourceLoader.exists(path):
			continue
		var d: AttackData = load(path) as AttackData
		if d == null:
			continue
		_warm_hold.append(d)
		var fids: Array[StringName] = [d.impact_id(), d.spark_fx_id, &"hit_spark_warm"]
		for i: int in 3:
			fids.append(HitVariety.pick(d.impact_id(), d))
		for fid: StringName in fids:
			if fid == &"" or seen.has(fid) or not FxSpawner.has_fx(fid):
				continue
			seen[fid] = true
			FxSpawner.spawn_in(get_tree(), fid, at, 1, 0.0)
		for snd: StringName in [d.sfx_hit, d.sfx]:
			var sp: String = MoveRunner.sfx_path(snd)
			if sp != "" and ResourceLoader.exists(sp):
				_warm_hold.append(load(sp))


func _tick_warm() -> void:
	if _warm_shot == null:
		return
	if _warm_f == 0 and hero != null:
		# the first blow's sparks (FxSpawner + PlaceLights.glow_hit): spawned once deep in the ground band under him, so their first draw is now, not on his
		# first hit (the capture-free walk's 114-140 ms frame sat on the first blow: R57 SLOW showed its CPU at 9 ms, the rest was the first draw)
		for fid: StringName in [&"hit_spark", &"hit_impact_steel"]:
			FxSpawner.spawn_in(get_tree(), fid, Vector2(hero.global_position.x, floor_y + 48.0), 1, 0.0)
		_warm_hero_hit()
	_warm_f += 1
	if _warm_f >= 3:
		if is_instance_valid(_warm_shot) and _warm_shot.active:
			_warm_shot.despawn()
		_warm_shot = null


func _warm_shots() -> void:
	var p: Projectile = Projectile.spawn(get_tree(), &"gold", Vector2(-4000.0, -4000.0), Vector2.ZERO, 0, null)
	_warm_shot = p  # it lives two physics frames (a Projectile joins the light sources on its first tick: the first bolt's 120-150 ms frame was that), then goes
	# the hit effects a shot or a blow of this fight spawns (FxSpawner loads an effect's SpriteFrames on its first use: the first bolt's impact cost a 120-150 ms
	# frame in the walk): their frames loaded now
	for fid: StringName in [&"hit_impact_steel", &"hit_spark"]:
		var tmp: AnimatedSprite2D = AnimatedSprite2D.new()
		FxSpawner.configure(tmp, fid, 1, 0.0)
		tmp.free()
	# the moves' tell sounds (data/sfx_map.json events): their files loaded now, not on the first tell
	var ev: Dictionary = {}
	if FileAccess.file_exists("res://data/sfx_map.json"):
		var v: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/sfx_map.json"))
		if v is Dictionary:
			ev = (v as Dictionary).get("events", {}) as Dictionary
	var sids: Array[String] = ["boss_hurt_worm", String(R57Boss.data().get("break_sound", "enemy_ox_slam"))]  # the hurt sound of its first blow (the walk's spike sat on his first hit) and the break's
	for mv: Variant in (R57Boss.data().get("moves", {}) as Dictionary).values():
		sids.append(String((mv as Dictionary).get("sound", "")))
	for sid: String in sids:
		if sid == "" or not ev.has(sid):
			continue
		for layer: Variant in ((ev[sid] as Dictionary).get("layers", []) as Array):
			for f: Variant in ((layer as Dictionary).get("files", []) as Array):
				var path: String = MoveRunner.sfx_path(StringName(String(f)))
				if path != "" and ResourceLoader.exists(path):
					_warm_hold.append(load(path))  # held while the arena lives: a load nobody holds is freed again and the first tell re-read it from disk (a 112 ms frame)


## D's art for the arena (its loader, loaded BY PATH: D's branch may land first); it is gated on D's own flag until the lead's look.
const ART_SCRIPT: String = "res://game/bosses/wasteland/r57/art/r57_arena_art.gd"


func _dress() -> void:
	if not ResourceLoader.exists(ART_SCRIPT):
		return
	var scr: GDScript = load(ART_SCRIPT) as GDScript
	if scr != null and _script_has(scr, "dress"):
		scr.call(&"dress", self)


static func _script_has(sc: Script, fn: String) -> bool:
	for m: Dictionary in sc.get_script_method_list():
		if String(m.get("name", "")) == fn:
			return true
	return false


func pile_state(id: String) -> int:
	for p: EyePile in piles:
		if p.pile_id == id:
			return p.state
	return -1


func set_pile_state(id: String, s: int) -> void:
	for p: EyePile in piles:
		if p.pile_id == id:
			p.set_state(s)


func _build_boss() -> void:
	boss = R57Boss.new()
	boss.name = "R57Boss"
	add_child(boss)
	if seed >= 0:
		boss.rng.seed = seed
	var bs: Array = arena.get("boss_spawn", [960, 296]) as Array
	boss.global_position = Vector2(float(bs[0]), floor_y)
	# R63H begin
	if R63Scope.boss_wh() and ResourceLoader.exists(R63H_EMBER):
		var em: GDScript = load(R63H_EMBER) as GDScript  # lane A's burning drums (GG: "fighting the iron procession at night ... lighting"), by path: the trench's thirds
		if em != null:
			for ex: float in [trench.x + (trench.y - trench.x) / 3.0, trench.x + (trench.y - trench.x) * 2.0 / 3.0]:
				em.call(&"place", self, Vector2(roundf(ex), floor_y))
	# R63H end
	boss.setup(self, hero)
	boss.fight_ended.connect(_on_fight_ended)
	boss.part_broken.connect(_on_part_broken_wreck)
	cam.set_boss_focus(boss, 0.4)
	var layer: CanvasLayer = CanvasLayer.new()
	layer.layer = 50
	layer.name = "R57BossUI"
	add_child(layer)
	var bar_scr: GDScript = load(BAR_SCRIPT) as GDScript if ResourceLoader.exists(BAR_SCRIPT) else null
	bar = (bar_scr.new() as BossBar) if bar_scr != null else BossBar.new()  # D's bar (both phase lines, the parts' small bars) when it exists, by path
	bar.boss = boss
	bar.title = String(R57Boss.data().get("name", "THE IRON PROCESSION"))
	bar.notch = float((R57Boss.data().get("phase_lines", [0.6, 0.25]) as Array)[0])
	layer.add_child(bar)


# ------------------------------------------------------------------ the tick
func _physics_process(d: float) -> void:
	if boss != null and is_instance_valid(boss):
		boss.shove_hero_out()
	if _start_now:
		_start_now = false
		if boss != null and not boss.started:
			boss.begin_fight()
			Music.cue(MUSIC_CUE)
			log.append("go")
	_tick_entrance()
	_tick_seals()
	_tag_grey()
	_tick_wrecks()
	_tick_warm()
	if _dead_f >= 0:
		_dead_f += 1
		# R59F begin
		if _dead_f == R58Flow.restart_f(RESTART_F) - ChainVeil.R59_CLOSE_F and not Bridge.playing and not no_auto_reload:  # Run 59 F (N12): the ink comes down over the 16 ticks before the reload (the reload's tick unchanged); FEEL > R59 FADES OFF: nothing
			ChainVeil.fade_then(get_tree(), Callable(), ChainVeil.R59_RETRY_OPEN_F)
		# R59F end
		# R58F begin
		if _dead_f >= R58Flow.restart_f(RESTART_F) and not Bridge.playing and not no_auto_reload:  # R58F: 60 ticks with FEEL > R58 FLOW (R58Flow), 110 OFF
		# R58F end
			GameState.door_arrival = &""
			from_death = true
			get_tree().reload_current_scene.call_deferred()
	super._physics_process(d)


func _tick_entrance() -> void:
	if boss == null or boss.started or result_memory != &"":
		return
	if entrance_f < 0:
		if hero != null and hero.global_position.x >= float(arena.get("entrance_x", 232)) + 24.0:
			entrance_f = 0
			_raise_west(false)
			hero.input.set_lock(&"r57_entrance", true)
			log.append("entrance")
			StoryHook.fire(&"hook_r57boss_entrance", hero, boss)  # the partner's words for the entrance (S's hook: a no-op until a line is written)
			boss.art.call(&"set_glow", &"eye", &"off")  # it stands dark (D: the cab slit and the searchlight's glass)
		return
	var t: int = entrance_f
	entrance_f += 1
	if t == 20:
		cam.beat_pan(Vector2i(int(boss.global_position.x), 180), 60)
	elif t == 80:
		boss.art.call(&"set_glow", &"eye", &"amber")  # the wake: its lamp and cab slit come on while the camera rests on it
	elif t == 120:
		cam.beat_pan_home(40)
	elif t >= ENTRANCE_F:
		cam.beat_end()
		hero.input.set_lock(&"r57_entrance", false)
		boss.begin_fight()
		Music.cue(MUSIC_CUE)
		log.append("go")
		entrance_f = -1


func _tick_seals() -> void:
	if west_up and west_seal.position.y > 0.0:
		var h: float = floor_y - float((arena.get("lid_y", [-48, -24]) as Array)[0])
		west_seal.position.y = maxf(0.0, west_seal.position.y - h / float(SEAL_RISE_F))
	if east_open and seal_open_f >= 0 and seal_open_f < SEAL_SINK_F:
		seal_open_f += 1
		var h2: float = floor_y - float((arena.get("lid_y", [-48, -24]) as Array)[0])
		east_seal.position.y = roundf(h2 * float(seal_open_f) / float(SEAL_SINK_F))
		if seal_open_f >= SEAL_SINK_F:
			east_seal.collision_layer = 0
			east_seal.visible = false


## The chunks' greybox plates (WastelandChunk draws them while the arena has no painted bands yet) are the grey box: tagged as Run 56's blockout was.
func _tag_grey() -> void:
	for c: Node in chunks_host.get_children():
		for g: Node in c.get_children():
			if g is Polygon2D and (g as Polygon2D).texture == null and not g.has_meta(&"r56_grey"):
				g.set_meta(&"r56_grey", true)


func _on_fight_ended(res: StringName) -> void:
	result = res
	result_memory = res
	# R59F begin
	GameState.record_boss(&"machine", res)  # Run 59 F (N17): the Wasteland machine's Kill / Spare end, for the PATH page (a plain record)
	# R59F end
	log.append("ended_%s" % String(res))
	_open_east(false)
	fight_ended.emit(res)


func _r57_on_died(_p: Vector2) -> void:
	if result_memory == &"":
		_dead_f = 0


## The balance stage's restart in place: the boss, its parts and the piles fresh, the hero back at his spot, the seed advanced by one.
func restart_fight() -> void:
	if boss != null and is_instance_valid(boss):
		boss.queue_free()
	boss = null
	if bar != null and is_instance_valid(bar):
		bar.get_parent().queue_free()
	bar = null
	for p: EyePile in piles:
		p.set_state(0)
	for w: Dictionary in wrecks:
		for k: String in ["node", "body"]:
			if w[k] != null and is_instance_valid(w[k] as Node):
				(w[k] as Node).queue_free()
	wrecks.clear()
	if seed >= 0:
		seed += 1
	result = &""
	result_memory = &""
	_dead_f = -1
	if hero != null:
		hero.position = hero_spawn if hero_spawn != Vector2.INF else Vector2(float((arena.get("fight_spawn", [600, 296]) as Array)[0]), floor_y)
		hero.velocity = Vector2.ZERO
		hero.hp = hero.max_hp
	_build_boss()
	_start_now = true


# ------------------------------------------------------------------ the walk's hooks (tools/r41b/walk_wasteland.gd calls these by name: S's # R57W hunk)
const FIGHT_BOT: String = "res://tools/r57w/fight_bot.gd"  ## W's fight bot, by path (Run 23 lesson 4)
var _walk_bot: Node = null
var _walk: Node = null
var _notes_hooked: bool = false
var _hull_over_f: int = 0
var _leg_over_f: int = 0
var overlap_fails: int = 0
const LEGS_IN_FRONT: bool = false  ## all four legs draw BEHIND him (Back, z -1): he stands at a leg to hit the belly; a near leg in front would cover him (W, 00:40)


func _note(s: String) -> void:
	if _walk != null and is_instance_valid(_walk) and _walk.has_method(&"_note"):
		_walk.call(&"_note", s)
	print(s)


## One walk tick: W's fight bot plays the fight (god mode, DAMAGE x10), notes the phases, the part breaks and the end for the lead (BOSS_DESIGN section 8.3).
func r57_bot_tick(bot: Node = null) -> void:
	_walk = bot
	if boss == null or not is_instance_valid(boss) or hero == null:
		return
	if not _notes_hooked:
		_notes_hooked = true
		boss.phase_changed.connect(func(p: int) -> void: _note("R57 NOTE phase %d" % p))
		boss.part_broken.connect(func(id: StringName) -> void: _note("R57 NOTE part_broken %s" % String(id)))
		boss.fight_ended.connect(func(r: StringName) -> void: _note("R57 NOTE fight_ended %s" % String(r)))
		_note("R57 NOTE fight_bot %s" % FIGHT_BOT)
	if _walk_bot == null:
		_walk_bot = (load(FIGHT_BOT) as GDScript).new() as Node
		_walk_bot.name = "R57FightBot"
		add_child(_walk_bot)
		_walk_bot.call(&"setup", hero, boss, self)
	_walk_bot.call(&"tick")


## The walk's stage name: wasteland:r57:<state>, ":wait" while the entrance holds him, during the death's held beat, and before the seal has sunk.
func r57_walk_context() -> String:
	var st: String = String(boss.state) if boss != null and is_instance_valid(boss) else "none"
	var wait: bool = entrance_f >= 0 or st in ["kill", "spare"] or (st == "done" and seal_open_f < SEAL_SINK_F) or st == "shed"
	return "wasteland:r57:%s%s" % [st, ":wait" if wait else ""]


## The overlap rule for this boss (BOSS_DESIGN section 1): his body inside the drawn HULL for > 2 ticks fails; a near leg over more than half his body for > 12 ticks
## fails. Returns "" or the failure (once per run of ticks). Boxes: the hull's and the near legs' drawn boxes this tick (the stand-in's numbers; D's offsets later).
func r57_overlap_fail(h: Hero) -> String:
	if boss == null or not is_instance_valid(boss) or h == null or boss.state in [&"dormant", &"kill", &"spare", &"done"]:
		_hull_over_f = 0
		_leg_over_f = 0
		return ""
	var body: Rect2 = Rect2(h.global_position + Vector2(-6.0, -46.0), Vector2(12.0, 46.0))  # his solid body (hero.tscn's 12 x 46)
	var dy: float = boss.call(&"_hull_dy")
	var hull: Rect2 = boss.lrect(-74.0, -118.0 + dy, 148.0, 50.0)
	var over: Rect2 = hull.intersection(body)
	_hull_over_f = _hull_over_f + 1 if (over.size.x >= 3.0 and over.size.y >= 3.0) else 0  # inside, not touching its edge
	var legs: float = 0.0
	if LEGS_IN_FRONT:
		for hx: float in [37.0, -54.0]:
			var leg: Rect2 = boss.lrect(hx - 7.0, -77.0 + dy, 14.0, 77.0 - dy)
			legs = maxf(legs, leg.intersection(body).get_area())
	_leg_over_f = _leg_over_f + 1 if legs > body.get_area() * 0.5 else 0
	if _hull_over_f == 3:
		overlap_fails += 1
		return "R57 the hero inside the boss's drawn hull for > 2 ticks at %s (pose %s)" % [str(h.global_position.round()), String(boss.drawn_pose())]
	if _leg_over_f == 13:
		overlap_fails += 1
		return "R57 a near leg over more than half his body for > 12 ticks at %s" % str(h.global_position.round())
	return ""


func _exit_tree_bots() -> void:
	if _walk_bot != null and is_instance_valid(_walk_bot):
		_walk_bot.call(&"release_all")


# ------------------------------------------------------------------ the moonshot (WORLD > R57 MOONSHOT, R57Scope.moonshot(); OFF = nothing here runs)
## A broken turret or pod falls off the machine and STAYS on the floor as wreck: a low solid piece (a step he can stand on), drawn by D's art when its hook exists
## (R57ArenaArt.wreck_piece), else a grey stand-in. It falls on an arc over WRECK_FALL_F ticks; its collider appears when it lands. A death reload builds a fresh arena.
const WRECK_FALL_F: int = 24
const WRECK_BOX: Dictionary = {&"turret": Vector2(63.0, 31.0), &"pod": Vector2(46.0, 31.0)}  ## D's drawn wreck pieces (X11, r57d head 6): the collider = the drawing (the lead 04:33)
var wrecks: Array[Dictionary] = []  ## {id, node, from, to, t, body}


func r57_wreck(id: StringName) -> void:
	if not R57Scope.moonshot() or boss == null or not WRECK_BOX.has(id):
		return
	for w: Dictionary in wrecks:
		if w["id"] == id:
			return
	var from: Vector2 = boss.global_position + Vector2((44.0 if id == &"turret" else -54.0) * float(boss.facing), -128.0)
	var land_x: float = clampf(from.x + 70.0 * (1.0 if id == &"turret" else -1.0) * float(boss.facing), trench.x + 40.0, trench.y - 40.0)
	land_x = wreck_land_x(land_x, (WRECK_BOX[id] as Vector2).x)
	var to: Vector2 = Vector2(land_x, floor_y)
	var node: Node2D = null
	if ResourceLoader.exists(ART_SCRIPT):
		var scr: GDScript = load(ART_SCRIPT) as GDScript
		if scr != null and _script_has(scr, "wreck_piece"):
			node = scr.call(&"wreck_piece", self, id, to, boss.facing) as Node2D
	if node == null:
		var sz: Vector2 = WRECK_BOX[id] as Vector2
		var p: Polygon2D = Polygon2D.new()
		p.color = Color("4a4456")
		p.polygon = PackedVector2Array([Vector2(-sz.x * 0.5, -sz.y), Vector2(sz.x * 0.5, -sz.y), Vector2(sz.x * 0.5, 0.0), Vector2(-sz.x * 0.5, 0.0)])
		p.set_meta(&"r56_grey", true)
		node = p
	if node.get_parent() == null:
		add_child(node)
	node.name = "Wreck_" + String(id)
	node.z_index = -2
	node.global_position = from.round()
	wrecks.append({"id": id, "node": node, "from": from, "to": to, "t": 0, "body": null})
	log.append("wreck_%s" % String(id))


## Where a wreck may lie (the 04:30 leap trace, seed 13: a pod wreck at x 252..292 shut the west end's pocket, the 188 px between the seal and pile A where the
## boss stands at its x clamp; the leap's landing and wave then covered every floor step left): never in an end pocket (between a seal and its nearest pile),
## never on a pile, the tower's legs or another wreck: moved to the nearer free floor toward the middle.
func wreck_land_x(x: float, w: float) -> float:
	var half: float = w * 0.5
	var spans: Array[Vector2] = []
	for p: EyePile in piles:
		spans.append(Vector2(p.x0, p.x1))
	var tw: Variant = (arena.get("tower", {}) as Dictionary).get("x", [])
	if tw is Array and (tw as Array).size() == 2:
		spans.append(Vector2(float(tw[0]), float(tw[1])))
	for wr: Dictionary in wrecks:
		var ws: Vector2 = WRECK_BOX[wr["id"]] as Vector2
		var wx: float = (wr["to"] as Vector2).x
		spans.append(Vector2(wx - ws.x * 0.5, wx + ws.x * 0.5))
	var lo: float = trench.x + half
	var hi: float = trench.y - half
	if not piles.is_empty():
		lo = maxf(lo, _first_pile_x1() + 8.0 + half)
		hi = minf(hi, _last_pile_x0() - 8.0 - half)
	var want: float = clampf(x, lo, hi)
	var cands: Array[float] = [want]
	for sp: Vector2 in spans:
		cands.append(sp.x - 8.0 - half)
		cands.append(sp.y + 8.0 + half)
	var best: float = want
	var best_d: float = INF
	for c: float in cands:  # the free spot nearest to where it would fall, inside the middle floor
		if c < lo or c > hi:
			continue
		var free: bool = true
		for sp2: Vector2 in spans:
			if c + half > sp2.x - 8.0 and c - half < sp2.y + 8.0:
				free = false
				break
		if free and absf(c - want) < best_d:
			best = c
			best_d = absf(c - want)
	x = best
	return x


func _first_pile_x1() -> float:
	var best: EyePile = null
	for p: EyePile in piles:
		if best == null or p.x0 < best.x0:
			best = p
	return best.x1 if best != null else trench.x


func _last_pile_x0() -> float:
	var best: EyePile = null
	for p: EyePile in piles:
		if best == null or p.x0 > best.x0:
			best = p
	return best.x0 if best != null else trench.y


func _tick_wrecks() -> void:
	for w: Dictionary in wrecks:
		var t: int = int(w["t"])
		if t >= WRECK_FALL_F:
			continue
		w["t"] = t + 1
		var k: float = minf(1.0, float(t + 1) / float(WRECK_FALL_F))  # lands exactly on its spot (no overshoot past the last tick)
		var a: Vector2 = w["from"] as Vector2
		var b: Vector2 = w["to"] as Vector2
		var at: Vector2 = a.lerp(b, k) + Vector2(0.0, -60.0 * 4.0 * k * (1.0 - k))
		(w["node"] as Node2D).global_position = at.round()
		if t + 1 == WRECK_FALL_F:
			var sz: Vector2 = WRECK_BOX[w["id"]] as Vector2
			var box: Rect2 = Rect2(b.x - sz.x * 0.5, b.y - sz.y, sz.x, sz.y)
			if hero != null:
				var hb: Rect2 = Rect2(hero.global_position + Vector2(-6.0, -46.0), Vector2(12.0, 46.0))
				if hb.intersects(box):
					hero.global_position.x = box.position.x - 7.0 if hero.global_position.x < box.get_center().x else box.end.x + 7.0  # it lands beside him, never in him
			var body: StaticBody2D = _wall("WreckBody_" + String(w["id"]), box)
			w["body"] = body
			Events.camera_shake.emit(1, 4)


func _on_part_broken_wreck(id: StringName) -> void:
	if id == &"armour":
		r57_wreck(&"turret")
		r57_wreck(&"pod")
	else:
		r57_wreck(id)

