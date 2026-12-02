class_name R46Look
extends RefCounted
## Run 46 lane F: which drawing Rimefang shows for a move's segment, and where its sockets are.
## The clips are lane A's (`RimefangClips`, game/bosses/snow/rimefang_clips.gd: frames, per-frame holds, `events` {tell_end, strike_on, strike_off, recover_end},
## `sockets` per frame {back_anchor, mouth, eye, tail_root}); this reader loads A's script BY PATH and calls it duck-typed, so lane F never fails to parse
## before A's head merges. Until a clip is in, Run 45's strips (assets/bosses/rimefang_r45/, 224 x 200 cells, feet at y 195, the body's middle at x 111)
## are cut into the same three segments by data/bosses/rimefang_r46.json "fallback_clips" (frame indices).
## A segment is played in proportion to the clip's own holds and stretched to the move table's ticks: `k` 0..1 through the segment.

const CLIPS_PATH: String = "res://game/bosses/snow/rimefang_clips.gd"
const SEGMENTS: Array[StringName] = [&"tell", &"strike", &"recover"]

var _clips: Object = null  ## A's RimefangClips script (static methods), or null
var _clips_tried: bool = false
var _img: Dictionary = {}  ## texture rid -> Image (the silhouette reader)
var _back: Dictionary = {}  ## "strip:frame:flip" -> Vector2 (cell px of the back socket)
var last_strip: String = ""
var last_frame: int = 0
var last_source: StringName = &""  ## &"a" (lane A's clip) or &"r45" (the fallback)
# R51 begin: the lead (Run 51): what RimefangClips.resolve needs at pick(): the move's tempo index (set by RimefangR46.begin_move) and the clip on the body now (set by _put_a)
var r51_tempo: int = 0
var r51_prev: String = ""
# R51 end


func clips() -> Object:
	if not _clips_tried:
		_clips_tried = true
		if ResourceLoader.exists(CLIPS_PATH):
			_clips = load(CLIPS_PATH) as Object
	return _clips


## A's clip as a Dictionary (empty when A has none for this id): RimefangClips.clip (texture, cell, frames, holds, events, sockets, ground_y, anchor_x, kind, tempo).
func a_clip(id: String) -> Dictionary:
	# R51 begin: lane R (Run 51): with R51 TRANSITIONS ON, a move's shorter tempo reads its own re-timed twin (RimefangClips.r51_twin; OFF / no twin = id), so
	# every caller computes its frame on the clip it will show
	return RimefangClips.clip(StringName(RimefangClips.r51_twin(id, r51_tempo)))
	# R51 end


# R51 begin: lane R (Run 51): most callers draw a segment at k = t / T with t counted FROM 1 (the move's tell, the slam's strike, the lances), so the
# segment's first drawing never showed and its last showed twice: a skip at every tell -> strike boundary (the slam's 55 px d33 -> d35 at every tempo).
# A run of one clip's segment that starts at a small k0 (0 < k0 <= 0.25: the caller's first tick, 1 / T) is re-scaled k' = (k - k0) / (1 - k0), so its
# first tick shows drawing 0 and its last the last drawing; a run that starts at k = 0 (callers counting from 0) is left alone. A run ends when k goes
# back or the key changes; per key, so two segments drawn in one tick do not disturb each other. Behind R51 TRANSITIONS (pick's caller check).
var _r51_runs: Dictionary = {}  ## "clip:segment" -> {k0, k, f}


func r51_norm_k(id: String, seg: StringName, k: float) -> float:
	var key: String = id + ":" + String(seg)
	var now: int = Engine.get_physics_frames()
	var r: Dictionary = _r51_runs.get(key, {}) as Dictionary
	if r.is_empty() or k < float(r["k"]) - 0.0001 or now - int(r["f"]) > 30:
		r = {"k0": k if k > 0.0 and k <= 0.25 else 0.0, "k": k, "f": now}
		_r51_runs[key] = r
	r["k"] = k
	r["f"] = now
	var k0: float = float(r["k0"])
	if k0 <= 0.0:
		return k
	return clampf((k - k0) / (1.0 - k0), 0.0, 1.0)


