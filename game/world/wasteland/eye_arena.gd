class_name EyeArena
extends WastelandRoom
## Run 42 A: THE WARDEN'S EYE arena (docs/goal28/BOSSES.md section 4; docs/goal42/ITER_A.md). One scene (rooms/boss/wasteland_eye.tscn, built by tools/r42a/eye_build.py): the walk-in ramp (x 0-320),
## the trench (x 320-1600, two screens, two pits, a gantry, four cover piles, the mast tower at its centre), the road out (x 1600-2240) behind a gate that opens when the fight ends.
## It is a WastelandRoom (the hero, the camera, the painted bands, the polygon ground and its collision, the lights) with: a FIXED view (the pits show, the camera follows x only), the night approach
## (he is held; the camera pans to the dark mast; the lamp opens; the camera pans home; the fight starts), a death that reloads the scene (the fight starts again, Run 35 FORGIVING), the gate.
## The Eye itself is lane E's (game/bosses/wasteland/warden_eye.gd, `WardenEye`): this script loads it by path (so the arena runs without it), calls `setup(arena, hero)`, `lamp_open()` and
## `begin_fight()`, and listens for its `fight_ended(result)` signal (&"killed" / &"spared"). Numbers: data/bosses/wasteland_arena.json (written by the build script, read by both lanes).
## The route: WastelandPass.done() asks `EyeArena.take()` first (the Wasteland's far edge goes to the arena when the Eye is in the route; the arena's far edge gives the route back).

const SCENE: String = "res://rooms/boss/wasteland_eye.tscn"
const ARENA_PATH: String = "res://data/bosses/wasteland_arena.json"
const EYE_SCRIPT: String = "res://game/bosses/wasteland/warden_eye.gd"
const ROUTE_ROW: StringName = &"r42e_warden_eye"  ## lane E's F2 BOSSES row (OFF until the fight is fair): the Eye is in the route only when it is ON
const RESTART_F: int = 110
const HOLD_F: int = 210  ## the camera rests on the dark mast this long before the pan (Run 43 E, the lead's ask: the dark mast is seen >= 6 s before the lens lights: 210 + the 150-tick pan + 10 = 370 ticks; Run 42 had 40 = 3.3 s)
const PAN_F: int = 150  ## ticks of the pan out to the mast
const LAMP_F: int = 90  ## ticks the lamp takes to open (E's clank lands at the start)
const HOME_F: int = 70  ## the pan back
const GATE_OPEN_F: int = 60

signal fight_ended(result: StringName)

var r43_look: StringName = &""  ## Run 43 A: which ending look the room shows now (tests)
static var result_memory: StringName = &""  ## killed / spared: the road's look reads it (a re-entry shows the same road)
static var passed: bool = false  ## the Wasteland handed over to the arena (WastelandPass.done)
static var arena_override: Dictionary = {}  ## tests: an arena dictionary instead of the file
static var log: Array[String] = []

var arena: Dictionary = {}
var eye: Node2D = null
var gate: StaticBody2D = null
var gate_art: Sprite2D = null
var valve: Sprite2D = null
var piles: Array[EyePile] = []
var mud: Array[Sprite2D] = []
var flooded: bool = false
var approach_f: int = -1
var approach_log: Array[String] = []
var from_route: bool = false
var _dead_f: int = -1
var _over_f: int = -1
var _result: StringName = &""
var _view_top: float = 56.0
var _view_h: float = 360.0


static func register_f2() -> void:
	pass  # the arena has no row of its own: it is reached through lane E's BOSSES > R42 WARDEN'S EYE row (OFF = Run 41's route exactly)


## True when the route goes through the arena: lane E's row ON and the scene there.
static func on() -> bool:
	return F2Tunables.has(ROUTE_ROW) and F2Tunables.get_b(ROUTE_ROW, false) and ResourceLoader.exists(SCENE)


## The Wasteland's far edge (WastelandPass.done's first line): true when the arena took the route; false once he has been through, or with the row OFF.
static func take(tree: SceneTree) -> bool:
	if passed:
		passed = false
		return false
	if not on():
		return false
	passed = true
	log.append("enter")
	result_memory = &""
# R57W begin
	if R57Scope.boss_on(): return R57Arena.go(tree)  # Run 57 W: BOSSES > R57 WASTELAND BOSS ON = the new boss's own arena (rooms/boss/wasteland_r57.tscn); OFF = the Eye exactly
