class_name WardenEye
extends Node2D
## Run 42 lane E: THE WARDEN'S EYE, the Wasteland's boss, phase 1 (docs/goal28/BOSSES.md section 4, docs/goal42/ITER_E.md; data/bosses/wasteland_eye.json). A ribbed lens housing on the Fortress's
## mast, fed by a bleeding Ichor pipe: a hide-and-strike fight. Its searchlight shaft hunts him across the trench; where the light rests the guns follow. Cover (sandbag piles, two pits) breaks the
## shaft; the lens is shuttered except for the 120 ticks after he PARRIES the Lockdown Bolt back into it.
##   1 sweep   the shaft tracks him at <= 2 px/tick (run speed outruns it); lit 20 ticks = crimson, lit 30 = LOCK; 24 ticks later the wall guns fire along it: leave the shaft or break the line (cover, a pit)
##   2 mortar  three shells (marks from tick 8, hot from 20, 72 px apart, the first on his spot): step off the marks
##   3 pipe    two geysers burst out of the Ichor pipe (bulges mark them from tick 8): step off the bulges
##   4 drones  two kite drones leave the mast, each shows a solid line down to where it will drop a flare; shoot them or leave the line
##   5 cover   it fixes on a sandbag pile (the pile sags and smokes from tick 8) and blows it up on 44: leave that cover
##   6 bolt    PARRY: a heavy bolt, its tip glints GOLD (the only gold) from tick 22; parried it goes back into the lens: it overheats (the vent pose) 120 ticks, x2 and the only time it can be hurt
## At 1 HP the guns fall silent: STRIKE the lens = kill, HOLD INTERACT at the valve wheel = spare (BossChoice; no lines: the spare is the Eye turned to the sky, a calm amber beacon).
## Hooks (lane A's arena): setup(arena, hero), lamp_open(), begin_fight(), signal fight_ended(result) (&"killed" / &"spared"), set_done(result); `health`, `started`, `state` for the BossBar.

signal fight_started()
signal move_started(id: StringName)
signal fight_ended(result: StringName)
signal phase_changed(phase: int)

const DATA_PATH: String = "res://data/bosses/wasteland_eye.json"
const ARENA_PATH: String = "res://data/bosses/wasteland_arena.json"
const ARENA_FALLBACK: String = "res://data/bosses/wasteland_eye_arena_fallback.json"
const ART: String = "res://assets/bosses/wasteland/"
const KITE_SHEET: String = "res://assets/enemies/wl_kite/wl_kite.png"

const INK: Color = Color("12081a")
const RED_DARK: Color = Color("5a1e2e")
const RED_MID: Color = Color("b0203a")
const RED_LINE: Color = Color("e0314a")
const RED_HOT: Color = Color("ff5a5a")
const GOLD_MID: Color = Color("ffc934")
const GOLD_HOT: Color = Color("fff08a")
const SMOKE: Color = Color("4a4166")
const STEAM: Color = Color("b5b4d0")

static var _raw: Dictionary = {}
static var _arena_cache: Dictionary = {}

var hero: Hero = null
var _death: BossDeath = null  ## Run 45 B (F2 R45 BOSS DEATH ON): the lamp's death on the one system (freeze, every shot gone, the hero safe, three drawn poses, the dither into Ichor)
var _kill_over: bool = false
var _kill_freeze: int = 0
var health: Health = Health.new()
var hurtbox: Hurtbox = Hurtbox.new()
var body: Sprite2D = Sprite2D.new()
var visual: Node2D = Node2D.new()
var fx: Node2D = Node2D.new()  ## top level: everything drawn in world px
var shaft: WardenShaft = WardenShaft.new()
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var arena: Dictionary = {}
var arena_node: Node = null  ## lane A's scene: set_pile_state(id, state) when it has it

var started: bool = false
var state: StringName = &"dark"  ## dark, intro, ready, idle, move, overheat, choice, kill, spare, done
var state_f: int = 0
var tick: int = 0
var phase: int = 1
var move_id: StringName = &""
var last_move: StringName = &""
var mv: Dictionary = {}
var move_t: int = 0
var gap_f: int = 0
var overheat_f: int = 0
var since_bolt: int = 0
var opening_left: Array[StringName] = []
var forced_queue: Array[StringName] = []  ## tests
var move_log: Array[Dictionary] = []  ## {id, start, tell_f}
var result: StringName = &""
var hold_f: int = 0
var parries: int = 0
var overheats: int = 0
var hits_on_hero: int = 0
var last_hit_tick: int = -9999
var bolt: Bolt = null
var drones: Array[Drone] = []
var piles: Array[Dictionary] = []  ## {id, rect, state}
var solid_polys: Array[PackedVector2Array] = []
var lens: Vector2 = Vector2(960.0, 104.0)
var gun: Vector2 = Vector2(960.0, 120.0)
var floor_y: float = 336.0
var trench: Vector2 = Vector2(320.0, 1600.0)
var tex: Dictionary[String, Texture2D] = {}
var _marked: Array[Hurtbox] = []
var _gmarks: Array[Dictionary] = []  ## {x0, x1, y, hot}: solid ground lines this tick
var _lines: Array[Dictionary] = []  ## {a, b, c, w}: solid lines this tick
var _rects: Array[Dictionary] = []  ## {r, c}: solid fills this tick
var _bits: Array[Dictionary] = []  ## smoke / steam / glass / debris: {p, v, c, life, s}
var _tracers: Array[Dictionary] = []
var light_color: Color = Color("c07a36")  ## the lens lamp (group light_sources): dim amber at rest, crimson through a tell, hot orange overheated
var light_energy: float = 0.35
var light_radius_px: int = 48
var _kite_tex: Texture2D = null
var _hot_tex: Texture2D = null
const SAG_PX: float = 30.0  ## an overheated lamp sags on its mount: the hurtbox and the drawing drop, so the gantry (not a jump) reaches it


# ------------------------------------------------------------------ data
static func data() -> Dictionary:
	if _raw.is_empty():
		_raw = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH)) as Dictionary
	return _raw


static func move_data(id: StringName) -> Dictionary:
	return (data()["moves"] as Dictionary).get(String(id), {}) as Dictionary


static func load_arena() -> Dictionary:
	if _arena_cache.is_empty():
		var p: String = ARENA_PATH if FileAccess.file_exists(ARENA_PATH) else ARENA_FALLBACK
		_arena_cache = JSON.parse_string(FileAccess.get_file_as_string(p)) as Dictionary
	return _arena_cache


static func reset_for_test() -> void:
	_raw = {}
	_arena_cache = {}


func max_hp() -> int:
	return int(data().get("max_hp", 100))


func hp_ratio() -> float:
	return float(health.hp) / float(maxi(1, health.max_hp))


