extends GdUnitTestSuite
## Run 06 lane A, session 3: the sword in the aimed directions (A2) and the distance-driven run start (A1).
##  - the new sword drawings (up-forward for hit 1 / hit 2 / the air hit, down-forward in the air, the pogo straight down) are lint clean, visible, and have exactly the
##    drawings and holds of the clip they stand for (so a move's drawing_map works unchanged),
##  - the mouse at the press picks them (45 degrees up: the up-forward drawings, 45 degrees down in the air: the down-forward ones, the pogo: straight down), the legs keep the
##    locomotion layer under the upper swings, F2 BODY > SWORD DIRECTIONS OLD gives the Run 05 drawings back,
##  - the run start follows the ground covered (F2 RUN BY DISTANCE): its planted boot slides far less than in the time-driven start, and it hands over to the run.

const FLOOR_Y: float = MoveKit.FLOOR_Y
const ACTIONS: Array[StringName] = [&"jump", &"move_right", &"move_left", &"move_up", &"move_down", &"attack_a", &"attack_b", &"dash", &"parry"]
const VARIANTS: Dictionary = {
	"sword_hit1_upfwd": "sword_hit1", "sword_hit2_upfwd": "sword_hit2", "sword_air_upfwd": "sword_air", "sword_air_downfwd": "sword_air", "sword_down_down": "sword_down",
}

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


func _new_body(y_off: float = 30.0) -> void:
	Hero.body_new()
	F2Tunables.set_value(&"hero_body_new", true)
	F2Tunables.set_value(&"r7a_attack_body", false)  # Run 07 A: these tests pin the Run 06 upper / legs split, which is F2 BODY > ATTACK BODY = OLD now
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y - y_off), "crisp")
	_hero.combat.set_slot(&"a", &"ferrum")


func _pl() -> HeroPLVisual:
	return _hero.visual as HeroPLVisual


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _move_id() -> String:
	return String(_hero.combat.runner.data.id) if _hero.combat.runner.running and _hero.combat.runner.data != null else ""


func _aim(deg: float) -> void:
	var chest: Vector2 = _hero.global_position + Vector2(0.0, -28.0)
	_hero.input.mouse_override = chest + Vector2(cos(deg_to_rad(deg)) * float(_hero.facing), -sin(deg_to_rad(deg))) * 120.0


func _shown() -> String:
	return String(_pl().sprite.animation)


func test_variant_drawings_are_lint_clean_visible_and_match_their_base() -> void:
	var pal: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://art/palette.json"))
	var master: Dictionary = {}
	for m: Variant in ((pal as Dictionary)["master"] as Array):
		var c: Color = Color.html(String((m as Dictionary)["hex"]))
		master[c.to_rgba32() | 0xFF] = true
	var bad: Array[String] = []
	var fewest: int = 99999
	var total: int = 0
	for clip: String in VARIANTS.keys():
		var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/anim/hero_pl/%s.json" % clip)) as Dictionary
		var base: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/anim/hero_pl/%s.json" % String(VARIANTS[clip]))) as Dictionary
		assert_array(info["holds"] as Array).override_failure_message("%s holds differ from %s" % [clip, VARIANTS[clip]]).is_equal(base["holds"] as Array)
		var img: Image = (load("res://assets/approved/hero_pl/%s.png" % clip) as Texture2D).get_image()
		var cw: int = int((info["cell"] as Array)[0])
		var n: int = img.get_width() / cw
		assert_int(n).override_failure_message("%s has %d drawings, %s has %d" % [clip, n, VARIANTS[clip], (base["holds"] as Array).size()]).is_equal((base["holds"] as Array).size())
		for i: int in n:
			var opaque: int = 0
			for y: int in img.get_height():
				for x: int in cw:
					var c: Color = img.get_pixel(i * cw + x, y)
					if c.a > 0.0 and c.a < 1.0:
						bad.append("%s drawing %d translucent pixel" % [clip, i])
					if c.a >= 1.0:
						opaque += 1
						if not master.has(c.to_rgba32() | 0xFF):
							bad.append("%s drawing %d colour %s not in the master palette" % [clip, i, c.to_html(false)])
			fewest = mini(fewest, opaque)
			total += 1
	assert_array(bad.slice(0, 8)).override_failure_message(str(bad.slice(0, 8))).is_empty()
	assert_int(fewest).override_failure_message("a drawing with only %d pixels" % fewest).is_greater(300)
	print("R6 A4 variant drawings: %d, fewest opaque pixels %d, 0 translucent, all in the master palette" % [total, fewest])


