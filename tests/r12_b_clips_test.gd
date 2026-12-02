extends GdUnitTestSuite
## Run 12 lane B: the new move drawings. Data first (every clip has its strip, whole-pixel alpha, the keys its layer needs), then the real hero: a move state plays its clip,
## a bow held on the move runs under the aim and back-pedals when he moves backward. Motion is judged by GG; this only pins that the drawings are wired.

const CLIP_DIR: String = "res://data/anim/hero_pl/"
const STRIP_DIR: String = "res://assets/approved/hero_pl/"
const FLOOR_Y: float = MoveKit.FLOOR_Y
const MOVE_CLIPS: Array[String] = ["wall_slide", "wall_jump", "wall_cling", "grapple_hang_wall", "grapple_hang_ledge", "sprint", "float"]
const AIM_CLIPS: Array[String] = ["bow_run_aim_fwd", "bow_run_aim_back", "magic_run_aim_fwd", "magic_run_aim_back"]

var _hero: Hero


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false


func after_test() -> void:
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	HeroHud.enabled = true
	F2Tunables.end_test()


func _json(clip: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(CLIP_DIR + clip + ".json")) as Dictionary


func _spawn(y_off: float) -> HeroPLVisual:
	F2Tunables.set_value(&"hero_body_new", true)
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y - y_off), "crisp")
	return _hero.visual as HeroPLVisual


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func test_every_new_clip_has_a_strip_with_hard_alpha_and_a_body_on_every_drawing() -> void:
	var bad: Array[String] = []
	var all: Array[String] = MOVE_CLIPS.duplicate()
	all.append_array(AIM_CLIPS)
	all.append_array(["bow_parry", "dash_slash"])
	for c: String in all:
		var js: Dictionary = _json(c)
		var tex: Texture2D = load(STRIP_DIR + c + ".png") as Texture2D
		if tex == null:
			bad.append("%s: no strip" % c)
			continue
		var cw: int = int((js["cell"] as Array)[0])
		var n: int = (js["holds"] as Array).size()
		if tex.get_width() != cw * n:
			bad.append("%s: strip %d wide for %d drawings of %d" % [c, tex.get_width(), n, cw])
			continue
		var img: Image = tex.get_image()
		for i: int in n:
			var solid: int = 0
			for y: int in img.get_height():
				for x: int in cw:
					var a: float = img.get_pixel(i * cw + x, y).a
					if a != 0.0 and a != 1.0:
						bad.append("%s drawing %d: alpha %f" % [c, i, a])
					if a == 1.0:
						solid += 1
			if solid < 300:
				bad.append("%s drawing %d: %d solid pixels" % [c, i, solid])
	assert_array(bad.slice(0, 8)).override_failure_message(str(bad.slice(0, 8))).is_empty()


func test_the_layers_each_clip_needs_are_there() -> void:
	for c: String in ["grapple_hang_wall", "grapple_hang_ledge"]:
		assert_int((_json(c)["grip"] as Array).size()).is_equal((_json(c)["holds"] as Array).size())
	for c: String in ["sprint", "bow_run_aim_fwd", "bow_run_aim_back", "magic_run_aim_fwd", "magic_run_aim_back"]:
		assert_int((_json(c)["stride"] as Array).size()).is_equal((_json(c)["holds"] as Array).size())
	for c: String in ["bow_run_aim_fwd", "bow_run_aim_back", "bow_parry"]:
		assert_int((_json(c)["bow"] as Array).size()).is_equal((_json(c)["holds"] as Array).size())
	var ds: Dictionary = _json("dash_slash")
	assert_int((ds["holds"] as Array).size()).override_failure_message("lane C's drawing_map names 4 drawings").is_equal(4)
	assert_int((ds["sword"] as Array).size()).is_equal(4)