# R51 end
## The frame of a segment at k (0..1). Returns {source, strip | clip, frame}.
func pick(id: String, seg: StringName, k: float) -> Dictionary:
	# R51 begin: the lead (Run 51): the one clip dispatch hook (lane R fills RimefangClips.resolve; the stub returns id)
	var r51_id: String = RimefangClips.resolve(id, r51_tempo, r51_prev)
	var a: Dictionary = a_clip(r51_id)
	if a.is_empty() and r51_id != id:
		a = a_clip(id)
	# R51 end
	if not a.is_empty():
		# R51 begin: lane R (Run 51): a bridge's drawings are indexed as its <to> clip's: the frame comes from that clip's own segments, clamped to the bridge
		var r51_src: Dictionary = a
		if r51_id != id and RimefangClips.r51_is_bridge(r51_id):
			var r51_to: Dictionary = a_clip(id)
			if not r51_to.is_empty():
				r51_src = r51_to
		var r51_k: float = r51_norm_k(id, seg, clampf(k, 0.0, 1.0)) if F2Tunables.get_b(F2Tunables.R51_TRANSITIONS, F2Tunables.R51_TRANSITIONS_DEFAULT) else clampf(k, 0.0, 1.0)
		var fr: int = mini(_a_frame(r51_src, seg, r51_k), maxi(0, int(a.get("frames", 1)) - 1))
		# R51 end
		return {"source": &"a", "clip": a, "frame": fr}
	var fb: Dictionary = (RimefangR46.r46_data().get("fallback_clips", {}) as Dictionary).get(id, {}) as Dictionary
	if fb.is_empty():
		return {}
	var span: Array = fb.get(String(seg), [0, 0]) as Array
	var f0: int = int(span[0])
	var f1: int = int(span[1])
	var f: int = f0 + roundi(clampf(k, 0.0, 1.0) * float(f1 - f0))
	return {"source": &"r45", "strip": String(fb.get("strip", "idle")), "frame": f}


## A's segments come from its events (frame indices): tell [0, tell_end), strike [tell_end, strike_off), recover [strike_off, recover_end].
## Inside a segment the frame follows the clip's own holds (a long-held drawing keeps its share of the time).
## A looped range of a lane A clip at tick t (by its own holds): the "hold" range when the clip has one (the stagger's dazed sway, the roar's held peak),
## else the whole clip (a loop kind: the ridden thrash). -1 when the clip is not lane A's.
func loop_frame(id: String, t: int) -> int:
	var c: Dictionary = a_clip(id)
	if c.is_empty():
		return -1
	var n: int = int(c.get("frames", 1))
	var lo: int = 0
	var hi: int = n - 1
	var hr: Variant = c.get("hold", null)
	if hr is Array and (hr as Array).size() >= 2:
		lo = clampi(int((hr as Array)[0]), 0, n - 1)
		hi = clampi(int((hr as Array)[1]), lo, n - 1)
	var hv: Variant = c.get("holds", [])
	var holds: Array = Array(hv as PackedInt32Array) if hv is PackedInt32Array else (hv as Array if hv is Array else [])
	var total: int = 0
	for i: int in range(lo, hi + 1):
		total += int(holds[i]) if i < holds.size() else 4
	var u: int = t % maxi(1, total)
	for i2: int in range(lo, hi + 1):
		u -= int(holds[i2]) if i2 < holds.size() else 4
		if u < 0:
			return i2
	return hi


# R51 begin: lane R (Run 51, Q's audit item 1): a flight with no flight table (RimefangR46.draw_flight with no k: chain_dive's climb and dive, back_leap, wall_launch's
# strike) drawn on the rig's angled flight (assets/bosses/rimefang_r51/flight_ang: the flight's paddle loop baked at 7 angles, nose-up to head-down) instead of
# Run 45's angle-binned leap strips. The bin follows the flight's direction (facing-relative), the paddle runs on twos; the cell's middle is the body's middle.
# false when the clip is not there (the row OFF: _dir_for never reads rimefang_r51), so the caller keeps Run 50's drawing.
var r51_ang_bin: int = -1
var r51_ang_t0: int = 0
var r51_ang_last: int = -100
var r51_ang_skip: int = 0
var r51_ang_drawn: float = 0.0
const R51_TURN_DEG: float = 15.0
const R51_REACH_GAP: float = 30.0  ## px over the floor (the body's middle) from which a falling angled flight shows the flight clip's landing reach
const R51_CLING_DY: float = -10.0  ## ... and its middle 10 px above the node (coil_wall's body centroid row 98 against its origin row 112, measured: cling -> dive 47 -> 40 px)
const R51_CLING_DX: float = 51.0  ## coil_wall's body middle sits 51 px off the wall face (its cell's anchor column 136, its body's middle column 85)
var r51_ang_wall: float = 0.0
var r51_ang_left: bool = false
var r51_ang_reach: bool = false


