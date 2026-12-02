extends GdUnitTestSuite
## Run 19 lane B, STEP0.
## (1) THE FORM FIX (GG, Run 18: "the tall form shows up again in the Cloister after the transformation"): every clip of Desire's sheet has
##     a form tag (data/bosses/desire_forms.json); after the transformation the form of every clip played is monster or winged (or the
##     transformation's own transition clips while they finish), and no tall-only drawing is ever on screen: in the room, through the
##     transformation, the crash and the Cloister's tail, and in the Cloister's fight.
## (2) THE EYE (GG's 05_hero_eye_glow.png: "a big banded rectangular glow behind the head"): no light, nothing over 1.0 for a bloom, and
##     every pixel of the lit eye and its glow is on his own drawing (inside the head's outline). The ribbon stays.

const FINALE: String = "res://rooms/finale/finale.tscn"
const SHEET: String = "res://assets/bosses/desire_r15/desire.json"

var _room: FinaleRoom = null
var _hero: Hero = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	DesireVisual.register_f2()
	for r: StringName in [&"r47f_fluid_hall", &"r47f_fluid_cloister", &"r47f_fluid_fall"]:
		F2Tunables.set_value(r, false)  # Run 47 lead: this suite reads Run 37's r15 sheet (its monster drawing set); the R47 rows are ON by default since the lead's look, so OFF here
	GameState.reset()
	Projectile.clear_pool()
	HeroHud.enabled = false


func after_test() -> void:
	Beats.headless_on = false
	Beats.clear()
	if is_instance_valid(_room):
		_room.get_parent().remove_child(_room)
		_room.queue_free()
	_room = null
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	FinaleRoom.start_checkpoint = 1
	FinaleRoom.skip_beats = false
	HeroHud.enabled = true
	Loadout.reset_to_defaults()
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _load(cp: int) -> void:
	var old: Node = get_tree().root.get_node_or_null("World")
	if old != null:
		get_tree().root.remove_child(old)
		old.queue_free()
	FinaleRoom.start_checkpoint = cp
	FinaleRoom.skip_beats = true
	GameState.door_arrival = &""
	_room = (load(FINALE) as PackedScene).instantiate() as FinaleRoom
	_room.name = "World"
	get_tree().root.add_child(_room)
	await _wait(20)


func test_every_clip_has_a_form_tag_and_no_monster_or_winged_clip_uses_a_tall_drawing() -> void:
	var anims: Dictionary = (JSON.parse_string(FileAccess.get_file_as_string(SHEET)) as Dictionary)["animations"] as Dictionary
	var bad: Array[String] = []
	# Run 19 B (the final walk: upright winged drawings inside the Scythe / the Stoop): those are listed and swapped under the lock on purpose
	var upright: Dictionary = {}
	for u: Variant in (DesireVisual.form_data().get("upright_in_monster", []) as Array):
		upright[int(u)] = true
	assert_int(upright.size()).override_failure_message("the upright drawings of phase-2 clips are not listed").is_greater_equal(5)
	for k: Variant in anims.keys():
		var f: String = DesireVisual.form_of(StringName(String(k)))
		if not f in ["tall", "transition", "monster", "winged"]:
			bad.append("%s: '%s'" % [k, f])
		if f in ["monster", "winged"]:
			for v: Variant in ((anims[k] as Dictionary)["tick_to_frame"] as Array):
				if DesireVisual.is_tall_only(int(v)) and not upright.has(int(v)):
					bad.append("%s uses tall drawing %d" % [k, int(v)])
	assert_int(bad.size()).override_failure_message("%s" % [bad.slice(0, 10)]).is_equal(0)
	for c: StringName in [&"m_idle", &"m_hurt", &"crawl", &"rise_hunger", &"c3_grab", &"lunge_windup"]:
		assert_str(DesireVisual.form_of(c)).is_equal("monster")
	for c: StringName in [&"p1_idle", &"idle", &"drift", &"stalk"]:
		assert_str(DesireVisual.form_of(c)).is_equal("tall")
	assert_str(DesireVisual.form_of(&"p3_glide")).is_equal("winged")
	# the Cloister's tail no longer ends on the floating hover
	for c: String in ["rise_hunger", "lunge_recover"]:
		assert_bool(((anims[c] as Dictionary)["tick_to_frame"] as Array).has(164)).override_failure_message("%s still ends on the hover" % c).is_false()