# ------------------------------------------------------------------ setup
func _ready() -> void:
	add_to_group(&"bosses")
	add_to_group(&"warden_eye")
	add_to_group(&"light_sources")
	rng.seed = 42
	z_index = -1
	health.name = "Health"
	health.max_hp = max_hp()
	health.floor_hp = int(data().get("plea_hp", 1))
	add_child(health)
	health.hp = health.max_hp
	visual.name = "Visual"
	add_child(visual)
	body.name = "Body"
	body.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	visual.add_child(body)
	for n: String in ["dark", "idle", "tell", "hot", "sky"]:
		var p: String = ART + "eye_%s.png" % n
		if ResourceLoader.exists(p):
			tex[n] = load(p) as Texture2D
	if R43Soldiers.eye_motion_on():
		_load_motion()
	if ResourceLoader.exists(KITE_SHEET):
		var at: AtlasTexture = AtlasTexture.new()
		at.atlas = load(KITE_SHEET) as Texture2D
		at.region = Rect2(0, 0, 56, 64)
		_kite_tex = at
	fx.name = "Fx"
	fx.top_level = true
	fx.z_as_relative = false
	fx.z_index = 6
	fx.draw.connect(_draw_fx)
	add_child(fx)
	shaft.name = "Shaft"
	add_child(shaft)
	hurtbox.name = "Hurtbox"
	hurtbox.team = &"enemy"
	hurtbox.rect = Rect2(-48, -32, 96, 64)
	hurtbox.actor = self
	hurtbox.on_hit = _on_hit
	hurtbox.enabled = false
	add_child(hurtbox)
	if arena.is_empty():
		setup(load_arena(), null)
	_show_pose("dark")


## The arena dict is lane A's data/bosses/wasteland_arena.json (nothing here is typed in by hand).
func setup(a: Dictionary, h: Hero) -> void:
	arena = a
	hero = h
	var m: Dictionary = a.get("mast", {}) as Dictionary
	var lc: Array = m.get("lens_centre", [960, 104]) as Array
	lens = Vector2(float(lc[0]), float(lc[1]))
	var go: Array = m.get("gun_origin", [960, 120]) as Array
	gun = Vector2(float(go[0]), float(go[1]))
	floor_y = float(a.get("floor_y", 336.0))
	var tr: Array = a.get("trench", [320, 1600]) as Array
	trench = Vector2(float(tr[0]), float(tr[1]))
	piles.clear()
	for v: Variant in (a.get("cover_piles", []) as Array):
		var pd: Dictionary = v as Dictionary
		var xs: Array = pd.get("x", [0, 0]) as Array
		var top: float = float(pd.get("top_y", floor_y - 66.0))
		piles.append({"id": String(pd.get("id", "")), "rect": Rect2(float(xs[0]), top, float(xs[1]) - float(xs[0]), floor_y - top), "state": 0})
	_rebuild_solids()
	if is_inside_tree():
		global_position = lens
		hurtbox.rect = Rect2(-48, -32, 96, 64)


func _find_hero() -> void:
	if hero != null and is_instance_valid(hero):
		return
	var hs: Array[Node] = get_tree().get_nodes_in_group(&"hero")
	hero = hs[0] as Hero if not hs.is_empty() else null


# ------------------------------------------------------------------ geometry (rays against the arena's solids; a destroyed pile is not a solid any more)
func _poly_of(a: Array) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	for p: Variant in a:
		var pa: Array = p as Array
		out.append(Vector2(float(pa[0]), float(pa[1])))
	return out


func _rebuild_solids() -> void:
	solid_polys.clear()
	var sol: Dictionary = arena.get("solids", {}) as Dictionary
	var fl: Array = sol.get("floor", []) as Array
	if not fl.is_empty():
		solid_polys.append(_poly_of(fl))
	for pd: Dictionary in piles:
		if int(pd["state"]) < 2:
			var r: Rect2 = pd["rect"] as Rect2
			solid_polys.append(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]))


## The first stone along a -> b (b itself when the way is clear).
func ray_first(a: Vector2, b: Vector2) -> Vector2:
	var best: Vector2 = b
	var bd: float = a.distance_squared_to(b)
	for poly: PackedVector2Array in solid_polys:
		var n: int = poly.size()
		for i: int in n:
			var h: Variant = Geometry2D.segment_intersects_segment(a, b, poly[i], poly[(i + 1) % n])
			if h != null:
				var d: float = a.distance_squared_to(h as Vector2)
				if d < bd:
					bd = d
					best = h as Vector2
	return best


func floor_at(x: float) -> float:
	return ray_first(Vector2(x, lens.y), Vector2(x, 700.0)).y


func torso() -> Vector2:
	return hero.global_position + Vector2(0.0, -24.0) if hero != null else Vector2(trench.x, floor_y - 24.0)


func _clamp_x(x: float, pad: float = 30.0) -> float:
	return clampf(x, trench.x + pad, trench.y - pad)


func _pit_free(x: float) -> float:
	for p: Variant in (arena.get("pits", []) as Array):
		var xs: Array = (p as Dictionary).get("x", [0, 0]) as Array
		if x > float(xs[0]) - 14.0 and x < float(xs[1]) + 14.0:
			return float(xs[0]) - 20.0 if x - float(xs[0]) < float(xs[1]) - x else float(xs[1]) + 20.0
	return x


# ------------------------------------------------------------------ the fight's hooks
## The pan reached the mast: the lamp opens with a whole-pixel clank.
func lamp_open() -> void:
	if state != &"dark":
		return
	state = &"intro"
	state_f = 0
	Events.camera_shake.emit(2, 8)


func begin_fight() -> void:
	if started:
		return
	_find_hero()
	if state == &"dark":
		state = &"ready"
	started = true
	state = &"idle"
	state_f = 0
	gap_f = int(data().get("first_gap_f", 90))
	for v: Variant in (data().get("opening_moves", []) as Array):
		opening_left.append(StringName(String(v)))
	hurtbox.enabled = true
	fight_started.emit()


## A re-entered arena after the fight (the road out): the Eye stands as the fight left it.
func set_done(res: StringName) -> void:
	result = res
	started = true
	state = &"done"
	hurtbox.enabled = false
	shaft.visible = res == &"spared"
	shaft.calm = res == &"spared"
	if res == &"spared":
		shaft.set_beam(lens, lens + Vector2(0.0, -320.0), 6)
	_show_pose("sky" if res == &"spared" else "hot")
	if res == &"killed" and BossDeath.on():
		body.visible = false  # it dissolved into Ichor: the mount is empty on re-entry


# ------------------------------------------------------------------ the tick
func _physics_process(_delta: float) -> void:
	_find_hero()
	tick += 1
	state_f += 1
	_gmarks.clear()
# R54 begin

	if R54Scope.boss_fixes():
		_r54_flare_marks()

# R54 end
	_lines.clear()
	_rects.clear()
	match state:
		&"dark":
			pass
		&"intro":
			_show_pose("dark" if (state_f / 6) % 2 == 0 and state_f < 30 else ("tell" if state_f < 42 else "idle"))
			if state_f >= int(data().get("intro_f", 60)):
				state = &"ready"
				state_f = 0
		&"ready":
			_show_pose("idle")
		&"idle":
			_show_pose("idle")
			shaft.visible = false
			gap_f -= 1
			if gap_f <= 0:
				_begin_move(_pick_move())
		&"move":
			move_t += 1
			if _tick_move(move_t):
				_end_move()
		&"overheat":
			_tick_overheat()
		&"choice":
			_tick_choice()
		&"kill":
			_tick_kill()
		&"spare":
			_tick_spare()
		&"done":
			pass
	_lamp()
	_tick_bits()
	_tick_tracers()
	fx.queue_redraw()


func _lamp() -> void:
	match state:
		&"dark", &"done":
			light_energy = 0.0 if result != &"spared" else 0.5
			light_color = Color("e0a040")
		&"overheat", &"choice", &"kill":
			light_color = Color("e08a14")
			light_energy = 0.5
			if state == &"kill" and _death != null:
				light_energy = 0.55 * (1.0 - 0.5 * float(_death.pose_index()))  # the lamp goes out in steps with the poses
		&"move":
			light_color = RED_LINE
			light_energy = 0.9 if move_t >= 8 else 0.35
		_:
			light_color = Color("c07a36")
			light_energy = 0.35