func r51_flight_ang(b: RimefangR46, dir: Vector2, red: bool) -> bool:
	var c: Dictionary = a_clip("flight_ang")
	if c.is_empty():
		return false
	var d: Vector2 = dir if dir.length() >= 0.01 else Vector2(float(b.facing_f), 0.0)
	var bins: Array = c.get("bins", [0]) as Array
	var paddle: int = maxi(1, int(c.get("paddle", 1)))
	var launch: int = int(c.get("launch", 0))
	var ang: float = rad_to_deg(atan2(d.y, absf(d.x)))  # nose-down positive, as the drawing faces
	ang *= clampf(absf(d.normalized().x) * 2.0, 0.35, 1.0)  # a near-vertical hop keeps its body near level (a cat hopping up does not stand on its tail)
	# a new flight (the clip on the body was not this one): it gathers first (launch drawings: the standing crouch, the compact leap) unless it leaves a wall
	# (then the compact leap only); its drawn angle turns at most R51_TURN_DEG a tick (a hop's apex: nose-up to nose-down over a few ticks, not one)
	var from_wall: bool = r51_prev in ["coil_wall", "cling", "climb"]
	if not (r51_prev in ["flight_ang", "flight"]) or b.tick - r51_ang_last > 2:  # ("flight": its landing reach, below)
		r51_ang_t0 = b.tick
		r51_ang_reach = false
		r51_ang_skip = 2 if from_wall else 0  # off a wall: straight onto the stretch (the crouch and the compact leap are floor launches)
		r51_ang_drawn = -75.0 if from_wall else clampf(ang * 0.5, -75.0, 75.0)  # off a wall the body starts upright as it clung
		r51_ang_wall = R51_CLING_DX * signf(d.x) if from_wall else 0.0  # ... and where the cling drew it (its body hangs ~51 px off the wall face)
	r51_ang_last = b.tick
	# nearing the wall it climbs to (chain_dive's hang): the body turns upright and moves out to where the cling will draw it; nearing the floor it levels
	var hang: Variant = b.cur.get("hang", null)
	var near_wall: float = 0.0
	if hang is Vector2 and b.cur.has("hang_wall") and not b.on_wall:
		near_wall = clampf(1.0 - (hang as Vector2).distance_to(b._pos) / 90.0, 0.0, 1.0)
		if near_wall > 0.0 and (hang as Vector2).distance_to(b._pos) < (b.cur.get("from", b._pos) as Vector2).distance_to(hang as Vector2):
			ang = lerpf(ang, -70.0, near_wall)
		else:
			near_wall = 0.0
	var gap: float = b.stand_y() - RimefangR46.BODY_CY - b._pos.y  # the body's middle over where it lands (a flight flies its middle: it lands 44 px up)
	if d.y > 0.0 and gap < 80.0:
		ang = lerpf(0.0, ang, clampf(gap / 80.0, 0.0, 1.0))  # the forelegs reach for the floor: never head-first into it; level, as the flight clip's reach
	r51_ang_wall = move_toward(r51_ang_wall, 0.0, R51_CLING_DX / 8.0)
	var r51_launching: bool = r51_ang_skip == 0 and b.tick - r51_ang_t0 < launch  # a floor launch holds its angle (the crouch, then the compact leap at half)
	if (not (from_wall or r51_ang_skip == 2) or b.tick > r51_ang_t0 + 1) and not r51_launching:  # off a wall: upright for the first two ticks (the turn away first)
		r51_ang_drawn = clampf(move_toward(r51_ang_drawn, ang, R51_TURN_DEG), -75.0, 75.0)
	var bi: int = 0
	for i: int in bins.size():
		if absf(float(bins[i]) - r51_ang_drawn) < absf(float(bins[bi]) - r51_ang_drawn):
			bi = i
	if r51_ang_bin >= 0 and r51_ang_bin < bins.size() and absf(float(bins[r51_ang_bin]) - r51_ang_drawn) < absf(float(bins[bi]) - r51_ang_drawn) + 6.0:
		bi = r51_ang_bin  # a little hysteresis: a curving arc does not flicker between two bins
	r51_ang_bin = bi
	var per: int = launch + paddle
	var age: int = b.tick - r51_ang_t0 + r51_ang_skip
	var f: int = bi * per + (age if age < launch else launch + (b.tick / 2) % paddle)
	# Run 45's _show_pounce did not turn him (facing_f) and flipped the drawing by the direction; the same here, with its pose name and its hurtbox (only the drawing changes)
	var r45_bin: int = clampi(roundi((ang + 75.0) / 15.0), 0, 10)
	# the drawing faces where HE faces (Q: Run 45's flip by the flight's x had back_leap's hop facing away for 16 ticks, then a flip at the landing); only
	# chain_dive's climb to its hang faces the way it flies (the move turns him at the dive itself)
	var left: bool = b.facing_f < 0
	if hang is Vector2 and not b.on_wall and absf(d.normalized().x) >= 0.2:
		left = d.x < 0.0
	r51_ang_left = left
	if from_wall and b.tick == r51_ang_t0:
		left = not left  # the first drawing off a wall still faces it, upright, as the cling did; the turn comes on the next tick (cling -> 41.7 -> 52.0 px, not 76)
	if r51_ang_reach or (d.y > 0.0 and gap < R51_REACH_GAP and b.tick > r51_ang_t0 + 1):
		r51_ang_reach = true  # once reaching for the floor it stays reaching (no back-and-forth to the paddle)
		# the last ticks over the floor: the flight clip's own landing reach (forelegs down; what every pounce shows before its landing), so the landing
		# that follows is the cut a pounce already makes (flight>pounce ~24 px), not a stretched paddle onto the squash (back_leap: 71-106 px)
		var fl: Dictionary = a_clip("flight")
		var kl: Variant = (fl.get("keys", {}) as Dictionary).get("land", null) if fl.get("keys", {}) is Dictionary else null
		if not fl.is_empty() and kl is Array and not (kl as Array).is_empty():
			b._put_a(fl, maxi(0, int((kl as Array)[0]) - 2), "_red" if red else "", ("pounce_red_%d" if red else "pounce_%d") % r45_bin, -1 if left else 1)
			b.body.position.y += RimefangR46.BODY_CY  # a feet-origin clip in flight: its middle on the node, as r50_draw_flight places it
			b.hurtbox.rect = Rect2(-30, -22, 60, 44)
			return true
	b._put_a(c, f, "_red" if red else "", ("pounce_red_%d" if red else "pounce_%d") % r45_bin, -1 if left else 1)
	b.body.position.x += roundf(r51_ang_wall - R51_CLING_DX * near_wall * signf(d.x))  # the drawing only: toward the cling's body (in) or from it (out)
	b.body.position.y += roundf(R51_CLING_DY * (absf(r51_ang_wall) / R51_CLING_DX + near_wall))  # the cling's body sits ~10 px higher than its node
	b.hurtbox.rect = Rect2(-30, -22, 60, 44)
	return true


