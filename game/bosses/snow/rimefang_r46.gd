class_name RimefangR46
extends RimefangR45
## Run 46 lane F (GG 22 Nov: "the attacks ... suck ... a very fast movement precision kind of boss fight ... not spam attacks ... you gotta be very fast with your dodging
## and your grapples ... maybe you have to grapple onto him"): Rimefang with a new brain, behind F2 SNOW BOSS > R46 NEW FIGHT (`r46f_new_fight`, OFF = Run 45's Rimefang exactly).
## Kept from Run 45 (red team 8): the body, the plea, the kill on BossDeath, the spare, the hazards (Lance, Wave), the crack light, the whole-pixel marks.
## New (docs/goal46/ITER_F.md): a small state machine (R46Fsm, the MIT shape of CodingQuests/godot-state-machine) PLAN -> POSITION -> TELL -> STRIKE -> RECOVER, plus
## OPEN (the stagger: a cyan ring on his back), RIDDEN and BREAK (a phase change in lane R's shaft); a weighted selector with reach and height bands, combos of 2-4,
## anti-kite / anti-camp / anti-hug (R46Selector); 7 attacks from data/bosses/rimefang_r46.json (THE MOVE TABLE, R46Moves); the clips are lane A's, read through R46Look.
## While the brain runs, Actor.state is &"fight" (the base's intro / plea / kill / spare / done states are untouched) and `fsm.name_now()` says which brain state.

const NEW_FIGHT_ROW: StringName = &"r46f_new_fight"
const R46_DATA: String = "res://data/bosses/rimefang_r46.json"
const BRAIN: bool = true

static var _r46_raw: Dictionary = {}
static var seen: Dictionary = {}  ## move id -> times its tell was seen THIS SESSION (a retry after a death has learned it: the learned tempo)

var arena46: Node = null  ## lane R's Arena46 (duck-typed), or null in Run 45's hall
var geo: R46Geo = null
var look: R46Look = R46Look.new()
var fsm: R46Fsm = null
var sel: R46Selector = null
var moves_k: R46Moves = null
var ring: R46BackRing = null
var cur: Dictionary = {}  ## the running move: {id, row, start, sight, tell_f, finisher, aim, ...}
var foot: Dictionary = {}  ## the perch he stands on
var on_wall: bool = false
var chain_left: int = 0
var chain_prev: StringName = &""
var chains: int = 0
var force_next: StringName = &""
var plan_wait_next: int = -1
var rode_this_chain: bool = false
var window_open: bool = false
var window_hits: int = 0
var window_dmg: int = 0
var pending_open: bool = false
var fight_log: Array[Dictionary] = []  ## per move: {id, tell_f, sight, finisher, hits_on_hero, window_hits} (bots, tests)
var stats: Dictionary = {"hits_on_hero": 0, "staggers": 0, "rides": 0, "ride_hits": 0, "throws": 0, "breaks": 0, "forced": 0}
var _kite_f: int = 0
var _camp_f: int = 0
var _camp_at: Vector2 = Vector2.ZERO
var _ring_f: int = 0
var _ring_at: Vector2 = Vector2.ZERO
var _hug_f: int = 0
var _hits_this_move: int = 0
var _iframes_until: int = -1
var _ride_dir: float = 1.0
var _break_from: Vector2 = Vector2.ZERO
var _break_to: Vector2 = Vector2.ZERO
var _break_old_y: float = 0.0
var _break_new_y: float = 0.0
var _prev_y: float = 0.0
var _collapsed: Dictionary = {}
var _entrance_wait: bool = false


# ------------------------------------------------------------------ switch, factory, data
static func register_r46() -> void:
	F2Tunables.section_of_tab[TAB] = "BOSSES"
	F2Tunables.add_toggle(TAB, NEW_FIGHT_ROW, "R46 NEW FIGHT", "ON (Run 46, GG 'a very fast movement precision kind of boss fight', 'maybe you have to grapple onto him'): the Snow leopard in lane R's tall shaft with a new brain: it picks a move, gets into place, tells it, strikes in strings of 2-4 with a window after the last; every attack answered by a dash through, a hook out, a jump or the gold parry; punish a string and a cyan ring shows on its back: hook it and ride it. OFF: Run 45's Rimefang exactly", true)  # Run 46 lead: ON after the lead's play (MIGRATIONS[8])


static func on() -> bool:
	return F2Tunables.get_b(NEW_FIGHT_ROW, true)


## The arena's factory (lane R calls it with its Arena46; Run 45's hall may call it with null): the new fight when the row is ON, else Run 45's boss exactly.
static func make_for(arena: Node) -> Rimefang:
	register_r46()
	var in_shaft: bool = arena != null and arena.has_method(&"perches")  # lane R's shaft is only reached when the row is ON (SnowPass reads it); a JUMP TO there always fights the new fight
	if not on() and not in_shaft:
		return RimefangR45.make()
	var b: RimefangR46 = RimefangR46.new()
	b.arena46 = arena
	return b


static func r46_data() -> Dictionary:
	# R50 begin: the lead's overlay (Run 50): with any R50 row ON the table is the R46 (or den) table with lane T's and lane N's files laid over it
	if r50_key() != 0:
		return r50_data(_den_active)
	# R50 end
	# R49 begin: while a boss fights in the den its table is the R46 table with data/bosses/rimefang_r49.json laid over it
	if _den_active:
		return r49_data()
	# R49 end
	if _r46_raw.is_empty():
		_r46_raw = JSON.parse_string(FileAccess.get_file_as_string(R46_DATA)) as Dictionary
	return _r46_raw


func _data_path() -> String:
	return R46_DATA if BRAIN else R45_DATA
# R49 begin: lane F's den (Run 49). The den is whatever room answers `is_den()` (lane A's Arena49): the fight there is always this one, whatever the route row says.
const R49_DATA: String = "res://data/bosses/rimefang_r49.json"
static var _r49_raw: Dictionary = {}
static var _den_active: bool = false  ## a boss that fights in the den is alive (r46_data() then reads the merged table); cleared in _exit_tree
var _den: bool = false


static func r49_data() -> Dictionary:
	# R50 begin: the lead's overlay (Run 50), the den's table
	if r50_key() != 0:
		return r50_data(true)
	# R50 end
	if _r49_raw.is_empty():
		var base: Dictionary = (JSON.parse_string(FileAccess.get_file_as_string(R46_DATA)) as Dictionary).duplicate(true)
		var over: Variant = JSON.parse_string(FileAccess.get_file_as_string(R49_DATA))
		_r49_raw = _deep_merge(base, over as Dictionary if over is Dictionary else {})
	return _r49_raw


# R50 begin: the lead's overlay (Run 50, REDTEAM 5). data/bosses/rimefang_r50.json (lane T) is laid over when F2 SNOW BOSS > R50 TELEGRAPHS is ON,
# data/bosses/rimefang_r50_moves.json (lane N) when R50 NEW ATTACKS is ON (arrays REPLACE: N restates any `links` array in full). The cache is keyed
# on the three rows and the den, so a toggle never reads a stale table; every row OFF = r46_data()/r49_data() exactly as Run 49.
static var r50_data_path: String = "res://data/bosses/rimefang_r50.json"  ## a test points it at user://tests/
static var r50_moves_path: String = "res://data/bosses/rimefang_r50_moves.json"  ## a test points it at user://tests/
static var _r50_raw: Dictionary = {}
static var _r50_cached_key: int = -1
# R51 begin: the lead (Run 51): lane T's file; the cache key holds the path too (a test that points it elsewhere never reads a stale table)
static var r51_data_path: String = "res://data/bosses/rimefang_r51.json"  ## a test points it at user://tests/
static var _r51_cached_path: String = ""
# R51 end
# R52 begin: the lead (Run 52): lane R's file; the cache key holds the path too
static var r52_data_path: String = "res://data/bosses/rimefang_r52.json"  ## a test points it at user://tests/
static var _r52_cached_path: String = ""
# R52 end
# R63B begin
static var r63_data_path: String = "res://data/bosses/rimefang_r63.json"  ## a test points it at user://tests/
var r63_quiet_until: int = -1  ## the den's pit (arena46.gd, R63B): no new move before this tick after he climbs back out
# R63B end
# R51 begin
var r51_tempo: int = 0  ## the tempo index of the move now: 0 the first sighting, 1 the middle, 2 learned (begin_move); RimefangClips.resolve reads it
# R51 end


## bit 1 = R50 TELEGRAPHS, bit 2 = R50 NEW ATTACKS, bit 4 = R50 FRAMES (0 = every R50 row OFF)
static func r50_key() -> int:
	var k: int = 0
	if F2Tunables.get_b(F2Tunables.R50_TELEGRAPHS, false):
		k |= 1
	if F2Tunables.get_b(F2Tunables.R50_NEW_ATTACKS, false):
		k |= 2
	if F2Tunables.get_b(F2Tunables.R50_FRAMES, false):
		k |= 4
	# R51 begin: the lead (Run 51): bit 16 = F2 SNOW BOSS > R51 STRINGS (lane T's data/bosses/rimefang_r51.json, laid over AFTER bit 2)
	if F2Tunables.get_b(F2Tunables.R51_STRINGS, F2Tunables.R51_STRINGS_DEFAULT):
		k |= 16
	# R51 end
	# R52 begin: the lead (Run 52): bit 32 = F2 SNOW BOSS > R52 RIMEFANG (lane R's data/bosses/rimefang_r52.json, laid over AFTER bit 16)
	if F2Tunables.get_b(F2Tunables.R52_RIMEFANG, F2Tunables.R52_RIMEFANG_DEFAULT):
		k |= 32
	# R52 end
	# R63B begin: Run 63 lane B: bit 64 = BOSSES > R63 FOREST + SNOW BOSS (data/bosses/rimefang_r63.json, laid over LAST)
	if R63BBoss.on():
		k |= 64
	# R63B end
	return k


static func r50_data(den: bool) -> Dictionary:
	var key: int = r50_key() | (8 if den else 0)
	# R51 begin
	if key == _r50_cached_key and not _r50_raw.is_empty() and _r51_cached_path == r51_data_path and _r52_cached_path == r52_data_path:
		return _r50_raw
	_r51_cached_path = r51_data_path
	# R51 end
	# R52 begin
	_r52_cached_path = r52_data_path
	# R52 end
	var t: Dictionary = (JSON.parse_string(FileAccess.get_file_as_string(R46_DATA)) as Dictionary).duplicate(true)
	if den:
		var o49: Variant = JSON.parse_string(FileAccess.get_file_as_string(R49_DATA))
		t = _deep_merge(t, o49 as Dictionary if o49 is Dictionary else {})
	if key & 1 and FileAccess.file_exists(r50_data_path):
		var o: Variant = JSON.parse_string(FileAccess.get_file_as_string(r50_data_path))
		t = _deep_merge(t, o as Dictionary if o is Dictionary else {})
	if key & 2 and FileAccess.file_exists(r50_moves_path):
		var o2: Variant = JSON.parse_string(FileAccess.get_file_as_string(r50_moves_path))
		t = _deep_merge(t, o2 as Dictionary if o2 is Dictionary else {})
	# R51 begin: the lead (Run 51): lane T's strings file, after lane N's moves file (arrays replace: T restates full `links` arrays)
	if key & 16 and FileAccess.file_exists(r51_data_path):
		var o3: Variant = JSON.parse_string(FileAccess.get_file_as_string(r51_data_path))
		t = _deep_merge(t, o3 as Dictionary if o3 is Dictionary else {})
	# R51 end
	# R52 begin: the lead (Run 52): lane R's file, after R51's strings file (arrays replace)
	if key & 32 and FileAccess.file_exists(r52_data_path):
		var o4: Variant = JSON.parse_string(FileAccess.get_file_as_string(r52_data_path))
		t = _deep_merge(t, o4 as Dictionary if o4 is Dictionary else {})
	# R52 end
	# R63B begin: Run 63 lane B (B2): the ice shards and the health, after R52's file
	if key & 64 and FileAccess.file_exists(r63_data_path):
		var o5: Variant = JSON.parse_string(FileAccess.get_file_as_string(r63_data_path))
		t = _deep_merge(t, o5 as Dictionary if o5 is Dictionary else {})
	# R63B end
	_r50_raw = t
	_r50_cached_key = key
	return _r50_raw


# R50 end
## `over` laid over `base`: dictionaries merge by key, everything else (arrays, numbers, strings) is replaced; keys starting with "_" are notes and are not merged.
static func _deep_merge(base: Dictionary, over: Dictionary) -> Dictionary:
	for k: Variant in over.keys():
		if String(k).begins_with("_"):
			continue
		if base.get(k) is Dictionary and over[k] is Dictionary:
			base[k] = _deep_merge(base[k] as Dictionary, over[k] as Dictionary)
		else:
			base[k] = over[k]
	return base


func is_den() -> bool:
	return _den


var _guard_up: bool = false
var _parry_ticks: Array[int] = []  ## the ticks the hero put his guard up (rising edges), for the gold window's shrink on a spammed parry


func _track_parry() -> void:
	var up: bool = false
	if hero != null and hero.combat != null and hero.combat.runner != null:
		var rn: MoveRunner = hero.combat.runner
		up = rn.running and rn.data != null and rn.data.is_parry()
	if up and not _guard_up:
		_parry_ticks.append(tick)
		if _parry_ticks.size() > 12:
			_parry_ticks.pop_front()
	_guard_up = up


## How many times the hero put his guard up in the last 120 ticks (the ball's gold window shrinks by 2 per press beyond the first).
func parry_presses_recent() -> int:
	var n: int = 0
	for t: int in _parry_ticks:
		if tick - t <= 120:
			n += 1
	return n


func den_cfg() -> Dictionary:
	return (r49_data().get("den", {}) as Dictionary)


## The den's extra percepts for R49Selector (his run speed, which way the hero looks, whether the hero stands on his footing): merged into ctx_now.
func r49_ctx() -> Dictionary:
	var dc: Dictionary = den_cfg()
	var faces: int = 1
	if hero != null:
		faces = 1 if (hero.facing > 0) == (_pos.x >= hero.global_position.x) else -1
	# wall moves (R46Selector's has_walls / high_anchor, den form): a launch needs a face within a run of him and a face to cross to; a dive needs a face near the hero
	var launch_ok: bool = false
	var dive_ok: bool = false
	if hero != null:
		var nf: Dictionary = geo.wall_near(_pos.x)
		launch_ok = not nf.is_empty() and absf((nf["pos"] as Vector2).x - _pos.x) <= float(dc.get("wall_run_px", 420)) and not geo.launch_target(_pos.x, hero.global_position.x).is_empty()
		dive_ok = not geo.face_near(hero.global_position.x, float(dc.get("dive_face_px", 520))).is_empty() and absf(hero.global_position.x - _pos.x) <= float(dc.get("dive_from_px", 760))
		# R50 begin: lane T: with R50 TELEGRAPHS a launch needs a real pair (r50_wall_pair: on his screen, away from its face, no pillar between, 160-520 px). The den's
		# yard has none (32/144/208 west, 1248 east): Run 49's launches there crossed THROUGH the west pillar and were pushed 90 px down out of it
		if launch_ok and not (r46_data().get("bound", {}) as Dictionary).is_empty():
			launch_ok = not r50_wall_pair().is_empty()
		# R50 end
	return {"run_px_f": float((data().get("speed", {}) as Dictionary).get("run", 6.5)), "position_max_f": int(dc.get("position_max_f", 60)), "hero_faces": faces,
		"off_foot": not hero_on_my_footing(), "has_walls": launch_ok, "high_anchor": dive_ok}
# R49 end
# R49 begin: the den's camera rule, wall use and lateral break (Run 49 F)
var _den_cid: String = ""  ## the collapse the running break asked for ("gate", "crown")
var _den_broke: bool = false
var _den_old_x1: float = 0.0  ## the right edge of the segment he fought in before this break (the wing that opens starts there)
var _den_stage: int = 0  ## the break's stage: 0 leap off the falling piece, 1 roar + the collapse, 2 wait for the wing, 3 the lateral leap, 4 wait for the hero
var _den_st_t: int = 0


## The view the camera shows (640 x 360 around its centre), or an empty Rect2 when the arena has no camera (a test).
func cam_view() -> Rect2:
	var cam: Camera2D = (arena46.get(&"cam") as Camera2D) if arena46 != null and is_instance_valid(arena46) else null
	if cam == null:
		return Rect2()
	var cc: Vector2 = cam.get_screen_center_position()
	var cr: Dictionary = den_cfg().get("camera", {}) as Dictionary
	return Rect2(cc - Vector2(float(cr.get("half_w", 320)), float(cr.get("half_h", 180))), Vector2(float(cr.get("half_w", 320)) * 2.0, float(cr.get("half_h", 180)) * 2.0))


## True when he is farther from the hero than the view plus `near_px` (the camera rule): horizontally 320 + 300, vertically 180 + 300.
func _den_far() -> bool:
	if hero == null:
		return false
	var cr: Dictionary = den_cfg().get("camera", {}) as Dictionary
	var near: float = float(cr.get("plan_near_px", cr.get("near_px", 300)))  # PLAN pulls him back well before the 300 px ceiling (the off-screen time is measured, < 10 %)
	var body_c: Vector2 = _pos + (Vector2.ZERO if on_wall else Vector2(0.0, -BODY_CY))
	return absf(hero.global_position.x - body_c.x) > float(cr.get("half_w", 320)) + near or absf((hero.global_position.y - 24.0) - body_c.y) > float(cr.get("half_h", 180)) + near


func _den_come_into_view() -> bool:
	# R51 begin: lane Q (AUDIT 8, F2 SNOW BOSS > R51 FIXES): a bound that lands while he is still far keeps PLAN waiting on its landing (no idle tick): the
	# next bound shows the landing first (_bound_settle's R51 hunk). Run 50 bounded again the next tick (flight d12 -> flight d0 flipped, a 46 px pop)
	if R51QFixes.on() and mv.has("lp_from"):
		if bound_to_hero_footing():
			return _den_far() and not on_wall
		return true
	# R51 end
	if mv.has("lp_from"):
		return not bound_to_hero_footing()  # a bound under way
	if not _den_far():
		return false
	if on_wall:
		return not drop_from_wall()
	return not bound_to_hero_footing()


## A crimson mark on the view's edge toward him while he tells from outside the view (an off-screen tell is never silent): a 3 x 16 bar with a hot tip.
func r49_edge_mark(calm: bool = false) -> void:
	var v: Rect2 = cam_view()
	if not _den or v.size == Vector2.ZERO:
		return
	var body_c: Vector2 = _pos + Vector2(0.0, -BODY_CY)
	if v.grow(24.0).has_point(body_c):
		return
	var p: Vector2 = Vector2(clampf(body_c.x, v.position.x + 10.0, v.end.x - 10.0), clampf(body_c.y, v.position.y + 10.0, v.end.y - 10.0))
	var left: bool = body_c.x < v.position.x
	var right: bool = body_c.x > v.end.x
	if left or right:
		var x: float = v.position.x + 4.0 if left else v.end.x - 7.0
		_mark_rect(Rect2(x, p.y - 8.0, 3.0, 16.0), (AMBER_MID if calm else RED_LINE), true, 0)
		_mark_rect(Rect2(x + (3.0 if left else -3.0), p.y - 3.0, 3.0, 6.0), (AMBER_HOT if calm else RED_HOT), true, 0)
	else:
		var y: float = v.position.y + 4.0 if body_c.y < v.position.y else v.end.y - 7.0
		_mark_rect(Rect2(p.x - 8.0, y, 16.0, 3.0), (AMBER_MID if calm else RED_LINE), true, 0)
		_mark_rect(Rect2(p.x - 3.0, y + (3.0 if body_c.y < v.position.y else -3.0), 6.0, 3.0), (AMBER_HOT if calm else RED_HOT), true, 0)


