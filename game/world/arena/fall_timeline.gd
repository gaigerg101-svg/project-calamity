class_name FallTimeline
extends Node2D
## Run 16 lane C, session 2: the Fall's backdrop as a DEPTH TIMELINE, not a loop (lane E's docs/design/FINALE_WORLD.md, section 6).
##   6.1  The cliff strip (the dead god's spine, everything west of the Edge's root) is 8 BANDS chosen by progress `p` (0 at the Edge, 1 at the
##        ground; the room feeds 1 minus Desire's health share). Each band has ONE landmark, which enters once and never again, and filler in
##        3 variants, never the same variant twice running, each set +-16 px across. If `p` runs ahead of the stream, filler is skipped; a
##        landmark never is. Two landmarks are at least 240 px of filler apart. Band 1 is still art pinned under the Cloister's deck (world y
##        432..1440 at scroll 0); the stream starts from it, so the fall begins on exactly what stood under the Cloister.
##   6.2  The turn: `turn(ticks)` (lane E calls it at p 0.50). The strip slides 200 px left out of frame, the far sky swings 160 px west and the
##        cloud layers shear after it, the receded cliff comes in as a silhouette on the left 120 px. After it the backdrop is mostly sky.
##   6.3  Parallax: the strip 100% of the scroll, clouds 50 / 33 / 12.5% with their own drift, the receded cliff 25%, wisps 150%; the horizon
##        (the far sky's plate) rises by `p` only, 96 px between p 0.50 and 1.00; the sun a further 40 px between p 0.67 and 1.00.
## Only clouds and wisps loop. Everything steps in whole pixels off the debris field's own `scrolled` counter, so all layers move on the same ticks.
## What it draws: a PNG from art/arenas/fall/strip/ (b<N>_landmark.png, b<N>_filler_<a|b|c>.png) when one is there, else the grey blockout
## (F2 DESIRE > ARENA BLOCKOUT), else nothing: with neither, the fall looks exactly as it did.

signal turn_started(ticks: int)
signal landmark_entered(band: int)

const FILLER_H: int = 192  ## one vertebra module
const LANDMARK_H: int = 384
const BAND1_H: int = 1008  ## band 1's still art: world y 432..1440
const BAND1_W: int = 1392  ## ... under the whole Cloister, x 1344..2736
const STRIP_W: int = 304
const MIN_GAP_PX: int = 240
const VARIANTS: int = 3
const JITTER_PX: int = 16
const TURN_P: float = 0.5
const TURN_STRIP_PX: float = 200.0
const TURN_SKY_PX: float = 160.0
const RECEDED_W: int = 120
const HORIZON_RISE_PX: float = 96.0
const SUN_RISE_PX: float = 40.0
const SHAFT_PX: float = 6000.0  ## the nominal shaft: 75 s at 80 px a second
## p where each band starts, its landmark (once), and what its filler is (the label language of GG's mock-ups; buildings stay low contrast).
const BANDS: Array[Dictionary] = [
	{"p": 0.00, "name": "the Cloister underside", "landmark": "the snapped tongue stub, the broken rib, arcade footings, statues' backs", "filler": "bone and pale ashlar"},
	{"p": 0.09, "name": "the faculty terraces", "landmark": "one terrace garden, a villa front, cypresses", "filler": "terraces between vertebrae"},
	{"p": 0.20, "name": "the stacks", "landmark": "stacked dormitories, one laundry line across a gap", "filler": "slate roofs, small windows"},
	{"p": 0.33, "name": "the Ichor Works", "landmark": "THE DRILL in a vertebra, brass pipes up the spine, one crane", "filler": "pipes, gantries, steam"},
	{"p": 0.50, "name": "the slag slums", "landmark": "the shanty town on scaffolds (far left, after the turn)", "filler": "scaffold, smoke"},
	{"p": 0.64, "name": "the bare spine", "landmark": "one huge clean vertebra, a deep amber seam", "filler": "bone only"},
	{"p": 0.80, "name": "the foundations", "landmark": "the spine's root, the first rib arches on both sides", "filler": "ribs, ruin stubs, mist"},
	{"p": 0.92, "name": "the bottom", "landmark": "the ground line, the slab, the lake", "filler": ""},
]
const CLOUD_RATES: Array[float] = [0.125, 0.33, 0.5]  ## back to front
const CLOUD_DRIFT: Array[int] = [-1, 1, -2]  ## px every 8 ticks, each its own way
const CLOUD_SHEAR: Array[float] = [0.33, 0.5, 0.5]  ## how much of the far sky's swing each takes in the turn
const CLOUD_TILE_H: int = 240
const WISP_RATE: float = 1.5