# R51 end
static func ev_of(a: Dictionary, key: String, fallback: int) -> int:
	var ev: Dictionary = a.get("events", {}) as Dictionary
	if ev.has(StringName(key)):
		return int(ev[StringName(key)])
	if ev.has(key):
		return int(ev[key])
	return fallback


## A's static helpers (region, origin_offset, socket), by name.
func a_call(method: StringName, args: Array) -> Variant:
	match method:
		&"region":
			return RimefangClips.region(args[0] as Dictionary, int(args[1]))
		&"origin_offset":
			return RimefangClips.origin_offset(args[0] as Dictionary, bool(args[1]))
		&"socket":
			return RimefangClips.socket(args[0] as Dictionary, int(args[1]), args[2] as StringName, bool(args[3]))
	return null


func _a_frame(a: Dictionary, seg: StringName, k: float) -> int:
	var n: int = int(a.get("frames", 1))
	var te: int = ev_of(a, "tell_end", 0)
	var so: int = ev_of(a, "strike_off", te)
	var re: int = ev_of(a, "recover_end", n - 1)
	var lo: int = 0
	var hi: int = maxi(0, te - 1)
	match seg:
		&"strike":
			lo = te
			hi = maxi(te, so - 1)
		&"recover":
			lo = so
			hi = maxi(so, re)
	lo = clampi(lo, 0, n - 1)
	hi = clampi(hi, lo, n - 1)
	var hv: Variant = a.get("holds", [])
	var holds: Array = Array(hv as PackedInt32Array) if hv is PackedInt32Array else (hv as Array if hv is Array else [])
	var total: float = 0.0
	for i: int in range(lo, hi + 1):
		total += float(holds[i]) if i < holds.size() else 1.0
	var want: float = k * total
	# R50 begin: lane R (Run 50): k * total lands on x.999 when the holds sum to the table's ticks (18 / 26 * 26 = 17.999...), which shows one drawing
	# twice and skips the next; Run 50's clips (rimefang_r50, "r50") get a tiny guard, Run 49's keep their exact behaviour
	if bool(a.get("r50", false)):
		want += 0.000001
	# R50 end
	var acc: float = 0.0
	for i: int in range(lo, hi + 1):
		acc += float(holds[i]) if i < holds.size() else 1.0
		if want < acc:
			return i
	return hi