# R57W end
	if ForestRoute.scene_handler.is_valid() or tree == null:
		ForestRoute.go(tree, SCENE)
	else:
		StoryInk.close(tree, 40, func() -> void: ForestRoute.go(tree, SCENE), 30)
	return true


static func reset_for_test() -> void:
	passed = false
	result_memory = &""
	arena_override = {}
	log.clear()
# R54 begin

	_r54_from_death = false

# R54 end


static func load_arena() -> Dictionary:
	if not arena_override.is_empty():
		return arena_override
	if not FileAccess.file_exists(ARENA_PATH):
		return {}
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(ARENA_PATH))
	return v as Dictionary if v is Dictionary else {}


func _ready() -> void:
	var jumped: Vector2 = entry  # a JUMP TO beat's spot (WastelandRoom._ready clears it)
	super._ready()
	add_to_group(&"eye_arena")
	arena = load_arena()
	var rc: Array = arena.get("rect", [0, 56, 2240, 360]) as Array
	_view_top = float(rc[1])
	_view_h = float(rc[3])
	cam.room_rect = Rect2(0.0, _view_top, room_w, _view_h)  # fixed: the camera follows x only (the pits show, the Eye stays in the top of the view)
	cam.limit_top = int(_view_top)
	cam.limit_bottom = int(_view_top + _view_h)
	hero.kill_y = _view_top + _view_h + 64.0
	var sp: Array = arena.get("hero_spawn", [96, 250]) as Array
	hero.position = Vector2(float(sp[0]), float(sp[1])) if jumped == Vector2.INF else jumped
	hero.last_safe_pos = hero.position
	cp_pos = hero.position
	cam.reset()
	_build_gate()
	_build_props()
	_build_eye()
	Events.hero_died.connect(_on_died)
	if result_memory == &"" and not Bridge.playing and hero.position.x < float((arena.get("trench", [320, 1600]) as Array)[0]):
		approach_f = 0  # the approach plays when he arrives from the mouth (a JUMP TO into the trench skips it)
	elif result_memory != &"":
		_open_gate(true)
	if eye != null and eye.has_method(&"set_done") and result_memory != &"":
		eye.call(&"set_done", result_memory)
	if result_memory != &"":
		_r43_ending(result_memory)  # a re-entry shows the same ending
# R54 begin

	var r54_retry: bool = _r54_from_death
	_r54_from_death = false
	if R54Scope.boss_fixes() and result_memory == &"" and not Bridge.playing:
		if approach_f == 0 and r54_retry and R35Move.forgiving_on():
			approach_f = -1  # B1: a death restarts at the fight (R35 FORGIVING, as the Sapheart's arena): the 8.8 s approach played once already
		if approach_f < 0:
			_r54_wake_f = 0  # B1 / B2: no approach (a death reload, or an entry past the ramp: JUMP TO "W5 EYE TRENCH"): the Eye wakes at once, never stays dark

# R54 end


func _exit_tree() -> void:
	super._exit_tree()
	if Events.hero_died.is_connected(_on_died):
		Events.hero_died.disconnect(_on_died)
	if hero != null and is_instance_valid(hero):
		hero.input.set_lock(&"eye_approach", false)


## The view stays put: the pits are inside it (a fall into one is 64 px, the floor is in view).
func _tick_view() -> void:
	return


func _build_eye() -> void:
	if not ResourceLoader.exists(EYE_SCRIPT):
		return
	var scr: GDScript = load(EYE_SCRIPT) as GDScript
	if scr == null:
		return
	eye = scr.new() as Node2D
	if eye == null:
		return
	eye.name = "WardenEye"
	add_child(eye)
	if eye.has_method(&"setup"):
		eye.call(&"setup", arena, hero)
	if eye.has_signal(&"fight_ended"):
		eye.connect(&"fight_ended", _on_fight_ended)
	cam.set_boss_focus(eye, 0.4)
# R54 begin

	if R54Scope.boss_fixes() and eye.get(&"arena_node") == null:
		eye.set(&"arena_node", self)  # B3: the Eye breaks a cover pile in its own rays; the pile he stands behind (art + collider) now breaks with it
	if R54Scope.boss_polish() and eye.get(&"health") is Health:
		_r54_add_bar()  # B7: every other boss has the bar (and its name card); the Eye had none

# R54 end


