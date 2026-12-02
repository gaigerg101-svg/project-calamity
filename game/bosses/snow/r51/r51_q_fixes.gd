class_name R51QFixes
extends RefCounted
## Run 51 lane Q: the per-tick audit's fixes (docs/goal51/AUDIT.md), every one behind F2 SNOW BOSS > R51 FIXES (`r51_fixes`, OFF = Run 50 exactly).
## 1. THE FLOOR GUARD (AUDIT 2, 3, 5): no drawn pixel of the leopard ever sits under the floor. After each tick's drawing (RimefangR46._place) the
##    drawing on his body is lifted so its lowest opaque row stands on the footing he stands on (standing) or on the den's floor (in the air: a
##    jump-through ledge he flies past is not a floor; on a wall: untouched). The audit saw Run 45's dive drawing 96 px under the floor, the hop's
##    51 px, a ball's last tick 54 px. The lowest row of each drawing is read once (Image.get_used_rect on the drawing's region) and kept; standing, only
##    Run 45's strips are read (a rig clip's feet are his origin; a sheet's first read costs 4-15 ms, measured by tools/r51q/getimage_cost.tscn); and the
##    rows come from a table made offline (ROWS_PATH, tools/r51q/lowrows.py) so nothing is read at run time; a sheet the table lacks falls back to the read.
## 2. THE LANDING HOLD (AUDIT 8, lane T's P2 log t1124-1125): PLAN's come_into_view bounded him again on the tick after a bound landed (flight d12 ->
##    flight d0 flipped, a 46 px pop, no landing drawing). A bound that would start within LAND_HOLD_F ticks of a landing first turns to
##    the hero and gathers on the pounce's coil for the rest of those ticks (PLAN / POSITION wait), then leaps from it.
## 3. A BREAK OR A PLEA IN THE AIR (AUDIT 4): the hunks in RimefangR46._den_break_begin / _end_brain read on() only.
## 4. THE WALL SWIPE'S SPOT (AUDIT 17): the hunks in R50Moves position_tick / tell_begin (never a cling teleport).
## 5. THE DIVE'S HEAD BOX (AUDIT 2): dive_head_hit, from R46Moves strike "dive". 6. HIS HURTBOX never under the floor (floor_guard).
## 7. THE FLINCH TO ITS PEAK (AUDIT P2-7 c): flinch_wait, from R46States.Plan.tick (not before the anti-hug back leap).

const LAND_HOLD_F: int = 10  ## AUDIT 8: a bound that lands while he is still far from the hero shows its landing this many ticks before the next bound

const ROWS_PATH: String = "res://game/bosses/snow/r51/r51_q_lowrows.json"  ## tools/r51q/lowrows.py: every sheet's lowest drawn row per cell (no run-time read)
static var _rows: Dictionary = {}  ## the table (loaded once)
static var _rows_loaded: bool = false
static var _imgs: Dictionary = {}  ## texture RID id -> Image (read once a session)
static var _low: Dictionary = {}  ## "<rid>|<region>" -> int: the lowest opaque row inside the region (-1 = nothing drawn)
static var lifted_ticks: int = 0  ## tests / probes: ticks the guard lifted a drawing
static var lifted_max: int = 0  ## tests / probes: the most px it lifted in one tick
static var hurt_lifts: int = 0  ## tests / probes: ticks his hurtbox was raised off the floor
static var reads: Array[String] = []  ## tests / probes: the textures read (get_image), in order: each costs 4-15 ms on a big sheet, once a session


static func on() -> bool:
	return F2Tunables.get_b(F2Tunables.R51_FIXES, F2Tunables.R51_FIXES_DEFAULT)


static func clear_cache() -> void:
	_imgs.clear()
	_low.clear()
	reads.clear()
	_rows_loaded = false
	_rows = {}
	last_dive_box = Rect2()
	lifted_ticks = 0
	lifted_max = 0
	hurt_lifts = 0


## The lowest opaque row inside `reg` of the texture (0 = the region's top row), or -1 when nothing is drawn there.
static func lowest_row(tex: Texture2D, reg: Rect2i) -> int:
	if tex == null:
		return -1
	var id: int = tex.get_rid().get_id()
	var key: String = "%d|%d,%d,%d,%d" % [id, reg.position.x, reg.position.y, reg.size.x, reg.size.y]
	if _low.has(key):
		return int(_low[key])
	var tl: int = _table_row(tex, reg)
	if tl != -2:
		_low[key] = tl
		return tl
	var img: Image = _imgs.get(id, null) as Image
	if img == null:
		img = tex.get_image()
		reads.append(tex.resource_path.get_file())
		if img != null and img.is_compressed():
			img.decompress()
		_imgs[id] = img
	var low: int = -1
	if img != null:
		var r: Rect2i = reg.intersection(Rect2i(Vector2i.ZERO, img.get_size()))
		if r.size.x > 0 and r.size.y > 0:
			var used: Rect2i = img.get_region(r).get_used_rect()  # alpha is 0 or 255 (zero-mixel rule 3): the used rect is the drawn box
			if used.size.y > 0:
				low = (r.position.y - reg.position.y) + used.position.y + used.size.y - 1
	_low[key] = low
	return low


