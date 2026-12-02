class_name WingPose
extends RefCounted
## Run 09 B2: which pose a wing layer shows this tick (PaperDoll asks for layers whose look anim is "wings").
##   fold   on the ground, and in the air when nothing else is going on (Jump let go: the wings fold while he falls)
##   flap   the layer's `flap` drawings as one beat: once on the double jump (DJ_BEAT_F ticks), and over and over while the wings lift
##          him (TuningData.wing_beat_f ticks a beat, faster)
##   glide  held while he glides
## Every beat that starts counts in `flaps` (PaperDoll sheds feathers from it).

const DJ_BEAT_F: int = 10
## Run 21 E (GG_WANTS B3, GG 20:53: "they should look more attached and alive"): F2 BODY > R21 GEAR ALIVE. The wings follow his motion:
## swept back on a dash (ground or air), raised on the rise, spread on the apex and the fall, and after a landing from the air they fold
## down through the low recovery drawing (LAND_F ticks) instead of snapping shut. Existing wing drawings only. OFF: Run 20.
const ALIVE_ROW: StringName = &"r21e_gear_alive"
## Run 22 A (GG_WANTS B3/F3): F2 BODY > R22 WING BEAT ALIVE. The flight beat's five drawings (up top, down mid, down low, recover low, recover high) were held evenly; the down-stroke is
## now quick and the recovery slow (BEAT_WEIGHTS, shares of the beat), and PaperDoll dips the wing 1 px on the bottom of the stroke and lifts it 1 px at the top. OFF: Run 21 (even).
const BEAT_ROW: StringName = &"r22a_wing_beat"
const BEAT_WEIGHTS: Array[float] = [0.18, 0.12, 0.12, 0.28, 0.30]
const LAND_F: int = 5
const AIR_MIN_F: int = 8  ## ticks in the air before the wings open (a step off a stair stays folded)
const RISE_VY: float = -60.0
var _air_t: int = 0
var _land_t: int = 99
var pose_alive: StringName = &""  ## tests: the R21 pose picked this tick ("" = the Run 20 rule)

## Run 36 K (F2 AIR > R36 WINGS, rule K1/K2): the layer's `anims` carries `cells` (rise / spread / land / dash / fold) and each flap drawing's `holds`; the beat is
## R36Kit.beat_ticks() long and each drawing is on screen for its share of it; the glide pair breathes every R36Kit.glide_breath_ticks().
var _glide_t: int = 0

var flap_t: int = -1  ## ticks into the current beat (-1 = no beat)
var flaps: int = 0  ## beats started (tests, the feathers)
var _period: int = DJ_BEAT_F


func start_flap(period: int = DJ_BEAT_F) -> void:
	flap_t = 0
	_period = maxi(1, period)
	flaps += 1