## The back socket of the drawing now on the body, in world px. A's `back_anchor` when the clip has one; else found on the drawing itself: the topmost
## opaque pixel over the middle of the back (cell x 78-100 facing right), so it always sits ON the silhouette.
func back_anchor_world(b: Node2D, body: Sprite2D) -> Vector2:
	if body.texture == null:
		return b.global_position + Vector2(0.0, -80.0)
	var reg: Rect2 = body.region_rect if body.region_enabled else Rect2(Vector2.ZERO, body.texture.get_size())
	var local: Vector2 = back_in_cell(body.texture, reg, body.flip_h)
	return body.global_position + local


func back_in_cell(tex: Texture2D, reg: Rect2, flip: bool) -> Vector2:
	var key: String = "%d:%d:%d:%s" % [tex.get_rid().get_id(), int(reg.position.x), int(reg.position.y), str(flip)]
	if _back.has(key):
		return _back[key] as Vector2
	var img: Image = _image_of(tex)
	var w: int = int(reg.size.x)
	var h: int = int(reg.size.y)
	var best: Vector2 = Vector2(float(w) * 0.45, float(h) * 0.5)
	if img != null:
		var by: int = h
		var bx: int = -1
		var c0: int = int(float(w) * 0.35)
		var c1: int = int(float(w) * 0.45)
		for cx: int in range(c0, c1 + 1):  # cx: the column in the texture (drawn facing right); x: the same column in the drawn cell
			var x: int = (w - 1 - cx) if flip else cx
			for y: int in h:
				if img.get_pixel(clampi(int(reg.position.x) + cx, 0, img.get_width() - 1), clampi(int(reg.position.y) + y, 0, img.get_height() - 1)).a > 0.5:
					if y < by:
						by = y
						bx = x
					break
		if bx >= 0:
			best = Vector2(float(bx), float(by) + 1.0)  # one pixel into the back: on the silhouette
	_back[key] = best
	return best


func _image_of(tex: Texture2D) -> Image:
	var id: int = tex.get_rid().get_id()
	if _img.has(id):
		return _img[id] as Image
	var img: Image = tex.get_image()
	if img != null and img.is_compressed():
		img.decompress()
	_img[id] = img
	return img


## Is cell pixel p (in the drawn, possibly mirrored, cell) opaque? (the socket test reads it)
func opaque_at(tex: Texture2D, reg: Rect2, flip: bool, p: Vector2i) -> bool:
	var img: Image = _image_of(tex)
	if img == null:
		return false
	var w: int = int(reg.size.x)
	var sx: int = (w - 1 - p.x) if flip else p.x
	var x: int = int(reg.position.x) + sx
	var y: int = int(reg.position.y) + p.y
	if x < 0 or y < 0 or x >= img.get_width() or y >= img.get_height():
		return false
	return img.get_pixel(x, y).a > 0.5


# R51 begin: lane R (Run 51, agreed with Q 03:58): a plea begun in the air (a hit at the plea's threshold mid-bound or mid-pounce) is DRAWN falling: on
# the hit tick the flight clip's landing reach hangs at the height he was hit (what shows through the hit-stop), then over R51_DROP_F ticks it falls
# (accelerating) to his snapped feet and lands on the flight's landing drawing, and the plea's own clips follow from their drawing 0. Q's line draws
# him standing at once; with R51 TRANSITIONS OFF that is what shows (Q's test pins it).
const R51_DROP_F: int = 5
var r51_drop_on: bool = false
var r51_drop_pre_bottom: float = 0.0  ## the drawn lowest row before the snap (world y)
var r51_drop_pre_x: float = 0.0  ## his x before the snap
var r51_drop_flip: bool = false  ## the drawing's flip before the snap
var r51_drop_y0: float = 0.0  ## the fall's height: the reach drawing's offset on the hit tick (px, - = up)
var r51_drop_x0: float = 0.0


