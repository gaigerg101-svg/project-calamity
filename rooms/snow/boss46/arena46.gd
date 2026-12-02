class_name Arena46
extends Node2D
## Run 46 lane R: RIMEFANG'S FROZEN SHAFT (docs/goal46/ITER_R.md). One tall room, 768 x 1776 (1.2 x 4.9 screens), three segments stacked, one per phase of lane F's fight:
##   1 THE FLOOR (the ice slab, y 1712)  2 THE BRIDGE (y 1060)  3 THE CROWN (no floor: the rib stubs, y 640, wall ledges, the swing).
## Every number is data (rooms/snow/boss46/arena46.json). F drives it: set_phase(n) at each phase break, collapse(id) on its slam ("floor", "bridge"; each telegraphs
## `telegraph_f` ticks and also fires by itself `auto_f` ticks after its phase begins). Rings frost in / crack out per phase (Ring46: dithered, never alpha), never the one he
## hangs on; a break waits while his hook is in a piece that would fall. The camera may show one segment's window (room_rect); a new phase opens the top at once, the
## bottom rises only after him, <= `cam_step` px a tick. A fall below the reached segment = one hazard hit back to safe ground (hero.kill_y; F sets `fall_hold_f` for the ride).
## A death reloads the room at the phase it died in (resume_phase: collapses done, the hero at that checkpoint, the entrance's 1 s re-entry): never every screen again.

const SCENE: String = "res://rooms/snow/boss46/arena46.tscn"
const DATA: String = "res://rooms/snow/boss46/arena46.json"
const F_SCRIPT: String = "res://game/bosses/snow/rimefang_r46.gd"
const ENTRANCE: StringName = &"rimefang_entrance"
const FIGHT_ROW: StringName = &"r46f_new_fight"
const ENTRANCE_OLD_ROW: StringName = &"r46r_entrance_old"
const TAB: String = "SNOW BOSS"
const RESTART_F: int = 110

signal phase_changed(n: int)
signal collapsed(id: StringName)
signal entrance_done
signal fight_ended(result: StringName)

static var resume_phase: int = 1  ## the phase a death reload comes back at (F reads it: that phase's HP top)
static var resume_cp: int = 1  ## the checkpoint (segment) it comes back at
static var _from_death: bool = false
static var chain_visit: bool = false  ## this visit came by the Snow route (its on_done was set once): a death reload still goes on to the Rib Gate
static var log: Array[String] = []  ## tests: "phase:2", "collapse:floor", "break:floor", "entrance", "fall", ...

@onready var hero: Hero = $Hero
@onready var cam: PixelCamera = $Camera
@onready var effects: Node2D = $Effects

# R49 begin
var data_path: String = DATA  ## Run 49 A: the JSON this room reads (the den's Arena49 sets its own in _init)
var art_dir: String = ART_DIR  ## Run 49 A: the painted bands' folder (the den's Arena49 sets its own in _init)
# R49 end
var d: Dictionary = {}
var rect: Rect2 = Rect2(0, 0, 768, 1776)
var phase: int = 1
var reached: int = 1  ## the highest segment he has stood in
var fall_hold_f: int = 0  ## F: while > 0 a fall never counts (the ride, the throw-off)
var _safe_cp: int = 1  ## the lowest checkpoint whose ground still stands (a collapse raises it)
var boss: Node2D = null
var bar: BossBar = null
var menu: PlaytestMenu = null
var ui: CanvasLayer = null
var rd: Dictionary = {"lights": []}  ## SnowLights reads `rd.lights` (the arena's own sources)
var art_layers: Array[Sprite2D] = []
var rings: Dictionary[String, Ring46] = {}
var bodies: Dictionary[String, StaticBody2D] = {}  ## every named solid / one-way piece
var kit: Dictionary[String, Sprite2D] = {}  ## its drawing (Kit46)
var broken: Dictionary[String, bool] = {}  ## collapse id -> done
var telegraph: Dictionary[String, int] = {}  ## collapse id -> ticks into its warning
var spurs: Array[Dictionary] = []  ## {ring: Ring46, left: int}
var entrance_on: bool = false
var on_done: Callable = Callable()  ## the route sets it (SnowPass._watch_boss): called when he leaves by the crown's roof
var _over_f: int = -1
var _boss_seen: bool = false
var swing_t: int = 0
var swinging: bool = false
var stage: Arena46Stage = null
var debris: Debris46 = null
var _auto_left: Dictionary[String, int] = {}
var _view: Rect2 = Rect2()
var _t: int = 0
var _dead_f: int = -1


static func register_f2() -> void:
	if F2Tunables.has(ENTRANCE_OLD_ROW):
		return
	F2Tunables.add_toggle(TAB, ENTRANCE_OLD_ROW, "R46 ENTRANCE (OLD FIGHT)", "Debug (Run 46 R): ON plays Run 46's ominous entrance (27 s, hold any button to skip) before Run 45's fight in the old shaft too. OFF (default): the old shaft keeps its 3.8 s approach. The new shaft always plays it", false)


## The chain's seam (SnowPass): the new shaft when F's fight is ON.
static func chain_on() -> bool:
	return F2Tunables.get_b(FIGHT_ROW, false) and ResourceLoader.exists(SCENE)


# R49 begin
static func load_data(path: String = DATA) -> Dictionary:  # Run 49 A: the den (Arena49) reads its own JSON; no argument = the shaft's, as before
	var j: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	return j as Dictionary if j is Dictionary else {}
# R49 end


## A fresh visit (the chain, JUMP TO) starts at phase 1; only a death reload keeps the phase.
static func fresh_visit() -> void:
	resume_phase = 1
	resume_cp = 1
	_from_death = false
	chain_visit = false


func _ready() -> void:
	register_f2()
	Rimefang.register_f2()
	# R58F begin
	var r58f_retry: bool = _from_death  # Run 58 F: this load is a death's retry (read before it is cleared below)
	# R58F end
	if not _from_death:
		resume_phase = 1
		resume_cp = 1
		chain_visit = false
	_from_death = false
# R49 begin
	d = load_data(data_path)  # Run 49 A: the instance's data (Arena49 sets it in _init); the shaft's own default