## The piles (one body each; the collider follows the state), the valve wheel at the pipe's end, the flood's film (hidden until E calls flood()).
func _build_props() -> void:
	var dir: String = "res://art/arenas/wasteland/eye42/"
	var i: int = 0
	for cv: Variant in (arena.get("cover_piles", []) as Array):
		var cd: Dictionary = cv as Dictionary
		var xr: Array = cd["x"] as Array
		var pile: EyePile = EyePile.new()
		add_child(pile)
		pile.setup(String(cd.get("id", "pile_%d" % i)), float(xr[0]), float(xr[1]), float(arena.get("floor_y", 336.0)), i % 2 == 1)
		piles.append(pile)
		i += 1
	var vp: Array = arena.get("valve_wheel", [1580, 308]) as Array
	if ResourceLoader.exists(dir + "valve.png"):
		valve = Sprite2D.new()
		valve.name = "ValveWheel"
		valve.texture = load(dir + "valve.png") as Texture2D
		valve.centered = false
		valve.position = Vector2(float(vp[0]) - 14.0, float(vp[1]) - 14.0)
		valve.z_index = -3
		valve.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(valve)
	if ResourceLoader.exists(dir + "mud.png"):
		var tr: Array = arena.get("trench", [320, 1600]) as Array
		var fy: float = float(arena.get("floor_y", 336.0))
		var py: float = float(arena.get("pit_floor_y", 400.0))
		var spans: Array[Array] = [[float(tr[0]), 480.0, fy - 14.0], [623.0, 1301.0, fy - 14.0], [1442.0, float(tr[1]), fy - 14.0], [498.0, 606.0, py - 14.0], [1318.0, 1426.0, py - 14.0]]
		for sp: Array in spans:
			var s: Sprite2D = Sprite2D.new()
			s.name = "Mud"
			s.texture = load(dir + "mud.png") as Texture2D
			s.centered = false
			s.region_enabled = true
			s.region_rect = Rect2(0.0, 0.0, float(sp[1]) - float(sp[0]), 14.0)
			s.position = Vector2(float(sp[0]), float(sp[2]))
			s.z_index = -9
			s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			s.visible = false
			add_child(s)
			mud.append(s)


## Lane E calls this at the mast's crack (50 %): the Ichor floods the lower trench (a dim amber film on the floor and in the pits; E applies the slow).
func flood() -> void:
	flooded = true
	for s: Sprite2D in mud:
		s.visible = true
	log.append("flood")


## Lane E's cover breaker: pile `id` goes to state 0 intact / 1 sagging and smoking / 2 rubble (the collider follows).
func set_pile_state(id: String, s: int) -> void:
	for p: EyePile in piles:
		if p.pile_id == id:
			p.set_state(s)


# R58F begin
const GATE_OVER_VIEW: float = 104.0  ## Run 58 F: the gate's wall reaches this far above the room's top (the view never shows its end), as the new arena's seals do


# R58F end
func _build_gate() -> void:
	var g: Array = arena.get("exit_gate", [1590, 216, 1620, 336]) as Array
	gate = StaticBody2D.new()
	gate.name = "Gate"
	gate.collision_layer = Actor.L_WORLD
	var cs: CollisionShape2D = CollisionShape2D.new()
	var r: RectangleShape2D = RectangleShape2D.new()
	# R58F begin
	var top: float = minf(float(g[1]), float((arena.get("rect", [0, 56, 2240, 360]) as Array)[1]) - GATE_OVER_VIEW)  # Run 58 F (BUGS L5): the wall from above the view's top to the floor (was y 216-336: a double jump and a dash cleared it at full health)
	r.size = Vector2(float(g[2]) - float(g[0]), float(g[3]) - top)
	cs.shape = r
	cs.position = Vector2((float(g[0]) + float(g[2])) * 0.5, (top + float(g[3])) * 0.5)
	# R58F end
	gate.add_child(cs)
	add_child(gate)
	var gdir: String = "res://art/arenas/wasteland/eye42/"
	if ResourceLoader.exists(gdir + "gate_0.png"):
		gate_art = Sprite2D.new()
		gate_art.name = "GateArt"
		gate_art.texture = load(gdir + "gate_0.png") as Texture2D
		gate_art.centered = false
		gate_art.position = Vector2(float(g[0]) - 5.0, float(g[3]) - 124.0)
		gate_art.z_index = -3
		gate_art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(gate_art)


func _open_gate(instant: bool) -> void:
	if gate == null or not is_instance_valid(gate):
		return
	gate.collision_layer = 0
	gate.visible = false
	if gate_art != null and ResourceLoader.exists("res://art/arenas/wasteland/eye42/gate_1.png"):
		gate_art.texture = load("res://art/arenas/wasteland/eye42/gate_1.png") as Texture2D
	log.append("gate_open")
	if not instant:
		cam.shake(1, 8)