## The faces a lance can come from in the den: within 140-560 px of the hero; none = two posts just outside his view.
func _den_spur_faces(hc: Vector2) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for f: Dictionary in geo.faces():
		var d: float = absf((f["pos"] as Vector2).x - hc.x)
		if d >= 140.0 and d <= 560.0:
			out.append(f)
	if out.is_empty():
		var top: float = geo.rect.position.y
		out.append({"pos": Vector2(clampf(hc.x - 440.0, geo.x_min() + 8.0, geo.x_max() - 8.0), stand_y() - 100.0), "kind": &"wall_l", "y0": top, "y1": stand_y()})
		out.append({"pos": Vector2(clampf(hc.x + 440.0, geo.x_min() + 8.0, geo.x_max() - 8.0), stand_y() - 100.0), "kind": &"wall_r", "y0": top, "y1": stand_y()})
	return out


func _den_break_begin() -> void:
	var cids: Array = den_cfg().get("break_collapse", ["", "gate", "crown"]) as Array
	_den_cid = String(cids[clampi(phase - 1, 0, cids.size() - 1)])
	_den_broke = _den_cid == ""
	_break_from = _pos
	_break_to = _den_break_to()
	# standing on the piece that is about to fall: he leaps to the new wing first, then roars and calls it
	_den_stage = 0 if (not foot.is_empty() and String(foot.get("breaks", "")) == _den_cid and _den_cid != "") else 1
	_den_st_t = 0
	# R51 begin: lane Q (AUDIT 4): a break that starts in the air (any hit at the threshold, mid-pounce or mid-bound) first bounds him down onto the footing
	# under him (in view) and roars there; stage 3 then takes him to the new wing as from the ground. Run 50 roared where he hung (~70 ticks floating) and
	# dropped him 86 px in one tick. Over the piece that is about to fall he leaps to the break's spot (as Run 50's stage 0)
	if R51QFixes.on() and not on_wall and absf(_pos.y - stand_y()) >= 1.0:
		_den_stage = 0
		_pos.y = minf(_pos.y + BODY_CY, stand_y())  # in the air _pos is his middle; the bound reads _pos as his feet (lp_from = _pos - BODY_CY): no 44 px jump up
		_break_from = _pos
		var r51_down: Vector2 = landing_point(_pos)
		if _den_cid == "" or String(_footing_for(r51_down + Vector2(0.0, 2.0)).get("breaks", "")) != _den_cid:
			_break_to = r51_down
	# R51 end
	# R50 begin: lane T: on a wall with R50 TELEGRAPHS he LEAPS off it first (stage 0; on_wall stays until the bound's start reads his middle, settle_on clears it):
	# Run 49 cleared on_wall at once, so the next bound read his wall middle as his feet and jumped him 44 px up in one tick
	if on_wall and not (r46_data().get("bound", {}) as Dictionary).is_empty():
		_den_stage = 0
	elif on_wall:
		on_wall = false
	# R50 end
	mv.erase("lp_from")
	mv.erase("lp_t")


## Where the break's leap lands: when a wing opens (the new segment is wider) the NEAR edge of it: at most 560 px from the hero (a camera's half width + 240), inside the wing, never past its
## spawn; when none opens (the crown: the same width) the spawn, which stands on the piece that survives.
func _den_break_to(hx: float = NAN) -> Vector2:
	if is_nan(hx):
		hx = hero.global_position.x if hero != null else geo.spawn.x
	if geo.rect.end.x > _den_old_x1 + 8.0:
		return Vector2(clampf(hx + 340.0, _den_old_x1 + 40.0, geo.spawn.x), geo.spawn.y)
	return _den_safe_spot(hx)


## A spot on the footing that survives this break's collapse that is nearest the hero, 340 px from him (inside his view): read from the arena's own perch list (R46Geo merges touching floors,
## the arena's pieces still say which ones fall).
func _den_safe_spot(hx: float = NAN) -> Vector2:
	if is_nan(hx):
		hx = hero.global_position.x if hero != null else geo.spawn.x
	var best: Vector2 = geo.spawn
	var bd: float = INF
	if arena46 == null or not is_instance_valid(arena46) or not arena46.has_method(&"perches"):
		return best
	for v: Variant in (arena46.call(&"perches", phase) as Array):
		var p: Dictionary = v as Dictionary
		var kind: String = String(p.get("kind", "floor"))
		if (kind != "floor" and kind != "ledge") or (_den_cid != "" and String(p.get("breaks", "")) == _den_cid):
			continue
		var pos: Variant = p.get("pos", [0, 0])
		var py: float = float((pos as Array)[1]) if pos is Array else (pos as Vector2).y
		var x0: float = float(p.get("x0", 0.0)) + 30.0
		var x1: float = float(p.get("x1", 0.0)) - 30.0
		if x1 <= x0 or kind != "floor":
			continue
		var side: float = 1.0 if _pos.x >= hx else -1.0
		var x: float = clampf(hx + side * 340.0, x0, x1)
		if absf(x - hx) < bd:
			bd = absf(x - hx)
			best = Vector2(x, py)
	return best


func _den_leap_ticks() -> int:
	var dd: Dictionary = den_cfg()
	return clampi(roundi(absf(_break_to.x - _pos.x) / float(dd.get("break_leap_px_f", 26.0))), int(dd.get("break_leap_f", 30)), int(dd.get("break_leap_max_f", 70)))


## true = the break is over. The calm (no attack, he is invulnerable): [leap off a piece that will fall], roar and call the collapse (A's own telegraph runs), wait until the wing is
## open, leap to it, wait for the hero to come within a screen.
func _den_break_tick(_t: int) -> bool:
	var dd: Dictionary = den_cfg()
	var bd: Dictionary = r46_data()["break"] as Dictionary
	var roar_f: int = int(bd.get("roar_f", 70))
	_den_st_t += 1
	match _den_stage:
		0:
			if _bound_settle(_break_to, _den_leap_ticks(), 160.0):
				_den_stage = 1
				_den_st_t = 0
			return false
		1:
			face_hero()
			var k: float = float(_den_st_t) / float(maxi(1, roar_f))
			_put("rear", mini(11, int(k * 12.0)), "_red" if k < 0.6 else "", "howl_red" if k < 0.6 else "howl")
			# R51 begin: lane R (agreed with T): the break's roar drawn on the rig's roar clip (stretched to the break's ticks) over Run 45's "rear" strip
			if F2Tunables.get_b(F2Tunables.R51_TRANSITIONS, F2Tunables.R51_TRANSITIONS_DEFAULT):
				r51_break_roar(k)
			# R51 end
			if _den_st_t == 1:
				Events.camera_shake.emit(3, 14)
			if _den_st_t == 12 and _den_cid != "":
				_collapse(_den_cid)
			if _den_st_t % 4 == 0:
				_bit(_pos + Vector2(float(rng.randi_range(-30, 30)), -80.0 + float(rng.randi_range(-30, 30))), Vector2(0.0, -0.8), AMBER_MID, 28, Vector2(1, 2))
			if _den_st_t >= roar_f:
				_den_stage = 2
				_den_st_t = 0
			return false
		2:
			# the wing is not open yet: he waits at the gate, but in sight: a hero who walks off is followed (never past the closed gate: the old segment's edge)
			var hx2: float = hero.global_position.x if hero != null else _pos.x
			if hero != null and absf(hx2 - _pos.x) > 300.0:
				var lim: float = minf(foot_x1(), _den_old_x1 - 60.0) if geo.rect.end.x > _den_old_x1 + 8.0 and not _den_broke else foot_x1()
				run_to(clampf(hx2 - signf(hx2 - _pos.x) * 300.0, foot_x0(), lim))
			else:
				idle_look()
			if _den_broke or _den_st_t >= 300:
				_den_stage = 3
				_den_st_t = 0
			return false
		3:
			if not mv.has("lp_from"):
				_break_to = _den_break_to()  # the hero may have moved while the gate was breaking
				if hero != null and absf(_break_to.x - hero.global_position.x) > 420.0:
					_break_to = _pos  # it would land off his view: he stays where he is, in sight, and the wing is open for him
			if (not mv.has("lp_from") and absf(_pos.x - _break_to.x) < 120.0) or _bound_settle(_break_to, _den_leap_ticks(), 160.0):
				_den_stage = 4
				_den_st_t = 0
			r49_edge_mark(true)
			return false
	idle_look()
	r49_edge_mark(true)
	var arrived: bool = hero != null and absf(hero.global_position.x - _pos.x) <= float(dd.get("arrive_px", 640))
	return (arrived and _den_st_t >= 40) or _den_st_t >= int(dd.get("break_calm_f", 420))
# R49 end


func _ready() -> void:
	super._ready()
	# R50 begin: lane T: a fight made fair by readable jumps gets more health, never faster jumps (the brief): r50_hp_mult in data/bosses/rimefang_r50.json
	var hm50: float = float(r46_data().get("r50_hp_mult", 1.0))
	if hm50 != 1.0:
		health.max_hp = roundi(float(health.max_hp) * hm50)
		health.hp = health.max_hp
	# R50 end
	if not BRAIN:
		geo = R46Geo.from_arena(arena46, 1)
		return
	rng.seed = 46
	# R49 begin: in lane A's den the ported brain picks (R49Selector: a behaviour tree + utility scores); the shaft keeps R46Selector exactly
	_den = arena46 != null and arena46.has_method(&"is_den")
	if _den:
		_den_active = true
	if _den:
		sel = R49Selector.new(r46_data()["moves"] as Dictionary, 49, den_cfg())
	else:
		sel = R46Selector.new(r46_data()["moves"] as Dictionary, 46)
	# R49 end
	moves_k = R46Moves.new(self)
	fsm = R46States.build(self)
	ring = R46BackRing.new()
	ring.name = "BackRing"
	ring.anchor_radius = float((r46_data()["ride"] as Dictionary).get("ring_radius", 10.0))
	ring.top_level = true
	ring.z_as_relative = false
	ring.z_index = 7
	add_child(ring)
	var rp: int = _resume_phase()
	phase = clampi(rp, 1, 3)
	geo = R46Geo.from_arena(arena46, phase)
	# R49 begin
	if _den:
		geo.den = true
		geo.launch_max_px = float(den_cfg().get("launch_max_px", 1000))
	# R49 end
	_apply_geo()
	_pos = geo.spawn
	foot = _footing_for(_pos)
	if not foot.is_empty():
		_pos.y = (foot["pos"] as Vector2).y
	global_position = _pos.round()
	if phase > 1:
		var ph: Array = r46_data().get("phases", []) as Array
		health.hp = clampi(roundi(float(health.max_hp) * float((ph[phase - 1] as Dictionary).get("from", 1.0))), 1, health.max_hp)
	if arena46 != null and arena46.has_signal(&"entrance_done"):
		_entrance_wait = true
		intro_f = 1000000
		arena46.connect(&"entrance_done", _on_entrance_done)
	if arena46 != null and arena46.has_signal(&"collapsed"):
		arena46.connect(&"collapsed", _on_collapsed)
	_show("stalk")


## A piece of lane R's shaft fell: the footings are read again (a broken one is gone); if he stood on it he lands on what is left.
func _on_collapsed(_id: StringName) -> void:
	# R49 begin: the den's break waits for the collapse it asked for
	if _den and String(_id) == _den_cid:
		_den_broke = true
	# R49 end
	geo.load_phase(phase)
	_apply_geo()
	if on_wall or state != &"fight":
		return
	var f: Dictionary = geo.footing_at(_pos.x, _pos.y - 4.0)
	if f.is_empty() or absf((f["pos"] as Vector2).y - _pos.y) > 4.0:
		settle_on(landing_point(_pos))
	else:
		foot = f


func _resume_phase() -> int:
	if arena46 == null:
		return 1
	if arena46.has_method(&"boss_resume_phase"):
		return int(arena46.call(&"boss_resume_phase"))
	var v: Variant = arena46.get(&"resume_phase")
	return int(v) if v != null else 1


## Lane R's entrance calls this at its roar beat: she rears and roars (Run 45's howl drawing until lane A's roar is in), held 60 ticks.
func entrance_roar() -> void:
	howl_at = state_f


func _on_entrance_done() -> void:
	_entrance_wait = false
	intro_f = 0
	howl_at = -1


func _apply_geo() -> void:
	arena_rect = geo.rect
	var mf: Dictionary = geo.main_footing()
	if not mf.is_empty():
		floor_y = (mf["pos"] as Vector2).y
		roof_y = geo.rect.position.y
	shaft_x0 = geo.x_min()
	shaft_x1 = geo.x_max()


## The footing under p (within a few px), else the nearest one's perch: never a jump to another height (a settle must not teleport him).
func _footing_for(p: Vector2) -> Dictionary:
	var f: Dictionary = geo.footing_at(p.x, p.y - 4.0)
	if not f.is_empty() and absf((f["pos"] as Vector2).y - p.y) < 30.0:
		return f
	return foot if not foot.is_empty() else geo.main_footing()


func _exit_tree() -> void:
	super._exit_tree()
	# R49 begin
	if _den:
		_den_active = false
	# R49 end
	if hero != null and is_instance_valid(hero) and _iframes_until >= 0:
		hero.extra_iframes = false
		_iframes_until = -1


# ------------------------------------------------------------------ the tick
func _tick() -> void:
	if not BRAIN:
		super._tick()
		return
	_iframes_tick()
	if state == &"idle" and started:
		_brain_start()
	if state != &"fight":
		super._tick()
		_ring_tick()
		return
	_prev_x = _pos.x
	_prev_y = _pos.y
	_find_hero()
	_lines.clear()
	_rects.clear()
	_patches.clear()
	_ribbon = {}
	_track()
	if _trail_fx != null:
		_trail_fx.visible = false  # Run 45's roll trail sprite: only the roll shows it (each rolling tick); it stayed on the wall after a roll (strip h2)
	if _roll_fx != null and is_instance_valid(_roll_fx):
		_roll_fx.visible = false  # lane A's roll trail: the same rule
	fsm.tick()
	# R51 begin: lane T: the string's second read, drawn over whatever the state drew this tick
	r51_cue_tick()
	# R51 end
	_moved = absf(_pos.x - _prev_x) > 0.05
	state_f += 1
	_step_bits()
	_place()
	_ring_tick()


func _brain_start() -> void:
	set_state(&"fight")
	chain_left = 0
	plan_wait_next = 40
	fsm.start(&"plan")


# R51 begin: lane Q (AUDIT 2, 3, 5; F2 SNOW BOSS > R51 FIXES): after every tick's drawing, in every state, the floor guard lifts the drawing so no drawn
# pixel sits under the footing he stands on (in the air: the den floor). Run 45's dive drawing sank 96 px, the hop's 51 px (game/bosses/snow/r51/r51_q_fixes.gd)
func _place() -> void:
	super._place()
	if R51QFixes.on():
		R51QFixes.floor_guard(self)


# R51 end
## The brain lets go (the plea, the end): no ring, no rider, no move.
func _end_brain() -> void:
	# R51 begin: lane R (agreed with Q): a plea begun in the air is recorded before the snap (R46Look.r51_air_from; a no-op otherwise)
	look.r51_air_from(self)
	# R51 end
	if hero_on_ring():
		throw_off(false)
	if ring != null:
		ring.park()
	window_open = false
	cur = {}
	if on_wall or foot.is_empty() or absf(_pos.y - stand_y()) > 2.0:
		settle_on(landing_point(_pos + Vector2(float(-wall_side) * 50.0 if on_wall else 0.0, 0.0)))
		# R51 begin: lane Q (AUDIT 4): a plea that starts in the air (a hit mid-bound / mid-pounce) drew the last flight drawing 55 px over his snapped feet
		# through the plea's freeze, then popped: draw him standing on the spot at once
		if R51QFixes.on():
			draw_seg("idle", &"tell", 0.0, "", "stalk")
			_place()
		# R51 end
	# R51 begin: lane R (agreed with Q): with R51 TRANSITIONS ON the hit tick shows the flight's landing reach where he was hit (it hangs through the
	# hit-stop, then falls: R46Look.r51_plea_drop), replacing the at-once standing drawing above
	look.r51_drop_begin(self)
	# R51 end


## The beaten plea on lane A's clips when they are in: `plea_in` (stance -> lying, once), then `plea` (the lying idle, looped). Else Run 45's lying drawing.
func _show(name: String, side: int = 0) -> void:
	if BRAIN and state == &"intro" and name.begins_with("howl") and howl_at >= 0:
		var rc: Dictionary = look.a_clip("roar")
		if not rc.is_empty():
			_put_a(rc, RimefangClips.frame_at(rc, state_f - howl_at), "", name)  # the entrance's roar on lane A's roar clip
			return
	if BRAIN and name == "ending" and state == &"kill":
		var dc: Dictionary = look.a_clip("death")
		if not dc.is_empty():
			_put_a(dc, RimefangClips.frame_at(dc, state_f), "", "ending")  # lane A's death from the blow (BossDeath's freeze, slow and dissolve run over it)
			return
	# R51 begin: lane R (agreed with Q): a plea begun in the air falls first (R46Look.r51_plea_drop), then its clips from their drawing 0
	if BRAIN and name == "ending" and state == &"plea" and look.r51_plea_drop(self):
		return
	# R51 end
	if BRAIN and name == "ending" and state == &"plea":
		var pin: Dictionary = look.a_clip("plea_in")
		var pl: Dictionary = look.a_clip("plea")
		if not pin.is_empty() and state_f < int(pin.get("total", 0)):
			_put_a(pin, RimefangClips.frame_at(pin, state_f), "", "ending")
			return
		if not pl.is_empty():
			_put_a(pl, RimefangClips.frame_at(pl, state_f), "", "ending")
			return
	super._show(name, side)


