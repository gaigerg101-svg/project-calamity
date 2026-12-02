extends GdUnitTestSuite
## Run 26 lane C (item 1): the three effects the Run 25 critic named, redrawn (tools/pixelfx/src/fx/calamity/en26-*.js, three takes each,
## tools/r26/c_fx26.py -> assets/enemies/fx/en26_<enemy>_<v>/; data/enemies/<id>.json "attack_fx_r26"; F2 WORLD > R26 ENEMY FX, OFF until the
## blind judge keeps them):
##   the Acolyte's ward ring circled its whole body (the bubble rule)  -> every take stays on its hand (the Run 25 ring does not: seen red)
##   the Moth's wings were a few white flecks at 1x                     -> every take draws solid wings (the Run 25 flecks do not: seen red)
##   the Ox's first frames kept a cream-gold arc and a floor flash      -> no gold band, no white, nothing bright in its first frames (Run 25: red)
## Also the room side (R26 ROOM POLISH): the polished take's files are picked only with the row on; the Yard's gate braziers stand on the floor.

const TAKES: Array[int] = [0, 1, 2]
const HAND: Vector2 = Vector2(11, -24)  ## the Acolyte's striking hand from its feet at the blow (en26-acolyte.js HAND)
const HAND_R: float = 20.0  ## the ward stays within this many px of the hand (the Run 25 ring reached 41 px: round its body)


func before_test() -> void:
	F2Tunables.clear_for_test()
	EnemyFx.register_f2()
	TrialsRoom.register_f2()


func after_test() -> void:
	F2Tunables.end_test()


func _data(id: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/enemies/%s.json" % id)) as Dictionary


## [frames (Image each), pivot] of a sheet in assets/enemies/fx/<id>/.
func _frames(id: String) -> Array:
	var base: String = "res://assets/enemies/fx/%s/%s" % [id, id]
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(base + ".json")) as Dictionary
	var img: Image = (load(base + ".png") as Texture2D).get_image()
	img.convert(Image.FORMAT_RGBA8)
	var out: Array[Image] = []
	for f: Variant in (meta["frames"] as Array):
		var r: Dictionary = (f as Dictionary)["frame"]
		out.append(img.get_region(Rect2i(int(r["x"]), int(r["y"]), int(r["w"]), int(r["h"]))))
	var pv: Array = ((meta.get("meta", {}) as Dictionary).get("pixelfx", {}) as Dictionary).get("pivot", [0, 0])
	return [out, Vector2(float(pv[0]), float(pv[1]))]


static func gold_band(c: Color) -> bool:
	return c.h >= 30.0 / 360.0 and c.h <= 60.0 / 360.0 and c.s >= 0.15 and c.v >= 0.6


func test_on_by_default_the_three_new_effects() -> void:
	assert_bool(EnemyFx.r26_on()).is_true()  # ON: the blind judge kept the Acolyte's (5/5), the Moth's (3/3), the Ox's retake D (3/4)
	assert_str(String(((EnemyFx.rows_of(_data("hollow_acolyte")))[0] as Dictionary)["fx"])).is_equal("en26_acolyte_2")
	assert_str(String(((EnemyFx.rows_of(_data("mote_moth")))[0] as Dictionary)["fx"])).is_equal("en26_moth_0")
	assert_str(String(((EnemyFx.rows_of(_data("ox_carrier")))[0] as Dictionary)["fx"])).is_equal("en26_ox_3")  # retake D (take A split)
	F2Tunables.set_value(EnemyFx.R26_ROW, false)
	for pair: Array in [["hollow_acolyte", "acolyte"], ["mote_moth", "moth"], ["ox_carrier", "ox"]]:
		assert_str(String(((EnemyFx.rows_of(_data(pair[0])))[0] as Dictionary)["fx"])).is_equal("en25_" + String(pair[1]))
	for pair: Array in [["acolyte", 3], ["moth", 3], ["ox", 4]]:
		for v: int in int(pair[1]):
			assert_bool(EnemyFx.has_fx(StringName("en26_%s_%d" % [pair[0], v]))).override_failure_message("take %s %d missing" % [pair[0], v]).is_true()