## The table's lowest row for a cell-aligned region of a sheet it knows (the same size as when it was made); -2 = not in the table (the caller reads).
static func _table_row(tex: Texture2D, reg: Rect2i) -> int:
	if not _rows_loaded:
		_rows_loaded = true
		if FileAccess.file_exists(ROWS_PATH):
			var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(ROWS_PATH))
			_rows = v as Dictionary if v is Dictionary else {}
	var e: Dictionary = _rows.get(tex.resource_path, {}) as Dictionary
	if e.is_empty() or int(e.get("w", -1)) != tex.get_width() or int(e.get("h", -1)) != tex.get_height():
		return -2
	var cells: Variant = e.get("%dx%d" % [reg.size.x, reg.size.y], null)
	if not cells is Array or reg.size.x <= 0 or reg.size.y <= 0 or reg.position.x % reg.size.x != 0 or reg.position.y % reg.size.y != 0:
		return -2
	var idx: int = (reg.position.y / reg.size.y) * (tex.get_width() / reg.size.x) + reg.position.x / reg.size.x
	var arr: Array = cells as Array
	return int(arr[idx]) if idx >= 0 and idx < arr.size() else -2


## The world y of the sprite's lowest drawn row, or NAN when nothing is drawn (no texture, hidden, an empty region).
static func drawn_bottom(spr: Sprite2D) -> float:
	if spr == null or spr.texture == null or not spr.is_visible_in_tree():
		return NAN
	var reg: Rect2i = Rect2i(spr.region_rect) if spr.region_enabled else Rect2i(Vector2i.ZERO, Vector2i(spr.texture.get_size()))
	var row: int = lowest_row(spr.texture, reg)
	if row < 0:
		return NAN
	return _top(spr, reg) + float(row)


static func _top(spr: Sprite2D, reg: Rect2i) -> float:
	return spr.global_position.y + spr.offset.y - (float(reg.size.y) * 0.5 if spr.centered else 0.0)


## The row no drawn pixel may pass: the footing he stands on, or (in the air) the den's floor. NAN on a wall.
static func floor_ref(b: RimefangR46) -> float:
	if b.on_wall:
		return NAN
	var sy: float = b.stand_y() if b.geo != null else b.floor_y
	return sy if absf(b._pos.y - sy) < 1.0 else b.floor_y


## THE FLOOR GUARD: lift the body's drawing so its lowest opaque row is on floor_ref at most. Returns the px lifted (0 = nothing to do).
static func floor_guard(b: RimefangR46) -> int:
	var spr: Sprite2D = b.body
	if spr == null or spr.texture == null or not spr.is_visible_in_tree():
		return 0
	var ref: float = floor_ref(b)
	if is_nan(ref):
		return 0
	# his hurtbox never under the floor either (a flight pose's box, centred on his middle, sat half under the floor for the tick he landed and while the
	# hop's tell drew a flight drawing standing): it rises with the drawing (the audit's hurtbox check: 51 % on the drawing those ticks)
	if b.hurtbox != null and b.global_position.y + b.hurtbox.rect.end.y > ref + 1.0:
		b.hurtbox.rect.position.y -= b.global_position.y + b.hurtbox.rect.end.y - ref
		hurt_lifts += 1
	# standing on a rig clip whose feet row is his origin no drawing sinks; a read costs 4-15 ms on a big sheet (a GPU read-back), so standing only the
	# centred drawings are read: Run 45's strips (the leap, the rear) and the clips drawn on his middle (CENTRED: the flight, the ball / roll, the leap, the
	# bridges into them); in the air every drawing is
	if absf(b._pos.y - ref) < 1.0 and not spr.texture.resource_path.contains("rimefang_r45") and not _centred(b._cur_clip):
		return 0
	var reg: Rect2i = Rect2i(spr.region_rect) if spr.region_enabled else Rect2i(Vector2i.ZERO, Vector2i(spr.texture.get_size()))
	if _top(spr, reg) + float(reg.size.y) - 1.0 <= ref:
		return 0  # the whole cell is above the floor: no read
	var low: float = drawn_bottom(spr)
	if is_nan(low) or low <= ref:
		return 0
	var up: int = ceili(low - ref)
	spr.position.y -= float(up)
	lifted_ticks += 1
	lifted_max = maxi(lifted_max, up)
	return up


const CENTRED: Array[String] = ["flight", "roll", "leap", "ball"]  ## clip ids drawn on his middle (a flight, a ball): standing, they can sink


static func _centred(clip: String) -> bool:
	for c: String in CENTRED:
		if clip.contains(c):
			return true
	return false


## AUDIT 8: a bound just landed (RimefangR46._den_come_into_view).
static func mark_landed(b: RimefangR46) -> void:
	b.set_meta(&"r51q_land_t", b.tick)
	b.set_meta(&"r51q_land_at", b._pos)