# R52 begin: lane R (Run 52, F2 SNOW BOSS > R52 RIMEFANG): the blow. Run 45's _begin_kill draws "the last roar" (its death strip's drawing 0, STANDING) and the freeze holds it
# for 18 ticks. He dies from the plea, so he lay down, stood up in one tick, was held standing, and Run 51's x_plea_death then put him back down after the freeze (two pops).
# With the row ON the freeze holds the bridge's first drawing (the blow's jolt, still lying: head back, jaw open, crest and tail flaring), and the death's clips follow from it.
func _begin_kill() -> void:
	var r52_from: String = look.r51_prev if look != null else ""
	super._begin_kill()
	# R63B begin: B6 the last blow (20 ticks of hit-stop, the 2x smash, the ichor rain, then G's card): row OFF makes nothing
	R63BKillBeat.play(self, &"rimefang")
	# R63B end
	if BRAIN and look != null and r52_from in ["plea", "plea_in"] and F2Tunables.get_b(F2Tunables.R52_RIMEFANG, F2Tunables.R52_RIMEFANG_DEFAULT):
		var r52_dc: Dictionary = look.a_clip("death")
		if not r52_dc.is_empty():
			_cur_clip = r52_from  # (Run 45's _put set it to "death": resolve() must see the plea as the clip on the body to answer x_plea_death)
			_put_a(r52_dc, 0, "", "ending")


## Run 52 lane R (item 3, hits that land): a landed blow chips ICE off him at the contact point: three to five 2-3 px chips in the picked cold ramp (data/fx_picks.json row 01: #4a4166 #766c98
## #b5b4d0 #f8f2e0: lavender and white, never gold, never crimson) that splash back toward the hero and up for 6-10 ticks (his body sprite draws under the effect layer but a chip thrown INTO his
## pale fur would vanish, so they leave toward the dark). Each chip has a 1 px dark underlay (#4a4166, offset 1,1) so it reads on the pale fur and on the dark den alike. The flash, the freeze and
## the jitter stay HitFeedback's. Deterministic (no rng: the fight's seeded sequence is the same with the row ON), at most one burst every 3 ticks.
const R52_SHARD_V: Array[Vector2] = [Vector2(2.0, -2.2), Vector2(3.0, -1.0), Vector2(1.2, -3.0), Vector2(2.5, -1.7), Vector2(1.6, -1.2)]
const R52_SHARD_S: Array[Vector2] = [Vector2(3, 3), Vector2(3, 2), Vector2(2, 3), Vector2(2, 2), Vector2(2, 2)]
const R52_CHIP_DARK: Color = Color("4a4166")
const R52_CHIP_COLS: Array[Color] = [Color("f8f2e0"), Color("f8f2e0"), Color("b5b4d0"), Color("b5b4d0"), Color("766c98")]
var r52_shard_tick: int = -100


func r52_hit_shards(info: HitInfo) -> void:
	if not F2Tunables.get_b(F2Tunables.R52_RIMEFANG, F2Tunables.R52_RIMEFANG_DEFAULT) or tick - r52_shard_tick < 3:
		return
	r52_shard_tick = tick
	var at: Vector2 = info.contact if info.contact != Vector2.ZERO else _pos + Vector2(0.0, -40.0)
	var away: float = -1.0 if facing_f > 0 else 1.0  # (the blow's own direction)
	if info.source_pos != Vector2.ZERO and absf(at.x - info.source_pos.x) > 1.0:
		away = signf(at.x - info.source_pos.x)
	for i: int in 3 + mini(2, maxi(0, info.damage - 1)):
		var v: Vector2 = Vector2(-away * R52_SHARD_V[i].x, R52_SHARD_V[i].y)  # back toward the hero, up
		var life: int = 6 + (i * 3) % 5
		_bit(at.round() + Vector2(1.0, 1.0), v, R52_CHIP_DARK, life, R52_SHARD_S[i])  # the underlay first (drawn first, under the chip)
		_bit(at.round(), v, R52_CHIP_COLS[i], life, R52_SHARD_S[i])


# R52 end
## The plea lies where she is, on her own footing (Run 37's spots were the old hall's x: in lane R's crown they are over the gap).
func plea_spot() -> Vector2:
	if not BRAIN or foot.is_empty():
		return super.plea_spot()
	return Vector2(clampf(_pos.x, foot_x0() + 60.0, foot_x1() - 60.0), stand_y())


func brain_state() -> StringName:
	return fsm.name_now() if fsm != null and state == &"fight" else state


func _iframes_tick() -> void:
	if _iframes_until >= 0 and tick >= _iframes_until:
		_iframes_until = -1
		if hero != null and is_instance_valid(hero):
			hero.extra_iframes = false


# ------------------------------------------------------------------ anti-kite / anti-camp / anti-hug bookkeeping (data "brain_camp")
func _track() -> void:
	if hero == null:
		return
	# R49 begin
	if _den:
		geo.aim_x = hero.global_position.x
		_track_parry()
	# R49 end
	var c: Dictionary = r46_data()["brain_camp"] as Dictionary
	var hp: Vector2 = hero.global_position
	var dx: float = absf(hp.x - _pos.x)
	var dy: float = stand_y() - hp.y
	_kite_f = _kite_f + 1 if (dx > float(c.get("melee_dx", 170)) or dy > float(c.get("high_dy", 90))) else 0
	if hp.distance_to(_camp_at) <= float(c.get("camp_px", 40)):
		_camp_f += 1
	else:
		_camp_at = hp
		_camp_f = 0
	if hero.grapple != null and hero.grapple.attached() and hero.grapple.anchor.distance_to(_ring_at) < 4.0:
		_ring_f += 1
	elif hero.grapple != null and hero.grapple.attached():
		_ring_at = hero.grapple.anchor
		_ring_f = 0
	else:
		_ring_f = 0
	_hug_f = _hug_f + 1 if (dx < float(c.get("hug_dx", 54)) and absf(dy) < 30.0 and hero.is_on_floor() and not on_wall) else 0


func _camp_force() -> StringName:
	var c: Dictionary = r46_data()["brain_camp"] as Dictionary
	# R49 begin: the den's pillar tops and ledges have no room to hop away from a hero at his side (the back leap clamped to the same 60 px and looped 40 times in 45 s): the claws answer
	if _hug_f >= int(c.get("hug_f", 30)) and (not _den or foot_x1() - foot_x0() >= 260.0):
		return &"hug"
	# R49 end
	if _camp_f >= int(c.get("camp_f", 150)) or _ring_f >= int(c.get("ring_f", 120)):
		return &"camp"
	if _kite_f >= int(c.get("kite_f", 60)):
		return &"kite"
	return &""


# ------------------------------------------------------------------ PLAN: decide (then POSITION moves him)
func plan_wait() -> int:
	if plan_wait_next >= 0:
		return plan_wait_next
	if chain_left > 0:
		# R51 begin: lane T: PLAN's pause between two links of a string (r51_string.think_f by phase; P1 = Run 50's 6)
		if r51_hand_f() >= 0:
			return int(per_phase(r51_str().get("think_f", [6, 6, 6])))
		# R51 end
		return int(r46_data().get("think_f", 6))
	return chain_gap()


## Off his screen (more than ~3/4 of a screen above or below him): bound to the footing nearest him first (a move, no damage). True while moving.
func come_into_view() -> bool:
	if hero == null:
		return false
	# R49 begin: the den's camera rule (everything he does starts in the view or within `near_px` of its edge)
	if _den:
		return _den_come_into_view()
	# R49 end
	var dy: float = absf(hero.global_position.y - stand_y())
	if not mv.has("lp_from") and (dy < 240.0 or on_wall):
		return false
	if on_wall:
		return not drop_from_wall()
	var nf: Dictionary = geo.nearest_footing(hero.global_position)
	var p: Dictionary = nf.get("perch", {}) as Dictionary
	if p.is_empty() or absf(((p["pos"] as Vector2).y) - stand_y()) < 4.0:
		return false
	return not bound_to_hero_footing()


## A lance or a crest still in the air or on the floor (the hazards this fight throws).
func hazards_live() -> bool:
	# R51 begin: lane T (F2 SNOW BOSS > R51 STRINGS): from r51_string.overlap_from_phase, inside a string the next link does not wait for the last move's
	# lances and crests (a lance rain during a chase: Calamity's overlapping hazards); a new string still waits for them (the breather, Keren)
	if r51_hand_f() >= 0 and chain_left > 0 and phase >= int(r51_str().get("overlap_from_phase", 9)):
		return false
	# R51 end
	for n: Node in _hazards_root.get_children():
		if n is RimefangHazards.Lance or n is RimefangHazards.Wave:
			return true
	return false


func chain_gap() -> int:
	return int(per_phase(r46_data().get("chain_gap_f", [54, 44, 36])))


func ctx_now(forced: StringName) -> Dictionary:
	var hp: Vector2 = hero.global_position if hero != null else _pos
	var span: float = foot_x1() - foot_x0()
	# R49 begin: the same ctx, with the den's extras merged in when the ported brain reads it
	var cx: Dictionary = {"phase": phase, "now": tick, "dx": absf(hp.x - _pos.x), "dy": stand_y() - hp.y, "forced": forced,
		"chain_prev": chain_prev if forced == &"" else &"", "has_walls": geo.walls.size() >= 2, "span": span,
		"high_anchor": geo.high_anchor(_pos.x, 420.0, hp.y - 230.0) != null, "high_dy": float((r46_data()["brain_camp"] as Dictionary).get("high_dy", 90))}
	if _den:
		cx.merge(r49_ctx(), true)
	return cx
	# R49 end


func decide() -> StringName:
	# R63B begin: B2 (the lead's R2): after he climbs back from the spiked pit, no new move for r63_quiet_until ticks (no death loop at the rim)
	if R63BBoss.on() and tick < r63_quiet_until:
		return R49Selector.WAIT
	# R63B end
	var forced: StringName = force_next if force_next != &"" else _camp_force()
	# R49 begin
	var saved_force: StringName = force_next  # a WAIT from the den's tree uses nothing up
	# R49 end
	force_next = &""
	if chain_left <= 0:
		var cl: Array = per_phase(r46_data().get("chain_len", [[2, 2], [2, 3], [3, 4]])) as Array
		chain_left = rng.randi_range(int(cl[0]), int(cl[1]))
		chain_prev = &""
		chains += 1
		rode_this_chain = false
		# R51 begin: lane T: a new chain starts with no string cue up (a position that gave up ended the last one)
		r51_cue = false
		# R51 end
	var id: StringName = sel.pick(ctx_now(forced))
	# R49 begin: the den's tree is waiting (its Waiter runs): the forced pick stays for the next ask, PLAN asks again
	if id == R49Selector.WAIT:
		force_next = saved_force
		return id
	# R49 end
	if id == &"":
		chain_left = 0
		chain_prev = &""
		# R51 begin: lane T: no link passed after all: the cue goes with the string
		r51_cue = false
		# R51 end
		return &""
	if forced != &"":
		stats["forced"] = int(stats["forced"]) + 1
		log_ev.append("forced_" + String(forced))
		_kite_f = 0
		_camp_f = 0
		_ring_f = 0
		_hug_f = 0
	return id


func cur_row() -> Dictionary:
	return cur.get("row", {}) as Dictionary


func begin_move(id: StringName) -> void:
	var r: Dictionary = sel.row(id)
	cur = {"id": id, "row": r, "start": tick, "sight": int(seen.get(String(id), 0))}
	if bool(r.get("attack", true)):
		chain_left -= 1
		cur["finisher"] = chain_left <= 0
	else:
		cur["finisher"] = false
		chain_left = maxi(chain_left, 1)
	cur["tell_f"] = maxi(1, learned_ticks(r.get("tell", [30, 14]), cur))
	# R51 begin: the lead (Run 51): the tempo index learned_ticks uses (0 first, 1 middle, 2 learned), for RimefangClips.resolve
	r51_tempo = clampi(int(cur.get("sight", 0)), 0, 2)
	if look != null:
		look.r51_tempo = r51_tempo
	# R51 end
	chain_prev = id
	attack_id = id
	last_attack = id
	_hits_this_move = 0
	# R50 begin: lane T: a capped bound under way is never dropped mid-air by a new move (it lands first: R46States.Position flies it on)
	var keep50: bool = mv.has("lp_f") and mv.has("lp_from")
	for k: String in ["lp_from", "lp_t", "drop_to", "bound_from", "bound_t"]:
		if not (keep50 and (k == "lp_from" or k == "lp_t")):
			mv.erase(k)
	# R50 end
	move_log.append({"id": String(id), "start": tick, "tell_f": int(cur["tell_f"]), "zone": "r46", "phase": phase, "finisher": bool(cur["finisher"])})
	if move_log.size() > 200:
		move_log.pop_front()
	move_started.emit(id)


## The tempo of a [first, learned] pair: the first sighting this session, the middle on the second, learned from the third.
func learned_ticks(v: Variant, c: Dictionary) -> int:
	var a: Array = v as Array if v is Array else [v, v]
	var first: int = int(a[0])
	var lrn: int = int(a[1]) if a.size() > 1 else first
	var n: int = int(c.get("sight", 0))
	if n <= 0:
		return first
	if n == 1:
		return roundi((float(first) + float(lrn)) * 0.5)
	return lrn


func seen_move(c: Dictionary) -> void:
	var id: String = String(c.get("id", ""))
	seen[id] = int(seen.get(id, 0)) + 1


func in_reach(c: Dictionary) -> bool:
	if hero == null:
		return true
	var reach: Array = (c.get("row", {}) as Dictionary).get("reach", [0, 9999]) as Array
	var dx: float = absf(hero.global_position.x - _pos.x)
	return dx >= float(reach[0]) - 20.0 and dx <= float(reach[1]) + 20.0


func recover_ticks() -> int:
	var r: Dictionary = cur_row()
	var fl: Dictionary = r46_data()["floors"] as Dictionary
	if not bool(cur.get("finisher", false)) and bool(r.get("attack", true)) and not sel.can_link(StringName(String(cur.get("id", ""))), ctx_now(&"")):
		cur["finisher"] = true  # no link can follow it now: it ends the chain, so it gets the long window
		chain_left = 0
	if bool(cur.get("finisher", false)):
		# R51 begin: lane T: the punish window after a string (or a lone move): its recovery + the breath after it is at least window_min_f (one full hero combo +
		# the run to him, RESEARCH.md s.3), whatever the phase's shorter breath
		if r51_hand_f() >= 0 and bool(r.get("attack", true)):
			var r51_wm: int = int(per_phase(r51_str().get("window_min_f", [0, 0, 0])))
			return maxi(maxi(int(r.get("recover_f", 24)), int(fl.get("finisher_recover", 24))), r51_wm - chain_gap())
		# R51 end
		return maxi(int(r.get("recover_f", 24)), int(fl.get("finisher_recover", 24)))
	var gap: int = maxi(int(per_phase(r46_data().get("link_gap_f", [18, 15, 12]))), int(fl.get("link_gap", 12)))
	if String(r.get("kind", "")) in ["pounce", "dive"]:
		gap = maxi(gap, 16)  # the landing is drawn
	if not bool(r.get("attack", true)):
		gap = 1
	# R51 begin: lane T: a link in a string skips its end pose (hand_f ticks) when its kind is in skip_kinds (the rakes: a melee combo's end pose; the flights
	# keep their drawn landing, the roar and the slam their way down, the tail sweep its turn); the recovery drawing keeps its own pace (r51_draw_n: only its
	# first part shows, never fast-forwarded)
	var r51_hf: int = r51_hand_f()
	if r51_hf > 0 and bool(r.get("attack", true)) and (r51_str().get("skip_kinds", []) as Array).has(String(r.get("kind", ""))):
		cur["r51_draw_n"] = gap
		gap = mini(gap, r51_hf)
	# R51 end
	return gap


func end_move() -> void:
	if cur.is_empty() or bool(cur.get("logged", false)):
		return
	cur["logged"] = true
	fight_log.append({"id": String(cur.get("id", "")), "tell_f": int(cur.get("tell_f", 0)), "sight": int(cur.get("sight", 0)), "finisher": bool(cur.get("finisher", false)),
		"hits_on_hero": _hits_this_move, "window_hits": window_hits, "phase": phase})
	if fight_log.size() > 300:
		fight_log.pop_front()


func log_hit(_id: StringName) -> void:
	_hits_this_move += 1
	stats["hits_on_hero"] = int(stats["hits_on_hero"]) + 1


func per_phase(v: Variant) -> Variant:
	if v is Array:
		var a: Array = v as Array
		return a[clampi(phase - 1, 0, a.size() - 1)] if not a.is_empty() else null
	return v


# ------------------------------------------------------------------ the place: footing, runs, bounds
func stand_y() -> float:
	return (foot["pos"] as Vector2).y if not foot.is_empty() else floor_y


func foot_x0() -> float:
	return float(foot.get("x0", geo.x_min())) if not foot.is_empty() else geo.x_min()


func foot_x1() -> float:
	return float(foot.get("x1", geo.x_max())) if not foot.is_empty() else geo.x_max()


func on_main_footing() -> bool:
	var mf: Dictionary = geo.main_footing()
	return not on_wall and not foot.is_empty() and not mf.is_empty() and (foot["pos"] as Vector2) == (mf["pos"] as Vector2)


func hero_feet() -> Vector2:
	return hero.global_position if hero != null else _pos


func hero_c() -> Vector2:
	return _hero_c()


func face_hero() -> void:
	if hero != null and absf(hero.global_position.x - _pos.x) > 2.0:
		facing_f = 1 if hero.global_position.x >= _pos.x else -1


func hero_on_my_footing() -> bool:
	if hero == null or on_wall:
		return false
	var hp: Vector2 = hero.global_position
	return hp.x >= foot_x0() - 30.0 and hp.x <= foot_x1() + 30.0 and hp.y <= stand_y() + 6.0 and hp.y > stand_y() - 220.0


## Where the claws start from: spot_dx in front of him on the side she is on (on her footing).
func claw_spot_x(dx: float) -> float:
	var hx: float = hero.global_position.x if hero != null else _pos.x
	var side: float = -1.0 if _pos.x < hx else 1.0
	return clampf(hx + side * dx, foot_x0(), foot_x1())


## A spot inside a move's reach band (the middle of it), on her footing, on her side of him.
func band_spot_x(r: Dictionary) -> float:
	var hx: float = hero.global_position.x if hero != null else _pos.x
	var reach: Array = r.get("reach", [0, 9999]) as Array
	var dx: float = absf(hx - _pos.x)
	if dx >= float(reach[0]) and dx <= float(reach[1]):
		return _pos.x
	var want: float = clampf(float(r.get("spot_dx", 200)), float(reach[0]), float(reach[1]))
	var side: float = -1.0 if _pos.x < hx else 1.0
	var x: float = clampf(hx + side * want, foot_x0(), foot_x1())
	if absf(x - hx) < float(reach[0]):
		x = clampf(hx - side * want, foot_x0(), foot_x1())  # cornered: the other side
	return x


func run_to(x: float) -> bool:
	var sp: float = float((data().get("speed", {}) as Dictionary).get("run", 6.5))
	# R50 begin: lane T: the ramped gait drawn by distance (r50_gait_to) when R50 TELEGRAPHS carries the "gait" table
	if not (r46_data().get("gait", {}) as Dictionary).is_empty():
		return r50_gait_to(x, sp)
	# R50 end
	var done: bool = _walk_to(clampf(x, foot_x0(), foot_x1()), sp)
	_pos.y = stand_y()
	_draw_walk()
	return done or absf(_pos.x - clampf(x, foot_x0(), foot_x1())) < 1.0