var box: Rect2 = Rect2(2736.0, 960.0, 960.0, 480.0)  ## the fall box
var cliff_x: float = 2736.0  ## the cliff's plane: the strip's right edge
var top_y: float = 432.0  ## where band 1 starts at scroll 0 (right under the deck)
var view_left: float = 2640.0  ## the camera's left limit before the turn
var scrolled: int = 0  ## the room sets it from the debris field every tick
var p: float = 0.0  ## the room sets it: 1 minus Desire's health share in the fall
var far_layer: ArenaStack.Layer = null  ## the fall stack's far sky: it rises by p and swings in the turn
var colour_bone: Color = Color.WHITE  ## the colour script's grade for the strip
var strip_in_fall: bool = false  ## Run 18 C: the cliff strip is drawn once the fall scrolls (OFF: only the C3 tilt shows the cliff)
var clouds_on: bool = true  ## Run 17 C: the room turns the painted clouds off at the landing
var segments: Array[Dictionary] = []  ## live pieces of the strip: band, kind, variant, dx, y0 (px below top_y at scroll 0), h, w
var history: Array[Dictionary] = []  ## every piece that ever entered, in order (tests)
var turned: bool = false
var turn_u: float = 0.0  ## 0 before the turn, 1 after it
var horizon_px: int = 0  ## how far the horizon has risen (tests)
var sun_px: int = 0
var _turn_t: int = -1
var _turn_n: int = 1
var _next_y: int = 0
var _band_done: int = 0  ## bands whose landmark has entered (1-based count)
var _since_landmark: int = 0
var _last_filler: Vector2i = Vector2i(-1, -1)
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _t: int = 0
var _parts: Array[Part] = []
var _has_art: bool = false


static func band_at(progress: float) -> int:
	var b: int = 1
	for i: int in BANDS.size():
		if progress >= float(BANDS[i]["p"]):
			b = i + 1
	return b


func _ready() -> void:
	_rng.seed = 1616
	process_physics_priority = 111  # after the camera and the arena stacks
	var strip_dir: String = ArenaStack.art_dir + "fall/strip"
	if DirAccess.dir_exists_absolute(strip_dir):
		for f: String in DirAccess.get_files_at(strip_dir):
			if f.ends_with(".png") or f.ends_with(".png.import"):
				_has_art = true
	for row: Array in [[&"sun", -12], [&"cloud0", -11], [&"cloud1", -10], [&"cloud2", -9], [&"receded", -8], [&"strip", -7], [&"wisps", 8], [&"tags", ArenaStack.TAG_Z]]:
		var part: Part = Part.new()
		part.name = String(row[0])
		part.kind = row[0] as StringName
		part.owner_t = self
		part.z_index = int(row[1])
		part.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(part)
		_parts.append(part)
	reset()


## Back to the top of the fall: band 1 pinned under the deck, nothing else entered.
func reset() -> void:
	segments.clear()
	history.clear()
	scrolled = 0
	p = 0.0
	turned = false
	turn_u = 0.0
	_turn_t = -1
	horizon_px = 0
	sun_px = 0
	_band_done = 1
	_since_landmark = 0
	_last_filler = Vector2i(-1, -1)
	_add({"band": 1, "kind": &"landmark", "variant": 0, "dx": 0, "y0": 0, "h": BAND1_H, "w": BAND1_W})
	_next_y = BAND1_H
	_fill()


