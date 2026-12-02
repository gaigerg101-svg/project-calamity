extends GdUnitTestSuite
## The hero's drawings at run time (night 01, block A review). The JSON/PNG test (tools/tests/test_hero_sprite.py)
## checks the art; this one checks what HeroVisual really puts on screen each physics tick, read from the
## Bridge "Visual" rows of real tape plays. Row i of a log is after tick i; a press on tape frame i is seen by tick i.
##   (a) no drawing is up for 1 tick unless an urgent reaction replaced it
##   (b) the take-off drawing is up on the jump-press tick
##   (c) land vs hard land follows the fall speed
##   (d) a stop from a run shows skid drawings, never a straight run -> idle
##   (e) a reversal shows a turn drawing, and hands to the run once it is back at full speed
##   (f) respawn drawings end the tick the player moves, jumps, dashes or presses anything
##   plus: the run steps one drawing at a time at every preset's run speed, and pogo drawings hold 2 ticks.

const FLOOR_Y: float = MoveKit.FLOOR_Y
## Reactions that may replace a drawing before it has been up 2 ticks (input response beats the 30 fps rule).
const REACTIONS: Array[String] = ["dash", "dash_air", "takeoff", "hurt", "death", "pogo", "land", "hard_land"]

var _hero: Hero


## These are the baked v2 hero's drawings (take-off, skid, turn, respawn ...): Day 02's rig hero is tested in hero_rig_visual_test.gd.
func before() -> void:
	Hero.visual_kind = &"bake"


func after() -> void:
	Hero.visual_kind = &""


func after_test() -> void:
	if F2Tunables.has(&"r12a_sprint"):
		F2Tunables.reset(&"r12a_sprint")
	if F2Tunables.has(&"r12a_accel"):
		F2Tunables.reset(&"r12a_accel")
	Input.action_release(&"jump")
	Input.action_release(&"move_right")
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null


func _arena(pos: Vector2 = Vector2(0, FLOOR_Y), preset: String = "crisp") -> Hero:
	_hero = MoveKit.arena(get_tree(), pos, preset)
	return _hero


## Plays a tape and returns [hero rows, visual rows] (row i = after tick i).
func _play(length: int, holds: Dictionary, preset: String = "") -> Array:
	var extra: Dictionary = {}
	if preset != "":
		extra["preset"] = preset
	var bridge: Node = get_tree().root.get_node("Bridge")
	bridge.call("play", MoveKit.tape(length, holds, extra))
	while bridge.get("playing"):
		await get_tree().physics_frame
	var hero_rows: Array[Dictionary] = []
	var vis_rows: Array[Dictionary] = []
	for r: Dictionary in (bridge.get("log_rows") as Array[Dictionary]):
		hero_rows.append(r["Hero"] as Dictionary)
		vis_rows.append(r["Visual"] as Dictionary)
	return [hero_rows, vis_rows]