## Run 43 A, the ending's look: KILLED = the Fortress's windows die (the sky picture with every amber pixel dark) and the pipe's seams go dark (the trench pictures' `_dead` twins); SPARED = the horizon haze
## warms a step, the windows stay lit. Pictures: art/arenas/wasteland/r43/eye_far*.png and eye42/play_0N_dead.png (tools/r43a/wl_end.py). A missing picture changes nothing.
const FAR_DIR: String = "res://art/arenas/wasteland/r43/"


func _r43_ending(result: StringName) -> void:
	var far: Node = find_child("far_0", true, false)
	var tex_path: String = FAR_DIR + ("eye_far_dead.png" if result == &"killed" else "eye_far_spared.png")
	if far is Sprite2D and ResourceLoader.exists(tex_path):
		(far as Sprite2D).texture = load(tex_path) as Texture2D
	r43_look = result
	for c: Node in chunks_host.get_children():
		var pl: Node = c.get_node_or_null("Play")
		if result == &"killed" and pl is Sprite2D and (pl as Sprite2D).texture != null:
			var rp: String = (pl as Sprite2D).texture.resource_path
			var dead: String = rp.replace(".png", "_dead.png")
			if rp.contains("/eye42/play_") and not rp.ends_with("_dead.png") and ResourceLoader.exists(dead):
				(pl as Sprite2D).texture = load(dead) as Texture2D


func _on_fight_ended(result: StringName) -> void:
	# R59F begin
	GameState.record_boss(&"eye", result)  # Run 59 F (N17): the Warden's Eye's Kill / Spare end (when the Wasteland boss row is OFF)
	# R59F end
	_over_f = 0
	_result = result
	result_memory = result
	_r43_ending(result)
	log.append("ended_%s" % String(result))
	fight_ended.emit(result)


func _on_died(_p: Vector2) -> void:
	_dead_f = 0
# R54 begin

	_r54_from_death = true  # the reload this death makes is a retry (read and cleared in _ready)

# R54 end


func _physics_process(d: float) -> void:
	_approach_tick()
	if eye != null and eye.has_method(&"pile_state"):
		for p: EyePile in piles:
			var want: int = int(eye.call(&"pile_state", p.pile_id))
			if want != p.state:
				p.set_state(want)
	if _over_f >= 0:
		_over_f += 1
		if _over_f == GATE_OPEN_F:
			_open_gate(false)
	if _dead_f >= 0:
		_dead_f += 1
		# R59F begin
		if _dead_f == R58Flow.restart_f(RESTART_F) - ChainVeil.R59_CLOSE_F and not Bridge.playing:  # Run 59 F (N12): the ink comes down over the 16 ticks before the reload (the reload's tick unchanged); FEEL > R59 FADES OFF: nothing
			ChainVeil.fade_then(get_tree(), Callable(), ChainVeil.R59_RETRY_OPEN_F)
		# R59F end
		# R58F begin
		if _dead_f >= R58Flow.restart_f(RESTART_F) and not Bridge.playing:  # R58F: 60 ticks with FEEL > R58 FLOW (R58Flow), 110 OFF
		# R58F end
			GameState.door_arrival = &""
			get_tree().reload_current_scene.call_deferred()
	super._physics_process(d)


## Night, the camera holds on the dark mast: he is held 4 s (Run 30 boss rule 4: camera moves only, no bars, no zoom); the camera pans out to the mast, its lamp opens (E's clank), the camera
## pans home, the fight starts. A death reloads the scene and the fight starts at once (the approach plays once per run: `result_memory` stays &"" until the choice, so it plays again after a death:
## Run 35 FORGIVING skips it when R35Move says so).
func _approach_tick() -> void:
# R54 begin

	if _r54_wake_f >= 0:
		_r54_wake_tick()
	if approach_f >= 0 and R54Scope.boss_fixes():
		_r54_approach_tick()
		return