func showing() -> bool:
	return ArenaStack.blockout_on() or (_has_art and ArenaStack.art_on())  # Run 17 C: the painted strip follows F2 ARENA ART


func _add(seg: Dictionary) -> void:
	segments.append(seg)
	history.append(seg)
	if seg["kind"] == &"landmark":
		landmark_entered.emit(int(seg["band"]))


## The next piece of the strip, by the rules of section 6.1.
func _pick() -> Dictionary:
	var now: int = FallTimeline.band_at(p)
	if _band_done < now and (_since_landmark >= MIN_GAP_PX or _band_done == 0):
		_band_done += 1  # the next band's landmark: never skipped, lowest first, however far p has run ahead
		_since_landmark = 0
		return {"band": _band_done, "kind": &"landmark", "variant": 0, "dx": 0, "y0": _next_y, "h": LANDMARK_H, "w": STRIP_W}
	var band: int = _band_done
	if String(BANDS[band - 1]["filler"]) == "":
		return {}  # the bottom: nothing follows the ground
	var v: int = _rng.randi_range(0, VARIANTS - 1)
	if Vector2i(band, v) == _last_filler:
		v = (v + 1 + _rng.randi_range(0, VARIANTS - 2)) % VARIANTS  # never the same variant twice running
	_last_filler = Vector2i(band, v)
	_since_landmark += FILLER_H
	return {"band": band, "kind": &"filler", "variant": v, "dx": _rng.randi_range(-JITTER_PX, JITTER_PX), "y0": _next_y, "h": FILLER_H, "w": STRIP_W}


## Keeps the strip filled to 240 px under the box.
func _fill() -> void:
	var need: int = int(box.end.y - top_y) + 240 + scrolled
	var guard: int = 0
	while _next_y < need and guard < 64:
		guard += 1
		var seg: Dictionary = _pick()
		if seg.is_empty():
			return
		_add(seg)
		_next_y += int(seg["h"])


## The world rect of a piece of the strip now.
func seg_rect(seg: Dictionary) -> Rect2:
	var w: float = float(seg["w"])
	return Rect2(cliff_x - w + float(seg["dx"]) + strip_dx(), top_y + float(seg["y0"]) - float(scrolled), w, float(seg["h"]))


## The turn (section 6.2). Once: a second call is ignored.
func turn(ticks: int) -> void:
	if turned:
		return
	turned = true
	_turn_n = maxi(ticks, 1)
	_turn_t = 0
	turn_started.emit(_turn_n)


static func _ease_in(u: float) -> float:
	return u * u


static func _ease_out(u: float) -> float:
	return 1.0 - (1.0 - u) * (1.0 - u)


## How far the strip has slid left (0 .. -200 px): the first two thirds of the turn, ease in.
func strip_dx() -> float:
	return -roundf(TURN_STRIP_PX * FallTimeline._ease_in(clampf(turn_u * 1.5, 0.0, 1.0)))


## Run 18 C: px of cliff (the strip's pieces, the receded band) that draw inside `view` now. The fight's view must get 0.
func cliff_px_in_view(view: Rect2) -> int:
	var n: int = 0
	if scrolled == 0 or strip_in_fall:
		for seg: Dictionary in segments:
			var r: Rect2 = seg_rect(seg).intersection(view)
			n += int(r.size.x * r.size.y) if r.has_area() else 0
		if ArenaStack.art_on() and p < float(BANDS[BANDS.size() - 1]["p"]):
			var near_edge: float = cliff_x + strip_dx()
			n += int(clampf(view.position.x + float(RECEDED_ART_W) - near_edge, 0.0, float(RECEDED_ART_W))) * int(view.size.y)
	return n