func test_mouse_up_forward_picks_the_up_forward_drawings_on_the_ground_and_keeps_the_legs() -> void:
	_new_body()
	await _wait(30)
	var seen: Dictionary = {}
	for deg: float in [0.0, 45.0]:
		_aim(deg)
		Input.action_press(&"attack_a")
		var names: Array[String] = []
		for t: int in 70:  # a held press chains hit 1 -> hit 2 -> hit 3
			await _wait(1)
			var s: String = _shown()
			if not names.has(s):
				names.append(s)
			if _pl().layers_on() and s.begins_with("U_sword"):
				assert_bool(_pl().legs.visible).override_failure_message("legs layer hidden under %s" % s).is_true()
		Input.action_release(&"attack_a")
		seen[deg] = names
		await _wait(60)
	var fwd: Array = seen[0.0] as Array
	var up: Array = seen[45.0] as Array
	assert_bool(fwd.has("U_sword_hit1") and fwd.has("U_sword_hit2")).override_failure_message("forward: %s" % str(fwd)).is_true()
	assert_bool(not fwd.has("U_sword_hit1_upfwd")).is_true()
	assert_bool(up.has("U_sword_hit1_upfwd") and up.has("U_sword_hit2_upfwd")).override_failure_message("45 degrees up: %s" % str(up)).is_true()
	print("R6 A4 sword on the ground: forward %s | mouse 45 up %s" % [str(fwd), str(up)])


func test_air_hits_aimed_up_forward_and_down_forward_and_the_pogo_straight_down() -> void:
	_new_body(500.0)
	await _wait(6)
	var got: Dictionary = {}
	for deg: float in [45.0, -45.0]:
		if _hero.is_on_floor():
			break
		_aim(deg)
		Input.action_press(&"attack_a")
		await _wait(8)
		got[deg] = _shown()
		assert_bool(_pl().legs.visible).override_failure_message("legs layer hidden under the air hit at %d" % int(deg)).is_true()
		Input.action_release(&"attack_a")
		await _wait(30)
	assert_str(String(got.get(45.0, ""))).is_equal("U_sword_air_upfwd")
	assert_str(String(got.get(-45.0, ""))).is_equal("U_sword_air_downfwd")
	# the pogo / slam: the down key + attack in the air shows the blade straight down
	_hero.global_position = Vector2(0, FLOOR_Y - 500.0)
	_hero.velocity = Vector2.ZERO
	_hero.input.mouse_override = null
	await _wait(4)
	Input.action_press(&"move_down")
	Input.action_press(&"attack_a")
	var pogo: String = ""
	for t: int in 12:
		await _wait(1)
		if _move_id().begins_with("ferrum_pogo"):
			pogo = _shown()
			break
	Input.action_release(&"move_down")
	Input.action_release(&"attack_a")
	assert_str(pogo).override_failure_message("pogo shows '%s' (move %s)" % [pogo, _move_id()]).is_equal("sword_down_down")
	print("R6 A4 air: mouse 45 up %s, 45 down %s, pogo %s" % [got.get(45.0), got.get(-45.0), pogo])


func test_sword_directions_old_gives_the_run_05_drawings() -> void:
	F2Tunables.set_value(&"r6a_sword_dirs", false)
	_new_body()
	await _wait(30)
	_aim(45.0)
	Input.action_press(&"attack_a")
	await _wait(14)
	var s: String = _shown()
	Input.action_release(&"attack_a")
	assert_bool(s == "U_sword_hit1" or s == "U_sword_hit2").override_failure_message("OLD shows %s (never an _upfwd drawing)" % s).is_true()