# R50 begin: lane R (Run 50): the hit flinch. With F2 SNOW BOSS > R50 FRAMES ON and the rimefang_r50 `flinch` clip present, a hit that lands while
# no move runs (cur empty: the plan / idle), no window is open and he is not on a wall marks the tick; idle_look then draws the flinch (14 ticks:
# the head snaps back, the jaw opens, the body recoils and settles) instead of the breathing idle, its first 4 ticks on the _red twin (the hit flash,
# never a modulate). A move that starts meanwhile simply draws over it (the flinch never interrupts a move or a parry window).
var r50_flinch_t: int = -100000


func r50_flinch_mark() -> void:
	if not F2Tunables.get_b(F2Tunables.R50_FRAMES, F2Tunables.R50_FRAMES_DEFAULT):
		return
	if not cur.is_empty() or window_open or on_wall:
		return
	if look.a_clip("flinch").is_empty():
		return
	# R51 begin: lane R (agreed with T, Q's flinch audit b): a hit while the flinch runs keeps it going before the recoil peak, and after it jumps back to the peak
	if F2Tunables.get_b(F2Tunables.R51_TRANSITIONS, F2Tunables.R51_TRANSITIONS_DEFAULT) and r51_flinch_rehit():
		return
	# R51 end
	r50_flinch_t = tick


func r50_flinch_draw() -> bool:
	var t: int = tick - r50_flinch_t
	if t < 0 or t >= 40:
		return false
	var fc: Dictionary = look.a_clip("flinch")
	if fc.is_empty() or t >= int(fc.get("total", 14)):
		return false
	_put_a(fc, RimefangClips.frame_at(fc, t), "_red" if t < 4 else "", "stalk")
	# R51 begin: lane R (agreed with T, Q's flinch audit a): the flinch's first draw is t 1, so drawing 0 never showed: drawn one tick back
	if F2Tunables.get_b(F2Tunables.R51_TRANSITIONS, F2Tunables.R51_TRANSITIONS_DEFAULT):
		_put_a(fc, RimefangClips.frame_at(fc, maxi(0, t - 1)), "_red" if t < 4 else "", "stalk")
	# R51 end
	return true


# the turn-around: from idle_look only (never in a move), not on a wall: a hero who has crossed to the other side is answered by the rimefang_r50 `turn`
# clip (the body gathers, the sprite flips on its drawing events.tell_end, it ungathers); facing_f changes at the flip, face_hero is not reached meanwhile
var r50_turn_t: int = -100000
var r50_turn_to: int = 1
var r50_skid_t: int = -100000  ## a run that stops straight into idle_look (no gait skid on the way) brakes on the skid first (in-game log, 20:10)
var r50_land_t: int = -100000  ## a flight whose last drawing was the forepaws' strike (flight's next-to-last) lands on the squash first (in-game log, 20:20)


func r50_turn_draw() -> bool:
	if on_wall or not F2Tunables.get_b(F2Tunables.R50_FRAMES, F2Tunables.R50_FRAMES_DEFAULT):
		return false
	var fl: Dictionary = look.a_clip("flight")
	if not fl.is_empty():
		var land_i: int = int(fl.get("frames", 1)) - 1
		if String(a_cur.get("id", "")) == "flight" and _cur_frame == land_i - 1:
			r50_land_t = tick
		var fh: PackedInt32Array = fl.get("holds", PackedInt32Array()) as PackedInt32Array
		var tl: int = tick - r50_land_t
		if tl >= 0 and tl < (fh[land_i] if land_i < fh.size() else 4):
			_put_a(fl, land_i, "", "stalk")
			return true
	var sk: Dictionary = look.a_clip("skid")
	if not sk.is_empty():
		if String(a_cur.get("id", "")) in ["gallop", "gallop_in"]:
			r50_skid_t = tick
		var ts: int = tick - r50_skid_t
		if ts >= 0 and ts < int(sk.get("total", 7)):
			_put_a(sk, RimefangClips.frame_at(sk, ts), "", "stalk")
			return true
	var tc: Dictionary = look.a_clip("turn")
	if tc.is_empty():
		return false
	var total: int = int(tc.get("total", 14))
	var t: int = tick - r50_turn_t
	if t < 0 or t >= total:
		if hero == null or absf(hero.global_position.x - _pos.x) <= 24.0:
			return false
		var want: int = 1 if hero.global_position.x >= _pos.x else -1
		if want == facing_f:
			return false
		r50_turn_t = tick
		r50_turn_to = want
		t = 0
	var f: int = RimefangClips.frame_at(tc, t)
	if f >= R46Look.ev_of(tc, "tell_end", 0):
		facing_f = r50_turn_to
	_put_a(tc, f, "", "stalk")
	return true


# R50 end
func idle_look() -> void:
	# R50 begin: lane R: the turn-around (R50 FRAMES) before the instant face_hero flip
	if r50_turn_draw():
		return
	# R50 end
	face_hero()
	if on_wall:
		draw_cling(false)
		return
	if hero != null and absf(hero.global_position.x - _pos.x) > 260.0 and hero_on_my_footing():
		_pos.x = clampf(_pos.x + float(facing_f) * 1.4, foot_x0(), foot_x1())  # a far hero is stalked, slowly, while she breathes between strings
		_draw_walk()
		return
	# R50 begin: lane R: a hit taken while it stands plays the flinch over the idle
	if r50_flinch_draw():
		return
	# R50 end
	var ai: Dictionary = look.a_clip("idle")
	if not ai.is_empty():
		_put_a(ai, RimefangClips.frame_at(ai, tick), "", "stalk")  # lane A's breathing idle (a loop by its own holds)
		return
	_put("idle", _pingpong(tick / IDLE_HOLD, frames_of("idle")), "", "stalk")


func _draw_walk() -> void:
	# R50 begin: lane T: walk / gallop by DISTANCE (r50_draw_gait) with the "gait" table
	if not (r46_data().get("gait", {}) as Dictionary).is_empty():
		r50_draw_gait()
		return
	# R50 end
	var aw: Dictionary = look.a_clip("walk")
	if not aw.is_empty():
		_put_a(aw, RimefangClips.frame_at(aw, tick), "", "stalk")  # lane A's walk cycle
		return
	_put("walk", int(tick / WALK_HOLD) % maxi(1, frames_of("walk")), "", "stalk")


func bound_arc(from: Vector2, to: Vector2, k: float, apex: float) -> void:
	_pos = _arc_point(from, to, clampf(k, 0.0, 1.0), apex)
	if to.x != from.x:
		facing_f = 1 if to.x > from.x else -1


const BODY_CY: float = 44.0  ## the body's middle above its feet: a flight drawing (centred) flies on the middle, so it never sinks into the floor at take-off or landing


## A bound (no damage) to a point on a footing over `f` ticks: the drawn leap flies the body's MIDDLE from where it is to above the landing; true on arrival
## (then she stands there). From a wall the cling's middle is already the body's middle.
func _bound_settle(to: Vector2, f: int, apex: float) -> bool:
	# R51 begin: lane Q (AUDIT 8, lane T's P2 log t1124-1125, pop_known "flight (within)"): a bound that would start within R51QFixes.LAND_HOLD_F ticks of the
	# last landing shows that landing's crouch first (Run 50 bounded again the next tick: flight d12 -> flight d0 flipped, a 46 px pop, no landing drawing)
	if R51QFixes.on() and not mv.has("lp_from") and not on_wall and R51QFixes.landing_hold(self):
		return false
	# R51 end
	if not mv.has("lp_from"):
		mv["lp_from"] = _pos if on_wall else _pos + Vector2(0.0, -BODY_CY)
		mv["lp_t"] = 0
		# R50 begin: lane T: a bound (no damage: a reposition, the break's leap) flies at most bound.px_f (10) a tick, planned once at its start
		r50_plan_bound(to, f, apex)
		# R50 end
	# R50 begin: lane T: a capped bound keeps its own target
	if mv.has("lp_f") and mv.has("lp_to"):
		to = mv["lp_to"] as Vector2
	# R50 end
	mv["lp_t"] = int(mv["lp_t"]) + 1
	var a: Vector2 = mv["lp_from"] as Vector2
	var b2: Vector2 = to + Vector2(0.0, -BODY_CY)
	# R50 begin
	var k: float = clampf(float(mv["lp_t"]) / float(maxi(1, int(mv.get("lp_f", f)))), 0.0, 1.0)
	# R50 end
	var prev: Vector2 = _pos
	# R50 begin
	_pos = _arc_point(a, b2, k, float(mv.get("lp_apex", apex)))
	# R50 end
	if b2.x != a.x:
		facing_f = 1 if b2.x > a.x else -1
	# R50 begin: lane T: a capped bound is drawn on the flight clip by its tick (lane R's `flight`, else the pounce's strike drawings: a leap, never Run 45's
	# angle-binned dive), its feet on the body's middle + BODY_CY, so they never go under the footing it lands on (the lead, 18:45: a vertical dive sank 20 px)
	var drawn50: bool = mv.has("lp_f") and r50_draw_flight(b2 - a, false, "pounce", int(mv["lp_t"]), int(mv["lp_f"]))
	if not drawn50:
		_show_pounce(_pos - prev if _pos.distance_to(prev) > 0.5 else b2 - a, false)
	if k >= 1.0:
		mv.erase("lp_from")
		mv.erase("lp_t")
		settle_on(to)
		if drawn50:
			body.position.y -= BODY_CY  # he stands now: _pos is his feet, so the landing drawing's feet go on them (not BODY_CY under the floor)
		# R51 begin: lane Q (AUDIT 8): the landing's tick (a bound within R51QFixes.LAND_HOLD_F ticks shows the landing first)
		if R51QFixes.on():
			R51QFixes.mark_landed(self)
		# R51 end
		return true
	# R50 end
	return false


# R50 begin: lane T (GG 25 Nov: "jumps way too fast"): with data/bosses/rimefang_r50.json's "bound" table (F2 SNOW BOSS > R50 TELEGRAPHS) every bound flies at most
# bound.px_f a tick at any tick of its arc (Run 49: the den's break leap 26 px a tick, a bound to his footing 380 px in 22 ticks); the apex shrinks with a short
# bound (apex_k x the distance, at least apex_min, never above the caller's). Planned once at the bound's start (Run 49 re-read the break's ticks every tick).
func r50_plan_bound(to: Vector2, f: int, apex: float) -> void:
	mv.erase("lp_f")
	mv.erase("lp_apex")
	mv.merge(r50_bound_plan(mv["lp_from"] as Vector2, to + Vector2(0.0, -BODY_CY), f, apex), true)
	if mv.has("lp_f"):
		mv["lp_to"] = to  # a capped bound flies to the target it started for (the hero moving under it never bends it mid-air)
		mv["lp_f0"] = f
		mv["lp_apex0"] = apex


## The wall launch's two faces with R50 TELEGRAPHS: the one he clings on on the hero's screen (his x +- 320, the cling's ~96 px body inside it), the far one within 200 px of it; the clung one within
## the shortest run of where he stands (or lands, mid-bound), the one he crosses to LAUNCH_MIN_PX..launch_max_px away (never the same pillar); the shortest run wins, then
## the far face nearer the hero. {} when no such pair (Run 49's picks then).
func r50_wall_pair() -> Dictionary:
	return r50_wall_pair_for(hero_feet())


func r50_wall_pair_for(hf: Vector2) -> Dictionary:
	var v0: float = hf.x - 320.0
	var v1: float = hf.x + 320.0
	var from_x: float = (mv["lp_to"] as Vector2).x if mv.has("lp_to") and mv.has("lp_from") else _pos.x
	var on_screen: Callable = func(f: Dictionary) -> bool:
		var x: float = (f["pos"] as Vector2).x
		if x < v0 + 8.0 or x > v1 - 8.0:
			return false
		return x + 96.0 <= v1 if f.get("kind", &"wall_l") == &"wall_l" else x - 96.0 >= v0
	var best: Dictionary = {}
	var bd: float = INF
	for fa: Dictionary in geo.faces():
		if not bool(on_screen.call(fa)):
			continue
		var run_d: float = absf((fa["pos"] as Vector2).x - from_x)  # (no cap: he runs into the hero's screen, R46States.Position waits up to 200 ticks)
		for fb: Dictionary in geo.faces():
			var fbx: float = (fb["pos"] as Vector2).x
			if fb == fa or fbx < v0 - 200.0 or fbx > v1 + 200.0 or (String(fb.get("pillar", "")) != "" and fb.get("pillar", "") == fa.get("pillar", "x")):
				continue  # the far face within 200 px of his view (the den's camera leans toward the boss: the crossing stays in the frame)
			var gap: float = absf((fb["pos"] as Vector2).x - (fa["pos"] as Vector2).x)
			if gap < R46Geo.LAUNCH_MIN_PX or gap > geo.launch_max_px:
				continue
			# away from the face he clings to (Run 49 launched off a pillar's east face to the west wall, through the pillar, and was pushed out of it 90 px down),
			# and no pillar's body between the two faces
			var ax: float = (fa["pos"] as Vector2).x
			var bx: float = (fb["pos"] as Vector2).x
			if (bx > ax) != (fa.get("kind", &"wall_l") == &"wall_l"):
				continue
			var blocked: bool = false
			for pl: Dictionary in geo.pillars:
				if float(pl.get("x1", 0.0)) > minf(ax, bx) + 1.0 and float(pl.get("x0", 0.0)) < maxf(ax, bx) - 1.0:
					blocked = true
			if blocked:
				continue
			var score: float = run_d + 0.25 * absf((fb["pos"] as Vector2).x - hf.x)
			if score < bd:
				bd = score
				best = {"from": fa, "far": fb}
	return best


## The lance rain (R50 TELEGRAPHS, ice_lances.rain): n spurs on a line near the top of his screen (the view's top + 56, under the HUD; at least 120 px above his feet), the first
## over where he stands, the others rain_dx apart to either side (a gap to stand in between), inside his footing. Each falls straight down onto its footprint.
func r50_rain_spurs(n: int) -> Array:
	var lr: Dictionary = (r46_data()["moves"] as Dictionary).get("ice_lances", {}) as Dictionary
	var hf: Vector2 = hero_feet()
	var v: Rect2 = cam_view()
	var top: float = minf((v.position.y + 56.0) if v.size != Vector2.ZERO else hf.y - 180.0, hf.y - 120.0)  # under the HUD's band (its bars fill the top ~44 px)
	var dx: float = float(lr.get("rain_dx", 130.0))
	var side: float = 1.0 if _pos.x < hf.x else -1.0
	var xs: Array[float] = [hf.x]
	var flank: float = float(lr.get("rain_flank_px", 0.0))
	if flank > 0.0:
		# the roar is no free punish window: the next lances fall at his own flanks (the hero's side first), so hugging him while he roars means a footprint
		xs.append(_pos.x + side * flank)
		xs.append(_pos.x - side * flank)
	for k: int in range(1, 3):
		xs.append(hf.x + side * dx * float(k))
		xs.append(hf.x - side * dx * float(k))
	var nf: Dictionary = geo.footing_at(hf.x, hf.y - 4.0)
	var x0: float = float(nf.get("x0", geo.x_min())) + 20.0
	var x1: float = float(nf.get("x1", geo.x_max())) - 20.0
	var out: Array = []
	for x: float in xs:
		if out.size() >= n:
			break
		var cx: float = clampf(x, x0, maxf(x0, x1))
		var clash: bool = false
		for q: Variant in out:
			if absf((q as Vector2).x - cx) < float(lr.get("mark_w", 40.0)) + 30.0:
				clash = true  # never two footprints closer than a body (a gap to stand in)
		if not clash:
			out.append(Vector2(cx, roundf(top)))
	return out


## The coiled cling (lane R's `coil_wall`, R50 FRAMES: the cling compressed, a loop) for a wall tell that is about to leap (the wall launch, the dive's hang); Run 49's
## draw_cling when the clip is not there.
func r50_draw_coil_wall(red: bool) -> void:
	var cw: Dictionary = look.a_clip("coil_wall")
	if cw.is_empty():
		draw_cling(red)
		return
	_put_a(cw, RimefangClips.frame_at(cw, tick), "_red" if red else "", "cling_red" if red else "cling", 1 if wall_side > 0 else -1)
	hurtbox.rect = Rect2(0, -88, 92, 176) if wall_side < 0 else Rect2(-92, -88, 92, 176)


## The floor a rain lance from x lands on (his footing's line under it).
func r50_rain_floor(x: float) -> float:
	var hf: Vector2 = hero_feet()
	return landing_point(Vector2(x, hf.y - 4.0)).y


## The rain's footprints on the floor under its spurs: pulsing in the roar, hot in its last 12 ticks and while the lances fall.
func r50_rain_marks(spurs: Array, hot: bool, r: Dictionary) -> void:
	var c: Color = RED_LINE if hot or (tick / 6) % 2 == 0 else RED_MID
	var sl: float = float(r.get("streak_px", 56.0))
	for v: Variant in spurs:
		var p: Vector2 = (v as Vector2).round()
		r50_bar(p.x, r50_rain_floor(p.x), float(r.get("mark_w", 40.0)), c, RED_HOT if hot else Color(0, 0, 0, 0))
		# the ceiling warning: a solid 3 px crimson streak down the lance's column from where it will fall (the lead, 20:35: the 5 px squares hid under the HUD),
		# its head RED_HOT once hot (the brightest thing on screen)
		_mark_rect(Rect2(p.x - 1.0, p.y, 3.0, sl), c, true, 0)
		_mark_rect(Rect2(p.x - 2.0, p.y - 2.0, 5.0, 4.0), RED_HOT if hot else c, true, 0)


## {lp_f, lp_apex} for a bound of the body's middle from `a` to `b2` ({} with the row OFF: no "bound" table).
static func r50_bound_plan(a: Vector2, b2: Vector2, f: int, apex: float) -> Dictionary:
	var bt: Dictionary = r46_data().get("bound", {}) as Dictionary
	var px_f: float = float(bt.get("px_f", 0.0))
	if px_f <= 0.0:
		return {}
	var ap: float = minf(apex, maxf(float(bt.get("apex_min", 30.0)), float(bt.get("apex_k", 0.15)) * a.distance_to(b2)))
	return {"lp_apex": ap, "lp_f": R46Moves.r50_flight_ticks(a, b2, ap, px_f, f)}


# R50 end
func bound_to_main() -> bool:
	var mf: Dictionary = geo.main_footing()
	if mf.is_empty():
		return true
	var hx: float = hero.global_position.x if hero != null else _pos.x
	var x: float = clampf(_pos.x, float(mf.get("x0", 0.0)), float(mf.get("x1", 0.0)))
	if absf(x - hx) < 80.0:
		x = clampf(hx + (120.0 if x < hx else -120.0) * -1.0, float(mf.get("x0", 0.0)), float(mf.get("x1", 0.0)))
	return _bound_settle(Vector2(x, (mf["pos"] as Vector2).y), 22, 60.0)