## Runs of the same drawing: [{anim, frame, start, len}].
func _runs(vis: Array[Dictionary]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i: int in vis.size():
		var a: String = String(vis[i]["anim"])
		var f: int = int(vis[i]["frame"])
		if not out.is_empty() and out[-1]["anim"] == a and int(out[-1]["frame"]) == f:
			out[-1]["len"] = int(out[-1]["len"]) + 1
		else:
			out.append({"anim": a, "frame": f, "start": i, "len": 1})
	return out


## One-tick drawings that nothing urgent replaced (the last run of a log is still going, so it is not judged).
func _bad_short_runs(vis: Array[Dictionary]) -> Array[String]:
	var runs: Array[Dictionary] = _runs(vis)
	var bad: Array[String] = []
	for k: int in range(0, runs.size() - 1):
		if int(runs[k]["len"]) >= 2:
			continue
		var next_anim: String = String(runs[k + 1]["anim"])
		if next_anim != String(runs[k]["anim"]) and REACTIONS.has(next_anim):
			continue
		bad.append("%s_%d at tick %d (next %s)" % [runs[k]["anim"], runs[k]["frame"], runs[k]["start"], next_anim])
	return bad


func _first_anim(vis: Array[Dictionary], anim: String, from: int = 0) -> int:
	for i: int in range(from, vis.size()):
		if String(vis[i]["anim"]) == anim:
			return i
	return -1


func _vstate() -> Dictionary:
	return _hero.visual.debug_state()


func _step(n: int) -> void:
	for _i: int in n:
		await get_tree().physics_frame


# ---------------------------------------------------------------- (a) run holds at each preset's run speed
func _run_speed_case(preset: String, want_speed: float) -> void:
	Hero.sprint_on()
	F2Tunables.set_value(&"r12a_sprint", false)  # Run 12 A4: pins the plain run behind the SPRINT OFF row
	_arena(Vector2(0, FLOOR_Y), preset)
	var res: Array = await _play(110, {"move_right": [[5, 110]]}, preset)
	var hero_rows: Array[Dictionary] = res[0]
	var vis: Array[Dictionary] = res[1]
	assert_float(absf(float(hero_rows[100]["vx"]))).is_equal_approx(want_speed, 1.0)
	var run_runs: Array[Dictionary] = []
	for r: Dictionary in _runs(vis):
		if String(r["anim"]) == "run" and int(r["start"]) > 30:  # steady run only
			run_runs.append(r)
	assert_int(run_runs.size()).is_greater(8)
	var prev_frame: int = -1
	for r: Dictionary in run_runs.slice(0, run_runs.size() - 1):
		assert_int(int(r["len"])).override_failure_message("%s: run drawing %d is up %d tick(s) at tick %d" % [preset, r["frame"], r["len"], r["start"]]).is_greater_equal(2)
		if prev_frame >= 0:
			assert_int(int(r["frame"])).override_failure_message("%s: run skipped from drawing %d to %d" % [preset, prev_frame, r["frame"]]).is_equal((prev_frame + 1) % 12)
		prev_frame = int(r["frame"])
	assert_array(_bad_short_runs(vis)).override_failure_message("%s: %s" % [preset, str(_bad_short_runs(vis))]).is_empty()


func test_crisp_run_holds_two_ticks_and_steps_one_drawing() -> void:
	await _run_speed_case("crisp", 240.0)


func test_momentum_run_holds_two_ticks_and_steps_one_drawing() -> void:
	await _run_speed_case("momentum", 300.0)


# ---------------------------------------------------------------- (b) take-off on the press tick
func test_takeoff_drawing_is_up_on_the_jump_press_tick() -> void:
	_arena()
	var res: Array = await _play(60, {"jump": [[10, 40]]})
	var vis: Array[Dictionary] = res[1]
	assert_str(String(vis[9]["anim"])).is_equal("idle")
	assert_str(String(vis[10]["anim"])).is_equal("takeoff")
	assert_array(_bad_short_runs(vis)).is_empty()


# ---------------------------------------------------------------- (c) land vs hard land follows the fall speed
func test_small_drop_lands_soft_and_a_long_fall_lands_hard() -> void:
	_arena(Vector2(0, FLOOR_Y - 30))
	var res: Array = await _play(60, {})
	var vis: Array[Dictionary] = res[1]
	assert_int(_first_anim(vis, "land")).override_failure_message("small drop did not show land").is_greater(-1)
	assert_int(_first_anim(vis, "hard_land")).override_failure_message("small drop showed hard_land").is_equal(-1)
	after_test()
	_arena(Vector2(0, FLOOR_Y - 700))
	var res2: Array = await _play(120, {})
	var vis2: Array[Dictionary] = res2[1]
	assert_int(_first_anim(vis2, "hard_land")).override_failure_message("long fall did not show hard_land").is_greater(-1)


# ---------------------------------------------------------------- (d) a stop shows skid
func test_stop_from_a_run_shows_two_skid_drawings_not_a_dead_stop() -> void:
	_arena()
	var res: Array = await _play(110, {"move_right": [[10, 70]]})
	var vis: Array[Dictionary] = res[1]
	var sk: int = _first_anim(vis, "skid", 70)
	assert_int(sk).override_failure_message("no skid drawing after the stop").is_greater(-1)
	assert_int(sk).is_less_equal(73)
	var skid_runs: Array[Dictionary] = []
	for r: Dictionary in _runs(vis):
		if String(r["anim"]) == "skid" and int(r["start"]) >= 70:
			skid_runs.append(r)
	assert_int(skid_runs.size()).is_equal(2)
	for r: Dictionary in skid_runs:
		assert_int(int(r["len"])).is_greater_equal(2)
	# the tick before the first idle drawing is a skid drawing: a sprint pose never snaps to upright
	var idle_after: int = _first_anim(vis, "idle", 72)
	assert_int(idle_after).is_greater(0)
	assert_str(String(vis[idle_after - 1]["anim"])).is_equal("skid")


# ---------------------------------------------------------------- (e) a reversal shows a turn drawing
func test_reversal_from_a_run_shows_a_turn_drawing() -> void:
	Hero.sprint_on()
	F2Tunables.set_value(&"r12a_sprint", false)  # Run 12 A4: pins the plain run behind the SPRINT OFF row
	Hero.accel_build_on()
	F2Tunables.set_value(&"r12a_accel", false)  # Run 12 A1: this old baked body's turn drawing is timed to the 3-tick run-up (the live PixelLab body has its own skid, r6_a3)
	_arena()
	var res: Array = await _play(120, {"move_right": [[10, 60]], "move_left": [[60, 120]]})
	var hero_rows: Array[Dictionary] = res[0]
	var vis: Array[Dictionary] = res[1]
	assert_int(int(hero_rows[60]["facing"])).is_equal(-1)  # Crisp flips facing on the press tick
	var sk: int = _first_anim(vis, "skid", 60)
	assert_int(sk).override_failure_message("no turn drawing on the reversal").is_greater(-1)
	assert_int(sk).is_less_equal(62)
	for r: Dictionary in _runs(vis):
		if String(r["anim"]) == "skid" and int(r["start"]) >= 60:
			assert_int(int(r["len"])).is_greater_equal(2)
	assert_array(_bad_short_runs(vis)).is_empty()


## A reversal at full speed hands straight to the run: no skid or run-start drawing is shown once the hero runs the
## new way at 90% of the run speed (the 4-tick Crisp turn used to leave 7 ticks of braking poses at top speed).
func test_reversal_hands_off_to_the_run_at_full_speed() -> void:
	_arena()
	var res: Array = await _play(120, {"move_right": [[10, 60]], "move_left": [[60, 120]]})
	var hero_rows: Array[Dictionary] = res[0]
	var vis: Array[Dictionary] = res[1]
	var run_speed: float = _hero.tuning.run_speed_px_s
	var reached: int = -1
	for i: int in range(60, hero_rows.size()):
		var vx: float = float(hero_rows[i]["vx"])
		if reached < 0 and vx * float(hero_rows[i]["facing"]) >= 0.9 * run_speed:
			reached = i
		if reached >= 0:
			var a: String = String(vis[i]["anim"])
			var dump: String = ""
			for j: int in range(58, mini(70, hero_rows.size())):
				dump += " | %d %s %s vx%.0f f%d" % [j, String(hero_rows[j]["state"]), String(vis[j]["anim"]), float(hero_rows[j]["vx"]), int(hero_rows[j]["facing"])]
			assert_bool(a != "skid" and a != "run_start").override_failure_message(
				"tick %d shows %s at vx %.0f (run speed %.0f)%s" % [i, a, vx, run_speed, dump]).is_true()
	assert_int(reached).override_failure_message("the reversal never reached the run speed").is_greater(0)
	assert_int(reached).is_less_equal(70)


# ---------------------------------------------------------------- (f) respawn is cancelled by input
func _die_and_respawn() -> void:
	await _step(5)
	_hero.hp = 1
	assert_bool(_hero.take_hit(1, _hero.global_position + Vector2(20, 0))).is_true()
	for _i: int in 60:
		await get_tree().physics_frame
		if _hero.state == &"idle" and String(_vstate()["anim"]) == "respawn":
			return
	fail("the hero never reached the respawn drawings")


func test_respawn_plays_while_still_and_ends_when_the_player_jumps() -> void:
	_arena()
	await _die_and_respawn()
	await _step(2)
	assert_str(String(_vstate()["anim"])).is_equal("respawn")  # no input: the get-up goes on
	Input.action_press(&"jump")
	await _step(2)
	assert_str(String(_vstate()["anim"])).override_failure_message("respawn drawing still up after a jump press").is_not_equal("respawn")


func test_respawn_ends_when_the_player_runs() -> void:
	_arena()
	await _die_and_respawn()
	Input.action_press(&"move_right")
	await _step(3)
	assert_str(String(_vstate()["anim"])).override_failure_message("respawn drawing still up while running").is_not_equal("respawn")


# ---------------------------------------------------------------- pogo drawings hold two ticks
func test_pogo_drawings_hold_two_ticks() -> void:
	_arena(Vector2(0, FLOOR_Y - 200))
	await _step(4)
	_hero.set_state(&"pogo")
	var seen: Array[String] = []
	var run_len: int = 0
	var last: String = ""
	for _i: int in 14:
		await get_tree().physics_frame
		var d: Dictionary = _vstate()
		var key: String = "%s_%d" % [d["anim"], d["frame"]]
		if String(d["anim"]) != "pogo":
			break
		if key == last:
			run_len += 1
		else:
			if last != "":
				assert_int(run_len).override_failure_message("pogo drawing %s was up %d tick(s)" % [last, run_len]).is_greater_equal(2)
			last = key
			run_len = 1
			seen.append(key)
	assert_bool(seen.size() >= 1).override_failure_message("pogo drawings never showed").is_true()


# ---------------------------------------------------------------- weapon layer (night 01, block D-ferrum)
const FERRUM_ANIMS: Array[StringName] = [&"slash_1", &"slash_2", &"slash_3", &"air_slash", &"up_slash", &"pogo_slash", &"dash_slash", &"parry_ferrum"]


func test_the_weapon_layer_shows_on_ferrum_drawings_and_hides_in_locomotion() -> void:
	var hero: Hero = _arena()
	var vis: HeroVisual = hero.visual
	assert_object(vis.weapon_sprite).is_not_null()
	assert_bool(vis.weapon_visible()).is_false()
	vis.show_drawing(&"slash_1", 4)
	assert_bool(vis.weapon_visible()).is_true()
	assert_str(String(vis.weapon_sprite.animation)).is_equal("slash_1")
	assert_int(vis.weapon_sprite.frame).is_equal(4)
	assert_vector(vis.weapon_sprite.offset).is_equal(vis.sprite.offset)
	assert_bool(vis.weapon_sprite.flip_h == vis.sprite.flip_h).is_true()
	assert_vector(vis.weapon_sprite.scale).is_equal(Vector2.ONE)
	assert_float(vis.weapon_sprite.rotation).is_equal(0.0)
	# a drawing without a weapon drawing (another type's move borrowing a locomotion drawing) hides the sword
	vis.show_drawing(&"land", 0)
	assert_bool(vis.weapon_visible()).is_false()
	vis.show_drawing(&"slash_2", 3)
	assert_bool(vis.weapon_visible()).is_true()
	vis.release_drawing()
	assert_bool(vis.weapon_visible()).is_false()


func test_the_weapon_layer_mirrors_with_the_facing() -> void:
	var hero: Hero = _arena()
	var vis: HeroVisual = hero.visual
	hero.facing = -1
	vis.show_drawing(&"slash_1", 4)
	assert_bool(vis.sprite.flip_h).is_true()
	assert_bool(vis.weapon_sprite.flip_h).is_true()
	assert_vector(vis.weapon_sprite.offset).is_equal(vis.sprite.offset)
	hero.facing = 1
	vis.show_drawing(&"slash_1", 4)
	assert_bool(vis.weapon_sprite.flip_h).is_false()
	assert_vector(vis.weapon_sprite.offset).is_equal(vis.sprite.offset)


func test_every_ferrum_animation_has_one_weapon_drawing_per_body_drawing() -> void:
	var hero: Hero = _arena()
	var vis: HeroVisual = hero.visual
	for tier: int in [1, 2]:
		vis.set_weapon_tier(tier)
		for a: StringName in FERRUM_ANIMS:
			assert_bool(vis.has_anim(a)).is_true()
			var body: int = vis.sprite.sprite_frames.get_frame_count(a)
			var wep: int = vis.weapon_sprite.sprite_frames.get_frame_count(a)
			assert_int(wep).is_equal(body)


# ---------------------------------------------------------------- bow layer (day 01, block A2)
const SAGITTA_ANIMS: Array[StringName] = [&"draw", &"quick_shot", &"heavy_shot", &"air_draw", &"air_quick", &"air_heavy", &"down_shot", &"backstep_shot", &"parry_sagitta"]


func test_sagitta_drawings_show_the_bow_and_ferrum_drawings_show_the_blade() -> void:
	var hero: Hero = _arena()
	var vis: HeroVisual = hero.visual
	for tier: int in [1, 2]:
		vis.set_weapon_tier(tier)
		vis.show_drawing(&"draw", 4)
		assert_bool(vis.weapon_visible()).is_true()
		assert_str(String(vis.weapon_kind(&"draw"))).is_equal("sagitta")
		var bow: AtlasTexture = vis.weapon_sprite.sprite_frames.get_frame_texture(&"draw", 4) as AtlasTexture
		assert_str(bow.atlas.resource_path).is_equal("res://assets/approved/weapons/sagitta.png")
		assert_object(vis.weapon_sprite.material).is_null()  # the bow never carries the blade's ichor material
		assert_bool(vis.weapon_sprite.self_modulate == Color.WHITE).is_true()
		assert_vector(vis.weapon_sprite.offset).is_equal(vis.sprite.offset)
		assert_vector(vis.weapon_sprite.scale).is_equal(Vector2.ONE)
		vis.show_drawing(&"slash_1", 4)
		assert_str(String(vis.weapon_kind(&"slash_1"))).is_equal("ferrum")
		var blade: AtlasTexture = vis.weapon_sprite.sprite_frames.get_frame_texture(&"slash_1", 4) as AtlasTexture
		assert_bool(blade.atlas.resource_path.contains("ferrum_t")).is_true()
		assert_bool(vis.weapon_sprite.material != null).is_equal(tier >= 2)
		vis.show_drawing(&"quick_shot", 1)
		assert_object(vis.weapon_sprite.material).is_null()
	vis.release_drawing()
	assert_bool(vis.weapon_visible()).is_false()


func test_every_sagitta_animation_has_one_bow_drawing_per_body_drawing_and_bow_sockets() -> void:
	var hero: Hero = _arena()
	var vis: HeroVisual = hero.visual
	var anims: Dictionary = vis.meta["animations"] as Dictionary
	for a: StringName in SAGITTA_ANIMS:
		assert_bool(vis.has_anim(a)).is_true()
		var body: int = vis.sprite.sprite_frames.get_frame_count(a)
		assert_int(vis.weapon_sprite.sprite_frames.get_frame_count(a)).is_equal(body)
		for d: Variant in ((anims[String(a)] as Dictionary)["drawings"] as Array):
			var socks: Dictionary = (d as Dictionary)["sockets"] as Dictionary
			assert_bool(socks.has("bow_string") and socks.has("bow_grip")).is_true()
		vis.show_drawing(a, 0)
		assert_vector(vis.socket(&"bow_grip")).is_not_equal(Vector2.ZERO)


func test_tier_2_lights_the_gold_line_with_ichor_glow_and_tier_1_does_not() -> void:
	var hero: Hero = _arena()
	var vis: HeroVisual = hero.visual
	vis.set_weapon_tier(1)
	vis.show_drawing(&"slash_1", 4)
	var t1: Texture2D = vis.weapon_sprite.sprite_frames.get_frame_texture(&"slash_1", 4)
	assert_object(vis.weapon_sprite.material).is_null()
	vis.set_weapon_tier(2)
	var t2: Texture2D = vis.weapon_sprite.sprite_frames.get_frame_texture(&"slash_1", 4)
	assert_object(vis.weapon_sprite.material).is_not_null()
	var m: ShaderMaterial = vis.weapon_sprite.material as ShaderMaterial
	assert_object(m).is_not_null()
	assert_str(m.shader.resource_path).is_equal("res://game/shaders/ichor_glow.gdshader")
	assert_object(m.get_shader_parameter(&"matid_tex")).is_not_null()
	assert_bool(t1 == t2).is_false()
	assert_str(String(vis.weapon_sprite.animation)).is_equal("slash_1")  # the tier swap keeps the drawing on screen
	assert_int(vis.weapon_sprite.frame).is_equal(4)
	# the tier call HeroCombat makes: set_tier(2) reaches the visual
	hero.combat.set_tier(1)
	assert_int(vis.weapon_tier).is_equal(1)
	hero.combat.set_tier(2)
	assert_int(vis.weapon_tier).is_equal(2)


func test_the_weapon_is_drawn_in_front_of_the_body_when_the_drawing_says_so() -> void:
	var hero: Hero = _arena()
	var vis: HeroVisual = hero.visual
	var parent: Node = vis.sprite.get_parent()
	vis.show_drawing(&"slash_1", 3)
	var front: bool = bool((((vis.meta["animations"] as Dictionary)["slash_1"] as Dictionary)["drawings"] as Array)[3]["weapon_front"])
	var in_front: bool = vis.weapon_sprite.get_index() > vis.sprite.get_index()
	assert_bool(in_front).is_equal(front)
	assert_object(vis.weapon_sprite.get_parent()).is_same(parent)


# ---------------------------------------------------------------- awakened glow overlay (night 01, block F)
## What the screen shows for a linear HDR colour: clamp to 1.0 per channel, then sRGB.
func _display(v: Vector3) -> Vector3i:
	var out: Array[int] = []
	for c: float in [v.x, v.y, v.z]:
		out.append(int(roundf(pow(clampf(c, 0.0, 1.0), 1.0 / 2.2) * 255.0)))
	return Vector3i(out[0], out[1], out[2])


func _shader_vec3(code: String, uniform_name: String) -> Vector3:
	var re: RegEx = RegEx.new()
	re.compile("uniform vec3 " + uniform_name + " = vec3\\(([0-9.]+), ([0-9.]+), ([0-9.]+)\\)")
	var m: RegExMatch = re.search(code)
	assert_object(m).is_not_null()
	return Vector3(float(m.get_string(1)), float(m.get_string(2)), float(m.get_string(3)))


func test_awakened_draws_a_glow_overlay_in_the_same_cell_and_hides_when_normal() -> void:
	var hero: Hero = _arena()
	var vis: HeroVisual = hero.visual
	assert_object(vis.glow_overlay).is_not_null()
	assert_bool(vis.glow_overlay.visible).is_false()
	vis.awakened = true
	await _step(2)
	assert_bool(vis.glow_overlay.visible).is_true()
	assert_str(String(vis.glow_overlay.animation)).is_equal(String(vis.sprite.animation))
	assert_int(vis.glow_overlay.frame).is_equal(vis.sprite.frame)
	assert_vector(vis.glow_overlay.offset).is_equal(vis.sprite.offset)
	assert_bool(vis.glow_overlay.flip_h == vis.sprite.flip_h).is_true()
	assert_vector(vis.glow_overlay.scale).is_equal(Vector2.ONE)
	assert_float(vis.glow_overlay.rotation).is_equal(0.0)
	assert_float(vis.glow_overlay.self_modulate.r).is_equal(HeroVisual.HERO_GLOW_CAP)
	# a drawing change on the body moves the overlay with it (the Ferrum slash, mirrored)
	hero.facing = -1
	vis.show_drawing(&"slash_1", 3)
	assert_str(String(vis.glow_overlay.animation)).is_equal("slash_1")
	assert_int(vis.glow_overlay.frame).is_equal(3)
	assert_bool(vis.glow_overlay.flip_h).is_true()
	vis.release_drawing()
	vis.awakened = false
	assert_bool(vis.glow_overlay.visible).is_false()


func test_the_glow_levels_fit_under_the_ceiling_the_item_colour_allows() -> void:
	# A canvas_item shader cannot write above texture x modulate x self_modulate (measured with a probe scene), so every level
	# must stay below (id x 20 / 255) x cap for the pixels it is written on, or the glow silently clamps.
	var code: String = FileAccess.get_file_as_string("res://game/actors/hero_glow.gdshader")
	var cap: float = HeroVisual.HERO_GLOW_CAP
	var limits: Dictionary[String, float] = {
		"hair_light": 5.0, "hair_mid": 5.0, "hair_dark": 5.0, "streak_hdr": 8.0, "eye_gold": 6.0, "shine_hdr": 8.0,
	}
	for k: String in limits.keys():
		var v: Vector3 = _shader_vec3(code, k)
		var ceiling: float = limits[k] * 20.0 / 255.0 * _lin(cap)
		assert_float(maxf(v.x, maxf(v.y, v.z))).is_less_equal(ceiling)
	# the HDR ones really are above 1.0 (hair light, streak, shine); the faint eye a little above, the shaded hair about 1
	# review round 1: the colours AFTER the display clips at 1.0 (sRGB of the clamped linear value). The lit hair is a warm white
	# that is not a pure #ffffff block, the shaded tones step down, and the streak is Ichor gold (G and B under 1.0 so it
	# does not clip to white) at least 40 levels away from the hair on some channel.
	var hair_l: Vector3 = _shader_vec3(code, "hair_light")
	var hair_m: Vector3 = _shader_vec3(code, "hair_mid")
	var hair_d: Vector3 = _shader_vec3(code, "hair_dark")
	var streak: Vector3 = _shader_vec3(code, "streak_hdr")
	assert_float(hair_l.x).is_greater(1.0)  # still catches the glow
	assert_float(hair_l.x).is_less_equal(1.7)
	assert_float(hair_l.z).is_less(1.0)  # not a pure white block on screen
	assert_float(hair_m.x).is_less_equal(1.0)
	assert_float(streak.x).is_greater(2.0)
	assert_float(streak.y).is_less_equal(1.0)
	assert_float(streak.z).is_less_equal(1.0)
	assert_float(_shader_vec3(code, "eye_gold").x).is_greater(1.0)
	var lit: Vector3i = _display(hair_l)
	var mid: Vector3i = _display(hair_m)
	var dark: Vector3i = _display(hair_d)
	var gold: Vector3i = _display(streak)
	assert_int(lit.x - mid.x).is_greater_equal(10)  # three readable hair steps
	assert_int(mid.x - dark.x).is_greater_equal(30)
	assert_int(maxi(absi(gold.x - lit.x), maxi(absi(gold.y - lit.y), absi(gold.z - lit.z)))).is_greater_equal(40)
	assert_int(gold.x).is_equal(255)  # Ichor ramp #ffd531: red full, green 190-235, blue 20-90
	assert_int(gold.y).is_between(190, 235)
	assert_int(gold.z).is_between(20, 90)
	var ichor: String = FileAccess.get_file_as_string("res://game/shaders/ichor_glow.gdshader")
	var re: RegEx = RegEx.new()
	re.compile("uniform float (glow_low|glow_mid|glow_high) = ([0-9.]+)")
	var levels: int = 0
	for m: RegExMatch in re.search_all(ichor):
		levels += 1
		assert_float(float(m.get_string(2))).is_less_equal(_lin(HeroVisual.HDR_CAP))  # the gold tone's red is 1.0, so x level <= cap (linear)
		assert_float(float(m.get_string(2))).is_greater_equal(20.0)  # review round 2: a 1 px line needs about 20+ linear to glow at all
		assert_float(float(m.get_string(2))).is_greater(1.0)
	assert_int(levels).is_equal(3)
	# review round 2: the streak needs the same kind of energy (a 4 px source): 100+ linear, under its ceiling (checked above)
	assert_float(streak.x).is_greater_equal(100.0)


## The self_modulate ceiling is an sRGB-style colour: in the hdr_2d canvas it arrives linear (measured with tools/bake_glow_probe.gd,
## where a ColorRect of 2.0 reads back as 4.95), so a cap of 8 allows about 130 linear on a texture value of 1.0.
func _lin(c: float) -> float:
	return pow((c + 0.055) / 1.055, 2.4)


## Review round 1 fix 1: the rig draws lunges and dashes shifted left inside the cell; the figure is moved back so the feet do not
## jump in world space (a foot step between drawings is only the lunge speed the hero really has).
func test_attack_drawings_keep_the_feet_planted_in_world_space() -> void:
	var hero: Hero = _arena()
	var vis: HeroVisual = hero.visual
	hero.global_position = Vector2(300.0, FLOOR_Y)
	for anim: StringName in FERRUM_ANIMS:
		var n: int = vis.sprite.sprite_frames.get_frame_count(anim)
		var worst: float = 0.0
		var prev: float = NAN
		for i: int in n:
			vis.show_drawing(anim, i)
			# day 01: every Ferrum drawing is drawn in place (no rig shift), so the game moves no drawing back
			assert_float(vis._comp_x).override_failure_message("%s drawing %d: comp_x %.1f" % [anim, i, vis._comp_x]).is_equal(0.0)
			var fx: float = vis.socket(&"feet").x
			if not is_nan(prev):
				worst = maxf(worst, absf(fx - prev))
			prev = fx
			assert_float(absf(fx - 300.0)).override_failure_message("%s drawing %d: feet %.1f px from the hero" % [anim, i, fx - 300.0]).is_less_equal(8.0)
		# ground moves keep the feet planted (rig leg IK, day 01: about 0 px); the air moves tuck and kick the legs on purpose
		var limit: float = 1.0 if anim in [&"slash_1", &"slash_2", &"slash_3", &"up_slash"] else (3.5 if anim == &"parry_ferrum" else 8.0)
		assert_float(worst).override_failure_message("%s: feet step %.1f px between drawings" % [anim, worst]).is_less_equal(limit)
	# the sprite follows: mirrored by facing, weapon and glow sprites too
	vis.show_drawing(&"slash_3", 4)
	var off_r: float = vis.sprite.offset.x
	assert_float(vis.weapon_sprite.offset.x).is_equal(off_r)
	hero.facing = -1
	vis.show_drawing(&"slash_3", 4)
	assert_float(vis.sprite.offset.x).is_equal(-off_r)
	assert_float(vis.weapon_sprite.offset.x).is_equal(-off_r)
	vis.release_drawing()
	hero.facing = 1
	assert_float(vis._comp_x).is_equal(0.0)  # locomotion is not compensated


## Review round 1 fix 2: a pogo bounce ends the swing before its strike and stab were drawn; the stab shows after the hit.
func test_pogo_bounce_still_shows_the_strike_and_the_stab() -> void:
	var hero: Hero = _arena()
	var vis: HeroVisual = hero.visual
	vis.show_drawing(&"pogo_slash", 0)
	Events.hero_pogo.emit(hero.global_position)  # what Hero.bounce() does
	vis.release_drawing()
	assert_bool(vis.is_holding_drawing()).is_true()
	var seen: Array[int] = []
	for t: int in 8:
		seen.append(vis.sprite.frame if vis.is_holding_drawing() else -1)
		vis.update_locomotion()
	assert_array(seen).is_equal([1, 1, 2, 2, 2, -1, -1, -1])
	assert_bool(vis.weapon_visible()).is_false()
	# a bounce after the stab was already drawn, or no bounce at all, releases at once
	vis.show_drawing(&"pogo_slash", 2)
	Events.hero_pogo.emit(hero.global_position)
	vis.release_drawing()
	assert_bool(vis.is_holding_drawing()).is_false()
	vis.show_drawing(&"pogo_slash", 0)
	vis.release_drawing()
	assert_bool(vis.is_holding_drawing()).is_false()


## Review round 2 item 9: in the real game Hero.set_state releases the drawing BEFORE Events.hero_pogo fires (a capture showed
## tick 5 jump straight to takeoff). The upward bounce speed already on the body must count as the hit.
func test_pogo_stab_still_plays_when_the_release_comes_before_the_pogo_signal() -> void:
	var hero: Hero = _arena()
	var vis: HeroVisual = hero.visual
	vis.show_drawing(&"pogo_slash", 0)
	hero.velocity.y = -335.0  # Hero.bounce sets this first
	vis.release_drawing()  # set_state(air) releases before the signal
	assert_bool(vis.is_holding_drawing()).is_true()
	var seen: Array[int] = []
	for t: int in 6:
		seen.append(vis.sprite.frame if vis.is_holding_drawing() else -1)
		vis.update_locomotion()
	assert_array(seen).is_equal([1, 1, 2, 2, 2, -1])
	# a knockback (up 120 px/s) or a plain release without any bounce does not hold the stab
	# the real bounce releases twice in one tick (move exit, then end_attack): the stab must survive the second call
	hero.velocity.y = -335.0
	vis.show_drawing(&"pogo_slash", 0)
	vis.release_drawing()
	vis.release_drawing()
	assert_bool(vis.is_holding_drawing()).is_true()
	vis.update_locomotion()
	vis._pogo_hold_start = -1  # the unit test does not advance physics frames: pretend this release comes on a later one
	vis.release_drawing()  # a later release (hurt, dash) does end it
	assert_bool(vis.is_holding_drawing()).is_false()
	hero.velocity.y = -120.0
	vis.show_drawing(&"pogo_slash", 0)
	vis.release_drawing()
	assert_bool(vis.is_holding_drawing()).is_false()
	hero.velocity.y = 0.0
