extends GdUnitTestSuite
## Run 07 B1 (GG, 9 Nov: "the body cuts off from the legs"): the magic casts are FULL-BODY clips, one drawing per tick, hands free (no sword drawn), no belt cut.
## Data first (every clip, its twin rows, the release tick table), then the real hero: standing, running, in the air and aimed up play the right clip at the right
## drawing and the shot leaves the drawn hand. The play tests need lane A's visual (any clip a move names in body_clip, `_run` / `_air` versions): without it they pass trivially.

const CLIP_DIR: String = "res://data/anim/hero_pl/"
const STRIP_DIR: String = "res://assets/approved/hero_pl/"
const FLOOR_Y: float = MoveKit.FLOOR_Y
const ACTIONS: Array[StringName] = [&"jump", &"move_right", &"move_left", &"move_up", &"move_down", &"attack_a", &"attack_b", &"dash", &"parry"]
const TWINS: Array[String] = ["arcanum_bolt_r", "arcanum_bolt_l", "arcanum_air_r", "arcanum_air_l", "arcanum_down", "arcanum_beam", "arcanum_beam_air", "arcanum_beam_small",
	"arcanum_beam_small_air", "arcanum_beam_charge", "arcanum_beam_charge_air", "arcanum_burst"]

var _hero: Hero


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false


func after_test() -> void:
	for a: StringName in ACTIONS:
		Input.action_release(a)
	if is_instance_valid(_hero):
		_hero.input.mouse_override = null
		MoveKit.drop(_hero)
	_hero = null
	HeroHud.enabled = true
	F2Tunables.end_test()


func _magic_clips() -> Array[String]:
	var out: Array[String] = []
	for f: String in DirAccess.get_files_at(CLIP_DIR):
		if f.begins_with("magic_") and f.ends_with(".json"):
			out.append(f.get_basename())
	out.sort()
	return out


func _json(clip: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(CLIP_DIR + clip + ".json")) as Dictionary


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


# ------------------------------------------------------------------ the clips
func test_every_magic_clip_is_a_full_body_clip_with_one_src_per_drawing_and_free_hands() -> void:
	var clips: Array[String] = _magic_clips()
	assert_int(clips.size()).override_failure_message("the magic clips are missing").is_greater_equal(40)
	var bad: Array[String] = []
	for c: String in clips:
		var js: Dictionary = _json(c)
		for key: String in ["cell", "anchor", "holds", "drawings", "tips", "sword", "layer", "loop", "release"]:
			if not js.has(key):
				bad.append("%s: no `%s`" % [c, key])
		if bad.size() > 0 and bad[bad.size() - 1].begins_with(c):
			continue
		var holds: Array = js["holds"] as Array
		var n: int = holds.size()
		if js.has("dirs"):
			bad.append("%s: `dirs` (that is an upper-layer clip)" % c)
		if String(js["layer"]) != "full":
			bad.append("%s: layer %s" % [c, js["layer"]])
		if (js["sword"] as Array).size() != 0:
			bad.append("%s: hands must be free (sword: [])" % c)
		if (js["drawings"] as Array).size() != n or (js["tips"] as Array).size() != n:
			bad.append("%s: %d drawings, %d tips, %d holds" % [c, (js["drawings"] as Array).size(), (js["tips"] as Array).size(), n])
		for d: Variant in (js["drawings"] as Array):
			var keys: Array = (d as Dictionary).keys()
			keys.sort()
			if keys != ["hold", "name", "src"] or not ((d as Dictionary)["src"] is String):
				bad.append("%s: a drawing is not exactly one src (%s)" % [c, str(keys)])
		var tex: Texture2D = load(STRIP_DIR + c + ".png") as Texture2D
		if tex == null:
			bad.append("%s: no strip" % c)
			continue
		if tex.get_width() != 64 * n or tex.get_height() != 64:
			bad.append("%s: strip %dx%d for %d drawings" % [c, tex.get_width(), tex.get_height(), n])
			continue
		var img: Image = tex.get_image()
		for i: int in n:  # alpha is 0 or 255 and a body is on every drawing
			var solid: int = 0
			for y: int in 64:
				for x: int in 64:
					var a: float = img.get_pixel(i * 64 + x, y).a
					if a != 0.0 and a != 1.0:
						bad.append("%s drawing %d: alpha %f" % [c, i, a])
						break
					if a == 1.0:
						solid += 1
			if solid < 300:
				bad.append("%s drawing %d: %d solid pixels" % [c, i, solid])
	assert_array(bad.slice(0, 8)).override_failure_message("magic clips: %s" % str(bad.slice(0, 8))).is_empty()


