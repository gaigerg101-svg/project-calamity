extends GdUnitTestSuite
## Run 16 B: the bar move's drawings (the lunge, "The Snatch"), drawn to lane A's contract (data/bosses/desire_moves.json, `CONTRACT BAR`
## 81eef996). The contract's numbers are repeated here on purpose: if lane A changes a tick length or the hitbox, this fails until the
## clips are redrawn (tools/r16b/desire_r16.py). Fluid means: a full animation, key poses on their ticks, no drawing held long.

const CLIPS: Dictionary = {  # clip -> [ticks, the contract's starts, fewest drawings]
	&"lunge_windup": [44, [0, 5, 10, 18, 32, 38], 12],
	&"lunge_strike": [10, [0, 2, 8], 4],
	&"lunge_recover": [46, [0, 6, 12, 30, 36, 41], 14],
	&"lunge_feint_out": [14, [0, 4, 9], 3],
}
const HITBOX: Rect2i = Rect2i(16, -50, 56, 42)  ## px from its feet, facing right (the contract's hitboxes[0].rect and the strike's draw_box)
const CONTACT: Array[int] = [2, 3, 4, 5, 6, 7]   ## the strike clip's FLIGHT ticks (move ticks 46-51)
const MAX_HOLD: int = 5                          ## ticks one drawing may stay up inside these clips

var _v: DesireVisual
var _img: Image


func before_test() -> void:
	F2Tunables.clear_for_test()
	DesireVisual.reset_assets()
	_v = auto_free(DesireVisual.new()) as DesireVisual
	add_child(_v)
	_img = (load(DesireVisual.DIR_R15 + "desire.png") as Texture2D).get_image()
	if _img.is_compressed():
		_img.decompress()
	_img.convert(Image.FORMAT_RGBA8)


func after_test() -> void:
	DesireVisual.reset_assets()
	F2Tunables.end_test()


## The opaque box of drawing `idx`, in px from the anchor (facing right, y up negative).
func _box(idx: int) -> Rect2i:
	var c: Vector2i = _v.cell()
	var cols: int = int(DesireVisual.meta().get("atlas_cols", 16))
	var used: Rect2i = _img.get_region(Rect2i((idx % cols) * c.x, (idx / cols) * c.y, c.x, c.y)).get_used_rect()
	return Rect2i(used.position - _v.anchor(), used.size)


func test_the_clips_exist_with_the_contract_lengths_and_key_poses_on_their_ticks() -> void:
	assert_bool(DesireVisual.is_r15()).is_true()
	for clip: StringName in CLIPS.keys():
		var want: Array = CLIPS[clip] as Array
		assert_bool(_v.has_anim(clip)).override_failure_message("no clip %s" % clip).is_true()
		var m: PackedInt32Array = _v.tickmap(clip)
		assert_int(m.size()).override_failure_message("%s is %d ticks, the contract says %d" % [clip, m.size(), want[0]]).is_equal(int(want[0]))
		for s: int in want[1] as Array:
			if s > 0:
				assert_bool(m[s] != m[s - 1]).override_failure_message("%s: no new drawing on the key tick %d" % [clip, s]).is_true()
		assert_array((_v.clip_keys(clip).get("starts", []) as Array).map(func(x: Variant) -> int: return int(x))).is_equal(want[1])


func test_every_clip_is_a_full_animation_and_no_drawing_is_held_long() -> void:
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


func test_the_hitbox_is_inside_the_contact_drawings_and_he_can_jump_them() -> void:
	var m: PackedInt32Array = _v.tickmap(&"lunge_strike")
	for t: int in CONTACT:
		var b: Rect2i = _box(m[t])
		assert_bool(b.encloses(HITBOX)).override_failure_message("strike tick %d: the hitbox %s is not inside the drawing %s" % [t, HITBOX, b]).is_true()
		# session 2: the FLIGHT redrawn with the coil's head size (the lead's note) is 60-64 px tall with its hair and wing tips; the contract asked
		# for 56. The hitbox's top is still 50 (what a jump must clear); lane A is told.
		assert_int(-b.position.y).override_failure_message("strike tick %d: the drawing is %d px tall over its feet (64 at most)" % [t, -b.position.y]).is_less_equal(64)
		assert_int(b.end.x).override_failure_message("strike tick %d: the claws reach %d px (72 at least)" % [t, b.end.x]).is_greater_equal(72)