## How far the farthest opaque pixel of any frame is from the hand (sheet px; the effect is drawn unflipped, origin = the feet).
func _reach_from_hand(id: String) -> float:
	var fp: Array = _frames(id)
	var pv: Vector2 = fp[1] as Vector2
	var worst: float = 0.0
	for f: Image in fp[0] as Array[Image]:
		for y: int in f.get_height():
			for x: int in f.get_width():
				if f.get_pixel(x, y).a > 0.5:
					worst = maxf(worst, (Vector2(x, y) - pv - HAND).length())
	return worst


func test_the_acolyte_ward_stays_on_its_hand() -> void:
	assert_float(_reach_from_hand("en25_acolyte")).override_failure_message("the Run 25 ring should reach round its body").is_greater(HAND_R)
	for v: int in TAKES:
		var r: float = _reach_from_hand("en26_acolyte_%d" % v)
		assert_float(r).override_failure_message("acolyte take %d reaches %.1f px from its hand (a ring round the body)" % [v, r]).is_less_equal(HAND_R)


## The biggest 4-connected opaque blob in a frame (a wing that reads is a drawing, not a fleck).
static func biggest_blob(f: Image) -> int:
	var w: int = f.get_width()
	var h: int = f.get_height()
	var seen: PackedByteArray = PackedByteArray()
	seen.resize(w * h)
	var best: int = 0
	for y0: int in h:
		for x0: int in w:
			if seen[y0 * w + x0] == 1 or f.get_pixel(x0, y0).a < 0.5:
				continue
			var n: int = 0
			var stack: Array[Vector2i] = [Vector2i(x0, y0)]
			seen[y0 * w + x0] = 1
			while not stack.is_empty():
				var p: Vector2i = stack.pop_back()
				n += 1
				for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var q: Vector2i = p + d
					if q.x < 0 or q.y < 0 or q.x >= w or q.y >= h or seen[q.y * w + q.x] == 1 or f.get_pixel(q.x, q.y).a < 0.5:
						continue
					seen[q.y * w + q.x] = 1
					stack.append(q)
			best = maxi(best, n)
	return best


## A wing that reads at 1x: in the middle of the effect (frames 4-10) the biggest single drawing is >= 16 px.
func _wing_frames_ok(id: String) -> bool:
	var frames: Array[Image] = _frames(id)[0] as Array[Image]
	for i: int in range(4, mini(11, frames.size())):
		if biggest_blob(frames[i]) < 16:
			return false
	return true


func test_the_moth_wings_read_at_1x() -> void:
	assert_bool(_wing_frames_ok("en25_moth")).override_failure_message("the Run 25 flecks should fail the wing rule").is_false()
	for v: int in TAKES:
		assert_bool(_wing_frames_ok("en26_moth_%d" % v)).override_failure_message("moth take %d: a frame with no wing >= 16 px" % v).is_true()


## The Ox's first frames (0-5, the slam's impact): no gold band, no white, and nothing brighter than the stone's lit step (#b5b4d0, v 0.82).
func _ox_first_frames_dark(id: String) -> bool:
	var frames: Array[Image] = _frames(id)[0] as Array[Image]
	for i: int in mini(6, frames.size()):
		var f: Image = frames[i]
		for y: int in f.get_height():
			for x: int in f.get_width():
				var c: Color = f.get_pixel(x, y)
				if c.a < 0.5:
					continue
				if gold_band(c) or c.v > 0.83:
					return false
	return true