func bound_to_hero_footing() -> bool:
	if hero == null:
		return true
	var nf: Dictionary = geo.nearest_footing(hero.global_position)
	var at: Vector2 = nf.get("at", _pos) as Vector2
	var p: Dictionary = nf.get("perch", {}) as Dictionary
	if not p.is_empty():
		var side: float = -1.0 if _pos.x < at.x else 1.0
		# R49 begin: in the den he lands a camera's half-width away (380 px), not on top of him
		var land_px: float = float(den_cfg().get("bound_land_px", 380)) if _den else 100.0
		at.x = clampf(at.x + side * land_px, float(p.get("x0", at.x)), float(p.get("x1", at.x)))
		# R49 end
	return _bound_settle(at, 22, 60.0)


func drop_from_wall() -> bool:
	if not mv.has("drop_to"):
		mv["drop_to"] = landing_point(_pos + Vector2(float(-wall_side) * 60.0, 0.0))
	if _bound_settle(mv["drop_to"] as Vector2, 18, 30.0):
		mv.erase("drop_to")
		return true
	return false


func landing_point(p: Vector2) -> Vector2:
	var f: Dictionary = geo.footing_at(p.x, p.y)
	if not f.is_empty():
		return Vector2(clampf(p.x, float(f.get("x0", p.x)), float(f.get("x1", p.x))), (f["pos"] as Vector2).y)
	var nf: Dictionary = geo.nearest_footing(p)
	return nf.get("at", Vector2(p.x, floor_y)) as Vector2


func settle_on(p: Vector2) -> void:
	_pos = p
	on_wall = false
	mv.erase("bound_from")
	mv.erase("bound_t")
	mv.erase("lp_from")
	mv.erase("lp_t")
	mv.erase("drop_to")
	foot = _footing_for(p + Vector2(0.0, 2.0))
	if not foot.is_empty():
		_pos.y = (foot["pos"] as Vector2).y


func landed_on_footing() -> bool:
	var feet: Vector2 = _pos + Vector2(0.0, 30.0)
	for p: Dictionary in geo.footings:
		var fy: float = (p["pos"] as Vector2).y
		if feet.x >= float(p.get("x0", 0.0)) and feet.x <= float(p.get("x1", 0.0)) and feet.y >= fy and feet.y <= fy + 40.0:
			settle_on(Vector2(feet.x, fy))
			return true
	return false


func clamp_in_segment(p: Vector2) -> Vector2:
	return Vector2(clampf(p.x, geo.x_min() + 30.0, geo.x_max() - 30.0), clampf(p.y, geo.rect.position.y + 40.0, geo.rect.end.y - 10.0))


func cling_on(w: Dictionary) -> void:
	if w.is_empty():
		return
	on_wall = true
	wall_side = 1 if w.get("kind", &"wall_r") == &"wall_r" else -1
	_pos.x = (w["pos"] as Vector2).x
	_pos.y = clampf(_pos.y, float(w.get("y0", _pos.y - 300.0)) + 40.0, float(w.get("y1", _pos.y)))
	facing_f = -wall_side


func climb_toward(ty: float, sp: float) -> void:
	_pos.y = move_toward(_pos.y, ty, sp)


## Where he is GOING (the line pounce): the ring he is pulling to (or hangs on), else 12 ticks ahead of his flight, else where he stands.
func predict_target(lead_f: int) -> Vector2:
	if hero == null:
		return _pos
	var g: Grapple = hero.grapple
	var p: Vector2 = hero.global_position
	if g != null and g.attached():
		p = g.anchor - Grapple.PULL_OFFSET  # his feet when the hand reaches the anchor
	elif not hero.is_on_floor():
		p = hero.global_position + hero.velocity * float(lead_f) / 60.0
	return clamp_in_segment(p + Vector2(0.0, -24.0))


# ------------------------------------------------------------------ drawing (lane A's clips through R46Look, else Run 45's strips)
func draw_seg(clip: String, seg: StringName, k: float, variant: String, pose_name: String) -> void:
	var pk: Dictionary = look.pick(clip, seg, k)
	if pk.is_empty():
		_put("idle", 0, "", pose_name)
		return
	if pk.get("source", &"") == &"a":
		_put_a(pk["clip"] as Dictionary, int(pk["frame"]), variant, pose_name)
		return
	if not _put(String(pk["strip"]), int(pk["frame"]), variant, pose_name):
		_put("idle", 0, "", pose_name)


## One frame of a lane A clip on the body: the clip's origin (its feet line, or its middle for a flight clip) on _pos, mirrored with her facing.
## Lane A's RimefangClips (game/bosses/snow/rimefang_clips.gd): `texture` (one row; `texture_red` / `texture_gold` when a move has them), `cell`, `ground_y` (the feet
## row), `anchor_x` (the body's middle column), and its static region(c, f) / origin_offset(c, flip) / socket(c, f, name, flip). The clip's feet go on _pos.
var a_cur: Dictionary = {}  ## the lane A clip on the body now ({} = a Run 45 strip)


func _put_a(c: Dictionary, frame: int, variant: String, pose_name: String, flip_override: int = 0) -> void:
	# R51 begin: the lead (Run 51): the one clip dispatch hook. RimefangClips.resolve(id, tempo, prev_id) names the clip to show (lane R: a tempo twin, a bridge
	# when the clip that was showing is the bridge's "from"); a stub returning id, so OFF is Run 50 exactly
	var r51_id: String = String(c.get("id", ""))
	if r51_id != "":
		var r51_to: String = RimefangClips.resolve(r51_id, r51_tempo, _cur_clip)
		if r51_to != r51_id:
			var r51_c: Dictionary = RimefangClips.clip(StringName(r51_to))
			if not r51_c.is_empty():
				c = r51_c
	# R51 end
	var tex: Texture2D = c.get("texture" + variant, null) as Texture2D
	if tex == null and variant != "":
		var vc: Dictionary = look.a_clip(String(c.get("id", "")) + variant)  # lane A's tell variants are clips of their own (rake1_red, rake1_gold, roll_red, pounce_red), the same JSON
		if not vc.is_empty():
			tex = vc.get("texture", null) as Texture2D
	if tex == null:
		tex = c.get("texture", c.get("tex", null)) as Texture2D
	if tex == null:
		return
	var cell: Vector2i = c.get("cell", Vector2i(256, 176)) as Vector2i
	var n: int = maxi(1, int(c.get("frames", tex.get_width() / maxi(1, cell.x))))
	var f: int = clampi(frame, 0, n - 1)
	pose = pose_name
	_cur_clip = String(c.get("id", "a"))
	_cur_frame = f
	a_cur = c
	# R51 begin: the clip showing now is the next pick's prev_id
	if look != null:
		look.r51_prev = _cur_clip
	# R51 end
	body.texture = tex
	body.region_enabled = true
	var reg: Variant = look.a_call(&"region", [c, f])
	# R51 begin: lane R (Run 51, agreed with T): the fallback reader knows multi-row sheets (cols = texture width / cell.x), as RimefangClips.region does
	var r51_cols: int = maxi(1, tex.get_width() / maxi(1, cell.x))
	body.region_rect = reg as Rect2 if reg is Rect2 else Rect2(float((f % r51_cols) * cell.x), float((f / r51_cols) * cell.y), float(cell.x), float(cell.y))
	# R51 end
	body.flip_h = facing_f < 0 if flip_override == 0 else flip_override < 0
	var off: Variant = look.a_call(&"origin_offset", [c, body.flip_h])
	if off is Vector2:
		body.position = off as Vector2
	else:
		var ax: int = int(c.get("anchor_x", cell.x / 2))
		var gy: int = int(c.get("ground_y", cell.y - 1))
		body.position = Vector2(-float(cell.x - 1 - ax) if body.flip_h else -float(ax), -float(gy))
	_set_hurtbox(pose_name)


## The back socket in the world: lane A's `back_anchor` of the frame on the body, else found on the drawing's silhouette (R46Look).
func back_anchor_world() -> Vector2:
	var a_drawn: bool = not a_cur.is_empty() and body.texture != null and (body.texture == a_cur.get("texture", null) or body.texture == a_cur.get("texture_red", null) or body.texture == a_cur.get("texture_gold", null))
	if a_drawn:
		var s: Variant = look.a_call(&"socket", [a_cur, _cur_frame, &"back_anchor", body.flip_h])
		if s is Vector2:
			return (global_position + (s as Vector2)).round()
	return look.back_anchor_world(self, body).round()


func draw_flight(dir: Vector2, red: bool, k: float = -1.0) -> void:
	var clip: String = String(cur_row().get("clip", "pounce"))
	# R50 begin: lane T: an R50 flight (cur has flight_f) keeps its launch and landing drawings at their own holds and fills the middle (lane R's `flight` clip when it exists)
	if k >= 0.0 and cur.has("flight_f") and r50_draw_flight(dir, red, clip, roundi(k * float(cur["flight_f"])), int(cur["flight_f"])):
		return
	# R50 end
	if k >= 0.0 and not look.a_clip(clip).is_empty():
		if dir.x != 0.0:
			facing_f = 1 if dir.x > 0.0 else -1
		draw_seg(clip, &"strike", k, "_red" if red else "", "pounce_red_5" if red else "pounce_5")
		body.position.y += BODY_CY  # a flight flies the body's middle; lane A's clips put the FEET on the origin
		hurtbox.rect = Rect2(-52, -34, 104, 68)
		return
	# R51 begin: lane R (agreed with T): a flight with no table draws the rig's angled flight (R46Look.r51_flight_ang), not Run 45's leap strips
	if F2Tunables.get_b(F2Tunables.R51_TRANSITIONS, F2Tunables.R51_TRANSITIONS_DEFAULT) and look.r51_flight_ang(self, dir, red):
		return
	# R51 end
	_show_pounce(dir, red)


func draw_cling(red: bool) -> void:
	var cc: Dictionary = look.a_clip("cling")
	var cl: Dictionary = look.a_clip("climb")
	if not cl.is_empty() and absf(_pos.y - _prev_y) > 0.5:
		cc = cl  # moving up or down the wall: lane A's climb loop (the same wall origin)
	if not cc.is_empty():
		# lane A's cling: origin "wall" (the paws on the face at anchor_x, the body's middle at ground_y), drawn with the wall on its RIGHT: mirrored for a left wall
		_put_a(cc, RimefangClips.frame_at(cc, tick), "_red" if red else "", "cling_red" if red else "cling", 1 if wall_side > 0 else -1)
		hurtbox.rect = Rect2(0, -88, 92, 176) if wall_side < 0 else Rect2(-92, -88, 92, 176)
		return
	if not _put_cling("cling_red" if red else "cling", wall_side):
		_show("cling", wall_side)


func draw_hang(red: bool) -> void:
	_put("coil", 2 + (tick / 6) % 2, "_red" if red else "", "crouch_red" if red else "crouch")


## The roll's rev in the tell: the four tight balls on the floor (feet = _pos), never one held > 10 ticks.
func draw_ball_rev(t: int) -> void:
	var rs: Texture2D = strip("roll_red")
	if rs == null:
		rs = strip("roll")
	if rs == null or frames_of("roll") < 15:
		_put("coil", 3, "_red", "crouch_red")
		return
	var idx: int = REV_BALLS[(t / maxi(2, 10 - t / 6)) % REV_BALLS.size()]
	body.texture = rs
	body.region_enabled = true
	body.region_rect = Rect2(float(idx * CELL_W), 0.0, float(CELL_W), float(CELL_H))
	body.flip_h = facing_f < 0
	body.position = Vector2(-float(CELL_W / 2), -142.0)
	pose = "ball_red_0"
	hurtbox.rect = Rect2(-36, -78, 72, 72)
	if t % 2 == 0:
		_scrape(Vector2(_pos.x, stand_y() - 2.0), 0, 0.8)


# ------------------------------------------------------------------ marks (crimson = danger, the brightest; whole pixels; never dotted)
func clear_marked() -> void:
	_marked.clear()


func claw_box(r: Dictionary) -> Rect2:
	var reach: float = float(r.get("box_reach", 92))
	var bh: float = float(r.get("box_h", 80))
	return Rect2(_pos.x + (8.0 if facing_f > 0 else -8.0 - reach), _pos.y - bh - 4.0, reach, bh)


func claw_tell_marks(r: Dictionary, hot: bool) -> void:
	_claw_marks(claw_box(r), RED_LINE if hot else RED_MID)
	_eye_glint(RED_HOT if hot else RED_MID)


func target_mark(p: Vector2, hot: bool) -> void:
	var at: Vector2 = landing_point(p) if geo.footing_at(p.x, p.y).size() > 0 else p
	_landing_streak(at, false, RED_LINE if hot else RED_MID, hot)
	_eye_glint(RED_HOT if hot else RED_MID)


func wall_line_mark(_c: Dictionary, y: float, hot: bool) -> void:
	var far: Dictionary = geo.wall_far(_pos.x)
	if far.is_empty():
		return
	var fx: float = (far["pos"] as Vector2).x
	_landing_streak(Vector2(fx + (3.0 if far.get("kind", &"wall_l") == &"wall_l" else -3.0), y), true, RED_LINE if hot else RED_MID, hot)
	_eye_glint(RED_HOT if hot else RED_MID)


func roll_tell_marks(_c: Dictionary, hot: bool) -> void:
	var dirx: float = 1.0 if _pos.x < (foot_x0() + foot_x1()) * 0.5 else -1.0
	var end_x: float = foot_x1() if dirx > 0.0 else foot_x0()
	_landing_streak(Vector2(end_x, stand_y() - 40.0), true, RED_LINE if hot else RED_MID, hot)


func slam_marks(both: bool, hot: bool) -> void:
	var c: Color = RED_LINE if hot else RED_MID
	var y: float = stand_y() - 2.0
	var x0: float = _pos.x + float(facing_f) * 70.0
	var x1: float = foot_x1() if facing_f > 0 else foot_x0()
	_mark_line(Vector2(x0, y), Vector2(x1, y), c, 2)
	if both:
		var x2: float = _pos.x - float(facing_f) * 70.0
		_mark_line(Vector2(x2, y), Vector2(foot_x0() if facing_f > 0 else foot_x1(), y), c, 2)
	_eye_glint(RED_HOT if hot else RED_MID)


func speed_streak(dir: Vector2) -> void:
	if tick % 2 == 0:
		for i: int in 2:
			_bit(_pos - dir * float(30 + i * 10) + Vector2(0.0, float(rng.randi_range(-14, 14))), -dir * 1.2, RED_LINE if i == 0 else ICE_MID, 8, Vector2(3, 1))


## A body box (the pounce, the launch, the dive): the hitbox, not the drawn body: thin enough to dash through (48-56 px).
func body_hit(r: Dictionary, _red: bool) -> void:
	var w: float = float(r.get("box_w", 48))
	var h: float = float(r.get("box_h", 44))
	var rect: Rect2 = Rect2(_pos - Vector2(w * 0.5, h * 0.5), Vector2(w, h))
	if _hit(rect, false, int(r.get("damage", 1)), _v2(r.get("knock", [200, -150]))):
		log_hit(StringName(String(cur.get("id", ""))))


# ------------------------------------------------------------------ the roll, the lances, the slam
func roll_step(c: Dictionary, r: Dictionary) -> bool:
	var rad: float = float(r.get("r", 27))
	var spd: float = float(per_phase(r.get("speed", [7.5, 8.5, 9.0])))
	var dirx: float = float(c.get("dir", 1.0))
	c["roll_t"] = int(c.get("roll_t", 0)) + 1
	var x: float = _pos.x + dirx * spd
	var lo: float = foot_x0() + rad
	var hi: float = foot_x1() - rad
	if x <= lo or x >= hi:
		x = clampf(x, lo, hi)
		if int(c.get("bounces_left", 0)) > 0:
			c["bounces_left"] = int(c["bounces_left"]) - 1
			c["dir"] = -dirx
			Events.camera_shake.emit(2, 6)
			log_ev.append("ricochet")
		else:
			_pos = Vector2(x, stand_y())
			# R51 begin: lane R (agreed with T): the ball's last tick keeps its drawing where it was (the body carried +42 for the ball's middle; the 42 px drop sank it into the floor for a tick)
			if F2Tunables.get_b(F2Tunables.R51_TRANSITIONS, F2Tunables.R51_TRANSITIONS_DEFAULT):
				body.position.y -= 42.0
			# R51 end
			return true
	_pos = Vector2(x, stand_y() - 42.0)
	facing_f = 1 if float(c.get("dir", dirx)) >= 0.0 else -1
	var fr: int = int(c["roll_t"]) / 2 % 8
	var rc: Dictionary = look.a_clip("roll")
	var rf: int = look.loop_frame("roll", int(c["roll_t"]))
	if not rc.is_empty() and rf >= 0:
		# lane A's drawn tumble (its "hold" range looped); the drawing's feet on the footing, the ball's middle 53 px up; the trail behind it
		_put_a(rc, rf, "_red", "ball_red_%d" % (fr % 8))
		body.position.y += stand_y() - _pos.y
		hurtbox.rect = Rect2(-36, -36, 72, 72)
		_roll_trail("red")
	else:
		_show_ball("red", fr if facing_f > 0 else 7 - fr)
	var rect: Rect2 = Rect2(_pos - Vector2(rad, rad), Vector2(rad * 2.0, rad * 2.0))
	if _hit(rect, false, int(r.get("damage", 1)), _v2(r.get("knock", [260, -140]))):
		log_hit(&"tumble_roll")
	_pos.y = stand_y() - 42.0
	return int(c["roll_t"]) > 400


## The spurs the lances fire FROM: on the walls (both, alternating), around his height; never closer than 90 px to him.
func pick_spurs(n: int) -> Array:
	# R50 begin: lane T (Run 49 NEXT 1, the person bot's top HP sink): with R50 TELEGRAPHS the den's lances RAIN from the top of his screen (r50_rain_spurs)
	if bool(((r46_data()["moves"] as Dictionary).get("ice_lances", {}) as Dictionary).get("rain", false)):
		return r50_rain_spurs(n)
	# R50 end
	var out: Array = []
	var hc: Vector2 = hero_c()
	var offs: Array[float] = [0.0, -70.0, 70.0, -140.0, 140.0]
	var ws: Array[Dictionary] = geo.walls.duplicate()
	# R49 begin: in the den the spurs sit on faces near the hero (never 1500 px away across the room)
	if _den:
		ws = _den_spur_faces(hc)
	# R49 end
	if ws.is_empty():
		ws = [{"pos": Vector2(geo.x_min(), stand_y() - 100.0), "kind": &"wall_l", "y0": geo.rect.position.y, "y1": stand_y()},
			{"pos": Vector2(geo.x_max(), stand_y() - 100.0), "kind": &"wall_r", "y0": geo.rect.position.y, "y1": stand_y()}]
	ws.sort_custom(func(a: Dictionary, bb: Dictionary) -> bool: return absf((a["pos"] as Vector2).x - hc.x) > absf((bb["pos"] as Vector2).x - hc.x))
	for i: int in n:
		var w: Dictionary = ws[0]  # ONE wall's lances at a time, the wall farther from him (lead, 09:15: both walls at once over the crown's gap was too much)
		var wx: float = (w["pos"] as Vector2).x + (6.0 if w.get("kind", &"wall_l") == &"wall_l" else -6.0)
		var y: float = clampf(hc.y + offs[i % offs.size()], maxf(float(w.get("y0", geo.rect.position.y)), geo.rect.position.y) + 20.0, minf(float(w.get("y1", stand_y())), stand_y()) - 20.0)
		var p: Vector2 = Vector2(wx, y)
		if p.distance_to(hc) < 90.0:
			p.y = clampf(p.y - 100.0, geo.rect.position.y + 20.0, stand_y() - 20.0)
		out.append(p)
	return out