func test_a_move_state_plays_its_drawing_and_off_goes_back() -> void:
	var v: HeroPLVisual = _spawn(120.0)
	await _wait(2)
	Events.hero_move_state.emit(&"float")
	if _hero.get(&"move_state") != null:
		_hero.set(&"move_state", &"float")
	assert_str(String(v.call(&"_pick_pl"))).is_equal("float")
	F2Tunables.set_value(&"r12b_moves", false)
	assert_str(String(v.call(&"_pick_pl"))).is_not_equal("float")


func test_the_bow_held_on_the_move_runs_and_back_pedals() -> void:
	var v: HeroPLVisual = _spawn(0.0)
	await _wait(4)
	assert_bool(_hero.is_on_floor()).is_true()
	v.call(&"show_drawing", &"bow_draw", 2)
	_hero.velocity.x = 240.0 * float(_hero.facing)
	assert_str(String(v.call(&"_r12_aim_clip", &"bow_draw", 2))).is_equal("bow_run_aim_fwd")
	_hero.velocity.x = -240.0 * float(_hero.facing)
	assert_str(String(v.call(&"_r12_aim_clip", &"bow_draw", 2))).is_equal("bow_run_aim_back")
	assert_str(String(v.call(&"_r12_aim_clip", &"magic_cast_r_run", 3))).is_equal("magic_run_aim_back")
	_hero.velocity.x = 240.0 * float(_hero.facing)
	assert_str(String(v.call(&"_r12_aim_clip", &"magic_cast_r_run", 3))).override_failure_message("a running cast keeps its own running drawing going forward").is_equal("")
	_hero.velocity.x = 0.0
	assert_str(String(v.call(&"_r12_aim_clip", &"bow_draw", 2))).override_failure_message("standing keeps the standing drawing").is_equal("")


## The real hero at the real sprint speed: inside one step the planted boot stays on the floor (what the eye reads as "legs follow distance").
func test_the_sprint_boot_stays_planted_in_game() -> void:
	var v: HeroPLVisual = _spawn(0.0)
	await _wait(30)
	var js: Dictionary = _json("sprint")
	var feet: Array = js["feet_x"] as Array
	var stance: Array = js["stance"] as Array
	var half: float = float((js["cell"] as Array)[0]) * 0.5
	Input.action_press(&"move_right")
	await _wait(80)
	var prev_x: float = NAN
	var prev_s: int = -1
	var total: float = 0.0
	var worst: float = 0.0
	var n: int = 0
	for t: int in 90:
		await _wait(1)
		if v.legs == null or not v.legs.visible or v.legs.animation != &"sprint":
			prev_x = NAN
			continue
		var k: int = v.legs.frame
		var world: float = _hero.global_position.x + v.legs.offset.x - half + float(feet[k])
		if not is_nan(prev_x) and int(stance[k]) == prev_s:
			var d: float = absf(world - prev_x)
			total += d
			worst = maxf(worst, d)
			n += 1
		prev_x = world
		prev_s = int(stance[k])
	Input.action_release(&"move_right")
	print("R12B FOOT SLIDE sprint in game: mean %.2f worst %.2f px/tick over %d ticks" % [total / maxf(1.0, float(n)), worst, n])
	assert_int(n).override_failure_message("the sprint never played").is_greater(20)
	assert_float(total / float(n)).is_less_equal(1.5)
	assert_float(worst).override_failure_message("worst boot slide %.2f px/tick" % worst).is_less_equal(3.0)


## Letting go of a sprint plays the skid (the clip table only looked for the run before).
func test_letting_go_of_a_sprint_skids() -> void:
	var v: HeroPLVisual = _spawn(0.0)
	await _wait(30)
	Input.action_press(&"move_right")
	await _wait(80)
	assert_str(String(v.get(&"_shown_clip"))).override_failure_message("not sprinting yet").is_equal("sprint")
	Input.action_release(&"move_right")
	var seen: Array[String] = []
	for t: int in 25:
		await _wait(1)
		var c: String = String(v.get(&"_shown_clip"))
		if seen.is_empty() or seen[seen.size() - 1] != c:
			seen.append(c)
	print("R12B after a sprint: %s" % str(seen))
	assert_bool(seen.has("skid")).override_failure_message("clips: %s" % str(seen)).is_true()


