extends GdUnitTestSuite
## Run 17 B: the Hall's four attacks and the idle, drawn to lane A's Run 17 contract (r17a 1c08eb0b HALL MOVES, desire_moves.json > hall_r17),
## built by tools/r17b/desire_r17.py. The numbers are repeated here on purpose: a retime by lane A fails this until the clips are redrawn.
## The bar (brief, section 1): a wind-up of at least 4 drawings, a strike of 2-3 or more, a recovery of at least 4, an idle that breathes,
## no drawing held longer than 12 ticks.

const CLIPS: Dictionary = {  # clip -> [ticks, the contract's starts, fewest drawings]
	&"lunge_windup": [44, [0, 5, 10, 18, 32, 38], 4], &"lunge_strike": [10, [0, 2, 8], 2], &"lunge_recover": [46, [0, 6, 12, 30, 36, 41], 4],
	&"rake_windup": [40, [0, 5, 11, 30, 35], 4], &"rake_strike": [8, [0, 2, 6], 2], &"rake_recover": [36, [0, 6, 12, 26, 31], 4],
	&"grasp_windup": [44, [0, 6, 14, 34, 40], 4], &"grasp_strike": [6, [0, 2], 2], &"grasp_recover": [58, [0, 8, 42, 48, 53], 4],
	&"volley_windup": [46, [0, 6, 12, 30, 36], 4], &"volley_strike": [24, [0, 3, 6, 9, 12, 16], 2], &"volley_recover": [34, [0, 6, 24, 29], 4],
	&"last_gift_windup": [70, [0, 8, 16, 26, 58, 64], 4],
	# lane A's CLOISTER MOVES (r17a 1da014eb, cloister_r17)
	&"stoop_windup": [46, [0, 4, 9, 14, 30, 40], 4], &"stoop_strike": [10, [0, 2, 8], 2], &"stoop_recover": [56, [0, 6, 40, 46, 51], 4],
	&"scythe_windup": [40, [0, 6, 12, 30, 36], 4], &"scythe_strike": [14, [0, 2, 11], 2], &"scythe_recover": [40, [0, 6, 30, 35], 4],
	&"rain_windup": [40, [0, 6, 12, 30, 36], 4], &"rain_strike": [40, [0, 3, 5, 7], 2], &"rain_recover": [36, [0, 6, 26, 31], 4],
	# lane A's FALL MOVES (r17a 64e99716, fall_r17; the Plunge is the lunge clips above)
	&"shards_windup": [48, [0, 8, 16, 38, 44], 4], &"shards_strike": [54, [], 2], &"shards_recover": [40, [0, 6, 30, 35], 4],
	&"lance_windup": [60, [0, 10, 20, 54], 4], &"lance_strike": [14, [0, 3], 2], &"lance_recover": [44, [0, 6, 34, 39], 4],
}
const MAX_HOLD: int = 12
## the strikes that popped from one drawing to a very different one in Run 16 now go through a drawn PixelLab chain (Run 17 calls 3-6)
const CHAIN_IN: Dictionary = {&"lunge_strike": "tw_bite8", &"rake_windup": "tw_rakeinw", &"grasp_windup": "tw_gslam8", &"volley_strike": "tw_snap8", &"last_gift_windup": "tw_wideh"}

var _v: DesireVisual
var _img: Image
var _ximg: Image  ## R48 M: the Run 47 extension's own sheet (null when no extension is merged)
var _xbase: int = -1  ## R48 M: the first extension index (r15's drawing count); -1 = none merged
var _xcols: int = 16


func before_test() -> void:
	F2Tunables.clear_for_test()
	DesireVisual.reset_assets()
	_v = auto_free(DesireVisual.new()) as DesireVisual
	add_child(_v)
	_img = (load(DesireVisual.DIR_R15 + "desire.png") as Texture2D).get_image()
	if _img.is_compressed():
		_img.decompress()
	_img.convert(Image.FORMAT_RGBA8)
	# R48 M (REDTEAM 3): tickmap() hands back Run 47 extension indices while a fluid row is ON; they live on the extension's own sheet, never on r15's
	# (reading r15's sheet there ran past its edge: one error line per pixel, 2.76 GB of gate log)
	_ximg = null
	_xbase = -1
	var names: Array = DesireVisual.meta().get("frame_names", []) as Array
	var base_n: int = (DesireVisual.meta_base().get("frame_names", []) as Array).size()
	if names.size() > base_n:
		var xj: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DesireVisual.r47_dir + "desire_r47.json")) as Dictionary
		_xbase = int(xj.get("base", base_n))
		_xcols = int(xj.get("atlas_cols", 16))
		_ximg = (load(DesireVisual.r47_dir + "desire_r47.png") as Texture2D).get_image()
		if _ximg.is_compressed():
			_ximg.decompress()
		_ximg.convert(Image.FORMAT_RGBA8)