func test_the_recovery_ends_on_the_idle_and_nothing_goes_under_the_floor() -> void:
	var rec: PackedInt32Array = _v.tickmap(&"lunge_recover")
	# Run 19 B (tools/r19b/forms.py): the lunge is the Hunger's (the Cloister): its recovery ends on the Hunger's own crouch (m_idle's first
	# drawing), not the tall form's idle
	assert_int(rec[rec.size() - 1]).is_equal(_v.tickmap(&"m_idle")[0] if _v.has_anim(&"m_idle") else _v.tickmap(&"idle")[0])
	for clip: StringName in [&"lunge_windup", &"lunge_strike", &"lunge_recover"]:
		for idx: int in _v.tickmap(clip):
			if not String((DesireVisual.meta()["frame_names"] as Array)[idx]).begins_with("r16_"):
				continue  # the idle's own drawing (Run 15) lets its drips hang 2 px under the line
			assert_int(_box(idx).end.y).override_failure_message("%s: drawing %d goes %d px under the floor line" % [clip, idx, _box(idx).end.y]).is_less_equal(0)


func test_a_faster_variant_cuts_only_the_hold_and_keeps_it_breathing() -> void:
	var full: PackedInt32Array = _v.tickmap(&"lunge_windup")
	var fast: PackedInt32Array = _v.tickmap_cut(&"lunge_windup", 10)  # the contract's lunge_fast: 10 ticks off the COIL hold
	assert_int(fast.size()).is_equal(34)
	assert_array(Array(fast.slice(0, 18))).is_equal(Array(full.slice(0, 18)))
	assert_array(Array(fast.slice(8 + 14))).is_equal(Array(full.slice(32)))
	var held: Dictionary = {}
	for i: int in range(18, 22):
		held[fast[i]] = true
	assert_int(held.size()).is_greater_equal(2)
	assert_int(_v.tickmap_cut(&"lunge_recover", 6).size()).is_equal(40)
	assert_int(_v.tickmap_cut(&"idle", 6).size()).is_equal(_v.tickmap(&"idle").size())  # an older clip has no hold: unchanged


func test_the_idle_is_sixteen_drawings_and_starts_on_the_rest_pose() -> void:
	var m: PackedInt32Array = _v.tickmap(&"idle")
	assert_int(m.size()).is_equal(72)  # the contract's shared clip: idle, 72 ticks, a loop
	assert_bool(_v.is_loop(&"idle")).is_true()
	var seen: Dictionary = {}
	var run: int = 0
	for i: int in m.size():
		seen[m[i]] = true
		run = run + 1 if i > 0 and m[i] == m[i - 1] else 1
		assert_int(run).is_less_equal(MAX_HOLD)
	assert_int(seen.size()).is_equal(16)


## Gold means parry only: the halo arc is plain bone-white in the base art; the game tints the glow layer gold for a parry tell.
func test_the_halo_arc_is_not_gold_in_the_base_art() -> void:
	var c: Vector2i = _v.cell()
	var cols: int = int(DesireVisual.meta().get("atlas_cols", 16))
	var names: Array = DesireVisual.meta()["frame_names"] as Array
	var gold: Array[String] = []
	for clip: StringName in [&"idle", &"lunge_windup", &"lunge_strike", &"lunge_recover"]:
		for idx: int in _v.tickmap(clip):
			var h: Array = ((DesireVisual.meta()["sockets"] as Dictionary)[names[idx]] as Dictionary)["halo"] as Array
			var n: int = 0
			for y: int in range(maxi(0, int(h[1]) - 6), mini(c.y, int(h[1]) + 7)):
				for x: int in range(maxi(0, int(h[0]) - 12), mini(c.x, int(h[0]) + 13)):
					var p: Color = _img.get_pixel((idx % cols) * c.x + x, (idx / cols) * c.y + y)
					# the three golds an arc was ever drawn in (ichor_2, ichor_3, ichor_4); the bare back's orange skin beside it is not the arc
					if p.a8 == 255 and [Vector3i(255, 201, 52), Vector3i(224, 138, 20), Vector3i(255, 240, 138)].has(Vector3i(p.r8, p.g8, p.b8)):
						n += 1
			if n > 3 and not gold.has(String(names[idx])):
				gold.append("%s (%d px)" % [names[idx], n])
	assert_array(gold).override_failure_message("a gold arc in the base art: %s" % str(gold)).is_empty()


func test_the_new_drawings_have_hard_alpha() -> void:
	var soft: int = 0
	var c: Vector2i = _v.cell()
	var cols: int = int(DesireVisual.meta().get("atlas_cols", 16))
	var done: Dictionary = {}
	for clip: StringName in CLIPS.keys():
		for idx: int in _v.tickmap(clip):
			if done.has(idx):
				continue
			done[idx] = true
			for y: int in c.y:
				for x: int in c.x:
					var a: int = _img.get_pixel((idx % cols) * c.x + x, (idx / cols) * c.y + y).a8
					if a != 0 and a != 255:
						soft += 1
	assert_int(soft).is_equal(0)