## Run 43 E (F2 BOSSES > R43 EYE MOTION): the clips of assets/bosses/wasteland/eye_r43.png (idle 6, tell 8, hot 6; cell 128 x 96 centred on the housing), each frame an AtlasTexture of the sheet.
var _motion: Dictionary = {}
var _pose_name: String = ""
var _pose_f: int = 0


func _load_motion() -> void:
	var p: String = ART + "eye_r43.png"
	if not ResourceLoader.exists(p):
		return
	var sheet: Texture2D = load(p) as Texture2D
	var js: Variant = JSON.parse_string(FileAccess.get_file_as_string(ART + "eye_r43.json"))
	if sheet == null or not (js is Dictionary):
		return
	var cell: Array = (js as Dictionary).get("cell", [128, 96]) as Array
	var clips: Dictionary = (js as Dictionary).get("clips", {}) as Dictionary
	for k: Variant in clips.keys():
		var cd: Dictionary = clips[k] as Dictionary
		var arr: Array[Texture2D] = []
		for i: int in int(cd.get("frames", 1)):
			var at: AtlasTexture = AtlasTexture.new()
			at.atlas = sheet
			at.region = Rect2(float(i * int(cell[0])), float(int(cd.get("row", 0)) * int(cell[1])), float(cell[0]), float(cell[1]))
			arr.append(at)
		_motion[String(k)] = arr


## The overheat's steam (the lead, 21 Nov: single lilac dots at 1x): three clustered puffs a side, from the cage's shoulders. Each puff is a clump of three overlapping squares (4, 3, 3 px) that rises 26 px over 42 ticks,
## SHRINKS a step at a time and dims (light grey-dusk -> grey-dusk -> dusk) instead of breaking into dots; whole pixels, dimmer than danger, never white.
func _draw_steam() -> void:
	var cols: Array[Color] = [Color("9a96b0"), Color("7a7490"), Color("5c5870")]
	var clump: Array = [[0, 0, 4], [-3, 2, 3], [3, 1, 3]]  # offset x, offset y, size at birth
	for side: int in [-1, 1]:
		for i: int in 3:
			var age: int = (tick + i * 14 + (0 if side < 0 else 6)) % 42
			var k: float = float(age) / 42.0
			var cx: float = roundf(body.global_position.x + float(side) * (26.0 + k * 6.0))
			var cy: float = roundf(body.global_position.y - 12.0 - k * 26.0)
			var c: Color = cols[0 if k < 0.4 else (1 if k < 0.75 else 2)]
			var shrink: int = 0 if k < 0.5 else (1 if k < 0.8 else 2)
			for part: Variant in clump:
				var pa: Array = part as Array
				var sz: int = maxi(2, int(pa[2]) - shrink)
				fx.draw_rect(Rect2(Vector2(cx + float(int(pa[0])), cy + float(int(pa[1]))), Vector2(sz, sz)), c)


func _show_pose(p: String) -> void:
	if not _motion.is_empty() and _motion.has(p):
		if p != _pose_name:
			_pose_name = p
			_pose_f = 0
		var fr: Array = _motion[p] as Array
		var fi: int = 0
		match p:
			"tell":
				fi = mini(_pose_f / 4, fr.size() - 1)  # 8 drawings, 4 ticks each, the last held
			"idle":
				fi = (_pose_f / 10) % fr.size()
			_:
				fi = (_pose_f / 6) % fr.size()
		_pose_f += 1
		body.texture = fr[fi] as Texture2D
		body.centered = true
		return
	var t: Texture2D = tex.get(p) as Texture2D
	if t == null:
		t = tex.get("idle") as Texture2D
	body.texture = t
	body.centered = true


# ------------------------------------------------------------------ choosing a move (the fairness rules: never twice in a row, a bolt at least every bolt_every moves, volleys <= 40 % by weight)
func _pick_move() -> StringName:
	if not forced_queue.is_empty():
		return forced_queue.pop_front()
	if not opening_left.is_empty():
		return opening_left.pop_front()
	if since_bolt >= int(data().get("bolt_every", 4)) - 1 and last_move != &"bolt":
		return &"bolt"
	var ids: Array[StringName] = []
	var ws: Array[float] = []
	var tot: float = 0.0
	for k: String in (data()["moves"] as Dictionary).keys():
		var id: StringName = StringName(k)
		if id == last_move or (id == &"cover" and _cover_pick() < 0):
			continue
		ids.append(id)
		var w: float = float(move_data(id).get("weight", 1))
		ws.append(w)
		tot += w
	var r: float = rng.randf() * tot
	for i: int in ids.size():
		r -= ws[i]
		if r <= 0.0:
			return ids[i]
	return ids[ids.size() - 1]


func _begin_move(id: StringName) -> void:
	state = &"move"
	move_id = id
	move_t = 0
	mv = {}
	_marked.clear()
	var d: Dictionary = move_data(id)
	move_log.append({"id": id, "start": tick, "tell_f": int(d.get("tell_f", 30))})
	since_bolt = 0 if id == &"bolt" else since_bolt + 1
	last_move = id
	move_started.emit(id)


func _end_move() -> void:
	var rec: int = int(move_data(move_id).get("recover_f", 30))
	shaft.visible = false
	shaft.warn = false
	shaft.locked = false
	shaft.fire = false
	state = &"idle"
	state_f = 0
	gap_f = int(data().get("gap_f", 70)) + rec
	move_id = &""


func _tick_move(t: int) -> bool:
	match move_id:
		&"sweep":
			return _mv_sweep(t)
		&"mortar":
			return _mv_mortar(t)
		&"pipe":
			return _mv_pipe(t)
		&"drones":
			return _mv_drones(t)
		&"cover":
			return _mv_cover(t)
		&"bolt":
			return _mv_bolt(t)
	return true


# ------------------------------------------------------------------ hurting the hero (the shared rule: ForestHazards.hit_hero)
func _hit(rect: Rect2, gold: bool, dmg: int, knock: Vector2, shot: Node = null) -> bool:
	var source: Vector2 = rect.get_center()
	var kx: Vector2 = knock
	if hero != null and hero.global_position.x < source.x:
		kx.x = -absf(kx.x)
	var landed: bool = ForestHazards.hit_hero(get_tree(), rect, self, dmg, source, kx, _marked, gold, shot)
	if landed:
		hits_on_hero += 1
	return landed


# ------------------------------------------------------------------ 1 THE SWEEP (signature)
func _wedge_half(dist: float, d: Dictionary) -> float:
	return float(d.get("wedge_near", 3.0)) + dist * float(d.get("wedge_slope", 0.032))


## Is `p` in the shaft (the wedge round the lens -> aim line) with nothing in the way?
func lit(p: Vector2, aim: Vector2, d: Dictionary) -> bool:
	var dir: Vector2 = (aim - lens).normalized()
	var v: Vector2 = p - lens
	var along: float = v.dot(dir)
	if along < 24.0:
		return false
	var off: float = absf(v.cross(dir))
	if off > _wedge_half(along, d) + 6.0:
		return false
	return ray_first(lens, p).distance_to(p) < 6.0