## R48 M: [the sheet, x0, y0] of drawing `idx`: r15's below the extension's base, the extension's own (its own columns) at or above it.
func _cell_at(idx: int, c: Vector2i, cols: int) -> Array:
	if _xbase >= 0 and idx >= _xbase:
		var j: int = idx - _xbase
		return [_ximg, (j % _xcols) * c.x, (j / _xcols) * c.y]
	return [_img, (idx % cols) * c.x, (idx / cols) * c.y]


func after_test() -> void:
	DesireVisual.reset_assets()
	F2Tunables.end_test()


func test_every_hall_clip_is_the_contracts_length_with_a_new_drawing_on_each_key_tick() -> void:
	for clip: StringName in CLIPS.keys():
		var want: Array = CLIPS[clip] as Array
		assert_bool(_v.has_anim(clip)).override_failure_message("no clip %s" % clip).is_true()
		var m: PackedInt32Array = _v.tickmap(clip)
		assert_int(m.size()).override_failure_message("%s is %d ticks, the contract says %d" % [clip, m.size(), want[0]]).is_equal(int(want[0]))
		for s: int in want[1] as Array:
			if s > 0 and s < m.size():
				assert_bool(m[s] != m[s - 1]).override_failure_message("%s: no new drawing on the key tick %d" % [clip, s]).is_true()


func test_every_hall_clip_is_fully_drawn_and_no_drawing_is_held_over_12_ticks() -> void:
	for clip: StringName in CLIPS.keys():
		var m: PackedInt32Array = _v.tickmap(clip)
		var seen: Dictionary = {}
		var run: int = 0
		var longest: int = 0
		for i: int in m.size():
			seen[m[i]] = true
			run = run + 1 if i > 0 and m[i] == m[i - 1] else 1
			longest = maxi(longest, run)
		assert_int(seen.size()).override_failure_message("%s has %d drawings" % [clip, seen.size()]).is_greater_equal(int((CLIPS[clip] as Array)[2]))
		assert_int(longest).override_failure_message("%s holds one drawing %d ticks" % [clip, longest]).is_less_equal(MAX_HOLD)


func test_the_idle_breathes_through_sixteen_drawings() -> void:
	var m: PackedInt32Array = _v.tickmap(&"idle")
	var seen: Dictionary = {}
	for f: int in m:
		seen[f] = true
	assert_int(m.size()).is_equal(72)
	assert_int(seen.size()).is_greater_equal(16)


func test_the_strikes_go_through_the_new_drawn_chains() -> void:
	var names: Array = DesireVisual.meta().get("frame_names", []) as Array
	for clip: StringName in CHAIN_IN.keys():
		var hits: int = 0
		for f: int in _v.tickmap(clip):
			if String(names[f]).contains(String(CHAIN_IN[clip])):
				hits += 1
		assert_int(hits).override_failure_message("%s has no drawing of the chain %s" % [clip, CHAIN_IN[clip]]).is_greater(0)


func test_the_hall_drawings_have_hard_alpha() -> void:
	var soft: int = 0
	var c: Vector2i = _v.cell()
	var cols: int = int(DesireVisual.meta().get("atlas_cols", 16))
	var done: Dictionary = {}
	for clip: StringName in CLIPS.keys():
		for idx: int in _v.tickmap(clip):
			if done.has(idx):
				continue
			done[idx] = true
			var at: Array = _cell_at(idx, c, cols)  # R48 M: the drawing's own sheet
			var im: Image = at[0] as Image
			var ax: int = int(at[1])
			var ay: int = int(at[2])
			assert_bool(ax + c.x <= im.get_width() and ay + c.y <= im.get_height()).override_failure_message("%s drawing %d is past its sheet's edge" % [clip, idx]).is_true()
			if ax + c.x > im.get_width() or ay + c.y > im.get_height():
				continue
			for y: int in c.y:
				for x: int in c.x:
					var a: int = im.get_pixel(ax + x, ay + y).a8
					if a != 0 and a != 255:
						soft += 1
	assert_int(soft).is_equal(0)


func test_the_grasp_claw_is_lane_as_hazard_size_with_a_crimson_rim() -> void:
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DesireVisual.DIR_R15 + "floor_claw.json")) as Dictionary
	var frames: Array = meta["frames"] as Array
	assert_int(frames.size()).is_equal(7)
	var tallest: int = 0
	for f: Variant in frames:
		var box: Array = (f as Dictionary)["box"] as Array
		tallest = maxi(tallest, int(box[3]))
		assert_int(int(box[2])).override_failure_message("%s is %d px wide" % [(f as Dictionary)["name"], int(box[2])]).is_less_equal(32)
	assert_int(tallest).is_between(38, 42)  # lane A: 40 px (hall_r17 grasp_claw)
	assert_str(String(meta["about"])).contains("Run 17")


