extends GdUnitTestSuite
## Run 16 B, session 2: the Chamber's other moves and the shared clips, drawn to lane A's contract (data/bosses/desire_moves.json), and the
## C2 cutscene poses lane E's storyboard names (docs/design/FINALE_WORLD.md 4.1). Lengths and key ticks come from the contract file itself.

const DRAWN: Array[StringName] = [  ## every contract clip lane B has drawn so far
	&"idle", &"stalk", &"evade_hop", &"turn", &"hurt", &"parried_reel", &"stagger_open", &"veil_out", &"veil_in", &"stage_break",
	&"lunge_windup", &"lunge_strike", &"lunge_recover", &"lunge_feint_out",
	&"rake_windup", &"rake_strike", &"rake_recover", &"rake_back_windup", &"rake_back_strike", &"rake_back_recover",
	&"grasp_windup", &"grasp_strike", &"grasp_recover", &"volley_windup", &"volley_strike", &"volley_recover",
	&"feast_windup", &"swoop_strike", &"swoop_coil", &"feast_crash",
	&"stoop_windup", &"stoop_strike", &"stoop_recover", &"scythe_windup", &"scythe_strike", &"scythe_recover", &"scythe_back_windup",
	&"rain_windup", &"rain_strike", &"rain_recover", &"clutch_windup", &"clutch_strike", &"clutch_recover", &"clutch_hold",
	&"shed_windup", &"shed_strike", &"shed_recover", &"tempest_windup", &"tempest_strike", &"tempest_recover",
	&"last_gift_windup", &"hurl_windup", &"hurl_strike", &"hurl_recover", &"shards_windup", &"shards_strike", &"shards_recover",
	&"lance_windup", &"lance_strike", &"lance_recover", &"grab_windup", &"grab_strike", &"grab_recover",
]
const C2_POSES: Dictionary = {&"blown_back": 4, &"tumble_out": 6, &"crash_skid": 3, &"downed": 2, &"rise_hunger": 8,  ## pose -> fewest drawings (FINALE_WORLD.md C2)
	&"spent_edge": 4, &"hand_close_line": 4, &"drag_pull": 4, &"fall_back": 4}  ## and C3's four
## Run 17 B: the Hall clips lane A retimed for Run 17; their lengths are pinned by tests/r17_b_hall_test.gd
const R17_PINNED: Array[StringName] = [&"rake_windup", &"rake_strike", &"rake_recover", &"grasp_windup", &"grasp_strike", &"grasp_recover",
	&"volley_windup", &"volley_strike", &"volley_recover", &"last_gift_windup"]
const MAX_HOLD: int = 6  ## ticks one drawing may stay up in a Run 16 clip
## clip -> [the hitbox, first contact tick, last contact tick] (the contract's hitboxes[0].rect; ticks inside the strike clip)
const CONTACTS: Dictionary = {
	&"rake_strike": [Rect2i(4, -30, 76, 30), 0, 5],
	&"rake_back_strike": [Rect2i(4, -34, 76, 34), 0, 5],
	&"swoop_strike": [Rect2i(16, -50, 56, 42), 2, 14],
}

var _v: DesireVisual
var _img: Image
var _want: Dictionary = {}  ## clip -> [ticks, starts]


func before_test() -> void:
	F2Tunables.clear_for_test()
	DesireVisual.reset_assets()
	_v = auto_free(DesireVisual.new()) as DesireVisual
	add_child(_v)
	_img = (load(DesireVisual.DIR_R15 + "desire.png") as Texture2D).get_image()
	if _img.is_compressed():
		_img.decompress()
	_img.convert(Image.FORMAT_RGBA8)
	_want = {}
	var doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/bosses/desire_moves.json")) as Dictionary
	for c: Variant in doc.get("shared_clips", []) as Array:
		_want[StringName(String((c as Dictionary)["clip"]))] = [int((c as Dictionary)["ticks"]), []]
	for m: Variant in doc["moves"] as Array:
		var frames: Dictionary = (m as Dictionary).get("frames", {}) as Dictionary
		for k: Variant in frames.keys():
			var part: Dictionary = frames[k] as Dictionary
			var name: StringName = StringName(String(part.get("clip", "")))
			if name != &"" and not _want.has(name):
				_want[name] = [int(part["ticks"]), part.get("starts", [])]
		for e: Variant in (m as Dictionary).get("extra_clips", []) as Array:
			_want[StringName(String((e as Dictionary)["clip"]))] = [int((e as Dictionary)["ticks"]), (e as Dictionary).get("starts", [])]


func after_test() -> void:
	DesireVisual.reset_assets()
	F2Tunables.end_test()


func _box(idx: int) -> Rect2i:
	var c: Vector2i = _v.cell()
	var cols: int = int(DesireVisual.meta().get("atlas_cols", 16))
	var used: Rect2i = _img.get_region(Rect2i((idx % cols) * c.x, (idx / cols) * c.y, c.x, c.y)).get_used_rect()
	return Rect2i(used.position - _v.anchor(), used.size)