func _mv_sweep(t: int) -> bool:
	var d: Dictionary = move_data(&"sweep")
	var tell_f: int = int(d.get("tell_f", 30))
	if t == 1:
		var s: float = -1.0 if torso().x > (trench.x + trench.y) * 0.5 else 1.0
		mv["aim"] = Vector2(_clamp_x(torso().x + s * 320.0, 10.0), floor_y - 6.0)
		mv["lit"] = 0
		mv["lock"] = -1
		mv["fired"] = false
	var aim: Vector2 = mv["aim"] as Vector2
	_show_pose("tell" if t < tell_f + 40 or int(mv["lock"]) >= 0 else "idle")
	if t >= 8:
		shaft.visible = true
	var lit_f: int = int(mv["lit"])
	var lock: int = int(mv["lock"])
	if t >= tell_f and lock < 0:
		var goal: Vector2 = torso()
		aim = aim.move_toward(goal, float(d.get("slew_px_tick", 2.0)))
		mv["aim"] = aim
		var dir: Vector2 = (aim - lens).normalized()
		if lit(torso(), lens + dir * 100.0, d):
			lit_f += 1
		else:
			lit_f = maxi(0, lit_f - 2)
		mv["lit"] = lit_f
		if lit_f >= int(d.get("lock_f", 30)):
			lock = 0
			mv["lock"] = 0
	elif lock >= 0:
		lock += 1
		mv["lock"] = lock
		if lock == int(d.get("fire_after_f", 24)):
			_sweep_fire(d, aim)
	# the shaft: from the lens along the aim line to the first stone
	var dir2: Vector2 = (aim - lens).normalized()
	var to: Vector2 = ray_first(lens, lens + dir2 * 1400.0)
	var ln: float = lens.distance_to(to)
	shaft.set_beam(lens, to, clampi(roundi(_wedge_half(ln, d)), 4, 44))
	shaft.warn = lit_f >= int(d.get("warn_f", 20)) and lock < 0
	shaft.locked = lock >= 0  # stays true through the guns' firing (lane L's landing pool stays crimson-low then)
	shaft.fire = bool(mv["fired"]) and lock < int(d.get("fire_after_f", 24)) + 12
	if lock >= 0 and lock > int(d.get("fire_after_f", 24)) + 12:
		return true
	return t >= tell_f + int(d.get("max_f", 480)) and lock < 0


func _sweep_fire(d: Dictionary, aim: Vector2) -> void:
	mv["fired"] = true
	var dir: Vector2 = (aim - lens).normalized()
	var ports: Array = arena.get("gun_ports", []) as Array
	var to: Vector2 = ray_first(lens, lens + dir * 1400.0)
	for p: Variant in ports:
		var pa: Array = p as Array
		_tracers.append({"a": Vector2(float(pa[0]), float(pa[1])), "b": to, "age": 0})
	Events.camera_shake.emit(2, 6)
	if lit(torso(), lens + dir * 100.0, d):
		_hit(Rect2(torso() - Vector2(3.0, 3.0), Vector2(6.0, 6.0)), false, int(d.get("damage", 1)), Vector2(160.0, -140.0))


# ------------------------------------------------------------------ 2 MORTAR LINE
func _mv_mortar(t: int) -> bool:
	var d: Dictionary = move_data(&"mortar")
	var tell_f: int = int(d.get("tell_f", 40))
	var launch_f: int = int(d.get("launch_f", 40))
	var flight_f: int = int(d.get("flight_f", 30))
	var mo: Dictionary = arena.get("mortar", {}) as Dictionary
	var launch_y: float = float(mo.get("launch_y", 210.0))
	if t == 1:
		var s: float = -1.0 if torso().x > (trench.x + trench.y) * 0.5 else 1.0
		var marks: Array[Dictionary] = []
		for i: int in int(d.get("count", 3)):
			var x: float = _clamp_x(torso().x + s * float(i) * float(d.get("spacing", 72)))
			marks.append({"x": x, "y": floor_at(x), "age": -1})
		mv["marks"] = marks
		mv["s"] = s
	_show_pose("tell" if t < tell_f + 10 else "idle")
	var marks2: Array = mv["marks"] as Array
	var bw: float = float(d.get("blast_w", 28))
	for m: Dictionary in marks2:
		var age: int = int(m["age"])
		if age < 0 and t >= int(d.get("mark_from", 8)) and t < launch_f + flight_f:
			_gmarks.append({"x0": float(m["x"]) - bw * 0.5, "x1": float(m["x"]) + bw * 0.5, "y": float(m["y"]), "hot": t >= int(d.get("hot_from", 20))})
	if t == launch_f:
		for m2: Dictionary in marks2:
			m2["age"] = 0
	for m3: Dictionary in marks2:
		var a: int = int(m3["age"])
		if a < 0:
			continue
		m3["age"] = a + 1
		a += 1
		var end: Vector2 = Vector2(float(m3["x"]), float(m3["y"]))
		var start: Vector2 = Vector2(end.x - float(mv["s"]) * 150.0, launch_y)
		if a <= flight_f:
			var k: float = float(a) / float(flight_f)
			var p: Vector2 = start.lerp(end, k)
			p.y -= 120.0 * 4.0 * k * (1.0 - k)
			_lines.append({"a": p - (end - start).normalized() * 14.0, "b": p, "c": RED_LINE, "w": 5})
			_lines.append({"a": p - (end - start).normalized() * 9.0, "b": p, "c": RED_HOT, "w": 3})
			_rects.append({"r": Rect2(p - Vector2(3, 3), Vector2(6, 6)), "c": Color("ffc8d0")})
		elif a <= flight_f + int(d.get("blast_f", 8)):
			var br: Rect2 = Rect2(end.x - bw * 0.5, end.y - float(d.get("blast_h", 44)), bw, float(d.get("blast_h", 44)))
			_rects.append({"r": br, "c": RED_LINE})
			_rects.append({"r": Rect2(br.position + Vector2(5, 4), br.size - Vector2(10, 4)), "c": RED_HOT})
			_hit(br, false, int(d.get("damage", 1)), Vector2(150.0, -130.0))
		elif a <= flight_f + int(d.get("blast_f", 8)) + 20:
			_rects.append({"r": Rect2(end.x - bw * 0.5 - 2, end.y - 3, bw + 4, 3), "c": RED_DARK})
	return t >= launch_f + flight_f + int(d.get("blast_f", 8)) + 12


# ------------------------------------------------------------------ 3 PIPE BURST
func _mv_pipe(t: int) -> bool:
	var d: Dictionary = move_data(&"pipe")
	var tell_f: int = int(d.get("burst_f", d.get("tell_f", 36)))  ## the bulges swell for burst_f ticks (the pose's own tell is tell_f; a dodge of 36 px takes ~14 ticks: a first-timer who reads at tick 34 still makes it)
	var len_f: int = int(d.get("burst_len_f", 40))
	if t == 1:
		var s: float = -1.0 if torso().x > (trench.x + trench.y) * 0.5 else 1.0
		var xs: Array[float] = [_pit_free(_clamp_x(torso().x)), _pit_free(_clamp_x(torso().x + s * float(d.get("spread", 150))))]
		mv["xs"] = xs
		mv["w"] = float(d.get("width", 40))
	_show_pose("tell" if t < tell_f else "idle")
	var xs2: Array = mv["xs"] as Array
	var w: float = float(mv["w"])
	var pipe: Dictionary = arena.get("pipe", {}) as Dictionary
	var py: Array = pipe.get("y", [floor_y - 28.0, floor_y - 4.0]) as Array
	for xv: Variant in xs2:
		var x: float = float(xv)
		if t >= int(d.get("mark_from", 8)) and t < tell_f:
			var hot: bool = t >= int(d.get("hot_from", 20))
			_gmarks.append({"x0": x - w * 0.5, "x1": x + w * 0.5, "y": floor_y, "hot": hot})
			# the bulge: crimson seams on the pipe, swelling
			var sw: int = 4 + (t - 8) / 6
			_rects.append({"r": Rect2(x - w * 0.5, float(py[0]) - float(sw), w, 3), "c": RED_HOT if hot else RED_LINE})
			_rects.append({"r": Rect2(x - w * 0.5, float(py[0]) - float(sw) + 3, w, float(py[1]) - float(py[0]) + float(sw) - 2), "c": RED_DARK})
		elif t >= tell_f and t < tell_f + len_f:
			var h: float = float(d.get("height", 96))
			var k: int = t - tell_f
			var hh: float = h * minf(1.0, float(k + 3) / 8.0) * (1.0 if k < len_f - 8 else float(len_f - k) / 8.0)
			for i: int in int(w / 4.0):
				var jitter: float = float((i * 7 + k * 3) % 5) * 3.0
				_rects.append({"r": Rect2(x - w * 0.5 + float(i) * 4.0, floor_y - hh + jitter, 4, hh - jitter), "c": RED_LINE if i % 2 == 0 else RED_MID})
			_rects.append({"r": Rect2(x - 6, floor_y - hh * 0.8, 12, hh * 0.8), "c": RED_HOT})
			if k % 12 == 0:
				_marked.clear()  # a column that stays hurts again every 12 ticks
			_hit(Rect2(x - w * 0.5, floor_y - h, w, h), false, int(d.get("damage", 1)), Vector2(140.0, -150.0))
	return t >= tell_f + len_f + 6