## The camera's left limit: it moves from the cliff's margin to the box's edge with the strip.
func left_limit() -> float:
	return roundf(lerpf(view_left, box.position.x, FallTimeline._ease_in(clampf(turn_u * 1.5, 0.0, 1.0))))


## The far sky's place across: 160 px east of its rest before the turn, at rest after it (ease out over the whole turn).
func sky_dx() -> float:
	return roundf(TURN_SKY_PX * (1.0 - FallTimeline._ease_out(turn_u)))


## The receded cliff: 0 hidden, 1 in (the last two thirds of the turn).
func receded_k() -> float:
	return clampf((turn_u - 1.0 / 3.0) * 1.5, 0.0, 1.0)


func _physics_process(_delta: float) -> void:
	_t += 1
	if _turn_t >= 0:
		_turn_t += 1
		turn_u = clampf(float(_turn_t) / float(_turn_n), 0.0, 1.0)
		if _turn_t >= _turn_n:
			_turn_t = -1
	_fill()
	while not segments.is_empty() and seg_rect(segments[0]).end.y < box.position.y - 64.0 and scrolled > 0:
		segments.pop_front()
	# the horizon and the sun move by progress only, a pixel at a time
	var want_h: int = roundi(HORIZON_RISE_PX * clampf((p - TURN_P) / (1.0 - TURN_P), 0.0, 1.0))
	var want_s: int = roundi(SUN_RISE_PX * clampf((p - 0.67) / 0.33, 0.0, 1.0))
	if _t % 2 == 0:
		horizon_px += signi(want_h - horizon_px)
		sun_px += signi(want_s - sun_px)
	if far_layer != null and is_instance_valid(far_layer):
		far_layer.shift = Vector2(sky_dx(), -float(horizon_px))
	var on: bool = showing()
	for part: Part in _parts:
		part.visible = on
		if on:
			part.queue_redraw()


## One drawn layer of the timeline (they differ only in z and in what they ask the timeline to draw).
class Part:
	extends Node2D
	var kind: StringName = &""
	var owner_t: FallTimeline = null

	func _draw() -> void:
		if owner_t != null:
			owner_t.draw_part(self, kind)


func draw_part(ci: CanvasItem, kind: StringName) -> void:
	match kind:
		&"strip":
			if scrolled > 0 and not strip_in_fall:
				return  # Run 18 C (the lead: "the grey cliff column at the left edge in every Fall still"): the cliff shows in the C3 tilt only
			for seg: Dictionary in segments:
				_draw_seg(ci, seg, false)
		&"tags":
			if ArenaStack.blockout_on() and ArenaStack.labels_on():
				for seg: Dictionary in segments:
					_draw_seg(ci, seg, true)
		&"cloud0":
			_draw_clouds(ci, 0)
		&"cloud1":
			_draw_clouds(ci, 1)
		&"cloud2":
			_draw_clouds(ci, 2)
		&"wisps":
			_draw_wisps(ci)
		&"receded":
			_draw_receded(ci)
		&"sun":
			_draw_sun(ci)


static func seg_art(seg: Dictionary) -> Texture2D:
	if not ArenaStack.art_on():
		return null
	var id: String = "b%d_landmark" % int(seg["band"]) if seg["kind"] == &"landmark" else "b%d_filler_%s" % [int(seg["band"]), "abc"[int(seg["variant"])]]
	return ArenaStack._load("%sfall/strip/%s.png" % [ArenaStack.art_dir, id])


func _draw_seg(ci: CanvasItem, seg: Dictionary, tag: bool) -> void:
	var r: Rect2 = seg_rect(seg)
	if r.end.y < box.position.y - 600.0 or r.position.y > box.end.y + 40.0:
		return
	if tag:
		ArenaBlockout.strip_tag(ci, seg, r)
		return
	var tex: Texture2D = FallTimeline.seg_art(seg)
	if tex != null:
		ci.draw_texture(tex, Vector2(r.end.x - float(tex.get_width()), r.position.y), colour_bone)
	elif ArenaStack.blockout_on():
		ArenaBlockout.strip_piece(ci, seg, r, colour_bone)