func test_a_locked_visual_swaps_every_tall_clip_and_drawing() -> void:
	var v: DesireVisual = DesireVisual.new()
	add_child(v)
	await _wait(1)
	v.transformed = true
	v.form_lock = &"monster"
	for c: StringName in [&"idle", &"p1_idle", &"hurt", &"drift", &"stalk", &"p1_stagger", &"turn"]:
		v.play(c)
		assert_str(DesireVisual.form_of(v.anim)).override_failure_message("%s played as %s" % [c, v.anim]).is_equal("monster")
		for i: int in 30:
			v.tick()
			assert_bool(DesireVisual.is_tall_only(v.drawing)).override_failure_message("%s showed tall drawing %d" % [c, v.drawing]).is_false()
	v.show_drawing(&"p1_idle", v.tickmap(&"p1_idle")[0])  # a MoveRunner asking for a tall drawing directly
	assert_bool(DesireVisual.is_tall_only(v.drawing)).is_false()
	F2Tunables.set_value(DesireVisual.FORM_ROW, false)
	v.play(&"p1_idle")
	assert_str(String(v.anim)).is_equal("p1_idle")  # OFF: any clip
	v.queue_free()


func test_every_phase2_move_pose_draws_the_monster() -> void:
	# lane A's phase-2 moves (desire_moves.json cloister_r19 / cloister_r17): every pose a MoveRunner drives, tick by tick, under the lock
	var moves: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/bosses/desire_moves.json")) as Dictionary
	var anims: Dictionary = (JSON.parse_string(FileAccess.get_file_as_string(SHEET)) as Dictionary)["animations"] as Dictionary
	var monster_d: Dictionary = {}
	for k: Variant in anims.keys():
		if DesireVisual.form_of(StringName(String(k))) in ["monster", "transition"]:
			for v: Variant in ((anims[k] as Dictionary)["tick_to_frame"] as Array):
				monster_d[int(v)] = true
	var upright_d: Dictionary = {}
	for u: Variant in (DesireVisual.form_data().get("upright_in_monster", []) as Array):
		upright_d[int(u)] = true
	var poses: Dictionary = {}
	for key: String in ["cloister_r19", "cloister_r17"]:
		var blk: Variant = moves.get(key, {})
		var text: String = JSON.stringify(blk)
		var re: RegEx = RegEx.new()
		re.compile("\"([a-z0-9_]+_(?:windup|strike|recover|hold|release))\"")
		for mt: RegExMatch in re.search_all(text):
			poses[mt.get_string(1)] = true
	assert_int(poses.size()).override_failure_message("no phase-2 poses found").is_greater(8)
	var v: DesireVisual = DesireVisual.new()
	add_child(v)
	await _wait(1)
	v.transformed = true
	v.form_lock = &"monster"
	var bad: Array[String] = []
	for p: Variant in poses.keys():
		var clip: StringName = StringName(String(p))
		if not v.has_anim(clip):
			continue
		var m: PackedInt32Array = v.tickmap(clip)
		for i: int in m.size():
			v.show_drawing(clip, m[i])
			if not monster_d.has(v.drawing) or upright_d.has(v.drawing):  # the final walk: never an upright winged drawing either
				bad.append("%s[%d] -> %d" % [clip, i, v.drawing])
				break
	v.queue_free()
	assert_int(bad.size()).override_failure_message("phase-2 poses showing a non-monster drawing: %s" % [bad]).is_equal(0)


func test_in_the_room_after_the_transformation_only_monster_drawings_play() -> void:
	Beats.headless_on = true
	Beats.reset_for_test()
	await _load(1)
	_room._on_last_gift_parried()
	var seen_transform: bool = false
	var tall_after: Array[String] = []
	var ticks_after: int = 0
	for i: int in 1500:
		await _wait(1)
		var v: DesireVisual = _room.desire.visual
		if v.anim == &"p1_transform":
			seen_transform = true
		if v.transformed and v.form == &"" and _room.desire.visible:
			ticks_after += 1
			if DesireVisual.is_tall_only(v.drawing):
				tall_after.append("%s:%d" % [v.anim, v.drawing])
		if _room.stage == &"walk" and ticks_after > 300:
			break
	assert_bool(seen_transform).override_failure_message("the transformation never played").is_true()
	assert_int(ticks_after).is_greater(60)
	assert_int(tall_after.size()).override_failure_message("tall drawings after the transformation: %s" % [tall_after.slice(0, 10)]).is_equal(0)
	for c: Variant in _room.desire.visual.form_log.keys():
		var f: String = String(_room.desire.visual.form_log[c])
		assert_bool(f in ["monster", "winged", "transition"]).override_failure_message("%s (%s) played after the transformation" % [c, f]).is_true()