# R49 end
	var rr: Array = d.get("rect", [0, 0, 768, 1776]) as Array
	rect = Rect2(float(rr[0]), float(rr[1]), float(rr[2]), float(rr[3]))
	_build_bodies()
	_build_kit()
	_build_rings()
	_build_art()
	_build_far()
	_build_near()
	_build_stage()
	debris = Debris46.new()
	debris.name = "Debris"
	debris.floor_y = rect.end.y + 160.0
	add_child(debris)
	_build_rig()
	phase = resume_phase
	reached = resume_cp
	_apply_phase_instant(phase)
	var st: Vector2 = checkpoint(reached) if reached > 1 else _v(d.get("start", [96, 1712]))
	hero.position = st
	hero.last_safe_pos = st
	_boss()
	_build_braziers()
	var look: SnowLook = SnowLook.build(self, cam, "boss46")  # the Snow's look: snowfall, life, and the lights (rd.lights: the braziers' pools)
	if look != null and look.lights != null:
		lights = look.lights
		for s: Sprite2D in art_layers:
			look.lights.track(s, "play")  # the pools wash the painted wall (a light adds its colour x the picture's own texel)
		for k: String in kit.keys():
			look.lights.track(kit[k], "play")
	cam.room_rect = segment_rect(reached)
	_view = cam.room_rect
	_apply_limits()
	cam.reset()
	if boss != null:
		cam.set_boss_focus(boss, 0.4)
	# the lead (09:35): a climb put him and her at the very top edge over an empty shaft. The floor hold follows him (his chest stays within 36 px
	# under / 20 px over the view's middle: the lower 40-60 %), the view frames her body with his when they fit (frame_boss_y), and the window's
	# top follows them upward (_camera_tick)
	cam.base_band = Vector2(36.0, 20.0)
	cam.base_hard_px = 64  # never further: his chest stays within 32-68 % of the height even on a fast grapple pull (the world's floor excepted)
	cam.frame_boss_y = true
	Events.hero_died.connect(func(_p: Vector2) -> void: _dead_f = 0)
	Events.hero_respawned.connect(func(_p: Vector2) -> void: cam.reset())
	ui = CanvasLayer.new()
	ui.layer = 50
	ui.name = "UI"
	add_child(ui)
	bar = BossBar.new()
	bar.boss = boss
	bar.title = String(Rimefang.data().get("name", "RIMEFANG"))
	ui.add_child(bar)
	RelicSet.apply_live_defaults(hero)
	menu = PlaytestMenu.new()
	menu.name = "PlaytestMenu"
	menu.hero = hero
	ui.add_child(menu)
	_start_entrance()
	# R58F begin
	if r58f_retry and R58Flow.retry_skips() and entrance != null and entrance.playing and Beats.current() == Entrance46.BEAT:
		log.append("r58f_retry_skip")
		Beats.skip()  # Run 58 F (FEEL > R58 FLOW): a retry lands the entrance at once, every mark landed, as a player's hold-skip lands it (OFF: its re-entry plays, 60 ticks)
	# R58F end
	log.append("ready:%d" % phase)


# ------------------------------------------------------------------ the API (F drives it; docs/goal46/ITER_R.md "Interfaces")
## Phase n begins (F calls it at each phase break): its rings frost in, the camera opens up to its segment, its collapse starts counting toward its auto-fire.
func set_phase(n: int) -> void:
	n = clampi(n, 1, 3)
	if n == phase:
		return
	phase = n
	log.append("phase:%d" % n)
	for id: String in rings.keys():
		var r: Ring46 = rings[id]
		var rd_: Dictionary = (d.get("rings", {}) as Dictionary).get(id, {}) as Dictionary
		if int(rd_.get("from", 1)) <= n and r.state == &"hidden" and not broken.has(String(rd_.get("out", "_"))):
			r.frost_in(int(d.get("frost_in_f", 24)))
	for cid: String in (d.get("collapses", {}) as Dictionary).keys():
		var c: Dictionary = (d["collapses"] as Dictionary)[cid] as Dictionary
		if int(c.get("auto_phase", 99)) == n and not broken.has(cid) and not telegraph.has(cid):
			_auto_left[cid] = int(c.get("auto_f", 240))
	phase_changed.emit(n)


## Start a collapse's warning (>= 60 ticks, data `telegraph_f`); the break follows by itself. Again while it runs: nothing.
func collapse(id: String) -> void:
	var cs: Dictionary = d.get("collapses", {}) as Dictionary
	if not cs.has(id) or broken.has(id) or telegraph.has(id):
		return
	telegraph[id] = 0
	_auto_left.erase(id)
	log.append("collapse:" + id)


## The anchors live in phase n (world points), the swing's where it is now.
func anchors_for_phase(n: int) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for id: String in rings.keys():
		var rd_: Dictionary = (d.get("rings", {}) as Dictionary).get(id, {}) as Dictionary
		var out_id: String = String(rd_.get("out", ""))
		var gone: bool = out_id != "" and (broken.has(out_id) or (n > phase and n >= _phase_of_collapse(out_id)))  # now: as it is; a later phase: as planned
		if int(rd_.get("from", 1)) <= n and not gone:
			out.append(rings[id].global_position)
	for s: Dictionary in spurs:
		out.append((s["ring"] as Ring46).global_position)
	return out


## F (duck-typed): the phase a death reload came back at (1 = a fresh fight).
func boss_resume_phase() -> int:
	return resume_phase


func checkpoint(n: int) -> Vector2:
	if n >= 4 and d.has("exit"):
		return Vector2(480.0, float((d["exit"] as Dictionary).get("out_y", -48)) - 16.0)  # above the roof: out
	return _v(_seg(n).get("cp", [96, 1712]))


# ------------------------------------------------------------------ the way out (the reserve): the fight's end opens the crown's roof
var exit_open: bool = false
var exit_taken: bool = false
var _exit_f: int = -1


func _open_exit() -> void:
	if exit_open or not d.has("exit"):
		return
	exit_open = true
	_exit_f = 0
	if cam != null:
		cam.set_boss_focus(null)  # she is done: the view follows him alone up to the roof (her focus held the view on the stub she lay on)
	if phase < 3:
		phase = 3  # the fight ended low: the whole shaft is his to climb (every ring of every segment up; no collapse fires after the fight)
		for id0: String in rings.keys():
			var r0: Dictionary = (d.get("rings", {}) as Dictionary).get(id0, {}) as Dictionary
			if rings[id0].state == &"hidden" and not broken.has(String(r0.get("out", "_"))):
				rings[id0].frost_in(int(d.get("frost_in_f", 24)))
		_auto_left.clear()
	var ex: Dictionary = d["exit"] as Dictionary
	for id: Variant in (ex.get("open", []) as Array):
		var b: StaticBody2D = bodies.get(String(id)) as StaticBody2D
		if b != null:
			for ch: Node in b.get_children():
				if ch is CollisionShape2D:
					(ch as CollisionShape2D).set_deferred(&"disabled", true)
			b.set_meta(&"broken", true)
			if kit.has(String(id)):
				kit[String(id)].visible = false
			if debris != null:
				debris.drop(b.get_meta(&"rect") as Rect2, &"ice")
	var rd_: Dictionary = ex.get("ring", {}) as Dictionary
	if not rd_.is_empty():
		var r: Ring46 = Ring46.new()
		r.name = "Ring_X"
		r.ring_id = "X"
		r.top_y = float(rd_.get("top", 24))
		r.position = _v(rd_["at"])
		r.state = &"hidden"
		add_child(r)
		rings["X"] = r
		r.frost_in(int(d.get("frost_in_f", 24)))
	log.append("exit_open")