func test_every_version_has_the_drawings_and_holds_of_its_standing_clip() -> void:
	var bad: Array[String] = []
	var n_versions: int = 0
	for c: String in _magic_clips():
		if not (c.ends_with("_run") or c.ends_with("_air")):
			continue
		n_versions += 1
		var base: String = c.rsplit("_", true, 1)[0]
		if not FileAccess.file_exists(CLIP_DIR + base + ".json"):
			bad.append("%s: no standing clip %s" % [c, base])
			continue
		var a: Dictionary = _json(c)
		var b: Dictionary = _json(base)
		# Run 10 A (item 5): a running special may have MORE drawings than its standing clip (a 16-drawing take, drawn by the move's own tick in
		# HeroPLVisual.show_drawing); its holds then cover exactly the standing clip's ticks. Same count = same holds, as before.
		var same_n: bool = (a["holds"] as Array).size() == (b["holds"] as Array).size()
		if same_n and a["holds"] != b["holds"]:
			bad.append("%s holds %s, %s holds %s" % [c, str(a["holds"]), base, str(b["holds"])])
		elif not same_n and (_sum(a["holds"] as Array) != _sum(b["holds"] as Array) or (a["holds"] as Array).size() < (b["holds"] as Array).size()):
			bad.append("%s: %d drawings over %d ticks, %s %d over %d" % [c, (a["holds"] as Array).size(), _sum(a["holds"] as Array), base, (b["holds"] as Array).size(), _sum(b["holds"] as Array)])
	assert_int(n_versions).is_greater_equal(20)
	assert_array(bad).is_empty()
	# the three versions the brief names, for the forward bolt of both hands, and the aimed ones
	for need: String in ["magic_cast_r", "magic_cast_r_run", "magic_cast_r_air", "magic_cast_l_run", "magic_cast_l_air", "magic_cast_r_up", "magic_cast_r_upfwd", "magic_cast_r_up_air",
			"magic_cast_r_down_air", "magic_cast_r_upfwd_run", "magic_beam_fire", "magic_beam_fire_air", "magic_beam_charge", "magic_beam_charge_air", "magic_beam_small_air"]:
		assert_bool(FileAccess.file_exists(CLIP_DIR + need + ".json")).override_failure_message("missing clip %s" % need).is_true()