## The real wall: he slides with the wall behind him, on the wall clip, through lane A's own state.
func test_a_real_wall_slide_plays_its_drawing_with_his_back_to_the_wall() -> void:
	var v: HeroPLVisual = _spawn(220.0)
	_hero.global_position = Vector2(20, FLOOR_Y - 220)
	MoveKit.box(_hero.get_parent(), Rect2(40, FLOOR_Y - 400, 64, 400))
	Input.action_press(&"move_right")
	await _wait(30)
	Input.action_release(&"move_right")
	Input.action_press(&"move_right")
	await _wait(6)
	var clip: String = String(v.get(&"_shown_clip"))
	var flip: bool = v.sprite.flip_h
	Input.action_release(&"move_right")
	assert_str(clip).is_equal("wall_slide")
	assert_bool(flip).override_failure_message("the wall is on his right: he faces left").is_true()


## On a hang the rope leaves the raised fist, not the hip.
func test_the_rope_leaves_the_raised_fist_on_a_hang() -> void:
	var v: HeroPLVisual = _spawn(120.0)
	await _wait(2)
	v.sprite.animation = &"grapple_hang_ledge"
	v.sprite.frame = 0
	var hand: Vector2 = v.socket(&"hand_r") - _hero.global_position
	var grip: Array = (_json("grapple_hang_ledge")["grip"] as Array)[0] as Array
	assert_float(hand.y).is_less_equal(float(grip[1]) + 30.0)
	assert_float(hand.y).override_failure_message("the hand is at %s" % str(hand)).is_less(-20.0)


## The back-pedal at full run speed, in the real game: moving left, aiming right with the bow held. Printed for the report; the legs take short steps at run speed.
func test_the_back_pedal_is_measured_in_game() -> void:
	var v: HeroPLVisual = _spawn(0.0)
	await _wait(10)
	_hero.global_position.x = 300.0
	_hero.combat.select_weapon(&"sagitta")
	await _wait(2)
	_hero.input.mouse_override = _hero.global_position + Vector2(400.0, -30.0)
	Input.action_press(&"move_left")
	await _wait(20)
	_hero.input.mouse_override = _hero.global_position + Vector2(400.0, -30.0)
	Input.action_press(&"attack_a")
	var prev: float = NAN
	var same: Array[float] = []
	var seen: Dictionary = {}
	for t: int in 45:
		await _wait(1)
		_hero.input.mouse_override = _hero.global_position + Vector2(400.0, -30.0)
		var spr: AnimatedSprite2D = v.sprite
		seen[String(spr.animation)] = true
		if String(spr.animation) != "bow_run_aim_back":
			prev = NAN
			continue
		var c: Dictionary = _json("bow_run_aim_back")
		var flip: float = -1.0 if spr.flip_h else 1.0
		var bx: float = v._plant_boot_x(spr.animation, spr.frame)
		var wx: float = spr.global_position.x + spr.offset.x + flip * (bx - float((c["cell"] as Array)[0]) * 0.5)
		if not is_nan(prev) and absf(wx - prev) < 7.0:
			same.append(absf(wx - prev))
		prev = wx
	Input.action_release(&"attack_a")
	Input.action_release(&"move_left")
	_hero.input.mouse_override = null
	var mean: float = 0.0
	for d: float in same:
		mean += d
	mean /= maxf(1.0, float(same.size()))
	print("R12B BACK-PEDAL in game: clips %s, slide mean %.2f over %d pairs" % [str(seen.keys()), mean, same.size()])
	assert_bool(seen.has("bow_run_aim_back")).override_failure_message("clips: %s" % str(seen.keys())).is_true()
	assert_int(same.size()).override_failure_message("too few planted pairs to judge").is_greater(10)
	assert_float(mean).override_failure_message("back-pedal slide %.2f px/tick (limit 1.5)" % mean).is_less_equal(1.5)
