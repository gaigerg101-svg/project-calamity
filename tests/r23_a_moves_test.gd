extends GdUnitTestSuite
## Run 23 lane A, item 1: the hero's last three snaps (Run 22 audit: hard landing 13 px, pogo landing 9, air dash 9; the bar is 6).
##   hard landing: land_hard starts on two in-betweens (jump_land's touch and half squash, 1 tick each, through tools/r23/a_insert.py: the Run 10 insert chain);
##   pogo landing: the settle out of the pogo enters jump_land at drawing 4 (SETTLE_PHASE_BY), not 3;
##   air dash: the flat flying body is not seated on the upright body's centroid (R23_AIR_ENTRY), its own overlay is the smaller step.
## The overlay shift here is the audit's (tools/r22/a_moves_pops.py best_shift): the whole-body shift that lays one drawing on the other with
## the most shared pixels, feet on the clip anchor. The strips are read as raw PNGs (no import), so swapping the old strip back shows it red.

const CLIPS: String = "res://data/anim/hero_pl/"
const STRIPS: String = "res://assets/approved/hero_pl/"
const BAR: int = 6
const R: int = 14
const AUDITS: Array[String] = ["res://proofs/r23/a/ranked_after_base.json", "res://proofs/r23/a/ranked_after_extra.json", "res://proofs/r23/a/ranked_after_left.json"]

static var _cache: Dictionary = {}


## The opaque pixels of drawing `i` of `clip`, relative to the clip anchor (the feet).
static func _points(clip: String, i: int) -> PackedVector2Array:
	var key: String = "%s:%d" % [clip, i]
	if _cache.has(key):
		return _cache[key]
	var j: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CLIPS + clip + ".json"))
	var cw: int = int((j["cell"] as Array)[0])
	var ch: int = int((j["cell"] as Array)[1])
	var ax: int = int((j["anchor"] as Array)[0])
	var ay: int = int((j["anchor"] as Array)[1])
	var img: Image = Image.load_from_file(ProjectSettings.globalize_path(STRIPS + clip + ".png"))
	var out: PackedVector2Array = PackedVector2Array()
	for y: int in ch:
		for x: int in cw:
			if img.get_pixel(i * cw + x, y).a > 0.5:
				out.append(Vector2(x - ax, y - ay))
	_cache[key] = out
	return out


## max(|dx|, |dy|) of the best overlay shift between two drawings (ties go to the smaller shift, as the audit).
static func shift_size(a: PackedVector2Array, b: PackedVector2Array) -> int:
	var grid: Dictionary = {}
	for p: Vector2 in b:
		grid[Vector2i(p)] = true
	var best: float = -1e9
	var bs: Vector2i = Vector2i.ZERO
	for dy: int in range(-R, R + 1):
		for dx: int in range(-R, R + 1):
			var n: int = 0
			for p: Vector2 in a:
				if grid.has(Vector2i(int(p.x) + dx, int(p.y) + dy)):
					n += 1
			var v: float = float(n) - 0.02 * float(absi(dx) + absi(dy))
			if v > best:
				best = v
				bs = Vector2i(dx, dy)
	return maxi(absi(bs.x), absi(bs.y))


func _shift(a: String, ai: int, b: String, bi: int) -> int:
	return shift_size(_points(a, ai), _points(b, bi))


func test_the_hard_landing_starts_on_an_in_between() -> void:
	for k: int in 4:  # any drawing of the fall loop can be on screen when he lands
		var s: int = _shift("jump_fall", k, "land_hard", 0)
		print("R23A hard landing: jump_fall:%d -> land_hard:0 %d px" % [k, s])
		assert_int(s).override_failure_message("the fall drawing %d snaps %d px into the hard landing (bar %d)" % [k, s, BAR]).is_less_equal(BAR)
	for k: int in 4:  # the touch, the squash, two skeleton in-betweens (iteration 23), then the deep crouch
		var s1: int = _shift("land_hard", k, "land_hard", k + 1)
		print("R23A hard landing: land_hard:%d -> land_hard:%d %d px" % [k, k + 1, s1])
		assert_int(s1).override_failure_message("the in-between %d pops %d px" % [k, s1]).is_less_equal(BAR)


func test_the_hard_landing_keeps_its_length_and_ticks() -> void:
	var j: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CLIPS + "land_hard.json"))
	var holds: Array = j["holds"]
	var total: int = 0
	for h: Variant in holds:
		total += int(h)
	assert_int(total).is_equal(HeroPLVisual.HARD_LAND_TICKS)
	assert_int(holds.size()).is_equal(12)  # iteration 23: + two skeleton in-betweens before the deep crouch (RETIRE_LIST R23-I1)


func test_the_pogo_rises_into_a_near_drawing() -> void:
	var phase: int = int(HeroPLVisual.SETTLE_PHASE_BY.get(&"sword_down_down", HeroPLVisual.SETTLE_PHASE))
	var j: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CLIPS + "jump_land.json"))
	var d: int = 0
	var acc: int = 0
	for i: int in (j["holds"] as Array).size():
		acc += int((j["holds"] as Array)[i])
		if phase < acc:
			d = i
			break
	for k: int in [2, 3]:  # the pogo's stretched drawings he lands on
		var s: int = _shift("sword_down_down", k, "jump_land", d)
		print("R23A pogo landing: sword_down_down:%d -> jump_land:%d %d px" % [k, d, s])
		assert_int(s).override_failure_message("the pogo snaps %d px into jump_land:%d" % [s, d]).is_less_equal(BAR)


func test_the_air_dash_is_not_seated_on_the_old_centroid() -> void:
	assert_bool(HeroPLVisual.R23_AIR_ENTRY.has("dash_air:0")).is_true()
	assert_float((HeroPLVisual.R23_AIR_ENTRY["dash_air:0"] as Vector2).length()).is_less_equal(float(BAR))


## The saved moves audit (tools/r22/a_moves_audit.tscn: base, --extra, --extra --left; a_moves_pops.py --json): no snap or pop over the bar.
func test_the_saved_audits_meet_the_bar() -> void:
	for p: String in AUDITS:
		assert_bool(FileAccess.file_exists(p)).override_failure_message("missing " + p).is_true()
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(p))
		var s: Dictionary = d["summary"]
		print("R23A audit %s: %s" % [p.get_file(), str(s)])
		assert_float(float(s["worst_snap"])).override_failure_message("%s worst snap %s" % [p, str(s["worst_snap"])]).is_less_equal(float(BAR))
		assert_float(float(s["worst_pop"])).override_failure_message("%s worst pop %s" % [p, str(s["worst_pop"])]).is_less_equal(float(BAR))