# ------------------------------------------------------------------ 4 DRONE FLIGHT
func _mv_drones(t: int) -> bool:
	var d: Dictionary = move_data(&"drones")
	var tell_f: int = int(d.get("tell_f", 30))
	if t == 1:
		drones.clear()
		var s: float = -1.0 if torso().x > (trench.x + trench.y) * 0.5 else 1.0
		var bays: Array = (arena.get("mast", {}) as Dictionary).get("drone_bays", [[900, 100], [1020, 100]]) as Array
		var targets: Array[float] = [_clamp_x(torso().x), _clamp_x(torso().x + s * float(d.get("spread", 120)))]
		for i: int in 2:
			var ba: Array = bays[i] as Array
			var dr: Drone = Drone.new()
			dr.eye = self
			dr.a = Vector2(float(ba[0]), float(ba[1]))
			dr.b = Vector2(targets[i], float(d.get("fly_y", 132)))
			dr.fly_f = tell_f
			dr.off_f = int(d.get("off_f", 40))
			dr.tex = _kite_tex
			dr.name = "Drone%d" % i
			add_child(dr)
			dr.top_level = true
			dr.global_position = dr.a
			drones.append(dr)
	_show_pose("tell" if t < tell_f else "idle")
	for dr2: Drone in _live_drones():
		if dr2.dead or dr2.age > dr2.fly_f:
			continue
		if t >= int(d.get("mark_from", 8)):
			var gx: float = dr2.b.x
			var gy: float = floor_at(gx)
			_lines.append({"a": Vector2(gx, dr2.b.y + 16.0), "b": Vector2(gx, gy), "c": RED_HOT if t >= 20 else RED_LINE, "w": 1})
			_gmarks.append({"x0": gx - 12.0, "x1": gx + 12.0, "y": gy, "hot": t >= 20})
	if t == tell_f:
		for dr3: Drone in _live_drones():
			if not dr3.dead:
				dr3.drop_flare()
	var alive: bool = false
	for dr4: Drone in _live_drones():
		if not dr4.dead:
			alive = true
	return t >= tell_f + int(d.get("off_f", 40)) + 4 or (not alive and t > tell_f)


## The drones still standing (a shot one frees itself).
func _live_drones() -> Array[Drone]:
	var out: Array[Drone] = []
	for dv: Variant in drones:
		if is_instance_valid(dv):
			out.append(dv as Drone)
	return out


# ------------------------------------------------------------------ 5 COVER BREAKER
func _cover_pick() -> int:
	if hero == null:
		return -1
	var d: Dictionary = move_data(&"cover")
	var best: int = -1
	var bd: float = float(d.get("range_px", 320))
	for i: int in piles.size():
		if int(piles[i]["state"]) >= 2:
			continue
		var r: Rect2 = piles[i]["rect"] as Rect2
		var dd: float = absf(r.get_center().x - hero.global_position.x)
		if dd < bd:
			bd = dd
			best = i
	return best


func _set_pile(i: int, s: int) -> void:
	piles[i]["state"] = s
	_rebuild_solids()
	if arena_node != null and is_instance_valid(arena_node) and arena_node.has_method(&"set_pile_state"):
		arena_node.call(&"set_pile_state", String(piles[i]["id"]), s)


func _mv_cover(t: int) -> bool:
	var d: Dictionary = move_data(&"cover")
	var tell_f: int = int(d.get("tell_f", 44))
	if t == 1:
		mv["pile"] = _cover_pick()
	var i: int = int(mv["pile"])
	if i < 0:
		return true
	var r: Rect2 = piles[i]["rect"] as Rect2
	_show_pose("tell" if t < tell_f else "idle")
	if t >= int(d.get("sag_from", 8)) and t < tell_f:
		if t == int(d.get("sag_from", 8)):
			_set_pile(i, 1)
		_gmarks.append({"x0": r.position.x, "x1": r.end.x, "y": r.position.y, "hot": t >= 20})
		if t % 4 == 0:
			_bit(Vector2(r.position.x + rng.randf() * r.size.x, r.position.y), Vector2(rng.randf_range(-0.2, 0.2), rng.randf_range(-0.7, -0.3)), SMOKE, 30, Vector2(2, 2))
	if t >= tell_f - 8 and t < tell_f:  # the heavy shot: a thick crimson line from the mast gun to the pile
		var k: float = float(t - (tell_f - 8)) / 8.0
		var tip: Vector2 = gun.lerp(r.position + Vector2(r.size.x * 0.5, 0.0), k)
		_lines.append({"a": tip - (r.position - gun).normalized() * 18.0, "b": tip, "c": RED_HOT, "w": 4})
	if t == tell_f:
		_set_pile(i, 2)
		var br: Rect2 = Rect2(r.position.x - float(d.get("blast_pad", 28)), r.position.y - float(d.get("blast_h", 70)) + 40.0, r.size.x + float(d.get("blast_pad", 28)) * 2.0, float(d.get("blast_h", 70)))
		_hit(br, false, int(d.get("damage", 1)), Vector2(170.0, -140.0))
		Events.camera_shake.emit(2, 6)
		for k2: int in 14:
			_bit(Vector2(r.position.x + rng.randf() * r.size.x, r.position.y + 6.0), Vector2(rng.randf_range(-1.6, 1.6), rng.randf_range(-2.4, -0.6)), SMOKE if k2 % 2 == 0 else RED_MID, 26, Vector2(3, 3))
	if t > tell_f and t < tell_f + 8:
		_rects.append({"r": Rect2(r.position.x - 10.0, r.position.y - 30.0, r.size.x + 20.0, 36), "c": RED_MID})
	return t >= tell_f + 12