func spur_marks(spurs: Array, hot: bool) -> void:
	var c: Color = RED_LINE if hot else RED_MID
	var hc: Vector2 = hero_c()
	for v: Variant in spurs:
		var p: Vector2 = v as Vector2
		_mark_rect(Rect2(p + Vector2(-2.0, -2.0), Vector2(5.0, 5.0)), c, true, 0)
		var d: Vector2 = (hc - p).normalized()
		for i: int in 6:  # a short solid stub of crimson pointing where it will fly (never a dotted ray)
			_mark_rect(Rect2((p + d * float(4 + i)).round(), Vector2.ONE), RED_HOT if hot else c, true, 0)
	_eye_glint(RED_HOT if hot else RED_MID)


func fire_lances(c: Dictionary) -> void:
	var r: Dictionary = c.get("row", {}) as Dictionary
	if not c.has("spurs"):
		c["spurs"] = pick_spurs(int(per_phase(r.get("count", [3, 4, 5]))))
	var hc: Vector2 = hero_c()
	var li: int = 0
	# R50 begin: lane T: a rain lance falls straight down, ends on the floor under it, and leaves no hook (a spur in the air would float)
	var rain50: bool = bool(r.get("rain", false))
	for v: Variant in (c["spurs"] as Array):
		var p: Vector2 = v as Vector2
		var dir: Vector2 = Vector2.DOWN if rain50 else ((hc - p).normalized() if hc.distance_to(p) > 1.0 else Vector2.RIGHT)
		# R50 end
		var s: RimefangHazards.Lance = RimefangHazards.Lance.new()
		s.vel = dir * float(r.get("speed", 7.5))
		s.warn_f = int(r.get("warn_f", 20)) + li * int(r.get("stagger_f", 10))  # one after another (a rhythm to read and answer in turn), never a converging volley at once
		li += 1
		s.damage = int(r.get("damage", 1))
		s.knock = _v2(r.get("knock", [180, -120]))
		s.owner_node = self
		var a_lance: String = "res://assets/fx/r46a/" + String((r46_data().get("fx", {}) as Dictionary).get("lance", "lance_a"))
		s.look = a_lance if ResourceLoader.exists(a_lance + ".png") else String(r.get("look", ""))  # lane A's pixelfx lance (the lead's pick), else Run 45's
		s.bounds = geo.rect.grow(40.0)
		# R50 begin
		if rain50 and ResourceLoader.exists("res://assets/fx/r50t/lance_rain.png"):
			s.look = "res://assets/fx/r50t/lance_rain"  # the lance drawn straight down (lane A's 0 deg lance turned 90 deg offline, a lossless transpose: the baked bins stop at 75)
		s.floor_y = r50_rain_floor(p.x) if rain50 else geo.rect.end.y + 40.0
		s._pos = p
		s.line_to = p + dir * (40.0 if rain50 else 140.0)  # a short warning stub from the spur (Run 45's 900 px warning read as a debug ray across the screen)
		_hazards_root.add_child(s)
		_lances_made += 1
		if not rain50:
			geo.arena_call(&"add_spur", [p, int(r.get("spur_life_f", 120))])
		# R50 end
	Events.camera_shake.emit(2, 8)
	log_ev.append("lances")


func do_slam(c: Dictionary) -> void:
	var r: Dictionary = c.get("row", {}) as Dictionary
	floor_y = stand_y()
	var both: bool = bool(per_phase(r.get("both_ways", [false, true, true])))
	for dirx: float in ([float(facing_f), float(-facing_f)] if both else [float(facing_f)]):
		var end_x: float = foot_x1() if dirx > 0.0 else foot_x0()
		var ln: float = minf(float(r.get("wave_len", 520)), absf(end_x - (_pos.x + dirx * 70.0)))
		if ln < 20.0:
			continue
		_spawn_wave({"speed": r.get("wave_speed", 4.4), "len": ln, "h": r.get("wave_h", 34), "w": r.get("wave_w", 44), "damage": r.get("damage", 1),
			"knock": r.get("knock", [200, -170]), "look": r.get("look", "")}, dirx)
	Events.camera_shake.emit(3, 12)
	spawn_fx("slam", Vector2(_pos.x + float(facing_f) * 80.0, stand_y()), true)  # lane A's pixelfx shockwave where the paws land
	for i: int in 14:
		_bit(Vector2(_pos.x + float(facing_f) * 60.0 + float(rng.randi_range(-30, 30)), stand_y() - 4.0), Vector2(rng.randf_range(-1.6, 1.6), rng.randf_range(-2.2, -0.4)), BROWN_DIRT if i % 3 != 0 else ICE_HI, 28, Vector2(2, 2))
	log_ev.append("slam")
	if c.has("collapse"):
		_collapse(String(c["collapse"]))


## Lane A's pixelfx (R46Fx, data "fx"): `world` = a top-level effect at `pos` in the world; else it rides on the body (pos local to the boss's origin), above it.
func spawn_fx(key: String, pos: Vector2, world: bool, looping: bool = false) -> R46Fx:
	var fx_id: String = String((r46_data().get("fx", {}) as Dictionary).get(key, ""))
	if world:
		return R46Fx.spawn(_hazards_root, fx_id, pos, facing_f < 0, 5, true, looping)
	return R46Fx.spawn(visual, fx_id, pos, facing_f < 0, 1, false, looping)


var _roll_fx: R46Fx = null


## The roll's trail: lane A's looping pixelfx strip behind the ball (its pivot on the ball's middle); Run 45's sprite only when A's is not there.
func _roll_trail(colour: String) -> void:
	if R46Fx.meta(String((r46_data().get("fx", {}) as Dictionary).get("roll", ""))).is_empty():
		super._roll_trail(colour)
		return
	var centre: Vector2 = Vector2(roundf(_pos.x), roundf(minf(_pos.y, floor_y - 42.0)))
	if _roll_fx == null or not is_instance_valid(_roll_fx):
		_roll_fx = spawn_fx("roll", centre, true, true)
		if _roll_fx != null:
			_roll_fx.z_index = z_index - 1  # behind the ball (the boss draws at its own z; the trail one under it)
	if _roll_fx != null:
		_roll_fx.flip_h = facing_f < 0
		_roll_fx.place(centre)
		_roll_fx.visible = true


func _collapse(id: String) -> void:
	if _collapsed.has(id):
		return
	_collapsed[id] = true
	geo.arena_call(&"collapse", [id])
	log_ev.append("collapse_" + id)


# ------------------------------------------------------------------ the gold parry, the stagger (OPEN), the ride
func on_gold_parried() -> void:
	_parry_hit()
	if not rode_this_chain:
		pending_open = true


func take_pending_open() -> bool:
	var p: bool = pending_open
	pending_open = false
	return p


func begin_open() -> void:
	end_move()
	_clear_hazards()
	rode_this_chain = true
	chain_left = 0
	window_open = false
	stats["staggers"] = int(stats["staggers"]) + 1
	log_ev.append("stagger")
	if on_wall:
		settle_on(landing_point(_pos + Vector2(float(-wall_side) * 50.0, 0.0)))
	_pos.y = stand_y()


func open_tick(t: int) -> void:
	var of: int = int((r46_data()["ride"] as Dictionary).get("open_f", 90))
	var lf: int = look.loop_frame("stagger", t - 16) if t >= 16 else -1
	if lf >= 0 and t >= of - 16:
		draw_seg("stagger", &"recover", float(t - (of - 16)) / 16.0, "", "pant")  # lane A's rise back to the stance at the end of the window
	elif lf >= 0:
		_put_a(look.a_clip("stagger"), lf, "", "pant")  # lane A's dazed sway, looped (its "hold" range)
	else:
		draw_seg("stagger", &"tell" if t < 16 else &"strike", clampf(float(t) / 16.0, 0.0, 1.0) if t < 16 else float((t / 6) % 2), "", "pant")
	if ring != null:
		ring.clock = 1.0
		ring.follow(back_anchor_world())
	if t % 10 == 0:
		_bit(_pos + Vector2(float(rng.randi_range(-40, 40)), -60.0), Vector2(0.0, -0.4), ICE_HI, 20, Vector2(1, 2))
	if t == of - 1 and ring != null:
		ring.park()


func end_open() -> void:
	if ring != null:
		ring.park()
	plan_wait_next = 20


func hero_on_ring() -> bool:
	return ring != null and not ring.parked and hero != null and is_instance_valid(hero) and hero.grapple != null and hero.grapple.attached() and hero.grapple.anchor_node == ring


func begin_ride() -> void:
	stats["rides"] = int(stats["rides"]) + 1
	log_ev.append("ride")
	_ride_dir = 1.0 if _pos.x < (foot_x0() + foot_x1()) * 0.5 else -1.0
	_fall_hold()


func ride_tick(t: int) -> void:
	var rd: Dictionary = r46_data()["ride"] as Dictionary
	var rf: int = int(rd.get("ride_f", 120))
	var sp: float = float(rd.get("thrash_px_f", 2.5))
	var nx: float = _pos.x + _ride_dir * sp
	if nx <= foot_x0() + 40.0 or nx >= foot_x1() - 40.0 or (t > 0 and t % 50 == 0):
		_ride_dir = -_ride_dir
	_pos.x = clampf(nx, foot_x0() + 40.0, foot_x1() - 40.0)
	_pos.y = stand_y()
	facing_f = 1 if _ride_dir > 0.0 else -1
	var rl: int = look.loop_frame("ridden", t)
	if rl >= 0:
		_put_a(look.a_clip("ridden"), rl, "", "pant")  # lane A's thrash loop
	else:
		draw_seg("ridden", &"strike", float(t % 24) / 24.0, "", "pant")
	if ring != null:
		ring.clock = 1.0 - float(t) / float(maxi(1, rf))
		ring.follow(back_anchor_world())
	if t % 20 == 0:
		_fall_hold()
	if t % 6 == 0:
		_bit(_pos + Vector2(float(rng.randi_range(-50, 50)), -10.0), Vector2(rng.randf_range(-0.8, 0.8), -0.6), ICE_HI, 16, Vector2(2, 1))


## The throw (24 ticks): the dip, the buck (the rider flies on tick 8), the landing; the ring rides on until the buck.
func throw_tick(k: int) -> void:
	var seg: StringName = &"tell" if k < 8 else (&"strike" if k < 14 else &"recover")
	var kk: float = float(k) / 8.0 if k < 8 else (float(k - 8) / 6.0 if k < 14 else float(k - 14) / 10.0)
	draw_seg("throw", seg, clampf(kk, 0.0, 1.0), "", "pant")
	if k < 8 and ring != null and not ring.parked:
		ring.clock = 0.0
		ring.follow(back_anchor_world())
	if k == 8:
		throw_off(true)


## The throw-off: he flings the rider up and away; no damage, a short grace; the fall rule of lane R's shaft is held off.
func throw_off(full: bool) -> void:
	var rd: Dictionary = r46_data()["ride"] as Dictionary
	if hero_on_ring():
		hero.grapple.release(&"lost")
		hero.leave_grapple()
		var tv: Array = rd.get("throw_v", [260, -380]) as Array
		var side: float = -float(facing_f)
		hero.velocity = Vector2(side * float(tv[0]), float(tv[1]))
		hero.extra_iframes = true
		_iframes_until = tick + int(rd.get("throw_iframes_f", 30))
		stats["throws"] = int(stats["throws"]) + 1
		log_ev.append("throw" if full else "let_go")
	_fall_hold()
	if ring != null:
		ring.park()
	plan_wait_next = 40


func _fall_hold() -> void:
	if arena46 != null and is_instance_valid(arena46) and "fall_hold_f" in arena46:
		arena46.set(&"fall_hold_f", maxi(int(arena46.get(&"fall_hold_f")), int((r46_data()["ride"] as Dictionary).get("fall_hold_f", 90))))


## Every tick (any state): the ring rides on the drawing; a hanging hero is carried with it (the Veinwyrm's way); a parked ring never holds him.
func _ring_tick() -> void:
	if ring == null:
		return
	if state != &"fight" and not ring.parked:
		_end_brain()
		return
	if hero_on_ring():
		var m: Vector2 = ring.moved()
		if m != Vector2.ZERO:
			hero.global_position += m
		hero.grapple.anchor = ring.global_position
		hero.grapple.hook_pos = ring.global_position


# ------------------------------------------------------------------ hits on her: the ride's x2, the window's count, the phases
func _on_hit(info: HitInfo) -> bool:
	if not BRAIN:
		return super._on_hit(info)
	if state in [&"intro", &"ignite", &"kill", &"spare", &"done"]:
		return false
	if state == &"plea":
		_begin_kill()
		return true
	if fsm != null and fsm.is_in(&"break"):
		return false
	var dmg: int = maxi(1, info.damage)
	var riding: bool = fsm != null and fsm.is_in(&"ridden")
	if riding:
		dmg = roundi(float(dmg) * float((r46_data()["ride"] as Dictionary).get("ride_mult", 2.0)))
	var dealt: int = health.take(dmg)
	if dealt > 0:
		hits_taken += 1
		last_hit_tick = tick
		# R50 begin: lane R: the hit flinch (F2 SNOW BOSS > R50 FRAMES): marked only while it stands between moves
		r50_flinch_mark()
		# R50 end
		if riding:
			stats["ride_hits"] = int(stats["ride_hits"]) + 1
		if HitFeedback.on():
			HitFeedback.apply(get_tree(), self, info, {&"dealt": dealt, &"no_number": true})
		# R52 begin: lane R (Run 52): the shards a blow chips off him
		r52_hit_shards(info)
		# R52 end
		if window_open:
			window_hits += 1
			window_dmg += dealt
	if health.hp <= int(data().get("plea_hp", 1)) and state != &"plea":
		_end_brain()
		_begin_plea()
		return true
	var ph: Array = r46_data().get("phases", []) as Array
	if phase < ph.size() and hp_ratio() <= float((ph[phase] as Dictionary).get("from", 0.0)) and state == &"fight":
		fsm.change_state(&"break")
		return true
	var rd: Dictionary = r46_data()["ride"] as Dictionary
	if window_open and not rode_this_chain and state == &"fight" and (window_hits >= int(rd.get("stagger_hits", 3)) or window_dmg >= int(rd.get("stagger_dmg", 14))):
		fsm.change_state(&"open")
	return true


# ------------------------------------------------------------------ BREAK: the next segment of lane R's shaft
func begin_break() -> void:
	# R49 begin
	_den_old_x1 = geo.rect.end.x
	# R49 end
	end_move()
	if hero_on_ring():
		throw_off(false)
	if ring != null:
		ring.park()
	_clear_hazards()
	health.invulnerable = true
	window_open = false
	chain_left = 0
	cur = {}
	_break_old_y = stand_y()
	phase = mini(phase + 1, 3)
	stats["breaks"] = int(stats["breaks"]) + 1
	geo.arena_call(&"set_phase", [phase])
	geo.load_phase(phase)
	_apply_geo()
	_break_from = _pos
	_break_to = _pos  # he roars where he stands (in view), then climbs the wall beside the hero (_climb_beside) and drops onto the new footing when he arrives
	var mf: Dictionary = geo.main_footing()
	_break_new_y = (mf["pos"] as Vector2).y if not mf.is_empty() else _break_old_y
	# R49 begin
	if _den:
		_den_break_begin()
	# R49 end
	if on_wall:
		on_wall = false
	phase_changed.emit(phase)
	log_ev.append("phase%d" % phase)
	HitFeedback.phase_beat(self)


## true = the break is over (the fight goes on in the new segment)
func break_tick(t: int) -> bool:
	# R49 begin: the den's break is lateral (a collapse opens the next wing and he leaps to it)
	if _den:
		return _den_break_tick(t)
	# R49 end
	var bd: Dictionary = r46_data()["break"] as Dictionary
	var lf: int = int(bd.get("leap_f", 30)) if _break_from.distance_to(_break_to) > 4.0 else 0
	var rf: int = int(bd.get("roar_f", 70))
	if t <= lf and lf > 0:
		var prev: Vector2 = _pos
		bound_arc(_break_from, _break_to, float(t) / float(lf), 140.0)
		_show_pounce(_pos - prev if _pos != prev else Vector2(0, -1), false)
		return false
	if t == lf + 1:
		if lf > 0:
			settle_on(_break_to)
		Events.camera_shake.emit(3, 14)
	if t <= lf + rf:
		face_hero()
		var k: float = float(t - lf) / float(rf)
		_put("rear", mini(11, int(k * 12.0)), "_red" if k < 0.6 else "", "howl_red" if k < 0.6 else "howl")
		# R51 begin: lane R (agreed with T): the same rig roar over Run 45's "rear" strip
		if F2Tunables.get_b(F2Tunables.R51_TRANSITIONS, F2Tunables.R51_TRANSITIONS_DEFAULT):
			r51_break_roar(k)
		# R51 end
		if t % 4 == 0:
			_bit(_pos + Vector2(float(rng.randi_range(-30, 30)), -80.0 + float(rng.randi_range(-30, 30))), Vector2(0.0, -0.8), AMBER_MID, 28, Vector2(1, 2))
		return false
	var hp: Vector2 = hero.global_position if hero != null else _pos
	var off_old: bool = hp.y < _break_old_y - 100.0
	if geo.has_arena():
		if phase == 2 and (off_old or t >= 240):
			_collapse("floor")
		elif phase == 3 and (off_old or t >= 200):
			_collapse("bridge")
	var arrived: bool = hp.y <= _break_new_y + float(bd.get("arrive_dy", 120)) and hp.y >= geo.rect.position.y
	var calm: int = int(bd.get("calm_f", 600)) if geo.has_arena() else 60
	if geo.has_arena() and not arrived and t < calm:
		_climb_beside(hp)  # he climbs the shaft's wall a little above him, in view: never a boss that vanished up the screen
		return false
	if on_wall:
		return drop_from_wall() and t >= lf + rf + 30
	idle_look()
	return (arrived and t >= lf + rf + 30) or t >= calm