## The planted boot (rear foot of the stance, x from the strip JSON) in world x per tick, drawings 3, 4, 5 of the run start (one boot slides back across them).
func _start_slide(dist_driven: bool) -> Dictionary:
	F2Tunables.set_value(&"r6a_run_dist", dist_driven)
	F2Tunables.set_value(&"r6a_foot_lock", dist_driven)
	_new_body()
	await _wait(30)
	var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/anim/hero_pl/run_start.json")) as Dictionary
	var feet: Array = info["feet_x"] as Array
	var cell_w: int = int((info["cell"] as Array)[0])
	var x0: float = _hero.global_position.x
	Input.action_press(&"move_right")
	var prev: float = NAN
	var worst: float = 0.0
	var total: float = 0.0
	var n: int = 0
	var start_ticks: int = 0
	var first_run: int = -1
	var dist_start: float = 0.0
	var frames: Array[int] = []
	var pl: HeroPLVisual = _pl()
	for t: int in 60:
		await _wait(1)
		var clip: String = _shown().trim_prefix("U_")
		if clip != "run_start":
			if first_run < 0 and clip == "run":
				first_run = pl.legs.frame if pl.legs.visible else pl.sprite.frame
				dist_start = _hero.global_position.x - x0
			prev = NAN
			continue
		start_ticks += 1
		var spr: AnimatedSprite2D = pl.legs if (pl.legs.visible and pl.legs.animation == &"run_start") else pl.sprite
		var k: int = spr.frame
		frames.append(k)
		if k < 3 or k > 5:
			prev = NAN
			continue
		var fx: float = float(feet[k])
		var lx: float = (float(cell_w) - 1.0 - fx) if spr.flip_h else fx
		var wx: float = spr.global_position.x + spr.offset.x - float(cell_w) * 0.5 + lx
		if not is_nan(prev):
			var s: float = absf(wx - prev)
			worst = maxf(worst, s)
			total += s
			n += 1
		prev = wx
	Input.action_release(&"move_right")
	MoveKit.drop(_hero)
	_hero = null
	return {"worst": worst, "mean": total / maxf(float(n), 1.0), "n": n, "ticks": start_ticks, "first_run": first_run, "dist": dist_start, "frames": frames}


func test_run_start_by_distance_slides_less_and_hands_over_to_the_run() -> void:
	# Run 10 A: with TRANSITION EASE on (the default) the run start hands over at full speed after 3 ticks (lane B's real-time probe), so the
	# distance-driven start this test measures is the behaviour of the F2 OFF row: pinned there.
	F2Tunables.set_value(&"r10a_ease", false)
	var old: Dictionary = await _start_slide(false)
	var nu: Dictionary = await _start_slide(true)
	print("R6 A4 run start planted boot (drawings 3-5), px per tick: OLD by time worst %.2f mean %.2f over %d ticks (%d ticks of start) | NEW by distance worst %.2f mean %.2f over %d ticks (%d ticks of start), run carries on from drawing %d after %.0f px; frames %s" % [
		float(old["worst"]), float(old["mean"]), int(old["n"]), int(old["ticks"]), float(nu["worst"]), float(nu["mean"]), int(nu["n"]), int(nu["ticks"]), int(nu["first_run"]), float(nu["dist"]), str(nu["frames"])])
	assert_int(int(nu["ticks"])).override_failure_message("the distance-driven start played %d ticks" % int(nu["ticks"])).is_between(6, 30)
	assert_int(int(nu["n"])).override_failure_message("the planted-boot drawings 3-5 were on screen for %d ticks" % int(nu["n"])).is_greater(2)
	assert_float(float(nu["mean"])).override_failure_message("mean planted-boot slide %.2f px/tick (target under 1)" % float(nu["mean"])).is_less(1.0)
	assert_float(float(nu["mean"])).is_less(float(old["mean"]))
	assert_int(int(nu["first_run"])).override_failure_message("the run began on drawing %d, not 3" % int(nu["first_run"])).is_equal(3)


func _tap(action: StringName, ticks: int = 3) -> void:
	Input.action_press(action)
	await _wait(ticks)
	Input.action_release(action)