## `anims` = the layer json's anims. Returns [pose, cell index].
func step(hero: Hero, anims: Dictionary) -> Array:
	var flap: Array = (anims.get("flap", {}) as Dictionary).get("frames", []) as Array
	var on_floor: bool = hero != null and hero.is_on_floor()
	var gliding: bool = hero != null and hero.has_method(&"is_gliding") and bool(hero.call(&"is_gliding"))
	var flying: bool = hero != null and hero.has_method(&"is_flying") and bool(hero.call(&"is_flying"))
	pose_alive = &""
	if hero != null and F2Tunables.get_b(ALIVE_ROW, true):
		var r: Array = _alive(hero, anims, on_floor, gliding, flying)
		if not r.is_empty():
			pose_alive = r[0] as StringName
			return r
	if on_floor:
		flap_t = -1
		return [&"fold", _first(anims, "fold")]
	if flying:
		var beat: int = R36Kit.beat_ticks() if anims.has("cells") else WingFlightFx.beat_ticks(hero.tuning.wing_beat_f)  # Run 35 M (AIR > R35 WINGS): 11 ticks a beat so each drawing reads; Run 36 K: 16
		if flap_t < 0 or flap_t >= _period:
			start_flap(beat)  # the wings beat all the time he climbs
		_period = beat
	if flap_t >= 0 and not flap.is_empty():
		var bi: int = R36Kit.beat_index_holds(flap_t, _period, (anims.get("flap", {}) as Dictionary).get("holds", []) as Array) if anims.has("cells") else beat_index(flap_t, _period, flap.size(), F2Tunables.get_b(BEAT_ROW, true))
		var c: int = int(flap[clampi(bi, 0, flap.size() - 1)])
		flap_t += 1
		if flap_t >= _period and not flying:
			flap_t = -1
		return [&"flap", c]
	if gliding:
		if anims.has("cells"):  # Run 36 K: the wide pair breathes between its two drawings
			var gf: Array = (anims.get("glide", {}) as Dictionary).get("frames", [0]) as Array
			_glide_t += 1
			return [&"glide", int(gf[(_glide_t / R36Kit.glide_breath_ticks()) % maxi(1, gf.size())])]
		return [&"glide", _first(anims, "glide")]
	_glide_t = 0
	return [&"fold", _first(anims, "fold")]


## Run 21 E: the alive poses ([] = the Run 20 rule decides: the flight beat, the double jump beat, the glide).
func _alive(hero: Hero, anims: Dictionary, on_floor: bool, gliding: bool, flying: bool) -> Array:
	var poses: Array = []
	var cells: Dictionary = {}
	var names: Array = ["up_top", "down_mid", "down_low", "rec_low", "rec_high", "glide", "fold"]
	for i: int in names.size():
		cells[names[i]] = i
	var cm: Dictionary = anims.get("cells", {}) as Dictionary
	if not cm.is_empty():  # Run 36 K: the new sheet names its own cells
		cells["rec_low"] = int(cm.get("land", 3))
		cells["rec_high"] = int(cm.get("rise", 4))
		cells["glide"] = int(cm.get("spread", 5))
		cells["dash"] = int(cm.get("dash", cm.get("spread", 5)))
		cells["fold"] = int(cm.get("fold", 6))
	if not cells.has("dash"):
		cells["dash"] = cells["glide"]
	if on_floor:
		if _air_t >= AIR_MIN_F:
			_land_t = 0
		_air_t = 0
		flap_t = -1
		if hero.state == &"dash":
			return [&"dash", int(cells["dash"])]
		if _land_t < LAND_F:
			_land_t += 1
			return [&"land", int(cells["rec_low"])]
		return [&"fold", _first(anims, "fold")]
	_air_t += 1
	_land_t = 99
	if flying or gliding or flap_t >= 0:
		return []  # the beat and the glide as before
	if hero.state == &"dash":
		return [&"dash", int(cells["dash"])]
	if _air_t < AIR_MIN_F:
		return [&"fold", _first(anims, "fold")]
	if hero.velocity.y < RISE_VY:
		return [&"rise", int(cells["rec_high"])]
	return [&"spread", int(cells["glide"])]


## Which of the beat's `n` drawings is on screen `t` ticks into a beat of `period` ticks: even (Run 21), or by BEAT_WEIGHTS when `weighted` and the beat has the five drawings (pure: tests call it).
static func beat_index(t: int, period: int, n: int, weighted: bool) -> int:
	if not weighted or n != BEAT_WEIGHTS.size():
		return mini(n - 1, floori(float(t) * float(n) / float(maxi(1, period))))
	var u: float = float(t) / float(maxi(1, period))
	var acc: float = 0.0
	for i: int in n:
		acc += BEAT_WEIGHTS[i]
		if u < acc:
			return i
	return n - 1


static func _first(anims: Dictionary, pose: String) -> int:
	var frames: Array = (anims.get(pose, {}) as Dictionary).get("frames", [0]) as Array
	return int(frames[0]) if not frames.is_empty() else 0