## A looping layer in tiles of CLOUD_TILE_H: tile i is one of 3 variants (never the same as the tile before), drifting sideways on its own.
func _draw_clouds(ci: CanvasItem, i: int) -> void:
	if not ArenaStack.blockout_on():
		_draw_painted_clouds(ci, i)  # Run 17 C: the torn cloud masses streaming past (art/arenas/fall/clouds/, mock-ups 05 and 18)
		return
	var off: int = int(float(scrolled) * CLOUD_RATES[i])
	var drift: int = (_t / 8) * CLOUD_DRIFT[i] - roundi(TURN_SKY_PX * CLOUD_SHEAR[i] * FallTimeline._ease_out(turn_u))
	var first: int = off / CLOUD_TILE_H
	for k: int in range(first - 1, first + 4):
		var y: float = box.position.y + float(k * CLOUD_TILE_H - off)
		ArenaBlockout.cloud_tile(ci, i, FallTimeline.loop_variant(k, i), Rect2(box.position.x - 160.0, y, box.size.x + 320.0, float(CLOUD_TILE_H)), drift)


## Run 17 C: one painted cloud layer: tiles of CLOUD_TILE_H (c<layer>_<variant>.png, 1280 wide), the same scroll, variant and drift as the
## blockout's, wrapped sideways so the drift never shows an edge. With F2 ARENA ART off: nothing.
const CLEAR_PX: Array[float] = [700.0, 1500.0, 1500.0]  ## how far west each painted cloud layer tears away in the turn (the far one half way)


func _draw_painted_clouds(ci: CanvasItem, i: int) -> void:
	if not ArenaStack.art_on() or not clouds_on or p >= BANDS[BANDS.size() - 1]["p"]:
		return  # the bottom is still air: no clouds over the ground (06) and the dawn
	var off: int = int(float(scrolled) * CLOUD_RATES[i])
	var drift: int = (_t / 8) * CLOUD_DRIFT[i] - roundi(TURN_SKY_PX * CLOUD_SHEAR[i] * FallTimeline._ease_out(turn_u))
	var first: int = off / CLOUD_TILE_H
	for k: int in range(first - 1, first + 4):
		var tex: Texture2D = ArenaStack._load("%sfall/clouds/c%d_%d.png" % [ArenaStack.art_dir, i, FallTimeline.loop_variant(k, i)])
		if tex == null:
			return
		var w: int = tex.get_width()
		var y: float = box.position.y + float(k * CLOUD_TILE_H - off)
		var x: float = box.position.x - 160.0 + float(posmod(drift, w))
		if turned:
			# Run 17 C (session 5, the lead: "the turn to the open sky reads clearly"): in the turn the near cloud banks tear away west and do
			# not come back: the sky opens on the god and the glow under the horizon (the far bank stays, behind)
			var gone: float = roundf(FallTimeline._ease_in(turn_u) * CLEAR_PX[i])
			x = box.position.x - 160.0 - gone
			ci.draw_texture(tex, Vector2(x, y), colour_bone)
			continue
		ci.draw_texture(tex, Vector2(x, y), colour_bone)
		ci.draw_texture(tex, Vector2(x - float(w), y), colour_bone)


func _draw_wisps(ci: CanvasItem) -> void:
	if not ArenaStack.blockout_on():
		return
	var off: int = int(float(scrolled) * WISP_RATE)
	var tile: int = 420
	var first: int = off / tile
	for k: int in range(first - 1, first + 3):
		var y: float = box.position.y + float(k * tile - off)
		ArenaBlockout.wisp_tile(ci, FallTimeline.loop_variant(k, 7), Rect2(box.position.x - 96.0, y, box.size.x + 96.0, float(tile)))