# ------------------------------------------------------------------ 6 THE LOCKDOWN BOLT (PARRY)
func _mv_bolt(t: int) -> bool:
	var d: Dictionary = move_data(&"bolt")
	var tell_f: int = int(d.get("tell_f", 36))
	_show_pose("tell" if t < tell_f else "idle")
	if t >= int(d.get("gold_from", 22)) and t < tell_f:  # the only gold on the field: the muzzle's glint, the bolt's tip to come
		_rects.append({"r": Rect2(gun.x - 4, gun.y + 4, 9, 9), "c": INK})
		_rects.append({"r": Rect2(gun.x - 3, gun.y + 5, 7, 7), "c": GOLD_MID})
		_rects.append({"r": Rect2(gun.x - 1, gun.y + 7, 3, 3), "c": GOLD_HOT})
	elif t >= 8 and t < int(d.get("gold_from", 22)):
		_rects.append({"r": Rect2(gun.x - 3, gun.y + 5, 7, 7), "c": RED_MID})
	if t == tell_f:
		bolt = Bolt.new()
		bolt.eye = self
		bolt.name = "LockdownBolt"
		bolt.pos = gun + Vector2(0.0, 8.0)
		var to: Vector2 = torso()
		bolt.vel = (to - bolt.pos).normalized() * float(d.get("speed_px_tick", 4.4))
		bolt.damage = int(d.get("damage", 1))
		bolt.max_life = int(d.get("max_life_f", 300))
		add_child(bolt)
		bolt.top_level = true
		bolt.global_position = bolt.pos
	if t > tell_f:
		return bolt == null or not is_instance_valid(bolt)
	return false


## The bolt went back into the lens: the Eye overheats.
func on_bolt_returned() -> void:
	parries += 1
	var dealt: int = health.take(int(data().get("parry_damage", 8)))
	if dealt > 0:
		last_hit_tick = tick
	_begin_overheat()


func _set_sag(on: bool) -> void:
	visual.position = Vector2(0.0, SAG_PX if on else 0.0)
	hurtbox.position = Vector2(0.0, SAG_PX if on else 0.0)


func _begin_overheat() -> void:
	_set_sag(true)
	shaft.visible = false
	_clear_threats()
	state = &"overheat"
	state_f = 0
	overheat_f = int(data().get("overheat_f", 120))
	overheats += 1
	Events.camera_shake.emit(3, 8)
	for i: int in (0 if not _motion.is_empty() else 16):  # Run 43 E: the clustered puffs of _draw_steam replace this scatter of lilac squares while the clips are ON
		_bit(lens + Vector2(rng.randf_range(-40.0, 40.0), rng.randf_range(-28.0, -8.0)), Vector2(rng.randf_range(-0.5, 0.5), rng.randf_range(-1.2, -0.5)), STEAM, 40, Vector2(3, 3))
	if health.hp <= int(data().get("plea_hp", 1)):
		_begin_choice()


func _clear_threats() -> void:
	if bolt != null and is_instance_valid(bolt):
		bolt.queue_free()
	bolt = null
	for dr: Drone in _live_drones():
		dr.queue_free()
	drones.clear()
	_tracers.clear()
	for n: Node in get_tree().get_nodes_in_group(&"enemy_shots"):
		if n is KiteFlare:
			n.queue_free()


func _tick_overheat() -> void:
	_show_pose("hot")
	overheat_f -= 1
	if _motion.is_empty() and state_f % 5 == 0:  # Run 43 E: with the Eye's clips ON the clustered puffs of _draw_steam replace these scattered lilac bits
		_bit(lens + Vector2(rng.randf_range(-40.0, 40.0), -30.0), Vector2(rng.randf_range(-0.4, 0.4), rng.randf_range(-1.0, -0.5)), STEAM, 36, Vector2(3, 3))
	if overheat_f <= 0:
		_set_sag(false)
		state = &"idle"
		state_f = 0
		gap_f = int(data().get("after_overheat_gap_f", 90))


# ------------------------------------------------------------------ hits on the Eye
func _on_hit(info: HitInfo) -> bool:
	if state in [&"dark", &"intro", &"ready", &"kill", &"spare", &"done"]:
		return false
	if state == &"choice":
		_begin_kill()
		return true
	if state != &"overheat":
		# the lens is shuttered: a steel spark, nothing else (the lens is open only after a parry)
		FxSpawner.spawn_in(get_tree(), &"hit_spark", info.contact if info.contact != Vector2.ZERO else lens, 1, 0.0)
		return true
	var dealt: int = health.take(maxi(1, info.damage) * int(data().get("overheat_mult", 2)))
	if dealt > 0:
		last_hit_tick = tick
		if HitFeedback.on():
			HitFeedback.apply(get_tree(), self, info, {&"dealt": dealt, &"no_number": true})
	if health.hp <= int(data().get("plea_hp", 1)):
		_begin_choice()
	elif phase == 1 and hp_ratio() <= 0.5:
		phase = 2
		phase_changed.emit(2)
	return true


func feedback_weight() -> StringName:
	return &"boss"


func feedback_flash(tail: int, gold: bool) -> void:
	var r: HitReaction = HitReaction.of(self)
	r.max_flash_f = 2
	r.fill_f = 0
	r.flash(body, tail, gold)


func feedback_jitter_target() -> Node2D:
	return visual


func feedback_hurt_sound() -> StringName:
	return &"boss_hurt_worm"


# ------------------------------------------------------------------ the end: kill (strike the open lens) or spare (hold interact at the valve wheel)
func valve_pos() -> Vector2:
	var vw: Array = arena.get("valve_wheel", [1580, 308]) as Array
	return Vector2(float(vw[0]), float(vw[1]))


func _begin_choice() -> void:
	_set_sag(true)
	_clear_threats()
	shaft.visible = false
	# R61B begin
	if R61Scope.no_choice():
		_begin_kill()  # Run 61 B (N22, SNOW BOSS > R61 NO CHOICE): no choice state at all: its own death (the R57 WASTELAND BOSS OFF route)
		return
	# R61B end
	state = &"choice"
	state_f = 0
	hold_f = 0
	hurtbox.enabled = true


func _tick_choice() -> void:
	_show_pose("hot")
	hold_f = BossChoice.spare_tick(hero, valve_pos(), hold_f, data())
	if state_f % 8 == 0:
		_bit(lens + Vector2(rng.randf_range(-40.0, 40.0), -30.0), Vector2(rng.randf_range(-0.4, 0.4), rng.randf_range(-0.9, -0.4)), STEAM, 34, Vector2(2, 2))
	if BossChoice.spared(hold_f, data()):
		_begin_spare()


func _begin_kill() -> void:
	state = &"kill"
	state_f = 0
	hurtbox.enabled = false
	if BossDeath.on():
		_death = BossDeath.begin(self, &"warden_eye", hero)  # the freeze, the flash and the shake are its own; every hostile thing goes on this tick
		_death.control_returned.connect(_death_over)
		_kill_freeze = int(_death.cfg.get("freeze_f", 14))
		shaft.visible = false
		_show_pose("hot")  # the blow holds the overheat's flare
		body.modulate = Color.WHITE
		return
	Events.camera_shake.emit(4, 12)
	for i: int in 30:
		_bit(lens + Vector2(rng.randf_range(-44.0, 44.0), rng.randf_range(-30.0, 30.0)), Vector2(rng.randf_range(-2.4, 2.4), rng.randf_range(-3.0, -0.4)), Color("cfe4ee") if i % 3 == 0 else Color("766c98"), 50, Vector2(2, 2))


## BossDeath asks every boss to drop its own hostile leftovers on the killing blow.
func clear_hazards_for_death() -> void:
	_clear_threats()
	shaft.visible = false


func _exit_tree() -> void:
	if _death != null:
		_death.release()  # a freed room never leaves the hero locked


## The controls are back: the room hears the fight is over (once).
func _death_over() -> void:
	if _kill_over:
		return
	_kill_over = true
	result = &"killed"
	fight_ended.emit(&"killed")