func test_parry_has_its_own_drawings_and_plants_him_and_the_dash_slash_shows_a_lunge() -> void:
	for weapon: StringName in [&"ferrum", &"arcanum"]:
		_new_body()
		F2Tunables.set_value(&"r6a_parry_plant", true)  # Run 06 main: the plant is behind F2 PARRY PLANTS HIM (default OFF: GG's momentum rule)
		_hero.combat.set_slot(&"a", weapon)
		await _wait(30)
		Input.action_press(&"move_right")
		await _wait(30)
		var v0: float = absf(_hero.velocity.x)
		Input.action_press(&"parry")
		var shown: Array[String] = []
		var speeds: Array[float] = []
		for t: int in 14:
			await _wait(1)
			shown.append(_shown())
			speeds.append(absf(_hero.velocity.x))
		Input.action_release(&"parry")
		Input.action_release(&"move_right")
		var want: String = "parry_ferrum_r11" if weapon == &"ferrum" else "parry_arcanum"  # Run 11 A6: the new sword guard drawings
		assert_bool(shown.has(want)).override_failure_message("%s parry shows %s" % [weapon, str(shown)]).is_true()
		assert_float(speeds[8]).override_failure_message("%s parry: speed %.0f from %.0f on tick 9, he must be planted" % [weapon, speeds[8], v0]).is_less(1.0)
		print("R6 A4 %s parry: drawing %s, speed %.0f -> %s px/s over ticks 1/3/6/9/12" % [weapon, want, v0, str([speeds[0], speeds[2], speeds[5], speeds[8], speeds[11]])])
		MoveKit.drop(_hero)
		_hero = null
	# F2 OFF: no parry drawing, no plant
	F2Tunables.set_value(&"r6a_parry", false)
	_new_body()
	await _wait(30)
	Input.action_press(&"move_right")
	await _wait(30)
	Input.action_press(&"parry")
	var off_shown: Array[String] = []
	for t: int in 10:
		await _wait(1)
		off_shown.append(_shown())
	Input.action_release(&"parry")
	Input.action_release(&"move_right")
	assert_bool(not off_shown.has("parry_ferrum") and not off_shown.has("parry_ferrum_r11")).override_failure_message("OLD still shows %s" % str(off_shown)).is_true()


func test_the_right_click_dash_slash_shows_its_lunge_drawings() -> void:
	_new_body()
	await _wait(30)
	await _tap(&"attack_b")
	var shown: Array[String] = []
	for t: int in 24:
		await _wait(1)
		if _move_id() == "ferrum_dash_slash":
			shown.append(_shown())
	assert_bool(shown.size() > 10).override_failure_message("dash slash ran %d ticks (move %s)" % [shown.size(), _move_id()]).is_true()
	assert_bool(shown.has("dash_slash")).override_failure_message("drawings shown: %s" % str(shown.slice(0, 6))).is_true()


func test_the_air_dash_flies_flat_and_old_gives_the_lunge() -> void:
	for new_body: bool in [true, false]:
		F2Tunables.set_value(&"r6a_dashair", new_body)
		_new_body(300.0)
		await _wait(6)
		Input.action_press(&"move_right")
		Input.action_press(&"dash")
		await _wait(3)
		Input.action_release(&"dash")
		var shown: Array[String] = []
		for t: int in 14:
			await _wait(1)
			if _hero.state == &"dash":
				shown.append(_shown())
		Input.action_release(&"move_right")
		assert_bool(shown.size() > 3).override_failure_message("no air dash happened (state %s)" % str(_hero.state)).is_true()
		if new_body:
			assert_bool(shown.has("dash_air") and not shown.has("dash")).override_failure_message("air dash shows %s" % str(shown.slice(0, 6))).is_true()
			var pl: HeroPLVisual = _pl()
			assert_bool(pl.sprite.sprite_frames.get_frame_count(&"dash_air") == 4).is_true()
		else:
			assert_bool(shown.has("dash") and not shown.has("dash_air")).override_failure_message("OLD air dash shows %s" % str(shown.slice(0, 6))).is_true()
		MoveKit.drop(_hero)
		_hero = null