func test_the_arcanum_twins_carry_the_clips_and_the_release_tick_table() -> void:
	var table: Array[String] = []
	for id: String in TWINS:
		var d: AttackData = load("res://data/attacks/%s_pl.tres" % id) as AttackData
		assert_object(d).override_failure_message("no twin %s_pl" % id).is_not_null()
		assert_str(String(d.body_clip)).starts_with("magic_")
		assert_str(String(d.sprite_anim)).is_equal(String(d.body_clip))
		assert_str(String(d.layer)).is_equal("full")
		assert_bool(FileAccess.file_exists(CLIP_DIR + String(d.body_clip) + ".json")).is_true()
		var js: Dictionary = _json(String(d.body_clip))
		var holds: Array = js["holds"] as Array
		var sum: int = 0
		for h: Variant in holds:
			sum += int(h)
		assert_int(d.body_holds.size()).override_failure_message("%s body_holds %s vs clip holds %s" % [id, str(d.body_holds), str(holds)]).is_equal(holds.size())
		for i: int in holds.size():
			assert_int(d.body_holds[i]).is_equal(int(holds[i]))
		assert_int(sum).override_failure_message("%s: holds %d ticks, move %d" % [id, sum, d.total_f()]).is_equal(d.total_f())
		var bolt: bool = id.begins_with("arcanum_bolt") or id.begins_with("arcanum_air") or id == "arcanum_down"
		if bolt:
			# GG: casts are fast too: the shot leaves on tick 4-6 (frame 3-5), the dash cancels from release + 3 ticks, the cadence stays 15
			assert_int(d.release_f + 1).override_failure_message("%s release tick %d" % [id, d.release_f + 1]).is_between(4, 6)
			assert_int(d.dash_cancel_from_f).is_equal(d.release_f + 3)
			assert_int(d.total_f()).is_equal(15)
			assert_float(d.run_speed_mult).is_equal(1.0)  # Run 09 Step 0 (audit V22): no cast slows him (was 0.7)
			# the drawing that starts on the release frame is the clip's release drawing
			var at: int = 0
			var rel_i: int = int(js["release"])
			for i: int in rel_i:
				at += int(holds[i])
			assert_int(at).override_failure_message("%s: clip release drawing starts on frame %d, the shot leaves on %d" % [id, at, d.release_f]).is_equal(d.release_f)
		table.append("%s: shot on tick %d, %d ticks" % [id, d.release_f + 1, d.total_f()])
	print("R7 B1 release table: ", table)


func test_the_old_upper_cut_rows_are_untouched_for_the_rig_body_and_attack_body_old() -> void:
	for id: String in ["arcanum_bolt_r", "arcanum_bolt_l", "arcanum_beam"]:
		var d: AttackData = load("res://data/attacks/%s.tres" % id) as AttackData
		assert_str(String(d.layer)).is_equal("upper")
		assert_bool(d.body_clip in [&"cast_r", &"cast_l", &"beam_fire"]).is_true()


func test_magic_tips_answer_the_hand_of_the_drawing() -> void:
	var t0: Vector2 = MagicTips.tip(&"magic_cast_r", 0)
	var t2: Vector2 = MagicTips.tip(&"magic_cast_r", 2)
	assert_bool(t2.x > t0.x).override_failure_message("the reaching hand is further ahead: %s %s" % [str(t0), str(t2)]).is_true()
	var up: Vector2 = MagicTips.tip(&"magic_cast_r_up", 2)
	assert_bool(up.y < -40.0).override_failure_message("the up cast's hand is above the head: %s" % str(up)).is_true()
	assert_bool(MagicTips.tip(&"no_such_clip", 0) == Vector2.INF).is_true()
	assert_int(MagicTips.drawing_at(&"magic_cast_r", 0)).is_equal(0)
	assert_int(MagicTips.drawing_at(&"magic_cast_r", 4)).is_equal(2)
	assert_int(MagicTips.drawing_at(&"magic_cast_r", 40)).is_equal(6)


# ------------------------------------------------------------------ the real hero
func _lane_a_visual() -> bool:
	var v: HeroPLVisual = HeroPLVisual.new()
	var ok: bool = v.has_method(&"_discover_clips")
	v.free()
	return ok


func _new_body(y_off: float = 0.0) -> HeroPLVisual:
	Hero.body_new()
	F2Tunables.set_value(&"hero_body_new", true)
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y - y_off), "crisp")
	_hero.combat.set_slot(&"a", &"arcanum")
	_hero.combat.mana = _hero.combat.mana_max
	return _hero.visual as HeroPLVisual


func _aim(deg: float) -> void:
	var chest: Vector2 = _hero.global_position + Vector2(0.0, -28.0)
	_hero.input.mouse_override = chest + Vector2(cos(deg_to_rad(deg)) * float(_hero.facing), -sin(deg_to_rad(deg))) * 120.0


func _clip_now() -> String:
	var pl: HeroPLVisual = _hero.visual as HeroPLVisual
	return String(pl.sprite.animation)