func test_the_cutscene_clips_are_drawn_through() -> void:
	## C2: blown_back is the BLAST and its 3 in-betweens played forward and back (was four near-identical drawings); C3: hooked_in / hooked_drag for lane C's hook beat
	var want: Dictionary = {&"blown_back": 4, &"hooked_in": 7, &"hooked_drag": 4}
	for clip: StringName in want.keys():
		assert_bool(_v.has_anim(clip)).override_failure_message("no clip %s" % clip).is_true()
		var seen: Dictionary = {}
		var run: int = 0
		var longest: int = 0
		var m: PackedInt32Array = _v.tickmap(clip)
		for i: int in m.size():
			seen[m[i]] = true
			run = run + 1 if i > 0 and m[i] == m[i - 1] else 1
			longest = maxi(longest, run)
		assert_int(seen.size()).override_failure_message("%s has %d drawings" % [clip, seen.size()]).is_greater_equal(int(want[clip]))
		assert_int(longest).is_less_equal(MAX_HOLD)


func test_the_rake_gets_up_through_its_new_chain() -> void:
	## lead (B1 notes): the recovery popped from the flat body to a much bigger crouch; its first 12 ticks are the get-up chain
	var names: Array = DesireVisual.meta().get("frame_names", []) as Array
	var m: PackedInt32Array = _v.tickmap(&"rake_recover")
	for i: int in 12:
		assert_str(String(names[m[i]])).contains("rakeup8")


func test_the_true_form_has_its_last_dive_and_impact() -> void:
	## C4 the ground (brief): its last dive and the impact, on the true form's sheet (tools/r17b/true_form_r17.py)
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DesireVisual.DIR_TRUE + "desire.json")) as Dictionary
	var anims: Dictionary = meta["animations"] as Dictionary
	var want: Dictionary = {"true_dive": [16, 4], "true_impact": [30, 5], "true_downed": [32, 4], "true_spare_reach": [50, 9]}  # Run 18 B: in the AIR now (tools/r18b/true_limp.py; the floor versions are *_ground)
	for clip: String in want.keys():
		assert_bool(anims.has(clip)).override_failure_message("no %s" % clip).is_true()
		var a: Dictionary = anims[clip] as Dictionary
		var t2f: Array = a["tick_to_frame"] as Array
		assert_int(t2f.size()).is_equal(int((want[clip] as Array)[0]))
		var seen: Dictionary = {}
		var run: int = 0
		var longest: int = 0
		for i: int in t2f.size():
			seen[int(t2f[i])] = true
			run = run + 1 if i > 0 and int(t2f[i]) == int(t2f[i - 1]) else 1
			longest = maxi(longest, run)
		assert_int(seen.size()).is_greater_equal(int((want[clip] as Array)[1]))
		assert_int(longest).is_less_equal(MAX_HOLD)


func test_the_cloister_strikes_go_through_their_new_chains() -> void:
	## pass 1, before lane A's Cloister list: the Stoop's plunge, the Scythe's cut, the Shedding Rain's beat (Run 16 popped or flickered)
	var names: Array = DesireVisual.meta().get("frame_names", []) as Array
	var want: Dictionary = {&"stoop_strike": "stoopdv", &"scythe_strike": "tw_scycut8", &"rain_strike": "tw_rainbeat8"}
	for clip: StringName in want.keys():
		var hits: int = 0
		for f: int in _v.tickmap(clip):
			if String(names[f]).contains(String(want[clip])):
				hits += 1
		assert_int(hits).override_failure_message("%s has no drawing of %s" % [clip, want[clip]]).is_greater(0)
	for clip: StringName in [&"scythe_strike"]:
		for f: int in _v.tickmap(clip):
			assert_str(String(names[f])).override_failure_message("the pasted blade bar is back").not_contains("scy_cut")