func test_in_the_cloister_fight_every_clip_is_the_monster() -> void:
	await _load(2)
	var tall: Array[String] = []
	for i: int in 900:
		await _wait(1)
		var v: DesireVisual = _room.desire.visual
		if v.form == &"" and _room.desire.visible and DesireVisual.is_tall_only(v.drawing):
			tall.append("%s:%d" % [v.anim, v.drawing])
	var v2: DesireVisual = _room.desire.visual
	assert_str(String(v2.form_lock)).is_equal("monster")
	assert_int(tall.size()).override_failure_message("tall drawings in the Cloister: %s" % [tall.slice(0, 10)]).is_equal(0)
	for c: Variant in v2.form_log.keys():
		assert_bool(String(v2.form_log[c]) in ["monster", "winged"]).override_failure_message("%s (%s) in the Cloister" % [c, v2.form_log[c]]).is_true()


func test_the_eye_glow_stays_inside_the_head_and_nothing_blooms() -> void:
	Loadout.reset_to_defaults()
	Loadout.persist = false
	Hero.body_new()
	F2Tunables.set_value(&"hero_body_new", true)
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	await _wait(12)
	var e: EyeTrail = EyeTrail.of(_hero)
	assert_bool(EyeTrail.inside_on()).is_true()
	var checked: int = 0
	for facing_left: bool in [false, true]:
		if facing_left:
			Input.action_press(&"move_left")
			await _wait(6)
			Input.action_release(&"move_left")
		for t: int in 100:  # through every opal hue (HUE_F 48: 2 hues) and the ring's breathing
			await _wait(1)
			assert_bool(e.light == null or not e.light.visible).override_failure_message("the eye's light is on (it lit the wall behind his head)").is_true()
			assert_int(e._fp.size()).is_greater(0)
			for i: int in e._fp.size():
				var c: Color = e._fc[i]
				assert_float(maxf(c.r, maxf(c.g, c.b))).override_failure_message("an eye pixel over 1.0: the bloom").is_less_equal(1.0)
				var p: Vector2i = Vector2i(e._fp[i])
				assert_float(e.drawing_px(p).a).override_failure_message("eye glow pixel %s off his drawing (eye %s)" % [p, e.eye]).is_greater(0.5)
				assert_float(Vector2(p).distance_to(e.eye.round())).is_less_equal(3.01)
				checked += 1
			for p2: Vector2 in e._bp:  # behind him: only the ribbon (it starts at the eye, under his head), never a ring round the head
				assert_bool(Vector2(p2).distance_to(e.eye.round()) <= 2.01 and e.drawing_px(Vector2i(p2)).a < 0.5 and e.length_px < 1.0).is_false()
	assert_int(checked).is_greater(500)
	assert_int(e.behind_px).override_failure_message("the trail beside the eye is gone").is_greater(0)
	Input.action_release(&"move_left")


class _StageOwner:
	extends Node2D
	var stage: StringName = &"t2"


func test_every_cloister_stage_and_the_edge_lock_the_monster_without_the_transformation() -> void:
	# the final critic: at the grab (t2) it stood tall and winged; a checkpoint start never saw the transformation that sets `transformed`
	for st: StringName in [&"walk", &"ledge", &"offer", &"finisher", &"t2"]:
		var o: _StageOwner = _StageOwner.new()
		o.stage = st
		add_child(o)
		var v: DesireVisual = DesireVisual.new()
		o.add_child(v)
		await _wait(1)
		v.play(&"idle")
		assert_str(String(v.form_lock)).override_failure_message("stage %s: no monster lock" % st).is_equal("monster")
		assert_bool(DesireVisual.is_tall_only(v.drawing)).override_failure_message("stage %s shows a tall drawing" % st).is_false()
		o.queue_free()