## The break's calm: he clings to the wall nearer the hero, ~170 px above him (never above the new footing, never below the old one), and moves with him: the
## climb is watched, not fought (no attack until he arrives).
func _climb_beside(hp: Vector2) -> void:
	var w: Dictionary = geo.wall_near(hp.x)
	if w.is_empty():
		idle_look()
		return
	var wx: float = (w["pos"] as Vector2).x
	if not on_wall:
		if not mv.has("lp_from"):
			mv["climb_to"] = Vector2(wx, clampf(hp.y - 170.0, _break_new_y - 112.0, _break_old_y - 112.0))
		var to: Vector2 = mv.get("climb_to", Vector2(wx, hp.y - 170.0)) as Vector2
		if _bound_settle(Vector2(to.x, to.y + BODY_CY), 24, 60.0):
			cling_on(w)
			_pos.y = to.y
		return
	var ty: float = clampf(hp.y - 170.0, _break_new_y - 112.0, _break_old_y - 112.0)
	_pos.y = move_toward(_pos.y, ty, 5.0)
	face_hero()
	draw_cling(false)


func end_break() -> void:
	# R49 begin
	_den_stage = 0
	# R49 end
	health.invulnerable = false
	plan_wait_next = 30
# R50 begin: lane T (Run 50, GG 25 Nov: "the jump attack are too fast and hard to doge, need to be more telegrphed"). A jump attack's tell with
# F2 SNOW BOSS > R50 TELEGRAPHS (the row carries "mark_w"): the COIL (the deepest crouch drawing, or lane R's keys.coil) held for coil_share (>= 45 %) of the
# tell by hold weights, so it scales with the tempo; the LANDING MARK = the landing footprint (mark_w, the body's width; 3 px tall; crimson; pulsing) on the
# floor from the FIRST tell tick, locked (solid crimson, hot ends) from lock_f before the leap; at the lock the body flashes the `_red` twin for 2 ticks
# (a drawing, never modulate), then 2 plain, then stays red until the leap. The mark stays on its spot through the flight.


## The body's variant at tell tick t: plain while the aim tracks him; at the lock 2 ticks red, 2 plain, then red (committed).
static func r50_tell_variant(t: int, lock_at: int) -> String:
	if t <= lock_at:
		return ""
	var rel: int = t - lock_at - 1
	return "" if rel >= 2 and rel < 4 else "_red"


## The coil drawing of a clip's tell segment: lane R's keys.coil, else the tell drawing whose back socket sits lowest (the deepest crouch).
static func r50_coil_index(a: Dictionary) -> int:
	var keys: Variant = a.get("keys", {})
	if keys is Dictionary and (keys as Dictionary).get("coil", null) is Array and not ((keys as Dictionary)["coil"] as Array).is_empty():
		return int(((keys as Dictionary)["coil"] as Array)[0])
	var te: int = R46Look.ev_of(a, "tell_end", 0)
	var socks: Array = a.get("sockets", []) as Array
	var best: int = maxi(0, te - 1)
	var by: float = -INF
	for i: int in range(0, mini(te, socks.size())):
		var s: Variant = (socks[i] as Dictionary).get("back_anchor", null) if socks[i] is Dictionary else null
		var y: float = float((s as Array)[1]) if s is Array else (s as Vector2).y if s is Vector2 else -INF
		if y > by:
			by = y
			best = i
	return best


## The tell drawing at k (0..1): the drawings before the coil and after it keep their own holds' shares of (1 - share); the coil holds `share` of the tell.
static func r50_coil_frame(a: Dictionary, k: float, share: float) -> int:
	var te: int = R46Look.ev_of(a, "tell_end", 0)
	if te <= 1:
		return 0
	var c: int = clampi(r50_coil_index(a), 0, te - 1)
	var hv: Variant = a.get("holds", [])
	var holds: Array = Array(hv as PackedInt32Array) if hv is PackedInt32Array else (hv as Array if hv is Array else [])
	var rest: float = 0.0
	for i: int in te:
		if i != c:
			rest += float(holds[i]) if i < holds.size() else 1.0
	var want: float = clampf(k, 0.0, 1.0)
	var acc: float = 0.0
	for i2: int in te:
		var w: float = share if i2 == c else (1.0 - share) * ((float(holds[i2]) if i2 < holds.size() else 1.0) / maxf(1.0, rest))
		acc += w
		if want < acc:
			return i2
	return te - 1


## A jump attack's tell drawn the R50 way (the row carries "mark_w"): the coil on the body, the flash at the lock, the footprint at `aim`.
func r50_jump_tell(cur_m: Dictionary, r: Dictionary, t: int, tf: int, lock_at: int, clip: String) -> void:
	var k01: float = clampf(float(t) / float(maxi(1, tf)), 0.0, 1.0)
	var v: String = r50_tell_variant(t, lock_at)
	var a: Dictionary = look.a_clip(clip)
	var coil: Dictionary = look.a_clip("coil")
	var own_coil: bool = a.get("keys", {}) is Dictionary and (a.get("keys", {}) as Dictionary).has("coil")
	if not a.is_empty() and not own_coil and not coil.is_empty():
		# lane R's prone coil clip (R50 FRAMES) held in the coil's share, between the clip's own wind-down and push-off drawings
		var idx: int = r50_coil_frame_t(a, t, tf, float(r.get("coil_share", 0.5)))
		if idx == clampi(r50_coil_index(a), 0, maxi(0, R46Look.ev_of(a, "tell_end", 0) - 1)):
			if not cur_m.has("coil_t0"):
				cur_m["coil_t0"] = t
			_put_a(coil, RimefangClips.frame_at(coil, t - int(cur_m["coil_t0"])), v, "crouch_red" if v != "" else "crouch")
		else:
			_put_a(a, idx, v, "crouch_red" if v != "" else "crouch")
	elif not a.is_empty():
		_put_a(a, r50_coil_frame_t(a, t, tf, float(r.get("coil_share", 0.5))), v, "crouch_red" if v != "" else "crouch")
	else:
		draw_seg(clip, &"tell", k01, v, "crouch_red" if v != "" else "crouch")
	if cur_m.has("aim"):
		r50_landing_mark(cur_m["aim"] as Vector2, t > lock_at, r)


## The landing footprint: mark_w wide, 3 px tall, on the footing under p (or at p in the air); pulsing crimson while it tracks, solid crimson with hot ends once locked.
func r50_landing_mark(p: Vector2, hot: bool, r: Dictionary) -> void:
	var at: Vector2 = landing_point(p) if geo.footing_at(p.x, p.y).size() > 0 else p
	r50_bar(at.x, at.y, float(r.get("mark_w", 96.0)), RED_LINE if hot or (tick / 6) % 2 == 0 else RED_MID, RED_HOT if hot else Color(0, 0, 0, 0))
	_eye_glint(RED_HOT if hot else RED_MID)


## A footprint bar on the floor line y: w wide, 3 px tall, colour c, with 2 x 4 end caps in `cap` (none when cap.a is 0). Whole pixels, solid (never dotted).
func r50_bar(x: float, y: float, w: float, c: Color, cap: Color) -> void:
	var x0: float = roundf(x - w * 0.5)
	var yy: float = roundf(y)
	_mark_rect(Rect2(x0, yy - 3.0, w, 3.0), c, true, 0)
	if cap.a > 0.0:
		_mark_rect(Rect2(x0 - 2.0, yy - 4.0, 2.0, 4.0), cap, true, 0)
		_mark_rect(Rect2(x0 + w, yy - 4.0, 2.0, 4.0), cap, true, 0)


## The flight drawing at tick t of an f-tick flight on a clip's strike segment (or lane R's `flight` clip with a "hold" range): the launch and landing drawings
## keep their own holds (a third of the drawings each), the middle (or R's hold range, looped) fills the rest; f under the native length = Run 49's uniform stretch.
static func r50_flight_index(a: Dictionary, t: int, f: int) -> int:
	var n: int = int(a.get("frames", 1))
	var te: int = R46Look.ev_of(a, "tell_end", 0)
	var so: int = R46Look.ev_of(a, "strike_off", te)
	var lo: int = clampi(te, 0, n - 1)
	var hi: int = clampi(maxi(te, so - 1), lo, n - 1)
	var hr: Variant = a.get("hold", null)
	var looped: bool = hr is Array and (hr as Array).size() >= 2
	if String(a.get("id", "")) == "flight" or looped and te == 0:
		lo = 0
		hi = n - 1
		var kl: Variant = (a.get("keys", {}) as Dictionary).get("land", null) if a.get("keys", {}) is Dictionary else null
		if kl is Array and not (kl as Array).is_empty():
			hi = clampi(int((kl as Array)[0]) - 1, lo, n - 1)  # lane R's squash (keys.land) is the landing's, drawn in the recovery (r50_land_squash)
	var hv: Variant = a.get("holds", [])
	var holds: Array = Array(hv as PackedInt32Array) if hv is PackedInt32Array else (hv as Array if hv is Array else [])
	var hd: Callable = func(i: int) -> int: return maxi(1, int(holds[i]) if i < holds.size() else 1)
	var native: int = 0
	for i: int in range(lo, hi + 1):
		native += int(hd.call(i))
	var m0: int = lo + maxi(1, (hi - lo + 1) / 3)
	var m1: int = hi - maxi(1, (hi - lo + 1) / 3)
	if looped:
		m0 = clampi(int((hr as Array)[0]), lo, hi)
		m1 = clampi(int((hr as Array)[1]), m0, hi)
	if f <= native or m1 < m0:
		var want: float = clampf(float(t) / float(maxi(1, f)), 0.0, 1.0) * float(native)
		var acc: int = 0
		for i2: int in range(lo, hi + 1):
			acc += int(hd.call(i2))
			if want < float(acc):
				return i2
		return hi
	var head: int = 0
	for i3: int in range(lo, m0):
		head += int(hd.call(i3))
	var tail: int = 0
	for i4: int in range(m1 + 1, hi + 1):
		tail += int(hd.call(i4))
	var u: int = clampi(t, 0, f)
	if u < head:
		var a0: int = 0
		for i5: int in range(lo, m0):
			a0 += int(hd.call(i5))
			if u < a0:
				return i5
	if u >= f - tail:
		var a1: int = f - tail
		for i6: int in range(m1 + 1, hi + 1):
			a1 += int(hd.call(i6))
			if u < a1:
				return i6
		return hi
	var mid_n: int = 0
	for i7: int in range(m0, m1 + 1):
		mid_n += int(hd.call(i7))
	var span: int = maxi(1, f - tail - head)
	var v: int = u - head
	if looped:
		v = v % maxi(1, mid_n)
		var a2: int = 0
		for i8: int in range(m0, m1 + 1):
			a2 += int(hd.call(i8))
			if v < a2:
				return i8
		return m1
	var want2: float = float(v) / float(span) * float(mid_n)
	var a3: int = 0
	for i9: int in range(m0, m1 + 1):
		a3 += int(hd.call(i9))
		if want2 < float(a3):
			return i9
	return m1


## The wall launch's mark: on the far wall at the locked height, a 3 px bar mark_h (the body's height) tall; pulsing while it tracks, hot ends once locked.
func r50_wall_mark(y: float, hot: bool, r: Dictionary, far_face: Dictionary = {}) -> void:
	var far: Dictionary = far_face if not far_face.is_empty() else geo.wall_far(_pos.x)
	if far.is_empty():
		return
	y = clampf(y, float(far.get("y0", y - 40.0)) + 40.0, float(far.get("y1", y)))  # where he will really cling (the launch aims there too)
	var fx: float = roundf((far["pos"] as Vector2).x + (3.0 if far.get("kind", &"wall_l") == &"wall_l" else -3.0))
	var h: float = float(r.get("mark_h", 60.0))
	var y0: float = roundf(y - h * 0.5)
	var c: Color = RED_LINE if hot or (tick / 6) % 2 == 0 else RED_MID
	_mark_rect(Rect2(fx - 1.0, y0, 3.0, h), c, true, 0)
	if hot:
		_mark_rect(Rect2(fx - 2.0, y0 - 2.0, 5.0, 2.0), RED_HOT, true, 0)
		_mark_rect(Rect2(fx - 2.0, y0 + h, 5.0, 2.0), RED_HOT, true, 0)
	_eye_glint(RED_HOT if hot else RED_MID)


## Lane R's landing squash (the flight clip's keys.land drawing) for its own hold at the start of a recovery after an R50 flight; true while it shows.
func r50_land_squash(cur_m: Dictionary, t: int) -> bool:
	var own: Dictionary = look.a_clip(String((cur_m.get("row", {}) as Dictionary).get("clip", "pounce")))
	if own.get("keys", {}) is Dictionary and (own.get("keys", {}) as Dictionary).has("land"):
		return false  # the move's own re-baked recovery lands itself (lane R's pounce: keys.land): never two squashes
	var a: Dictionary = look.a_clip("flight")
	var kl: Variant = (a.get("keys", {}) as Dictionary).get("land", null) if a.get("keys", {}) is Dictionary else null
	if a.is_empty() or not (kl is Array) or (kl as Array).is_empty():
		return false
	if not cur_m.has("land_t0"):
		cur_m["land_t0"] = t
	var f: int = clampi(int((kl as Array)[0]), 0, int(a.get("frames", 1)) - 1)
	var hv: Variant = a.get("holds", [])
	var holds: Array = Array(hv as PackedInt32Array) if hv is PackedInt32Array else (hv as Array if hv is Array else [])
	if t - int(cur_m["land_t0"]) >= (int(holds[f]) if f < holds.size() else 4):
		return false
	_put_a(a, f, "", "pant")
	return true


## A flight drawn the R50 way (cur has flight_f): lane R's `flight` clip when it exists, else the move's own clip's strike segment, by r50_flight_index.
func r50_draw_flight(dir: Vector2, red: bool, clip: String, t: int, f: int) -> bool:
	var a: Dictionary = look.a_clip("flight")
	if a.is_empty():
		a = look.a_clip(clip)
	if a.is_empty():
		return false
	if dir.x != 0.0:
		facing_f = 1 if dir.x > 0.0 else -1
	_put_a(a, r50_flight_index(a, maxi(0, t - 1), maxi(1, f - 1)), "_red" if red else "", "pounce_red_5" if red else "pounce_5")  # a flight's first tick is t 1: it shows launch drawing 0 (R, 20:20)
	if String(a.get("origin", "feet")) == "feet":
		body.position.y += BODY_CY  # a flight flies the body's middle; a feet-origin clip puts the FEET on the origin
	hurtbox.rect = Rect2(-52, -34, 104, 68)
	return true


## The tell drawing at tick t of a tf-tick tell: the coil (lane R's keys.coil drawings, looped by their holds; else the one deepest crouch) holds `share` of the
## tell, the tell drawings before and after it keep their own holds' shares of the rest (so the coil scales with the tempo and the push-off stays quick).
static func r50_coil_frame_t(a: Dictionary, t: int, tf: int, share: float) -> int:
	var te: int = R46Look.ev_of(a, "tell_end", 0)
	if te <= 1:
		return 0
	var cs: Array[int] = []
	var keys: Variant = a.get("keys", {})
	if keys is Dictionary and (keys as Dictionary).get("coil", null) is Array:
		for v: Variant in ((keys as Dictionary)["coil"] as Array):
			if int(v) >= 0 and int(v) < te:
				cs.append(int(v))
	if cs.is_empty():
		cs.append(clampi(r50_coil_index(a), 0, te - 1))
	var c0: int = cs.min()
	var c1: int = cs.max()
	var hv: Variant = a.get("holds", [])
	var holds: Array = Array(hv as PackedInt32Array) if hv is PackedInt32Array else (hv as Array if hv is Array else [])
	var hd: Callable = func(i: int) -> int: return maxi(1, int(holds[i]) if i < holds.size() else 1)
	var pre: float = 0.0
	for i: int in range(0, c0):
		pre += float(hd.call(i))
	var post: float = 0.0
	for i2: int in range(c1 + 1, te):
		post += float(hd.call(i2))
	var rest_t: float = float(tf) * (1.0 - share)
	var pre_t: float = rest_t * pre / maxf(1.0, pre + post) if pre + post > 0.0 else 0.0
	var coil_t: float = float(tf) - rest_t if pre + post > 0.0 else float(tf)
	var u: float = float(clampi(t, 0, tf))
	if u < pre_t:
		var want: float = u / maxf(0.001, pre_t) * pre
		var acc: float = 0.0
		for i3: int in range(0, c0):
			acc += float(hd.call(i3))
			if want < acc:
				return i3
		return maxi(0, c0 - 1)
	if u < pre_t + coil_t or c1 + 1 >= te:
		var cu: int = int(u - pre_t)
		var loop_n: int = 0
		for i4: int in range(c0, c1 + 1):
			loop_n += int(hd.call(i4))
		var w: int = cu % maxi(1, loop_n)
		for i5: int in range(c0, c1 + 1):
			w -= int(hd.call(i5))
			if w < 0:
				return i5
		return c1
	var want2: float = (u - pre_t - coil_t) / maxf(0.001, float(tf) - pre_t - coil_t) * post
	var acc2: float = 0.0
	for i6: int in range(c1 + 1, te):
		acc2 += float(hd.call(i6))
		if want2 < acc2:
			return i6
	return te - 1


# ------------------------------------------------------------------ R50 the gait (lane T): a speed ramp, the walk and lane R's gallop drawn by DISTANCE
var _gait_v: float = 0.0  ## signed px a tick
var _gait_tick: int = -10
var _gait_last_x: float = NAN
var _gait_draw_tick: int = -10
var _gait_dist: float = 0.0  ## px travelled on the ground (the stride's phase)
var _gait_mode: String = "walk"  ## walk | in (gallop_in) | gallop | skid
var _gait_trans_t: int = 0
var _gait_slow: int = 0  ## ticks in a row the gallop has gone under walk_max - 1 (3 = it brakes into the skid)


## Toward x on his footing at up to `top` px a tick: speeds up over gait.ramp_f ticks, brakes to arrive (never faster than can still stop in the distance left,
## sqrt(2 a d)), a turn brakes first (the skid); drawn by distance (r50_draw_gait). True on arrival. (Lane N's charge rake reuses it.)
## Rejected: Run 49's constant 6.5 step with a snap stop (rimefang.gd _walk_to), which drew a 1.4 px a tick walk at 6.5.
func r50_gait_to(x: float, top: float) -> bool:
	var gt: Dictionary = r46_data().get("gait", {}) as Dictionary
	var tx: float = clampf(x, foot_x0(), foot_x1())
	if tick - _gait_tick > 1:
		_gait_v = 0.0  # he stood since the last call
	_gait_tick = tick
	var acc: float = top / maxf(1.0, float(gt.get("ramp_f", 10)))
	var d: float = tx - _pos.x
	if absf(d) < 1.0 and absf(_gait_v) <= acc:
		_pos.x = tx
		_gait_v = 0.0
		_pos.y = stand_y()
		r50_draw_gait()
		return true
	_gait_v = r50_gait_speed(_gait_v, d, top, acc)
	var nx: float = clampf(_pos.x + _gait_v, foot_x0(), foot_x1())
	if nx != _pos.x + _gait_v:
		_gait_v = 0.0  # the footing's end
	_pos.x = nx
	if absf(_gait_v) > 0.05:
		facing_f = 1 if _gait_v > 0.0 else -1
	_pos.y = stand_y()
	r50_draw_gait()
	return absf(tx - _pos.x) < 1.0 and absf(_gait_v) <= acc