## Run 45 B: the lamp never stays lit after 0 hp: the overheat's flare (hot), the lens calm and the housing dimming (idle), the lens OUT (dark): three drawn poses; then the dither eats the housing into Ichor.
func _tick_kill_r45() -> void:
	if _kill_freeze > 0:
		_kill_freeze -= 1
		return
	_death.tick()
	var pz: int = _death.pose_index()
	_show_pose("hot" if pz == 0 else ("idle" if pz == 1 else "dark"))
	body.modulate = Color.WHITE.lerp(Color(0.45, 0.42, 0.5), 0.0 if pz == 0 else (0.5 if pz == 1 else 1.0))
	if state_f % 6 == 0 and pz < 2:
		_bit(lens + Vector2(rng.randf_range(-36.0, 36.0), rng.randf_range(-26.0, 10.0)), Vector2(rng.randf_range(-0.5, 0.5), rng.randf_range(-1.0, -0.4)), STEAM, 30, Vector2(2, 2))
	_death.apply_dissolve(body, body.global_position.y + 40.0, 96.0)
	if _death.gone:
		body.visible = false
		state = &"done"
		result = &"killed"


func _tick_kill() -> void:
	if _death != null:
		_tick_kill_r45()
		return
	_show_pose("hot")
	body.modulate = Color(0.45, 0.42, 0.5)  # the lamp is dead: the housing goes grey
	if state_f >= int(data().get("kill_f", 100)):
		state = &"done"
		result = &"killed"
		fight_ended.emit(&"killed")


func _begin_spare() -> void:
	state = &"spare"
	state_f = 0
	hurtbox.enabled = false
	shaft.calm = true


func _tick_spare() -> void:
	# the guns are silent, the Eye turns to the sky: a calm amber beacon straight up
	_show_pose("sky" if state_f > 20 else "idle")
	shaft.visible = state_f > 30
	shaft.warn = false
	shaft.locked = false
	shaft.fire = false
	shaft.calm = true
	shaft.set_beam(lens + Vector2(0.0, -20.0), lens + Vector2(0.0, -340.0), 5)
	if state_f >= int(data().get("spare_f", 120)):
		state = &"done"
		result = &"spared"
		fight_ended.emit(&"spared")


# ------------------------------------------------------------------ bits and tracers
func _bit(p: Vector2, v: Vector2, c: Color, life: int, s: Vector2) -> void:
	_bits.append({"p": p, "v": v, "c": c, "life": life, "s": s})
	if _bits.size() > 200:
		_bits.pop_front()


func _tick_bits() -> void:
	var keep: Array[Dictionary] = []
	for b: Dictionary in _bits:
		b["life"] = int(b["life"]) - 1
		if int(b["life"]) <= 0:
			continue
		b["p"] = (b["p"] as Vector2) + (b["v"] as Vector2)
		b["v"] = (b["v"] as Vector2) + Vector2(0.0, 0.04)
		keep.append(b)
	_bits = keep


func _tick_tracers() -> void:
	var keep: Array[Dictionary] = []
	for tr: Dictionary in _tracers:
		tr["age"] = int(tr["age"]) + 1
		if int(tr["age"]) < 7:
			keep.append(tr)
	_tracers = keep


# ------------------------------------------------------------------ drawing (everything whole pixels, solid)
func _draw_fx() -> void:
	for m: Dictionary in _gmarks:
		fx.draw_set_transform(Vector2(0.0, roundf(float(m["y"]))))
		R42Enemies.draw_reach(fx, roundf(float(m["x0"])), roundf(float(m["x1"])), bool(m["hot"]), 7)
	fx.draw_set_transform(Vector2.ZERO)
	for r: Dictionary in _rects:
		var rr: Rect2 = r["r"] as Rect2
		fx.draw_rect(Rect2(rr.position.round(), rr.size.round()), r["c"] as Color)
	for l: Dictionary in _lines:
		_pline(l["a"] as Vector2, l["b"] as Vector2, l["c"] as Color, int(l["w"]))
	for tr: Dictionary in _tracers:
		_pline(tr["a"] as Vector2, tr["b"] as Vector2, RED_HOT if int(tr["age"]) < 3 else RED_LINE, 1)
		fx.draw_rect(Rect2((tr["a"] as Vector2).round() - Vector2(3, 3), Vector2(6, 6)), RED_HOT)  # the muzzle flash
	for b: Dictionary in _bits:
		fx.draw_rect(Rect2((b["p"] as Vector2).round(), b["s"] as Vector2), b["c"] as Color)
	if not _motion.is_empty() and state == &"overheat":
		_draw_steam()
	if state == &"choice":
		BossChoice.prompts(fx, valve_pos() + Vector2(-70.0, -62.0), data())
	if tex.is_empty():  # greybox until the drawings are in
		fx.draw_rect(Rect2(lens + Vector2(-48, -32), Vector2(96, 64)), Color("2a2a2f"))
		fx.draw_rect(Rect2(lens + Vector2(-3, -10), Vector2(6, 20)), RED_LINE if move_id != &"" else Color("c07a36"))


func _pline(a: Vector2, b: Vector2, c: Color, w: int) -> void:
	var steps: int = int(maxf(absf(b.x - a.x), absf(b.y - a.y)))
	for k: int in range(0, maxi(1, steps) + 1):
		var q: Vector2 = a.lerp(b, float(k) / float(maxi(1, steps))).round()
		fx.draw_rect(Rect2(q - Vector2(float(w / 2), float(w / 2)), Vector2(w, w)), c)