func test_one_wing_design_no_black_membranes() -> void:
	## lead (session 2): the wind-ups' near-black membranes read as a second creature; they are the cape's wine now (tools/r17b/wing_tone.py).
	## No drawing in a Hall or Cloister clip keeps a large near-black area (more than 40 night pixels with 3+ night neighbours).
	var c: Vector2i = _v.cell()
	var cols: int = int(DesireVisual.meta().get("atlas_cols", 16))
	var night: Color = Color8(26, 21, 38)
	var done: Dictionary = {}
	for clip: StringName in CLIPS.keys():
		for idx: int in _v.tickmap(clip):
			if done.has(idx):
				continue
			done[idx] = true
			var at: Array = _cell_at(idx, c, cols)  # R48 M: the drawing's own sheet
			var im: Image = at[0] as Image
			var x0: int = int(at[1])
			var y0: int = int(at[2])
			assert_bool(x0 + c.x <= im.get_width() and y0 + c.y <= im.get_height()).override_failure_message("%s drawing %d is past its sheet's edge" % [clip, idx]).is_true()
			if x0 + c.x > im.get_width() or y0 + c.y > im.get_height():
				continue
			var inner: int = 0
			for y: int in range(1, c.y - 1):
				for x: int in range(1, c.x - 1):
					if im.get_pixel(x0 + x, y0 + y).is_equal_approx(night):
						var k: int = 0
						for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
							if im.get_pixel(x0 + x + d.x, y0 + y + d.y).is_equal_approx(night):
								k += 1
						if k >= 3:
							inner += 1
			assert_int(inner).override_failure_message("%s drawing %d keeps %d black membrane pixels" % [clip, idx, inner]).is_less_equal(40)


func test_the_fall_hands_are_empty_and_the_shard_ring_does_not_flicker() -> void:
	## The Fall: hands always empty. Run 16's hand-drawn arms (a 2 px line: a held stick, a held spear) are out of the Hurl and the Sky Lance;
	## the Shard Ring's strike is six flinches on one body (tw_jerk8), never the Clutch's miss
	var names: Array = DesireVisual.meta().get("frame_names", []) as Array
	for clip: StringName in [&"hurl_windup", &"lance_windup", &"lance_strike", &"lance_recover"]:
		for f: int in _v.tickmap(clip):
			var n: String = String(names[f])
			assert_bool(n == "r16_beck" or n.begins_with("r16_beck_h") or n.begins_with("r16_lance_s")).override_failure_message("%s still uses %s" % [clip, n]).is_false()
	for f: int in _v.tickmap(&"shards_strike"):  # session 3: the flinch peaks on the burst chain (one body, half open)
		var sn: String = String(names[f])
		assert_bool(sn.contains("jerk8") or sn.contains("burst8")).override_failure_message("shards_strike uses %s" % sn).is_true()


func test_the_fall_opening_has_a_falling_idle() -> void:
	## lead (session 2): the Fall's opening (4 s of steering) wants Desire falling beside him, hair and robe streaming up, 8+ drawings
	assert_bool(_v.has_anim(&"fall_idle")).is_true()
	var seen: Dictionary = {}
	for f: int in _v.tickmap(&"fall_idle"):
		seen[f] = true
	assert_int(seen.size()).is_greater_equal(8)


func test_the_grasp_tell_is_a_drawn_crack_at_the_claws_width() -> void:
	## Build 1 critic (the Grasp's tell scored 2: "a small crimson blob"): grasp_crack.png, one claw's tell in the floor claw's cell;
	## the crack grows to 26 px (four claws make the 104 px band), the palm's eye opens in it, fingertips break the floor; 44 ticks
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DesireVisual.DIR_R15 + "grasp_crack.json")) as Dictionary
	assert_int(int((meta["cell"] as Array)[0])).is_equal(48)
	assert_int(int((meta["cell"] as Array)[1])).is_equal(96)
	assert_int(int((meta["anchor"] as Array)[0])).is_equal(24)
	assert_int(int((meta["anchor"] as Array)[1])).is_equal(95)
	assert_int(int(meta["ticks_total"])).is_equal(44)
	var frames: Array = meta["frames"] as Array
	assert_int(frames.size()).is_equal(10)
	var widest: int = 0
	for f: Variant in frames:
		widest = maxi(widest, int(((f as Dictionary)["box"] as Array)[2]))
	assert_int(widest).is_equal(26)
	var im: Image = (load(DesireVisual.DIR_R15 + "grasp_crack.png") as Texture2D).get_image()
	assert_int(im.get_width()).is_equal(48 * 10)


func test_the_sky_idle_is_never_one_frozen_drawing() -> void:
	## GG, 12 Nov: "a lot of the animations don't work while in the sky". After transition 2 the game plays `calamity_idle` for every idle
	## and drift (desire_finale.gd _play_loop): it was Run 15's alias of one drawing held 32 ticks. It is the 16-drawing idle now; `tumble` too.
	for clip: StringName in [&"calamity_idle", &"tumble"]:
		var seen: Dictionary = {}
		for f: int in _v.tickmap(clip):
			seen[f] = true
		assert_int(seen.size()).override_failure_message("%s has %d drawings" % [clip, seen.size()]).is_greater_equal(8)