## Called at the top of _end_brain, before the snap: a plea about to begin in the air is recorded (a no-op on the floor, in any other end, row OFF).
func r51_air_from(b: RimefangR46) -> void:
	r51_drop_on = false
	if not F2Tunables.get_b(F2Tunables.R51_TRANSITIONS, F2Tunables.R51_TRANSITIONS_DEFAULT) or b.state == &"plea":
		return
	if b.health == null or b.health.hp > int(Rimefang.data().get("plea_hp", 1)):
		return
	var low: float = R51QFixes.drawn_bottom(b.body)
	if is_nan(low) or low > b.stand_y() - 8.0:
		return
	r51_drop_on = true
	r51_drop_pre_bottom = low
	r51_drop_pre_x = b._pos.x
	r51_drop_flip = b.body.flip_h


## Called at the end of _end_brain (after the snap and his node's _place): the hit tick's drawing = the landing reach where he was hit.
func r51_drop_begin(b: RimefangR46) -> void:
	if not r51_drop_on:
		return
	r51_drop_y0 = 0.0
	r51_drop_x0 = r51_drop_pre_x - b._pos.x
	b._place()  # (his node on the snapped feet first: the fall's height is measured from there; Q's line places it too when R51 FIXES is ON)
	if not _r51_drop_put(b, 0):
		r51_drop_on = false
		return
	var nb: float = R51QFixes.drawn_bottom(b.body)
	if is_nan(nb):
		r51_drop_on = false
		return
	r51_drop_y0 = roundf(r51_drop_pre_bottom - nb)
	b.body.position.y += r51_drop_y0
	b.body.position.x += roundf(r51_drop_x0)


## The plea's drawing while a recorded drop plays (its first R51_DROP_F ticks), then the plea's clips shifted by them; false = not a dropped plea.
func r51_plea_drop(b: RimefangR46) -> bool:
	if not r51_drop_on or b.state != &"plea":
		return false
	var t: int = maxi(0, b.state_f)
	if t < R51_DROP_F:
		var i: int = t + 1
		if not _r51_drop_put(b, i):
			return false
		var e: float = float(i) / float(R51_DROP_F)
		b.body.position.y += roundf(r51_drop_y0 * (1.0 - e * e))  # falling: slow off the hit, fast into the floor
		b.body.position.x += roundf(r51_drop_x0 * (1.0 - e))
		return true
	var pin: Dictionary = a_clip("plea_in")
	var pl: Dictionary = a_clip("plea")
	var tt: int = t - R51_DROP_F
	if not pin.is_empty() and tt < int(pin.get("total", 0)):
		b._put_a(pin, RimefangClips.frame_at(pin, tt), "", "ending")
		return true
	if not pl.is_empty():
		b._put_a(pl, RimefangClips.frame_at(pl, tt), "", "ending")
		return true
	return false


## The drop's drawing i (0 = the hit tick .. R51_DROP_F = touchdown): the flight clip's landing reach, its 1-tick pre-landing, then its landing drawing.
func _r51_drop_put(b: RimefangR46, i: int) -> bool:
	var fl: Dictionary = a_clip("flight")
	var kl: Variant = (fl.get("keys", {}) as Dictionary).get("land", null) if fl.get("keys", {}) is Dictionary else null
	if fl.is_empty() or not (kl is Array) or (kl as Array).is_empty():
		return false
	var land: int = int((kl as Array)[0])
	var f: int = land if i >= R51_DROP_F else (land - 1 if i == R51_DROP_F - 1 else land - 2)
	b._cur_clip = "flight"  # (no bridge: the clip before the drop was a flight drawing, whatever Q's at-once line drew on the hit tick) ...
	RimefangClips.r51_last_id = ""  # ... and no bridge continued (a bound begun from the floor may still be inside x_idle_flight's drawings)
	b._put_a(fl, f, "", "ending", 1)
	if b.body.flip_h != r51_drop_flip:
		b._put_a(fl, f, "", "ending", -1)
	return true
# R51 end