## AUDIT 8: true while the last bound's landing is shown (PLAN waits): he turns to the hero (the next bound goes his way) and gathers on the pounce's
## coil (the second half of its tell: the crouch a leap springs from), so the next bound's first flight drawing follows a coil, not a standing pose.
## When the hero is behind him, Run 50's own turn-around (r50_turn_draw: the landing squash, then the turn clip) plays first and the hold waits for it
## (at most LAND_HOLD_F + 24 ticks): a bound never starts facing away (the lane check's P2 log: flight d12 R -> flight d0 L, then pounce d36 R -> flight d0 L).
static func landing_hold(b: RimefangR46) -> bool:
	var dt: int = b.tick - int(b.get_meta(&"r51q_land_t", -100000))
	if dt < 0 or dt >= LAND_HOLD_F + 24:
		return false
	if (b.get_meta(&"r51q_land_at", Vector2.INF) as Vector2).distance_to(b._pos) > 2.0:
		return false  # he is no longer where that bound landed (a state put him elsewhere): no landing to show
	var tc: Dictionary = b.look.a_clip("turn")
	var turning: bool = not tc.is_empty() and b.tick >= b.r50_turn_t and b.tick - b.r50_turn_t < int(tc.get("total", 14))
	if dt >= LAND_HOLD_F and not turning:
		return false
	if not b.r50_turn_draw():
		b.face_hero()  # (he already faces him: no flip)
		b.draw_seg("pounce", &"tell", 0.5 + 0.5 * minf(1.0, float(dt + 1) / float(LAND_HOLD_F)), "", "stalk")
	return true


## AUDIT 2 (T agreed by id, 01:17): the dive's hit box on the drawing's leading head too (body_hit keeps his middle's box; the move marks the hero once,
## so the two never hit twice). The head-down drawing leads his middle by ~96 px: Run 50's middle box reached a standing hero only when the drawn head
## was ~60 px into the floor. The box (the row's box_w x box_h) sits inside the head's lowest drawn row, along the dive's line, never under the floor.
static func dive_head_hit(b: RimefangR46, r: Dictionary, d: Vector2) -> void:
	var spr: Sprite2D = b.body
	if spr == null or spr.texture == null or d.y < 0.3:
		return
	var reg: Rect2i = Rect2i(spr.region_rect) if spr.region_enabled else Rect2i(Vector2i.ZERO, Vector2i(spr.texture.get_size()))
	var row: int = lowest_row(spr.texture, reg)
	if row < 0:
		return
	var top_local: float = spr.position.y + spr.offset.y - (float(reg.size.y) * 0.5 if spr.centered else 0.0)
	var head_y: float = minf(b._pos.y + top_local + float(row), b.floor_y)  # this tick's drawing on this tick's _pos (the body is placed after the move)
	var w: float = float(r.get("box_w", 48))
	var h: float = float(r.get("box_h", 44))
	var cy: float = head_y - h * 0.5
	if head_y <= b._pos.y + h * 0.5:
		return  # nothing drawn below the middle's own box: nothing more to cover (a levelled body reaching with its forelegs, 30-44 px down, too)
	var cx: float = b._pos.x + d.x / d.y * (cy - b._pos.y)
	var rect: Rect2 = Rect2(Vector2(cx - w * 0.5, cy - h * 0.5), Vector2(w, h))
	last_dive_box = rect
	if b._hit(rect, false, int(r.get("damage", 1)), b._v2(r.get("knock", [200, -150]))):
		b.log_hit(StringName(String(b.cur.get("id", ""))))


static var last_dive_box: Rect2 = Rect2()  ## tests: the head box of the last dive tick


const FLINCH_PEAK_F: int = 8  ## AUDIT P2-7 c: the hit flinch's recoil peak (Run 50's 14-tick flinch clip), the most PLAN waits for it

## AUDIT P2-7 c (T agreed by id, 01:56): a hit in PLAN plays its flinch to the recoil peak before his next move begins (Run 50's next move cut it on any
## drawing: flinch d7 -> flight d0, 45 px). Once per PLAN visit, from the FIRST flinch begun in it, at most FLINCH_PEAK_F ticks: a later hit in the same
## PLAN never restarts the wait (a hero hitting every few ticks never holds him in PLAN: the ride-freeze lesson). `st` = the running Plan state.
static func flinch_wait(b: RimefangR46, st: Object) -> bool:
	var visit: int = b.tick - int(st.get(&"t"))  # the tick this PLAN visit began (Plan's t is 0 on enter)
	if int(st.get_meta(&"r51q_visit", -1)) != visit:
		st.set_meta(&"r51q_visit", visit)
		st.set_meta(&"r51q_flinch0", -100000)
	var first: int = int(st.get_meta(&"r51q_flinch0", -100000))
	if first < visit and b.r50_flinch_t >= visit:
		first = b.r50_flinch_t
		st.set_meta(&"r51q_flinch0", first)
	if first < visit or b.tick - first >= FLINCH_PEAK_F:
		return false
	# the next move is the anti-hug back leap (a hero at his side, or one forced): no wait. That hop is still Run 45's upright leap strip, and from the
	# flinch's recoil drawing it is a 125 px cut (the lead, 02:17); until lane R's angled flight replaces it, the hop cuts the flinch as in Run 50
	if b.force_next == &"back_leap" or b._camp_force() == &"hug":
		return false
	return true