func test_every_drawn_clip_is_the_contracts_length_with_a_new_drawing_on_each_key_tick() -> void:
	for clip: StringName in DRAWN:
		if clip in R17_PINNED:
			continue  # Run 17: lane A's Hall retimes (hall_r17) are pinned by tests/r17_b_hall_test.gd
		assert_bool(_want.has(clip)).override_failure_message("%s is not in the contract any more" % clip).is_true()
		assert_bool(_v.has_anim(clip)).override_failure_message("no clip %s on the sheet" % clip).is_true()
		var m: PackedInt32Array = _v.tickmap(clip)
		var w: Array = _want[clip] as Array
		assert_int(m.size()).override_failure_message("%s is %d ticks, the contract says %d" % [clip, m.size(), w[0]]).is_equal(int(w[0]))
		for s: Variant in w[1] as Array:
			if int(s) > 0 and int(s) < m.size():
				assert_bool(m[int(s)] != m[int(s) - 1]).override_failure_message("%s: no new drawing on the key tick %d" % [clip, int(s)]).is_true()


func test_no_drawing_is_held_long_in_any_run_16_clip() -> void:
	var clips: Array[StringName] = []
	clips.assign(DRAWN)
	for p: StringName in C2_POSES.keys():
		clips.append(p)
	for clip: StringName in clips:
		var m: PackedInt32Array = _v.tickmap(clip)
		var run: int = 0
		var longest: int = 0
		for i: int in m.size():
			run = run + 1 if i > 0 and m[i] == m[i - 1] else 1
			longest = maxi(longest, run)
		assert_int(longest).override_failure_message("%s holds one drawing %d ticks" % [clip, longest]).is_less_equal(MAX_HOLD)


func test_each_hitbox_is_inside_its_contact_drawings() -> void:
	for clip: StringName in CONTACTS.keys():
		var c: Array = CONTACTS[clip] as Array
		var m: PackedInt32Array = _v.tickmap(clip)
		for t: int in range(int(c[1]), int(c[2]) + 1):
			var b: Rect2i = _box(m[t]).grow(2)  # lane A's own tolerance (tests/r16_a_lunge_test.gd): the Rake's flat contact drawing is 29 px tall, its hitbox 30
			assert_bool(b.encloses(c[0] as Rect2i)).override_failure_message("%s tick %d: the hitbox %s is not inside the drawing %s" % [clip, t, c[0], b]).is_true()


func test_the_rake_stays_low_enough_to_jump() -> void:
	# the contract: nothing of the Rake's blow higher than 30 px, the Backhand's 34 px. The blow is its forearm and claws: the front 12 px of the
	# drawing (further back its head and shoulders stand over the arm: 48 and 71 px, drawn but not part of the blow).
	for row: Array in [[&"rake_strike", 30], [&"rake_back_strike", 34]]:
		var m: PackedInt32Array = _v.tickmap(row[0] as StringName)
		var c: Vector2i = _v.cell()
		var cols: int = int(DesireVisual.meta().get("atlas_cols", 16))
		var an: Vector2i = _v.anchor()
		for t: int in range(2, 6):
			var top: int = 0
			for x: int in range(an.x + 68, c.x):
				for y: int in an.y:
					if _img.get_pixel((m[t] % cols) * c.x + x, (m[t] / cols) * c.y + y).a8 == 255:
						top = maxi(top, an.y - y)
						break
			assert_int(top).override_failure_message("%s tick %d: its arm is %d px high (%d at most)" % [row[0], t, top, row[1]]).is_less_equal(int(row[1]))


func test_the_turn_goes_through_the_front_and_ends_mirrored() -> void:
	var m: PackedInt32Array = _v.tickmap(&"turn")
	var seen: Dictionary = {}
	for f: int in m:
		seen[f] = true
	assert_int(seen.size()).is_greater_equal(5)
	var a: Rect2i = _box(m[0])
	var z: Rect2i = _box(m[m.size() - 1])
	assert_vector(Vector2(z.size)).is_equal(Vector2(a.size))
	assert_int(absi(z.position.x - (1 - a.end.x))).override_failure_message("the last drawing is not the first one mirrored about its feet: %s vs %s" % [a, z]).is_less_equal(1)


func test_the_c2_poses_exist_with_their_drawings() -> void:
	for pose: StringName in C2_POSES.keys():
		assert_bool(_v.has_anim(pose)).override_failure_message("no pose %s" % pose).is_true()
		var seen: Dictionary = {}
		for f: int in _v.tickmap(pose):
			seen[f] = true
		assert_int(seen.size()).override_failure_message("%s has %d drawings" % [pose, seen.size()]).is_greater_equal(int(C2_POSES[pose]))
	assert_bool(_v.is_loop(&"blown_back")).is_true()
	assert_bool(_v.is_loop(&"downed")).is_true()
	assert_bool(_v.is_loop(&"spent_edge")).is_true()
	assert_bool(_v.is_loop(&"fall_back")).is_true()
	# C1: the entrance turn is a real turn through the front (30 ticks, 9 drawings); its back idle is 16 drawings
	assert_int(_v.anim_ticks(&"intro_turn")).is_equal(30)
	for row: Array in [[&"intro_turn", 9], [&"intro_back_idle", 16], [&"spent_tumble", 8]]:
		var seen2: Dictionary = {}
		for f2: int in _v.tickmap(row[0] as StringName):
			seen2[f2] = true
		assert_int(seen2.size()).override_failure_message("%s has %d drawings" % [row[0], seen2.size()]).is_equal(int(row[1]))
	assert_bool(_v.is_loop(&"intro_back_idle")).is_true()