# R54 end
	if approach_f < 0:
		return
	var t: int = approach_f
	approach_f += 1
	var hold: Array = (arena.get("camera", {}) as Dictionary).get("approach_hold_mast", [960, 200]) as Array
	if t == 0:
		hero.input.set_lock(&"eye_approach", true)
		approach_log.append("hold")
	elif t == HOLD_F:
		approach_log.append("pan")
		cam.beat_pan(Vector2i(int(hold[0]), int(hold[1])), PAN_F)
	elif t == HOLD_F + PAN_F + 10:
		approach_log.append("lamp")
		if eye != null and eye.has_method(&"lamp_open"):
			eye.call(&"lamp_open")
	elif t == HOLD_F + PAN_F + 10 + LAMP_F:
		approach_log.append("home")
		cam.beat_pan_home(HOME_F)
	elif t == HOLD_F + PAN_F + 10 + LAMP_F + HOME_F:
		approach_log.append("go")
		cam.beat_end()
		hero.input.set_lock(&"eye_approach", false)
		if eye != null and eye.has_method(&"begin_fight"):
			eye.call(&"begin_fight")
		approach_f = -1


# R54 begin: lane B (R54 BOSS FIXES; docs/goal54/BUGS.md C2, B1, B2). OFF: Run 53 exactly.
# C2: the approach held him 3.5 s (HOLD_F) with the view on the empty ramp (the mast at x 960 is off the 0-640 view), though HOLD_F's note says the dark mast is
#     seen then. Same ticks, the rest moved onto the mast: he arrives (R54_ARRIVE_F), the camera pans out (PAN_F), rests on the DARK mast until the lamp's Run 53 tick
#     (HOLD_F + PAN_F + 10), the lamp opens (LAMP_F), the pan home (HOME_F), go: the lamp, the home pan and the fight's start land on the same ticks as before.
# B1: a death reload played the whole 8.8 s approach again (death to control 640 ticks); now it starts at the fight (R35 FORGIVING's rule in the Sapheart's arena).
# B2: an entry past the ramp (JUMP TO "W5 EYE TRENCH") skipped the approach and nothing else woke the Eye: it stayed dark, the gate shut (a soft-lock).
const R54_ARRIVE_F: int = 30  ## he lands on the ramp and the view is his for half a second before the pan out
const R54_WAKE_F: int = 60  ## no approach: the lamp opens at once (the Eye's own intro flicker), the fight begins after it; he is never held
static var _r54_from_death: bool = false
var _r54_wake_f: int = -1


func _r54_approach_tick() -> void:
	var t: int = approach_f
	approach_f += 1
	var hold: Array = (arena.get("camera", {}) as Dictionary).get("approach_hold_mast", [960, 200]) as Array
	var lamp_t: int = HOLD_F + PAN_F + 10
	if t == 0:
		hero.input.set_lock(&"eye_approach", true)
		approach_log.append("hold")
	elif t == R54_ARRIVE_F:
		approach_log.append("pan")
		cam.beat_pan(Vector2i(int(hold[0]), int(hold[1])), PAN_F)
	elif t == lamp_t:
		approach_log.append("lamp")
		if eye != null and eye.has_method(&"lamp_open"):
			eye.call(&"lamp_open")
	elif t == lamp_t + LAMP_F:
		approach_log.append("home")
		cam.beat_pan_home(HOME_F)
	elif t == lamp_t + LAMP_F + HOME_F:
		approach_log.append("go")
		cam.beat_end()
		hero.input.set_lock(&"eye_approach", false)
		if eye != null and eye.has_method(&"begin_fight"):
			eye.call(&"begin_fight")
		approach_f = -1


## B7 (R54 BOSS POLISH): the same BossBar every other arena builds (forest_boss.gd, arena46.gd): its health, its name card when the fight starts, the
## death lid. No phase notch: the Eye's 50 % line changes nothing it does, so the bar promises nothing there.
var r54_bar: BossBar = null


func _r54_add_bar() -> void:
	var layer: CanvasLayer = CanvasLayer.new()
	layer.layer = 50
	layer.name = "R54BossUI"
	add_child(layer)
	r54_bar = BossBar.new()
	r54_bar.boss = eye
	r54_bar.title = String(WardenEye.data().get("name", "THE WARDEN'S EYE"))
	r54_bar.notch = 0.0
	layer.add_child(r54_bar)


func _r54_wake_tick() -> void:
	var t: int = _r54_wake_f
	_r54_wake_f += 1
	if eye == null or not is_instance_valid(eye) or result_memory != &"":
		_r54_wake_f = -1
		return
	if t == 0:
		approach_log.append("wake")
		if eye.has_method(&"lamp_open"):
			eye.call(&"lamp_open")
	elif t >= R54_WAKE_F:
		approach_log.append("go")
		if eye.has_method(&"begin_fight"):
			eye.call(&"begin_fight")
		_r54_wake_f = -1

# R54 end