## The variant of tile `k` of a looping layer: 0..2, never the same as tile k - 1.
static func loop_variant(k: int, salt: int) -> int:
	return posmod(k * (1 + salt % 2) + salt, VARIANTS)  # a step of 1 or 2 through 3 variants: two tiles running always differ


## Run 17 C (the lead: "the Fall's cliff should show more than only when he steers left"): with the art on, the spine stays in shot as a
## receded band at the left edge of the screen, RECEDED_ART_W px of the strip's bone side, darker, scrolling at 25% of the fall: whenever
## the near strip itself is off screen (it stands west of the box; the camera only shows it when he steers left), and after the turn.
const RECEDED_ART_W: int = 96
const RECEDED_DIM: Color = Color(0.62, 0.6, 0.7)


func _draw_receded_art(ci: CanvasItem) -> void:
	var cam: Camera2D = ci.get_viewport().get_camera_2d() if ci.is_inside_tree() else null
	if cam == null or not ArenaStack.art_on() or p >= BANDS[BANDS.size() - 1]["p"]:
		return
	if scrolled > 0 and not strip_in_fall:
		return  # Run 18 C (the lead, walk m8): the receded band was the cliff column at the screen's left edge in every fight frame
	var left: float = roundf(cam.get_screen_center_position().x - 320.0)
	var near_edge: float = cliff_x + strip_dx()
	var show: int = int(clampf(left + float(RECEDED_ART_W) - near_edge, 0.0, float(RECEDED_ART_W)))  # px of the band not already covered by the near strip
	if show <= 0:
		return
	var off: int = int(float(scrolled) * 0.25)
	var first: int = off / FILLER_H
	var top: float = roundf(cam.get_screen_center_position().y - 180.0)
	var c: Color = Color(colour_bone.r * RECEDED_DIM.r, colour_bone.g * RECEDED_DIM.g, colour_bone.b * RECEDED_DIM.b)
	for n: int in range(first - 1, first + 4):
		var band: int = clampi(FallTimeline.band_at(p), 1, 7)
		var tex: Texture2D = ArenaStack._load("%sfall/strip/b%d_filler_%s.png" % [ArenaStack.art_dir, band, "abc"[FallTimeline.loop_variant(n, 11) % 3]])
		if tex == null:
			return
		var src: Rect2 = Rect2(float(tex.get_width() - RECEDED_ART_W), 0.0, float(RECEDED_ART_W), float(FILLER_H))
		ci.draw_texture_rect_region(tex, Rect2(left + float(show - RECEDED_ART_W), top + float(n * FILLER_H - off), float(RECEDED_ART_W), float(FILLER_H)), src, c)


func _draw_receded(ci: CanvasItem) -> void:
	if not ArenaStack.blockout_on():
		_draw_receded_art(ci)
	var k: float = receded_k()
	if k <= 0.0 or not ArenaStack.blockout_on():
		return
	var x: float = box.position.x - roundf(float(RECEDED_W) * (1.0 - k))
	var off: int = int(float(scrolled) * 0.25)
	var first: int = off / FILLER_H
	for n: int in range(first - 1, first + 5):
		var y: float = box.position.y + float(n * FILLER_H - off)
		ArenaBlockout.receded_tile(ci, FallTimeline.band_at(p), FallTimeline.loop_variant(n, 11), Rect2(x, y, float(RECEDED_W), float(FILLER_H)))


func _draw_sun(ci: CanvasItem) -> void:
	if not ArenaStack.blockout_on() or p < 0.6:  # (Run 17 C: tried with the art on: the stepped disc read as a placeholder; the s3 sky carries the dawn)
		return
	ArenaBlockout.sun(ci, Vector2(box.position.x + box.size.x * 0.72 + sky_dx(), box.position.y + 330.0 - float(horizon_px) - float(sun_px)))