func _exit_tick() -> void:
	if not exit_open or exit_taken:
		return
	_exit_f += 1
	var out_y: float = float((d["exit"] as Dictionary).get("out_y", -48))
	if (hero != null and hero.global_position.y < out_y) or _exit_f >= int((d["exit"] as Dictionary).get("fallback_f", 2700)):
		exit_taken = true
		reached = 4
		log.append("exit_taken" if _exit_f < int((d["exit"] as Dictionary).get("fallback_f", 2700)) else "exit_fallback")
		if Bridge.playing:
			return
		if on_done.is_valid():
			on_done.call()
		else:
			SnowPass.to_join(get_tree())  # a death reload or a JUMP TO has no route callable: the road still goes on (the Rib Gate, then the card)


func segment_rect(n: int) -> Rect2:
	var w: Array = _seg(n).get("window", [0, 0, 768, 1776]) as Array
	return Rect2(float(w[0]), float(w[1]), float(w[2]), float(w[3]))


## F's footholds in phase n: floor/ledge {pos, kind, x0, x1}, wall_l/wall_r {pos, kind, y0, y1}; a broken one is left out.
func perches(n: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for v: Variant in ((d.get("perches", {}) as Dictionary).get(str(clampi(n, 1, 3)), []) as Array):
		var p: Dictionary = (v as Dictionary).duplicate()
		if p.has("breaks") and broken.has(String(p["breaks"])):
			continue
		p["pos"] = _v(p["pos"])
		out.append(p)
	return out


func boss_spawn(n: int) -> Vector2:
	return _v(((d.get("boss_spawn", {}) as Dictionary).get(str(clampi(n, 1, 3)), [560, 1712])))


## An attack's ice spur (F's lances fire from them): a temporary anchor at `pos` for `life_f` ticks, frosting in like every ring.
func add_spur(pos: Vector2, life_f: int = -1) -> Ring46:
	var r: Ring46 = Ring46.new()
	r.name = "Spur"
	r.ring_id = "spur"
	r.state = &"hidden"
	r.position = pos.round()
	r.top_y = pos.y + float(GrappleRing.RADIUS + 1)  # a spur sits in the wall: no chain above it
	add_child(r)
	r.frost_in(int(d.get("frost_in_f", 24)))
	spurs.append({"ring": r, "left": life_f if life_f > 0 else int(d.get("spur_life_f", 150))})
	return r


# ------------------------------------------------------------------ building
func _build_bodies() -> void:
	for key: String in ["solids", "oneway"]:
		var oneway: bool = key == "oneway"
		var group: Dictionary = d.get(key, {}) as Dictionary
		for id: String in group.keys():
			var a: Array = group[id] as Array
			var b: StaticBody2D = StaticBody2D.new()
			b.name = ("Plank_" if oneway else "Solid_") + id
			b.collision_layer = Actor.L_ONEWAY if oneway else Actor.L_WORLD
			if oneway:
				b.add_to_group(&"oneway")
			var cs: CollisionShape2D = CollisionShape2D.new()
			var sh: RectangleShape2D = RectangleShape2D.new()
			sh.size = Vector2(float(a[2]), float(a[3]))
			cs.shape = sh
			cs.one_way_collision = oneway
			cs.position = Vector2(float(a[0]), float(a[1])) + sh.size * 0.5
			b.add_child(cs)
			b.set_meta(&"rect", Rect2(float(a[0]), float(a[1]), float(a[2]), float(a[3])))
			add_child(b)
			bodies[id] = b


## The play layer: every collision piece baked once by Kit46 onto its collider (z -6: over the painted wall, under the fighters).
func _build_kit() -> void:
	var i: int = 0
	for id: String in bodies.keys():
		var r: Rect2 = bodies[id].get_meta(&"rect") as Rect2
		var baked: Dictionary = Kit46.bake(Kit46.kind_of(id), r, 4600 + i * 17)
		var s: Sprite2D = Sprite2D.new()
		s.name = "Kit_" + id
		s.texture = baked["texture"] as Texture2D
		s.centered = false
		s.position = baked["pos"] as Vector2
		s.z_index = -6
		s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(s)
		kit[id] = s
		i += 1


var braziers: Array[Brazier46] = []
var lights: SnowLights = null


## The warm sources (data `braziers`): each drawn on its footing, its pool listed in rd.lights for SnowLights (built after this).
func _build_braziers() -> void:
	var ls: Array = []
	for v: Variant in (d.get("braziers", []) as Array):
		var bd: Dictionary = v as Dictionary
		var at: Vector2 = _v(bd["at"])
		var b: Brazier46 = Brazier46.new()
		b.name = "Brazier"
		b.position = at
		b.breaks = String(bd.get("breaks", ""))
		add_child(b)
		braziers.append(b)
		if b.breaks != "" and broken.has(b.breaks):
			b.visible = false  # its own pool goes with it
	rd["lights"] = ls  # (the braziers carry their own pools: SnowLights gets none from here)


func _build_rings() -> void:
	var rs: Dictionary = d.get("rings", {}) as Dictionary
	for id: String in rs.keys():
		var rd_: Dictionary = rs[id] as Dictionary
		var r: Ring46 = Ring46.new()
		r.name = "Ring_" + id
		r.ring_id = id
		r.top_y = float(rd_.get("top", 24))
		r.position = _v(rd_["at"])
		r.state = &"hidden"
		add_child(r)
		rings[id] = r


## Phase n as if it had been played up to its start (a death reload, JUMP TO, tests): the collapses of the earlier phases done, its rings live.
func _apply_phase_instant(n: int) -> void:
	for cid: String in (d.get("collapses", {}) as Dictionary).keys():
		if _phase_of_collapse(cid) <= n:
			_break(cid, true)  # it belongs to a phase already begun: done
	for id: String in rings.keys():
		var rd_: Dictionary = (d.get("rings", {}) as Dictionary).get(id, {}) as Dictionary
		var out_id: String = String(rd_.get("out", ""))
		var on: bool = int(rd_.get("from", 1)) <= n and not (out_id != "" and broken.has(out_id))
		rings[id].set_instant(on)


## The phase a collapse belongs to (its break comes in that phase's opening).
func _phase_of_collapse(cid: String) -> int:
	return int(((d.get("collapses", {}) as Dictionary).get(cid, {}) as Dictionary).get("auto_phase", 99))


func _build_rig() -> void:
	var rig: LightRig = LightRig.new()
	rig.name = "Lighting"
	rig.ambient = Color.WHITE
	rig.no_back_wall = true
	rig.hero_fill = 1.0
	rig.hero_rim = Color("8ab8d8")
	rig.rim_color = Color("8ab8d8")
	rig.hero_rim_strength = 1.0
	rig.key_dir = Vector2(-0.22, -1.0)
	add_child(rig)


## The painted bands (tools/r46r/stack.py builds each from its PixelLab panels): mid = the shaft's back wall, world-fixed 768 x 1776; near = the edge
## silhouettes over the fighters; far = what shows through the crown (parallax, whole pixels). A band that is not there yet: the stand-in shows.
const ART_DIR: String = "res://art/arenas/snow/boss46/"
const ART_Z: Dictionary[String, int] = {"far": -32, "mid": -25, "play": -6, "near": 40}


func _build_art() -> void:
	for n: String in ART_Z.keys():
# R49 begin
		var p: String = art_dir + n + ".png"
# R49 end
		if not ResourceLoader.exists(p):
			continue
		var s: Sprite2D = Sprite2D.new()
		s.name = "Art_" + n
		s.texture = load(p) as Texture2D
		s.centered = false
		s.z_index = ART_Z[n]
		s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		s.position = rect.position
		add_child(s)
		art_layers.append(s)


## The far band: our Snow's own night sky (the Frozen Falls' sky_cool, kept art) behind the crown's open roof, moving at 0.3 of the camera (whole px).
const FAR_SKY: String = "res://art/arenas/snow/falls/sky_cool.png"
const FAR_PARALLAX: float = 0.3
const FAR_Y: float = -120.0
var far_sky: Sprite2D = null


func _build_far() -> void:
	if not ResourceLoader.exists(FAR_SKY):
		return
	far_sky = Sprite2D.new()
	far_sky.name = "Art_far_sky"
	far_sky.texture = load(FAR_SKY) as Texture2D
	far_sky.centered = false
	far_sky.z_index = ART_Z["far"]
	far_sky.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	far_sky.position = Vector2(0.0, FAR_Y)
	add_child(far_sky)


func _far_tick() -> void:
	if far_sky == null or cam == null:
		return
	far_sky.position = Vector2(0.0, roundf(FAR_Y + float(cam.base_pos().y - 180) * FAR_PARALLAX))


## The near band's pieces (data `near`): one drawing placed at the walls' edges, mirrored on the right, whole pixels, in front of all.
func _build_near() -> void:
# R49 begin
	var p: String = art_dir + "near_a.png"
# R49 end
	if not ResourceLoader.exists(p):
		return
	var tex: Texture2D = load(p) as Texture2D
	for v: Variant in (d.get("near", []) as Array):
		var nd: Dictionary = v as Dictionary
		var s: Sprite2D = Sprite2D.new()
		s.name = "Near"
		s.texture = tex
		s.centered = false
		s.flip_h = bool(nd.get("flip", false))
		s.position = _v(nd["at"])
		s.z_index = ART_Z["near"]
		s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(s)


func has_art(n: String) -> bool:
	for s: Sprite2D in art_layers:
		if s.name == "Art_" + n:
			return true
	return false


## The stand-in shapes until the painted bands land (rock, the slab, the bridge, the ledges): whole pixels, dusk blue, never white.
func _build_stage() -> void:
	var bk: Arena46Stage = Arena46Stage.new()
	bk.name = "StandInBack"
	bk.arena = self
	bk.back = true
	bk.z_index = -30
	add_child(bk)
	stage = Arena46Stage.new()
	stage.name = "StandIn"
	stage.arena = self
	stage.z_index = -5  # over the kit: the slab's cracks through its warning, the bridge's chains
	add_child(stage)


func _boss() -> void:
	if not ResourceLoader.exists(F_SCRIPT):
		log.append("boss:none")
		return
	var sc: GDScript = load(F_SCRIPT) as GDScript
	if sc == null:
		return
	if _script_has(sc, "register_r46"):
		sc.call(&"register_r46")
	var b: Variant = sc.call(&"make_for", self) if _script_has(sc, "make_for") else null  # F's factory: RimefangR46.make_for(arena)
	if b is Node2D:
		boss = b as Node2D
		boss.name = "Rimefang"
		boss.position = boss_spawn(phase)
		add_child(boss)
		boss.global_position = boss_spawn(phase)  # Run 45's body puts itself at its old hall's spot in _ready: here she stands on this phase's spawn
		if boss.get(&"_pos") != null:
			boss.set(&"_pos", boss_spawn(phase))
		if boss.get(&"intro_f") != null:
			boss.set(&"intro_f", 99999)  # she waits for the entrance (entrance_done sets her going); F's boss also listens to entrance_done
		if boss.has_signal(&"fight_over"):
			boss.connect(&"fight_over", func(r: StringName) -> void:
				_over_f = 0
				fight_ended.emit(r))


# ------------------------------------------------------------------ the entrance (data/beats/rimefang_entrance.json through Beats; the marks are acted here)
var entrance: Entrance46 = null


func _start_entrance() -> void:
	entrance_on = true
	entrance = Entrance46.new()
	entrance.name = "Entrance46"
	entrance.host = self
	entrance.boss = boss
	entrance.cam = cam
	add_child(entrance)
	entrance.done.connect(func(skipped: bool) -> void:
		log.append("entrance_end:" + ("skip" if skipped else "full"))
		_entrance_over())
	entrance.start(entrance_ctx())
	log.append("entrance:" + ("play" if entrance.playing else "refused"))
	if entrance.playing:
		cam.room_rect = rect  # the entrance may show the whole shaft (its first pan comes after its first wait)
		_view = rect
		_apply_limits()


## The named points the beat sheet frames (the shaft's top, the bridge, the floor), the shard's wall, the shape's walk, the boss, his title.
func entrance_ctx() -> Dictionary:
	var ctx: Dictionary = {"top": Vector2(384.0, 200.0), "mid": Vector2(384.0, 960.0), "floor": Vector2(384.0, 1560.0), "spur": Vector2(40.0, 1600.0),
		"sil_x0": 40.0, "sil_x1": 728.0, "sil_y": 1060.0, "floor_y": 1712.0, "fog_w": 768.0, "text": String(Rimefang.data().get("name", "RIMEFANG"))}
	if boss != null:
		ctx["boss"] = boss
	else:
		ctx["boss"] = boss_spawn(1) + Vector2(0.0, -48.0)
	return ctx


func _entrance_over() -> void:
	if not entrance_on:
		return
	entrance_on = false
	_view = cam.room_rect
	if boss != null and is_instance_valid(boss) and boss.get(&"intro_f") != null and int(boss.get(&"intro_f")) > 30:
		boss.set(&"intro_f", 30)  # the fight starts on the cut: her first tell half a second later
	entrance_done.emit()


# ------------------------------------------------------------------ the tick
func _physics_process(_delta: float) -> void:
	_t += 1
	_reach_tick()
	_collapse_tick()
	_swing_tick()
	_spur_tick()
	_camera_tick()
	_far_tick()
	_fall_tick()
	if on_done.is_valid():
		chain_visit = true
	if _over_f >= 0:
		_over_f += 1
		# R58F begin
		if _over_f == R58Flow.exit_after_f(90):  # Run 58 F (FEEL > R58 FLOW): the way up opens 30 ticks after her end (90 OFF)
		# R58F end
			_open_exit()  # the way up opens; leaving by it (or the fallback) goes on with the route (on_done, or SnowPass.to_join after a death reload)
	elif _boss_seen and not entrance_on and (boss == null or not is_instance_valid(boss) or StringName(str(boss.get(&"state"))) in [&"kill", &"spare", &"done"]):
		_over_f = 0  # her end without a fight_over (freed, or a state that ends it): the way up opens all the same
		log.append("boss_gone")
	if not _boss_seen and boss != null and is_instance_valid(boss):
		_boss_seen = true
	_exit_tick()
	if _dead_f >= 0:
		_dead_f += 1
		# R59F begin
		if _dead_f == R58Flow.restart_f(RESTART_F) - ChainVeil.R59_CLOSE_F and not Bridge.playing:  # Run 59 F (N12): the ink comes down over the 16 ticks before the reload (the reload's tick unchanged); FEEL > R59 FADES OFF: nothing
			ChainVeil.fade_then(get_tree(), Callable(), ChainVeil.R59_RETRY_OPEN_F)
		# R59F end
		# R58F begin
		if _dead_f >= R58Flow.restart_f(RESTART_F) and not Bridge.playing:  # R58F: 60 ticks with FEEL > R58 FLOW (R58Flow), 110 OFF
		# R58F end
			resume_phase = phase
			resume_cp = phase
			_from_death = true
			GameState.door_arrival = &""
			get_tree().reload_current_scene.call_deferred()


## The highest segment whose footing he has stood on (his checkpoint).
func _reach_tick() -> void:
	if hero == null or not hero.is_on_floor():
		return
	var y: float = hero.global_position.y
	for n: int in [3, 2]:
		if n > reached and n <= phase and y <= float(_seg(n).get("reach_y", 0)) + 0.5:  # never past the fight's own segment (a rib stub in phase 2 is not the crown yet)
			reached = n
			log.append("reached:%d" % n)
			if boss != null:
				cam.set_boss_focus(boss, 0.4)  # the floor hold starts again from here (PixelCamera's boss base)
			break


func _collapse_tick() -> void:
	for cid: String in _auto_left.keys():
		_auto_left[cid] -= 1
		if _auto_left[cid] <= 0:
			_auto_left.erase(cid)
			collapse(cid)
	for cid: String in telegraph.keys():
		var c: Dictionary = (d.get("collapses", {}) as Dictionary).get(cid, {}) as Dictionary
		telegraph[cid] += 1
		_warn_tick(cid, c, telegraph[cid])
		if telegraph[cid] >= int(c.get("telegraph_f", 90)) and not _held_by_hook(cid):
			telegraph.erase(cid)
			_break(cid, false)
	if stage != null and not telegraph.is_empty():
		stage.queue_redraw()


## The warning, seen and felt: ice chips fall from the cracks every 6 ticks, a 1 px tremor every 30 (the stand-in draws the cracks growing / the planks shivering).
func _warn_tick(cid: String, c: Dictionary, t: int) -> void:
	if debris != null and t % 6 == 0:
		for r: Rect2 in _collapse_rects(c):
			debris.chip(Vector2(r.position.x + float((t * 37) % maxi(int(r.size.x), 1)), r.end.y))
		for ch: Variant in (d.get("chains", []) as Array):
			var chd: Dictionary = ch as Dictionary
			if String(chd.get("falls", "")) == cid:
				debris.chip(Vector2(float(chd["x"]) + float((t / 6) % 3 - 1) * 2.0, float(chd["top"]) + float((t * 13) % maxi(int(chd["bottom"]) - int(chd["top"]), 1))))
	if t % 30 == 1 and cam != null:
		cam.shake(1, 6)  # under the shake gate's 2 px floor on purpose: a tremor, not a blow
	for key: String in ["solids", "oneway"]:
		for id: Variant in (c.get(key, []) as Array):
			if kit.has(String(id)) and String(id) != "floor":
				kit[String(id)].position.y = (bodies[String(id)].get_meta(&"rect") as Rect2).position.y + float((t / 2) % 2)  # the shiver: 1 px


## The rects a collapse takes away.
func _collapse_rects(c: Dictionary) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for key: String in ["solids", "oneway"]:
		for id: Variant in (c.get(key, []) as Array):
			var b: StaticBody2D = bodies.get(String(id)) as StaticBody2D
			if b != null:
				out.append(b.get_meta(&"rect") as Rect2)
	return out


## True while his hook is in a piece this collapse takes away (the break waits for him).
func _held_by_hook(cid: String) -> bool:
	if hero == null or hero.grapple == null or not hero.grapple.attached():
		return false
	var c: Dictionary = (d.get("collapses", {}) as Dictionary).get(cid, {}) as Dictionary
	for key: String in ["solids", "oneway"]:
		for id: Variant in (c.get(key, []) as Array):
			if bodies.get(String(id)) != null and hero.grapple.anchor_body == bodies[String(id)]:
				return true
	return false


func _break(cid: String, instant: bool) -> void:
	if broken.has(cid):
		return
	broken[cid] = true
	var c: Dictionary = (d.get("collapses", {}) as Dictionary).get(cid, {}) as Dictionary
	for key: String in ["solids", "oneway"]:
		for id: Variant in (c.get(key, []) as Array):
			var b: StaticBody2D = bodies.get(String(id)) as StaticBody2D
			if b != null:
				for ch: Node in b.get_children():
					if ch is CollisionShape2D:
						(ch as CollisionShape2D).set_deferred(&"disabled", true)
				b.set_meta(&"broken", true)
				if kit.has(String(id)):
					kit[String(id)].visible = false  # the debris takes over from the drawing
	for id: String in rings.keys():
		var rd_: Dictionary = (d.get("rings", {}) as Dictionary).get(id, {}) as Dictionary
		if String(rd_.get("out", "")) == cid:
			if instant:
				rings[id].set_instant(false)
			elif not _ring_held(rings[id]):
				rings[id].crack_out(int(d.get("crack_out_f", 20)))
		if String(rd_.get("swing", "")) == cid:
			swinging = true
			rings[id].pivot = _v((d.get("swing", {}) as Dictionary).get("pivot", [384, 24]))
	for bz: Brazier46 in braziers:
		if bz.breaks == cid and bz.visible:
			bz.visible = false  # its footing fell: it falls with it, its pool goes out
			if not instant and debris != null:
				debris.drop(Rect2(bz.position.x - 13.0, bz.position.y - 25.0, 27.0, 25.0), &"plank")
	if not instant and debris != null:
		for r: Rect2 in _collapse_rects(c):
			debris.drop(r, &"ice" if c.has("solids") else &"plank")
		for ch: Variant in (d.get("chains", []) as Array):
			var chd: Dictionary = ch as Dictionary
			if String(chd.get("falls", "")) == cid:
				debris.drop(Rect2(float(chd["x"]), float(chd["top"]), 2.0, float(chd["bottom"]) - float(chd["top"])), &"chain")
		if cam != null:
			cam.shake(3, 16)
	var cp_after: int = int(c.get("cp_after", 0))
	if cp_after > 0 and hero != null:
		_safe_cp = maxi(_safe_cp, cp_after)
		hero.last_safe_pos = checkpoint(maxi(cp_after, reached))  # his ground is gone: a fall puts him back at the next checkpoint
	if stage != null:
		stage.queue_redraw()
	log.append("break:" + cid)
	collapsed.emit(StringName(cid))


func _ring_held(r: Ring46) -> bool:
	return hero != null and hero.grapple != null and hero.grapple.attached() and hero.grapple.anchor_node == r


## The snapped chain's ring swings from its pivot: whole-pixel positions on a pendulum (the hook follows a moving ring).
func _swing_tick() -> void:
	if not swinging:
		return
	swing_t += 1
	var sw: Dictionary = d.get("swing", {}) as Dictionary
	var pv: Vector2 = _v(sw.get("pivot", [384, 24]))
	var longest: float = 1.0
	for id0: String in rings.keys():
		var r0: Dictionary = (d.get("rings", {}) as Dictionary).get(id0, {}) as Dictionary
		if r0.has("swing"):
			longest = maxf(longest, _v(r0["at"]).distance_to(pv))
	# one chain, one angle: the lowest ring swings `amp_px` to each side, the ones above it in proportion
	var ang: float = asin(clampf(float(sw.get("amp_px", 140)) / longest, 0.0, 1.0)) * sin(TAU * float(swing_t) / float(sw.get("period_f", 240)))
	for id: String in rings.keys():
		var rd_: Dictionary = (d.get("rings", {}) as Dictionary).get(id, {}) as Dictionary
		if not rd_.has("swing"):
			continue
		var length: float = _v(rd_["at"]).distance_to(pv)
		rings[id].global_position = Vector2(roundf(pv.x + length * sin(ang)), roundf(pv.y + length * cos(ang)))


func _spur_tick() -> void:
	for i: int in range(spurs.size() - 1, -1, -1):
		var s: Dictionary = spurs[i]
		s["left"] = int(s["left"]) - 1
		var r: Ring46 = s["ring"] as Ring46
		if int(s["left"]) == int(d.get("crack_out_f", 20)) and not _ring_held(r):
			r.crack_out(int(d.get("crack_out_f", 20)))
		if int(s["left"]) <= 0 and not _ring_held(r):
			r.queue_free()
			spurs.remove_at(i)


## The camera's window: the reached segment's, its top opened to the phase's at once, its bottom rising <= cam_step px a tick (never faster than his pull).
func _camera_tick() -> void:
	if entrance_on or cam == null:
		return
	var goal: Rect2 = segment_rect(reached)
	var ph: Rect2 = segment_rect(phase)
	var top: float = minf(goal.position.y, ph.position.y)
	if hero != null:
		top = minf(top, hero.global_position.y - 260.0)  # he climbs above the segment: the window's top follows him (room for his jump over his head)
		var near: bool = boss != null and is_instance_valid(boss) and boss.global_position.distance_to(hero.global_position) < 420.0
		if near:
			top = minf(top, boss.global_position.y - 200.0)  # and her, while she is near him (a wall launch, a climb): never cut at the top edge
		# framing her body too while they share a screen's height, or while she is under / over him within 200 px across (the lead, 09:55: in phase 3
		# she sat half cut at the bottom edge while he hung above: her head and front paws, her tell, must read). The hard band (base_hard_px) keeps
		# him within 32-68 % whatever her frame asks; far apart across (another storey, the other wall) her frame is off
		cam.frame_boss_y = near and (absf(boss.global_position.y - hero.global_position.y) < 200.0 or absf(boss.global_position.x - hero.global_position.x) < 200.0)
	top = maxf(top, rect.position.y)
	var bottom: float = goal.end.y
	if cam.frame_boss_y:
		bottom = minf(maxf(bottom, boss.global_position.y + 40.0), rect.end.y)  # her feet inside the window when she is under him
	var step: float = float(d.get("cam_step", 6))
	var cur_top: float = _view.position.y
	var cur_bot: float = _view.end.y
	cur_top = top if top < cur_top else minf(cur_top + step, top)
	cur_bot = bottom if bottom > cur_bot else maxf(cur_bot - step, bottom)
	_view = Rect2(goal.position.x, cur_top, goal.size.x, maxf(cur_bot - cur_top, 360.0))
	if cam.room_rect != _view:
		cam.room_rect = _view
		_apply_limits()


func _apply_limits() -> void:
	cam.limit_left = int(cam.room_rect.position.x)
	cam.limit_top = int(cam.room_rect.position.y)
	cam.limit_right = int(cam.room_rect.end.x)
	cam.limit_bottom = int(cam.room_rect.end.y)


## The fall line of the segment he has reached (F's ride holds it off).
func _fall_tick() -> void:
	if hero == null:
		return
	if fall_hold_f > 0:
		fall_hold_f -= 1
		hero.kill_y = INF
		return
	hero.kill_y = float(_seg(reached).get("fall_y", 1840))
	# a broken footing is never "safe ground": the hero keeps the last spot he stood on, and a fall must not put him back over the hole
	if _safe_cp > reached and hero.last_safe_pos.y > checkpoint(_safe_cp).y + 4.0:
		hero.last_safe_pos = checkpoint(_safe_cp)
	# R63B begin: B2 (GG: "that hole that it creates has ice spikes that when you respawn from it takes damage"): with BOSSES > R63 FOREST + SNOW BOSS ON
	# the den's spiked pit owns its own fall (a fall costs 2 and CAN kill: Hero.take_hazard, K's; the far rim; 60 ticks of i-frames; no move at him)
	if R63BBoss.on():
		_r63_pit_tick()
	# R63B end


# R63B begin
## Run 63 lane B, B2: the den's phase-3 pit (the collapse named in data/bosses/r63_bosses.json rimefang.pit: the floors it takes away). Its spikes show from
## the collapse's first warning tick; once open, a fall below the segment's fall line costs `pit_damage` (2) through Hero.take_hazard(dmg, true): at
## <= 2 HP it kills (the death card / the den's retry); else he comes back on the rim FARTHER from Rimefang with `pit_iframes_f` (60) of i-frames
## after the blink, and Rimefang starts no move for `pit_quiet_f` (40) ticks. Nothing aims at him over the pit (R63BRime.hold_fire asks r63_over_pit).
var r63_spikes: Node2D = null
var r63_pit_log: Array[Dictionary] = []  ## tests / probes: {t, hp_before, hp_after, killed, rim}
var _r63_fall_cd: int = 0
var _r63_if_f: int = 0
var _r63_if_mine: bool = false


func _r63_pit_cfg() -> Dictionary:
	return R63BBoss.part("rimefang").get("pit", {}) as Dictionary


## The lead (04:00): "if a person-paced probe of 10 crossings fails more than 2, narrow the pit or add a mid ledge": ice ledges inside the pit at the
## rims' height (data rimefang.pit.ledges: [x, w] each), one-way, built when the pit opens; R63BPitSpikes draws them. Rimefang's own footing never uses them.
var r63_ledges: Array[Rect2] = []
var _r63_ledges_built: bool = false


func _r63_build_ledges() -> void:
	var pr: Rect2 = r63_pit_rect()
	for v: Variant in (_r63_pit_cfg().get("ledges", []) as Array):
		var a: Array = v as Array
		var rr: Rect2 = Rect2(float(a[0]), pr.position.y, float(a[1]), 12.0)
		var b: StaticBody2D = StaticBody2D.new()
		b.name = "R63BLedge%d" % r63_ledges.size()
		b.collision_layer = Actor.L_ONEWAY
		b.add_to_group(&"oneway")
		var cs: CollisionShape2D = CollisionShape2D.new()
		var sh: RectangleShape2D = RectangleShape2D.new()
		sh.size = rr.size
		cs.shape = sh
		cs.one_way_collision = true
		cs.position = rr.position + sh.size * 0.5
		b.add_child(cs)
		add_child(b)
		r63_ledges.append(rr)
	if r63_spikes != null:
		r63_spikes.queue_redraw()


## The pit's span (the union of the floors its collapse takes away), Rect2() when this room has none.
func r63_pit_rect() -> Rect2:
	var pc: Dictionary = _r63_pit_cfg()
	var out: Rect2 = Rect2()
	for id: Variant in (pc.get("floors", []) as Array):
		var b: StaticBody2D = bodies.get(String(id)) as StaticBody2D
		if b == null or not b.has_meta(&"rect"):
			continue
		var r: Rect2 = b.get_meta(&"rect") as Rect2
		out = r if out.size == Vector2.ZERO else out.merge(r)
	return out


func r63_pit_open() -> bool:
	return broken.has(String(_r63_pit_cfg().get("collapse", "crown"))) and r63_pit_rect().size.x > 0.0


func r63_pit_warned() -> bool:
	var cid: String = String(_r63_pit_cfg().get("collapse", "crown"))
	return broken.has(cid) or telegraph.has(cid)


## True when `p` is over the open pit (the den's R3: nothing is thrown at him there).
func r63_over_pit(p: Vector2) -> bool:
	if not R63BBoss.on() or not r63_pit_open():
		return false
	var pr: Rect2 = r63_pit_rect()
	return p.x > pr.position.x and p.x < pr.end.x and (hero == null or not hero.is_on_floor())


func _r63_pit_tick() -> void:
	if r63_spikes == null and r63_pit_rect().size.x > 0.0:
		r63_spikes = R63BPitSpikes.new()
		r63_spikes.name = "R63BPitSpikes"
		r63_spikes.set(&"arena", self)
		add_child(r63_spikes)
	if r63_spikes != null:
		r63_spikes.visible = r63_pit_warned()
	if _r63_if_f > 0:
		_r63_if_f -= 1
		hero.extra_iframes = true
		_r63_if_mine = true
	elif _r63_if_mine:
		hero.extra_iframes = false
		_r63_if_mine = false
	if _r63_fall_cd > 0:
		_r63_fall_cd -= 1
	if not r63_pit_open():
		return
	if not _r63_ledges_built:
		_r63_ledges_built = true
		_r63_build_ledges()
	var fall_y: float = float(_seg(reached).get("fall_y", 1840))
	hero.kill_y = INF  # the pit owns the fall while it is open
	if hero.global_position.y <= fall_y or _r63_fall_cd > 0:
		return
	var pc: Dictionary = _r63_pit_cfg()
	var pr: Rect2 = r63_pit_rect()
	var bx: float = (boss.get(&"_pos") as Vector2).x if boss != null and is_instance_valid(boss) and boss.get(&"_pos") is Vector2 else (pr.position.x + pr.end.x) * 0.5
	var left: Vector2 = Vector2(pr.position.x - float(pc.get("rim_in_px", 28)), pr.position.y)
	var right: Vector2 = Vector2(pr.end.x + float(pc.get("rim_in_px", 28)), pr.position.y)
	var rim: Vector2 = left if absf(left.x - bx) > absf(right.x - bx) else right
	hero.last_safe_pos = rim
	var hp0: int = hero.hp
	var killed: bool = false
	var dmg: int = int(R63BBoss.part("rimefang").get("pit_damage", 2))
	if hero.has_method(&"take_hazard"):
		if not F2Tunables.get_b(CheatsPage.GOD, false):
			hero.hurt_iframes = false  # the critic's R1: a knocked-in or dashing fall still costs its 2 (only god mode never dies)
			hero.dash_iframes = false
		killed = bool(hero.call(&"take_hazard", dmg, true))
	else:
		hero.call(&"_hazard_hit")  # K's method not merged: today's hazard (never kills)
	_r63_fall_cd = 30
	if not killed:
		_r63_if_f = int(hero.tuning.hazard_freeze_f) + int(pc.get("iframes_f", 60))
		if boss != null and is_instance_valid(boss) and boss.get(&"r63_quiet_until") != null:
			boss.set(&"r63_quiet_until", int(boss.get(&"tick")) + int(hero.tuning.hazard_freeze_f) + int(pc.get("quiet_f", 40)))
	r63_pit_log.append({"t": _t, "hp_before": hp0, "hp_after": hero.hp, "killed": killed, "rim": rim})
	log.append("r63_pit:%s" % ("killed" if killed else "rim"))
# R63B end


# ------------------------------------------------------------------ the walk's hook (tools/bots/walk_snow.gd calls bot_tick every tick in this room)
const CLIMB_BOT: String = "res://tools/r46r/climb_bot.gd"
const FIGHT_BOT: String = "res://tools/r37/e_bot.gd"  ## Run 45's walk's rough fight bot, for Run 45's body
const FIGHT_BOT_R46: String = "res://tools/r46f/precision_bot.gd"  ## F's precision bot (reads the screen), for F's fight
var _walk_bot: Node = null
var _climber: Node = null
var _bt: int = 0
var _still_pos: Vector2 = Vector2.INF
var _still_f: int = 0
var _jump_release_f: int = 0
var _ending_keys_freed: bool = false


## The walk (god mode, DAMAGE x10) plays the shaft like a person: it watches the entrance, fights with the rough bot while he stands in the fight's segment,
## climbs with the climber when the fight has gone up (assists counted), and after the end walks to and fro until the road goes on.
func bot_tick(_a: Variant = null, _b: Variant = null) -> void:
	_bt += 1
	if _jump_release_f > 0:
		_jump_release_f -= 1
		if _jump_release_f == 0:
			Input.action_release(&"jump")
	if hero == null or not is_instance_valid(hero) or entrance_on:
		return
	if _climber == null:
		_climber = (load(CLIMB_BOT) as GDScript).new() as Node
		_climber.name = "ClimbBot"
		add_child(_climber)
		_climber.call(&"setup", self, hero)
	var over: bool = boss == null or not is_instance_valid(boss) or StringName(str(boss.get(&"state"))) in [&"kill", &"spare", &"done"]
	if over:
		_fight_bot_off()
		if not _ending_keys_freed:
			_ending_keys_freed = true  # anything the plea's walk (or a bot) left held on the global Input goes up: a held move_left under the climber's move_right stood him still
			for a: StringName in [&"move_left", &"move_right", &"attack_a", &"jump", &"grapple", &"dash"]:
				Input.action_release(a)
		if exit_open and not exit_taken:
			# R61B begin
			if has_method(&"r61b_bot_out") and bool(call(&"r61b_bot_out")):
				return  # Run 61 B (N21, the den with WORLD > R61 ROUTE): out through the near broken wall, as a person
			# R61B end
# R54 begin

			if R54Scope.boss_fixes() and has_method(&"r54_exit_route"):
				_climber.call(&"begin", int(call(&"r54_exit_route", mini(reached + 1, 4))))  # the den: the way out from where the fight ended (S3 / C4)
				_climber.call(&"tick")
				return

# R54 end
			_climber.call(&"begin", mini(reached + 1, 4))  # up the shaft and out through the crown's roof, like a person
			_climber.call(&"tick")
		return  # before the roof opens he watches her end (the walk's context waits)
	if StringName(str(boss.get(&"state"))) == &"plea":
		_fight_bot_off()  # her plea: the walk takes the KILL choice as Run 45's walk did (walk up to her, strike); F's bot does not answer a plea
		var bx: float = boss.global_position.x - 40.0 * signf(boss.global_position.x - hero.global_position.x)
		var right: bool = bx > hero.global_position.x + 6.0
		var left: bool = bx < hero.global_position.x - 6.0
		Input.action_release(&"move_left" if right else &"move_right")
		if right or left:
			Input.action_press(&"move_right" if right else &"move_left")
		else:
			Input.action_release(&"move_left")
			Input.action_release(&"move_right")
			if _bt % 20 == 0:
				Input.action_press(&"attack_a")
			elif _bt % 20 == 3:
				Input.action_release(&"attack_a")
		return
	if phase > reached:
		_fight_bot_off()
		_climber.call(&"begin", phase)
		_climber.call(&"tick")
		return
	if _walk_bot == null:
		var path: String = FIGHT_BOT_R46 if (boss is RimefangR46 and ResourceLoader.exists(FIGHT_BOT_R46)) else FIGHT_BOT  # F's precision bot for F's fight (by path: Run 23 lesson 4)
		if ResourceLoader.exists(path):
			_walk_bot = (load(path) as GDScript).new() as Node
			_walk_bot.name = "WalkBot"
			add_child(_walk_bot)
			if path == FIGHT_BOT:
				_walk_bot.set(&"person", true)
			_walk_bot.call(&"setup", hero, boss, 46)
	if _walk_bot == null:
		return
	_walk_bot.process_mode = Node.PROCESS_MODE_INHERIT
	var hp: Vector2 = hero.global_position
	if hp.distance_to(_still_pos) > 6.0:
		_still_pos = hp
		_still_f = 0
	else:
		_still_f += 1
		if _still_f >= 80 and _walk_bot.has_method(&"_press"):  # a person fidgets: a hop every ~1.4 s of standing (the walk fails 3 s still)
			_walk_bot.call(&"_press", &"jump", 12)
			_walk_bot.call(&"_press", &"move_left" if hp.x > boss.global_position.x else &"move_right", 6)
			_still_f = 0
		elif _still_f >= 80:  # F's bot has no fidget: a person hanging still on a ring this long lets go with a jump (the walk fails 3 s still)
			Input.action_press(&"jump")
			_jump_release_f = 8
			_still_f = 0


func _fight_bot_off() -> void:
	if _walk_bot != null and is_instance_valid(_walk_bot) and _walk_bot.process_mode != Node.PROCESS_MODE_DISABLED:
		_walk_bot.call(&"release_all")
		_walk_bot.process_mode = Node.PROCESS_MODE_DISABLED


## The walk's stage name: snow:boss46:p<phase>, ":wait" while the entrance holds him.
func walk_context() -> String:
	var ending: bool = boss != null and is_instance_valid(boss) and StringName(str(boss.get(&"state"))) in [&"plea", &"kill", &"spare", &"done"] and not exit_open
	ending = ending or (_over_f >= 0 and not exit_open) or (exit_open and _exit_f < 180)  # her end, the beat before the roof opens, and 3 s after it (ring X frosts in, he turns to go)
	if boss != null and is_instance_valid(boss) and boss.has_method(&"brain_state") and StringName(str(boss.call(&"brain_state"))) == &"break":
		ending = true  # Run 46 lead (final walks): the BREAK is an authored interphase (she climbs, the floor waits for him to step off), not a stuck step
	return "snow:boss46:p%d%s" % [phase, ":wait" if entrance_on or ending else ""]  # her end (the plea, the death's held beat) holds him like a cutscene until the roof opens


# ------------------------------------------------------------------ helpers
## F's script is loaded by path (its class may not be merged yet): a static function it defines, by name.
static func _script_has(sc: Script, fn: String) -> bool:
	for m: Dictionary in sc.get_script_method_list():
		if String(m.get("name", "")) == fn:
			return true
	return false


func _seg(n: int) -> Dictionary:
	return (d.get("segments", {}) as Dictionary).get(str(clampi(n, 1, 3)), {}) as Dictionary


static func _v(a: Variant) -> Vector2:
	if a is Vector2:
		return a as Vector2
	var arr: Array = a as Array
	return Vector2(float(arr[0]), float(arr[1]))


func _exit_tree() -> void:
	if _walk_bot != null and is_instance_valid(_walk_bot):
		_walk_bot.call(&"release_all")
	if _climber != null and is_instance_valid(_climber):
		_climber.call(&"release_all")
	Input.action_release(&"move_left")  # bot_tick's to-and-fro walk holds these on the global Input; leaving lets go
	Input.action_release(&"move_right")
	Input.action_release(&"jump")
	Input.action_release(&"attack_a")