## The next signed speed toward a target d px away: +acc a tick up to top, never faster than can still stop in the distance left (sqrt(2 acc |d|), at least a
## crawl of min(|d|, acc)); moving away from it, a brake of 1.5 acc first (then the turn).
static func r50_gait_speed(v: float, d: float, top: float, acc: float) -> float:
	var dirn: float = signf(d)
	var s: float = absf(v)
	if v * dirn < 0.0:
		return signf(v) * maxf(0.0, s - acc * 1.5)
	return dirn * minf(absf(d), minf(minf(top, s + acc), maxf(sqrt(2.0 * acc * absf(d)), minf(absf(d), acc))))  # never past the target


## The cycle tick for `dist` px travelled on a stride of `stride` px over `total` ticks (the epsilon: float error would repeat a drawing, lane R).
static func r50_stride_tick(dist: float, stride: float, total: int) -> int:
	return clampi(int(fposmod(dist, stride) / stride * float(total) + 1e-6), 0, maxi(0, total - 1))


## The walk or the gallop for the ground he covered since the last call: below gait.walk_max (2.5) a tick the walk, above it lane R's gallop (its gallop_in
## once on the way up, its skid on the way down), each drawing chosen by the DISTANCE (stride_px a cycle), never the global tick, so a planted paw stays put.
## No gallop clip (R50 FRAMES OFF): Run 49's walk by tick at running speeds (it slides, as Run 49), by distance at walking speeds.
func r50_draw_gait() -> void:
	var gt: Dictionary = r46_data().get("gait", {}) as Dictionary
	if tick - _gait_draw_tick > 1:
		_gait_mode = "walk"  # he stood (idle, a turn, a flinch, a move drew meanwhile): the next step starts from the walk, never a skid from standing (R, 20:14)
		_gait_dist = 0.0
		_gait_slow = 0
	var dx: float = absf(_pos.x - _gait_last_x) if not is_nan(_gait_last_x) and tick - _gait_draw_tick <= 1 else 0.0
	if dx > 40.0:
		dx = 0.0  # a teleport (a settle, a phase), not a step
	_gait_last_x = _pos.x
	_gait_draw_tick = tick
	_gait_dist += dx
	var walk_max: float = float(gt.get("walk_max", 2.5))
	var gal: Dictionary = look.a_clip("gallop")
	# hysteresis (R, 20:14: around walk_max the mode flapped gallop -> skid -> in): into the gallop at walk_max, out only after 3 ticks under walk_max - 1
	var galloping: bool = _gait_mode == "gallop" or _gait_mode == "in"
	_gait_slow = _gait_slow + 1 if galloping and dx < walk_max - 1.0 else 0
	var fast: bool = dx >= walk_max or (galloping and _gait_slow < 3)
	if fast and not gal.is_empty():
		if _gait_mode == "walk" or _gait_mode == "skid":
			_gait_mode = "in" if not look.a_clip("gallop_in").is_empty() else "gallop"
			_gait_trans_t = 0
			if _gait_mode == "gallop":
				_gait_dist = 0.0
	elif _gait_mode == "gallop" or _gait_mode == "in":
		_gait_mode = "skid" if not look.a_clip("skid").is_empty() else "walk"
		_gait_trans_t = 0
	if _gait_mode == "in":
		var gi: Dictionary = look.a_clip("gallop_in")
		if _gait_trans_t < int(gi.get("total", 0)):
			_put_a(gi, RimefangClips.frame_at(gi, _gait_trans_t), "", "stalk")
			_gait_trans_t += 1
			return
		_gait_mode = "gallop"
		_gait_dist = 0.0  # the gallop starts from its first drawing
	if _gait_mode == "skid":
		var sk: Dictionary = look.a_clip("skid")
		if _gait_trans_t < int(sk.get("total", 0)):
			_put_a(sk, RimefangClips.frame_at(sk, _gait_trans_t), "", "stalk")
			_gait_trans_t += 1
			return
		_gait_mode = "walk"
		_gait_dist = 0.0
	if _gait_mode == "gallop":
		var stride: float = float(gal.get("stride_px", 156.0))
		var tot: int = int(gal.get("total", 24))
		_put_a(gal, RimefangClips.frame_at(gal, r50_stride_tick(_gait_dist, stride, tot)), "", "stalk")
		return
	var aw: Dictionary = look.a_clip("walk")
	if aw.is_empty():
		_put("walk", int(tick / WALK_HOLD) % maxi(1, frames_of("walk")), "", "stalk")
		return
	if dx >= walk_max:
		_put_a(aw, RimefangClips.frame_at(aw, tick), "", "stalk")  # running with no gallop drawn (R50 FRAMES OFF): Run 49's walk by tick
		return
	var ws: float = float(aw.get("stride_px", gt.get("walk_stride_px", 89.6)))
	var wt: int = int(aw.get("total", 64))
	_put_a(aw, RimefangClips.frame_at(aw, r50_stride_tick(_gait_dist, ws, wt)), "", "stalk")
# R50 end
# R51 begin: lane T (Run 51, GG 13 Nov: "too easy to dodge, needs to feel like Calamity / Infernum"; 25 Nov: "more telegraphed"). STRINGS: F2 SNOW BOSS > R51 STRINGS
# lays data/bosses/rimefang_r51.json over the table (the lead's overlay, bit 16): longer chains by phase, a linked move's end pose skipped (never the next tell),
# PLAN's pause between links shorter, the breath between strings shorter by phase, and a punish window after the string at least window_min_f. The string's
# SECOND READ (r51_cue): from a linked move's strike end into the next tell his cracks stay crimson (pose "snarl_red", never "pant"), his eyes blaze and
# crimson embers stream off his back; the last move of a string pants with the cracks dark. Row OFF: none of this runs (r51_hand_f() = -1).

var r51_cue: bool = false  ## the string's second read is up: a link follows (set in R46States.Recover for a linked move, off into_tell_f into the next tell)
var r51_cue_drawn: bool = false  ## the cue was drawn this tick (what a player sees; the bots read it with the pose)
var r51_cues: int = 0  ## cues shown this fight (stats, the probe)


static func r51_strings_on() -> bool:
	return F2Tunables.get_b(F2Tunables.R51_STRINGS, F2Tunables.R51_STRINGS_DEFAULT)


func r51_str() -> Dictionary:
	return r46_data().get("r51_string", {}) as Dictionary


## A linked move's kept recovery in a string this phase (0 = Run 50's link gap); -1 = no strings (the row OFF, or a table without the block).
func r51_hand_f() -> int:
	if not r51_strings_on():
		return -1
	var st: Dictionary = r51_str()
	if st.is_empty():
		return -1
	return int(per_phase(st.get("hand_f", [0, 0, 0])))


## POSITION (R46States.Position): start the tell where he is? A kind in start_close_kinds, start_close_f ticks into its position, the hero nearer than its band
## (by 20 px, in_reach's slack) but at least start_close_min_px away, on the footing (not on a wall, not mid-bound).
func r51_start_close(t: int) -> bool:
	if hero == null:
		return false
	return r51_start_close_at(t, absf(hero.global_position.x - _pos.x))


func r51_start_close_at(t: int, dx: float) -> bool:
	if r51_hand_f() < 0 or on_wall or mv.has("lp_from"):
		return false
	var st: Dictionary = r51_str()
	if t < int(st.get("start_close_f", 99999)) or not (st.get("start_close_kinds", []) as Array).has(String(cur_row().get("kind", ""))):
		return false
	var reach: Array = cur_row().get("reach", [0, 9999]) as Array
	return dx < float(reach[0]) - 20.0 and dx >= float(st.get("start_close_min_px", 60)) and absf(_pos.y - stand_y()) < 2.0


## The claws' floor mark (r51_string.claw_floor ON): from his claw box's near edge out to where the last swipe's box ends after every lunge
## (box_reach + lunge_px x swipes this phase), a solid 3 px bar on his footing; pulsing until hot_f ticks before the strike, then solid crimson with hot caps.
func r51_claw_floor(r: Dictionary, t: int, tf: int) -> void:
	if r51_hand_f() < 0 or not bool(r51_str().get("claw_floor", false)) or on_wall:
		return
	var n: int = int(per_phase(r.get("swipes", [2, 3, 3])))
	var reach: float = float(r.get("box_reach", 92)) + float(r.get("lunge_px", 24)) * float(n)
	var x0: float = _pos.x + (8.0 if facing_f > 0 else -8.0 - reach)
	var hot: bool = t >= tf - 12
	r50_bar(x0 + reach * 0.5, stand_y(), reach, RED_LINE if hot or (tick / 6) % 2 == 0 else RED_MID, RED_HOT if hot else Color(0, 0, 0, 0))


## THE RIDE'S CLOCK (Q's audit, 00:50: while RIDDEN every hit of the hero put a hit-stop on him and a hero hitting every few ticks froze his tick, so the
## 120-tick ride and its throw never came while he kept hitting: the ride lasted as long as the hero mashed, at x2 damage). With R51 STRINGS ON his
## hit-stop while ridden draws on a budget of r51_string.ride_hitstop_f ticks a ride (reset in R46States.Ridden.enter): the first hits still freeze him,
## then the ride runs on in real time to its throw. Every other hit-stop is Run 50's.
var r51_ride_freeze: int = 0


func add_hitstop(frames: int) -> void:
	if r51_hand_f() >= 0 and fsm != null and state == &"fight" and fsm.is_in(&"ridden"):
		var n: int = mini(frames, hitstop_f + maxi(0, int(r51_str().get("ride_hitstop_f", 99999)) - r51_ride_freeze))
		if n > hitstop_f:
			r51_ride_freeze += n - hitstop_f
			hitstop_f = n
		return
	super.add_hitstop(frames)


## POSITION's arrival (AUDIT 10): true while he still turns to face the hero before a tell (Run 50's skid after a gallop, then the turn clip, its flip on
## its own drawing: r50_turn_draw); false when he faces him (or stands within 24 px of him, or R50 FRAMES has no turn clip: the tell's face_hero as before).
func r51_turn_first() -> bool:
	if hero == null or on_wall:
		return false
	var turning: bool = tick - r50_turn_t < int(look.a_clip("turn").get("total", 0))
	var want: int = 1 if hero.global_position.x >= _pos.x else -1
	if not turning and (want == facing_f or absf(hero.global_position.x - _pos.x) <= 24.0):
		return false
	return r50_turn_draw()


## Raise the cue (R46States.Recover, a linked move).
func r51_cue_up() -> void:
	if not r51_cue:
		r51_cues += 1
		stats["r51_cues"] = r51_cues
	r51_cue = true


## The cue, drawn after the state drew the body this tick (the look picked at 23:05 from the per-tick strip: a 3 px cross and 1 px embers did not read at
## game size): in the linked move's RECOVER the body shows its own `_red` twin (the approved drawing with crimson cracks: the cracks stay lit where the last
## move of a string pants with them dark; only there: the run's walk/skid/turn clips have no twin, so a twin through POSITION flickered) and the pose is snarl_red
## (never pant: Rimefang._place lights the crack light crimson); the eye (the clip's eye socket) blazes, a eye_px cross with a streak trailing back; two 2 x 2
## embers rise off his back every ember_f ticks. Ends itself outside a string's states (a stagger, a ride, a break).
func r51_cue_tick() -> void:
	r51_cue_drawn = false
	if not r51_cue:
		return
	if state != &"fight" or fsm == null or not (fsm.is_in(&"recover") or fsm.is_in(&"plan") or fsm.is_in(&"position") or fsm.is_in(&"tell")):
		r51_cue = false
		return
	var cu: Dictionary = r51_str().get("cue", {}) as Dictionary
	var in_rec: bool = fsm.is_in(&"recover")
	if pose == "pant" or pose.begins_with("stalk"):
		pose = "snarl_red"
	var ba: Vector2 = back_anchor_world()
	var ep: Vector2 = (_mouth() + Vector2(float(-facing_f) * 14.0, -6.0)).round()
	if not a_cur.is_empty():
		var es: Variant = look.a_call(&"socket", [a_cur, _cur_frame, &"eye", body.flip_h])
		if es is Vector2 and (es as Vector2) != Vector2.ZERO:
			ep = (_pos.round() + (es as Vector2)).round()
		if in_rec:
			var rt: Texture2D = a_cur.get("texture_red", null) as Texture2D
			if rt == null:
				var vc: Dictionary = look.a_clip(String(a_cur.get("id", "")) + "_red")
				rt = (vc.get("texture", null) as Texture2D) if not vc.is_empty() else null
			if rt != null:
				body.texture = rt
	var e: int = maxi(3, int(cu.get("eye_px", 5)))
	var back: float = float(-facing_f)
	_mark_rect(Rect2(ep + Vector2(-float(e / 2), 0.0), Vector2(float(e), 1.0)), RED_HOT, true, 0)
	_mark_rect(Rect2(ep + Vector2(0.0, -float(e / 2)), Vector2(1.0, float(e))), RED_HOT, true, 0)
	var sl: float = float(cu.get("streak_px", 9))
	_mark_rect(Rect2(Vector2(ep.x + (float(e / 2) + 1.0 if back > 0.0 else -float(e / 2) - 1.0 - sl), ep.y), Vector2(sl, 1.0)), RED_LINE, true, 0)
	var ef: int = maxi(1, int(cu.get("ember_f", 2)))
	if tick % ef == 0:
		for i: int in 2:
			var j: int = (tick * 37 + i * 53) % 29 - 14  # a fixed scatter (never the fight's rng: the cue never moves a gameplay roll)
			_bit(ba + Vector2(float(j) * 1.6, float((tick * 13 + i * 7) % 9) - 6.0), Vector2(back * (0.5 + float((tick * 7 + i) % 9) * 0.1), -0.6 - float((tick * 11 + i * 3) % 8) * 0.12),
				RED_HOT if i == 0 else RED_LINE, 16, Vector2(2, 2))
	r51_cue_drawn = true
# R51 end
# R51 begin


# lane R (Run 51, agreed with T): the phase break's roar at k (0..1 of the break's roar) on the rig's roar clip (rimefang_r50 / r51), its own holds
# stretched to the break's ticks; crimson for the first 60 % as Run 45's strip was. Nothing when the clip is missing (Run 45's strip stays on the body).
func r51_break_roar(k: float) -> void:
	var rc: Dictionary = look.a_clip("roar")
	if rc.is_empty():
		return
	var kk: float = clampf(k, 0.0, 1.0)
	_put_a(rc, RimefangClips.frame_at(rc, mini(int(kk * float(int(rc.get("total", 1)))), int(rc.get("total", 1)) - 1)), "_red" if kk < 0.6 else "", "howl_red" if kk < 0.6 else "howl")


# lane R (Run 51, agreed with T, Q's flinch audit b): true when a flinch is running (it then stays, or jumps back to its recoil peak, the clip's keys.hit:
# a new snap back), so a hit never snaps the head forward to drawing 1 from a settling drawing. The draw is one tick back (r50_flinch_draw's R51 line).
func r51_flinch_rehit() -> bool:
	var fc: Dictionary = look.a_clip("flinch")
	var age: int = tick - r50_flinch_t
	if fc.is_empty() or age < 0 or age >= int(fc.get("total", 14)):
		return false
	var kh: Variant = (fc.get("keys", {}) as Dictionary).get("hit", [2]) if fc.get("keys", {}) is Dictionary else [2]
	var hi: int = int((kh as Array)[0]) if kh is Array and not (kh as Array).is_empty() else 2
	var hv: PackedInt32Array = fc.get("holds", PackedInt32Array()) as PackedInt32Array
	var peak_t: int = 0
	for i: int in mini(hi, hv.size()):
		peak_t += hv[i]
	if age > peak_t:
		r50_flinch_t = tick - peak_t  # the next draw (age peak_t + 1, one tick back) shows the peak drawing
	return true
# R51 end
# R54 begin


## Run 54 lane B (B5): the boss bar's marks at her own phase lines (rimefang_r46.json "phases": every phase's `from` after the first: 0.66, 0.33).
static func r54_phase_lines() -> Array:
	var out: Array = []
	var ph: Array = r46_data().get("phases", []) as Array
	for i: int in range(1, ph.size()):
		out.append(float((ph[i] as Dictionary).get("from", 0.0)))
	return out

# R54 end
# R54 begin


## Run 54 lane B (BUGS S9, Q's leak probe; R54 BOSS FIXES). Her brain is RefCounted and holds itself: the FSM's states each point back at the FSM, and the
## Run 49 selector's behaviour tree ends in lambdas that capture the selector. When the den freed her, those cycles kept the FSM, every state, the
## selector and its whole tree alive to the end of the process ("5 resources still in use at exit": r46_state / r46_fsm / r46_selector / r49_bt /
## r49_selector, ~190 objects a den visit, one more set per retry). When she is deleted (any free: the den's, a reload's), the cycles are cut.
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and R54Scope.boss_fixes():
		r54_break_brain()


func r54_break_brain() -> void:
	if fsm != null:
		for s: R46State in fsm.states.values():
			s.fsm = null
		fsm.states.clear()
		fsm.current = null
		fsm = null
	if sel != null and sel is R49Selector:
		(sel as R49Selector).r54_unlink()
	sel = null

# R54 end


# R64B begin
## Run 64 lane B, P5 (GG 2 Dec: "rimfang and all the bosses need contact damage like a terraria boss"; live 09:0x "a constant active hitbox"): with
## BOSSES > R64 CONTACT ON her DRAWN body (the Visual node's sprites: the walkthrough's silhouette reader, never a box) costs 1 on touch through the
## shared rule (R64Contact.tick_drawn: the push out, 60 ticks of grace to everything), in EVERY state the fight runs: the stalk, every tell, strike and
## recovery, the leaps, the wall, the roll, the pant, the phase changes, the hit-stop frames (run from _physics_process: Actor skips _tick while frozen).
## Exempt, named: a beat / cutscene (Beats), his input locked (the entrance before control), the plea / kill / spare / done, and the ride (he is on her
## back ring by design).
var r64: R64Contact = R64Contact.new(&"rimefang")


func _physics_process(delta: float) -> void:
	super(delta)
	if R64Contact.on():
		_r64_hp()
		r64_tick()


var _r64_hp_done: bool = false


## Her health x hp_mult (data/bosses/r64_contact.json rimefang) once, at the fight's first live tick (after the R50-R63 health chain set it).
func _r64_hp() -> void:
	if _r64_hp_done or not started:
		return
	_r64_hp_done = true
	var m: float = float(R64Contact.cfg(&"rimefang").get("hp_mult", 1.0))
	if absf(m - 1.0) < 0.001:
		return
	var full: bool = health.hp >= health.max_hp
	health.max_hp = maxi(1, roundi(float(health.max_hp) * m))
	health.hp = health.max_hp if full else mini(health.hp, health.max_hp)


func r64_live() -> bool:
	if hero == null or not is_instance_valid(hero) or Beats.is_playing() or hero.input.is_locked():
		return false
	if state in [&"plea", &"kill", &"spare", &"done"]:
		return false
	return not hero_on_ring()


func r64_tick() -> bool:
	if not r64_live():
		return false
	return r64.tick_drawn(hero, visual)
# R64B end