# ------------------------------------------------------------------ the bolt (a heavy shot; its tip is gold: the one parry)
class Bolt extends Node2D:
	var eye: WardenEye = null
	var pos: Vector2 = Vector2.ZERO
	var vel: Vector2 = Vector2.ZERO
	var damage: int = 2
	var age: int = 0
	var max_life: int = 300
	var parried: bool = false  ## HeroCombat's perfect parry reaches it through info.projectile
	var blocked: bool = false
	var _marked: Array[Hurtbox] = []
	var light_color: Color = Color("e0314a")
	var light_energy: float = 0.7
	var light_radius_px: int = 22

	func _ready() -> void:
		add_to_group(&"light_sources")
		add_to_group(&"enemy_shots")
		z_as_relative = false
		z_index = 7

	func is_gold() -> bool:
		return not parried

	func _exit_tree() -> void:
		if OS.get_cmdline_user_args().has("--debug=1"):
			print("R42E BOLT exit age=", age, " parried=", parried, " pos=", pos, " vel=", vel)

	func on_parried(_by: Node) -> void:
		if parried:
			return
		parried = true
		age = 0
		_marked.clear()
		if OS.get_cmdline_user_args().has("--debug=1"):
			print("R42E BOLT parried at ", pos)
		var sp: float = float(WardenEye.move_data(&"bolt").get("reflect_speed", 7.0))
		vel = (eye.lens - pos).normalized() * sp
		light_color = Color("fff08a")
		R29Fx.spawn(get_tree(), &"r29f_ricochet", pos, 1 if vel.x >= 0.0 else -1)

	## A late parry (a block) breaks it.
	func block(_by: Node = null) -> void:
		blocked = true
		if OS.get_cmdline_user_args().has("--debug=1"):
			print("R42E BOLT blocked (late parry) at ", pos)
		FxSpawner.spawn_in(get_tree(), &"hit_impact_steel", pos, 1, 0.0)
		queue_free()

	func _physics_process(_d: float) -> void:
		age += 1
		if age > max_life:
			queue_free()
			return
		if parried and age < 14 and vel.length() > 0.1:  # the hero sends a parried shot where he AIMS (HeroCombat._aim_reflect): a soft assist bends it toward the lens when he aimed within 40 degrees of it
			var want: Vector2 = (eye.lens - pos).normalized()
			var cur: Vector2 = vel.normalized()
			var ang: float = cur.angle_to(want)
			if absf(ang) < deg_to_rad(40.0):
				vel = cur.rotated(clampf(ang, -deg_to_rad(7.0), deg_to_rad(7.0))) * vel.length()
		var to: Vector2 = pos + vel
		if parried:
			if Rect2(eye.lens - Vector2(48, 32), Vector2(96, 64)).has_point(to):
				eye.on_bolt_returned()
				queue_free()
				return
		else:
			var hit: Vector2 = eye.ray_first(pos, to)
			if hit != to:  # it meets stone: it bursts there
				if OS.get_cmdline_user_args().has("--debug=1"):
					print("R42E BOLT burst on stone at ", hit)
				for i: int in 8:
					eye._bit(hit, Vector2(randf_range(-1.6, 1.6), randf_range(-2.0, -0.4)), Color("e0314a"), 18, Vector2(2, 2))
				queue_free()
				return
			var r: Rect2 = Rect2(to - Vector2(8, 6), Vector2(16, 12))
			if eye._hit(r, true, damage, Vector2(180.0, -140.0), self):
				if OS.get_cmdline_user_args().has("--debug=1"):
					print("R42E BOLT hit the hero parried=", parried)
				if not parried:
					queue_free()
					return
		pos = to
		position = pos.round()
		queue_redraw()

	func _draw() -> void:
		var d: Vector2 = vel.normalized() if vel.length() > 0.01 else Vector2.RIGHT
		# the body: a heavy crimson shaft along its path, hot core, the tip GOLD while it is the hero's to parry
		for i: int in 8:
			var q: Vector2 = -d * float(i * 3)
			draw_rect(Rect2(q.round() - Vector2(5, 5), Vector2(10, 10)), Color("12081a"))
		for i: int in 8:
			var q2: Vector2 = -d * float(i * 3)
			draw_rect(Rect2(q2.round() - Vector2(4, 4), Vector2(8, 8)), Color("b0203a") if i > 2 else Color("e0314a"))
		if parried:
			draw_rect(Rect2(Vector2(-5, -5), Vector2(10, 10)), Color("fff08a"))
		else:
			draw_rect(Rect2((d * 8.0).round() - Vector2(5, 5), Vector2(10, 10)), Color("12081a"))
			draw_rect(Rect2((d * 8.0).round() - Vector2(4, 4), Vector2(8, 8)), Color("ffc934"))
			draw_rect(Rect2((d * 8.0).round() - Vector2(2, 2), Vector2(4, 4)), Color("fff08a"))


# ------------------------------------------------------------------ a drone (the kite's drawing): flies a straight pass to where it will drop a flare, then leaves; one hit brings it down
class Drone extends Node2D:
# R54 begin

	var r54_flare: KiteFlare = null  ## B6: the flare it dropped (the Eye keeps its ground mark until it lands)

# R54 end
	var eye: WardenEye = null
	var a: Vector2 = Vector2.ZERO
	var b: Vector2 = Vector2.ZERO
	var fly_f: int = 30
	var off_f: int = 40
	var age: int = 0
	var dead: bool = false
	var flared: bool = false
	var tex: Texture2D = null
	var art: EnemyArt = null
	var spr: Sprite2D = Sprite2D.new()
	var hb: Hurtbox = Hurtbox.new()
	var light_color: Color = Color("e0a040")
	var light_energy: float = 0.25
	var light_radius_px: int = 18

	func _ready() -> void:
		add_to_group(&"light_sources")
		z_as_relative = false
		z_index = 5
		spr.texture = tex
		spr.centered = false
		spr.offset = Vector2(-29.0, -27.0)
		art = EnemyArt.get_for(&"wl_kite", Color.WHITE)  # Run 43 E: the drone flies on the Kite's own clips (walk = the wing and ribbon in the wind, strike = the drop), the sheet's own anchor
		if art != null and art.ok:
			spr.offset = -Vector2(art.anchor)
			spr.texture = art.tex(&"walk", 0)
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(spr)
		hb.team = &"enemy"
		hb.rect = Rect2(-18, -12, 36, 36)
		hb.actor = self
		hb.on_hit = _on_hit
		add_child(hb)

	func _on_hit(_info: HitInfo) -> bool:
		if dead:
			return false
		dead = true
		for i: int in 10:
			eye._bit(global_position + Vector2(randf_range(-10, 10), randf_range(-8, 12)), Vector2(randf_range(-1.6, 1.6), randf_range(-2.0, 0.4)), Color("9d9167") if i % 2 == 0 else Color("e0a040"), 24, Vector2(2, 2))
		queue_free()
		return true

	func drop_flare() -> void:
		if flared:
			return
		flared = true
		var f: KiteFlare = KiteFlare.spawn(get_tree(), eye, global_position + Vector2(0.0, 22.0), 3.4)
		f.damage = int(WardenEye.move_data(&"drones").get("damage", 1))
# R54 begin

		r54_flare = f
		if eye != null and is_instance_valid(eye):
			eye.r54_flares.append(f)  # the Eye keeps it: this drone flies off and is freed before its flare lands

# R54 end

	func _physics_process(_d: float) -> void:
		if dead:
			return
		age += 1
		if art != null and art.ok:  # the Kite's clips: the flight loops walk, the tell flame shows on the way in, the drop plays strike, the climb away loops walk again
			var clip: StringName = &"walk"
			var ct: int = age
			if age > fly_f - 36 and age <= fly_f:
				clip = &"tell"
				ct = age - (fly_f - 36)
			elif age > fly_f and age <= fly_f + 8:
				clip = &"strike"
				ct = age - fly_f
			spr.texture = art.tex(clip, art.frame_at(clip, ct))
		if age <= fly_f:
			var k: float = float(age) / float(fly_f)
			k = 1.0 - (1.0 - k) * (1.0 - k)
			global_position = a.lerp(b, k).round()
			spr.flip_h = b.x < a.x
		else:
			var away: float = 1.0 if b.x >= 960.0 else -1.0
			global_position = Vector2(b.x + away * float(age - fly_f) * 3.0, b.y - float(age - fly_f) * 0.8).round()
			if age > fly_f + off_f:
				queue_free()
# R54 begin


## Run 54 lane B (BUGS_B B6; R54 BOSS FIXES). The drones' crimson ground mark (where each flare will burn) was drawn only while the drones flew in
## (to t 30); the flare then fell ~45 more ticks onto that spot with nothing marking it. The hot ground mark now stays under every falling flare
## until it lands and burns (its own crimson patch takes over). Same spot, same colours: the tell simply does not vanish mid-fall.
var r54_flares: Array[KiteFlare] = []  ## the drones' flares still falling (each drone hands its flare over: it flies off before the flare lands)


func _r54_flare_marks() -> void:
	var live: Array[KiteFlare] = []
	for f: KiteFlare in r54_flares:
		if f == null or not is_instance_valid(f) or f.landed or f.burning:
			continue
		live.append(f)
		var gx: float = f.global_position.x
		_gmarks.append({"x0": gx - 12.0, "x1": gx + 12.0, "y": floor_at(gx), "hot": true})
	r54_flares = live

# R54 end