func test_the_ox_first_frames_have_no_cream_or_flash() -> void:
	assert_bool(_ox_first_frames_dark("en25_ox")).override_failure_message("the Run 25 slam's white chips should fail").is_false()
	for v: int in [0, 1, 2, 3]:
		assert_bool(_ox_first_frames_dark("en26_ox_%d" % v)).override_failure_message("ox take %d: a bright or gold pixel in its first frames" % v).is_true()


func test_every_take_has_no_gold_and_whole_alpha() -> void:
	for e: String in ["acolyte", "moth", "ox"]:
		var takes: Array = [0, 1, 2, 3] if e == "ox" else [0, 1, 2]
		for v: Variant in takes:
			var img: Image = (load("res://assets/enemies/fx/en26_%s_%d/en26_%s_%d.png" % [e, v, e, v]) as Texture2D).get_image()
			img.convert(Image.FORMAT_RGBA8)
			var gold: int = 0
			var half: int = 0
			for y: int in img.get_height():
				for x: int in img.get_width():
					var c: Color = img.get_pixel(x, y)
					if c.a > 0.0 and c.a < 1.0:
						half += 1
					elif c.a >= 1.0 and gold_band(c):
						gold += 1
			assert_int(gold).override_failure_message("en26_%s_%d has %d gold px" % [e, v, gold]).is_equal(0)
			assert_int(half).is_equal(0)


func test_room_polish_picks_its_files_only_when_on() -> void:
	assert_bool(TrialsRoom.polish_on()).is_true()  # ON by default (kept by the blind judge)
	F2Tunables.set_value(TrialsRoom.POLISH_ROW, false)
	assert_str(TrialsRoom.art_suffix()).is_equal("")
	assert_str(TrialsRoom.props_path("yard")).is_equal("res://art/arenas/trials/yard/props.json")
	F2Tunables.set_value(TrialsRoom.POLISH_ROW, true)
	assert_str(TrialsRoom.art_suffix()).is_equal("_r26")
	assert_str(TrialsRoom.props_path("yard")).is_equal("res://art/arenas/trials/yard/props_r26.json")
	F2Tunables.set_value(TrialsRoom.PROPS_ROW, false)  # the Run 24 pictures win over the polish
	assert_str(TrialsRoom.art_suffix()).is_equal("_r24")


func test_the_yard_braziers_stand_on_the_floor_in_mirrored_pairs() -> void:
	var m: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://art/arenas/trials/yard/props_r26.json")) as Dictionary
	var base: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://art/arenas/trials/yard/props.json")) as Dictionary
	var fy: int = int(m["floor_y"])
	var br: Array[Dictionary] = []
	var by_id: Dictionary = {}
	for e: Variant in (m["items"] as Array):
		if String((e as Dictionary)["rule"]) == "brazier":
			br.append(e as Dictionary)
			by_id[String((e as Dictionary)["id"])] = e
	assert_int(br.size()).is_equal(4)  # take 2: a facing pair at the entry, one at the gate
	for e: Variant in (base["items"] as Array):
		assert_str(String((e as Dictionary)["rule"])).is_not_equal("brazier")  # OFF = the Run 25 Yard, no brazier
	for e: Dictionary in br:
		var other: Dictionary = by_id.get(String(e["pair"]), {}) as Dictionary
		assert_str(String(other.get("pair", ""))).is_equal(String(e["id"]))
		assert_bool(bool(e.get("mirrored", false)) != bool(other.get("mirrored", false))).is_true()
		var r: Array = e["rect"]
		var bottom: int = int(r[1]) + int(r[3])
		assert_int(bottom).is_between(fy, fy + 3)  # take 3: its feet row on the walk line (sunk like his feet), never above it
		var l: Dictionary = e["light"]
		assert_str(String(l["kind"])).is_equal("brazier")
		var b: Array = l["box"]
		assert_bool(Rect2i(int(r[0]), int(r[1]), int(r[2]), int(r[3])).encloses(Rect2i(int(b[0]), int(b[1]), int(b[2]), int(b[3])))).is_true()