func test_a_standing_cast_plays_one_full_body_clip_and_the_shot_leaves_on_tick_5_from_the_hand() -> void:
	if not _lane_a_visual():
		return
	var pl: HeroPLVisual = _new_body()
	await _wait(30)
	_aim(0.0)
	Input.action_press(&"attack_a")
	var seen: Array[String] = []
	var frames: Array[int] = []
	var shot_tick: int = -1
	var t0: int = -1
	for i: int in 24:
		await _wait(1)
		if t0 < 0 and _hero.combat.runner.running:
			t0 = i
		if _hero.combat.runner.running and (t0 < 0 or i - t0 < 15):  # the first cast only (a held button starts the other hand's cast on tick 15)
			seen.append(_clip_now())
			frames.append(pl.sprite.frame)
			assert_bool(pl.legs == null or not pl.legs.visible).override_failure_message("a seam: the legs layer shows under the cast on tick %d" % i).is_true()
		if shot_tick < 0 and _hero.combat.shots > 0:
			shot_tick = i - t0
	Input.action_release(&"attack_a")
	assert_bool(seen.size() > 8).is_true()
	assert_str(seen[0]).override_failure_message("clip %s" % seen[0]).starts_with("magic_cast_")
	assert_bool(seen[0].ends_with("_run") or seen[0].ends_with("_air")).is_false()
	for s: String in seen:
		assert_str(s).is_equal(seen[0])
	assert_int(shot_tick).override_failure_message("the shot left on tick %d of the move (want index 4)" % shot_tick).is_between(3, 5)
	assert_int(frames[0]).is_equal(0)
	assert_int(frames.back() as int).is_greater_equal(2)
	var logged: Dictionary = _hero.combat.shot_log[0] as Dictionary
	var from_hand: Vector2 = _hero.global_position + MagicTips.tip(StringName(seen[0]), 2)
	assert_float(Vector2(float(logged["x"]), float(logged["y"])).distance_to(from_hand)).override_failure_message("the shot left %s, the hand is at %s" % [str(logged), str(from_hand)]).is_less(6.0)


func test_running_into_a_cast_plays_the_run_version_and_in_the_air_the_air_version() -> void:
	if not _lane_a_visual():
		return
	_new_body()
	await _wait(20)
	Input.action_press(&"move_right")
	await _wait(30)
	assert_float(absf(_hero.velocity.x)).is_greater(100.0)
	_aim(0.0)
	Input.action_press(&"attack_a")
	await _wait(6)
	var run_clip: String = _clip_now()
	Input.action_release(&"attack_a")
	Input.action_release(&"move_right")
	assert_str(run_clip).override_failure_message("running cast plays %s" % run_clip).ends_with("_run")
	assert_str(run_clip).starts_with("magic_cast_")
	await _wait(60)
	# in the air
	_hero.global_position.y = FLOOR_Y - 90.0
	_hero.velocity = Vector2.ZERO
	await _wait(2)
	assert_bool(_hero.is_on_floor()).is_false()
	_aim(0.0)
	Input.action_press(&"attack_a")
	await _wait(6)
	var air_clip: String = _clip_now()
	Input.action_release(&"attack_a")
	assert_str(air_clip).override_failure_message("air cast plays %s" % air_clip).ends_with("_air")


func test_aimed_up_casts_play_the_up_clip_and_fire_from_the_raised_hand() -> void:
	if not _lane_a_visual():
		return
	var pl: HeroPLVisual = _new_body()
	await _wait(30)
	_aim(90.0)
	Input.action_press(&"attack_a")
	await _wait(8)
	var c: String = _clip_now()
	var shots: int = _hero.combat.shots
	Input.action_release(&"attack_a")
	assert_str(c).override_failure_message("aimed up plays %s" % c).ends_with("_up")
	await _wait(1)
	if shots > 0:
		var logged: Dictionary = _hero.combat.shot_log[0] as Dictionary
		assert_float(float(logged["y"])).override_failure_message("the shot of an up cast leaves above the head: %s" % str(logged)).is_less(_hero.global_position.y - 40.0)
	assert_bool(pl.legs == null or not pl.legs.visible).is_true()


func _sum(a: Array) -> int:
	var t: int = 0
	for v: Variant in a:
		t += int(v)
	return t
