extends GdUnitTestSuite
## Run 05 lane A (the PixelLab body, F2 BODY > HERO BODY NEW): the clips, the twin attack data and the visual, measured on the real hero.
##  - the strips and JSON are on disk, every pixel is 0 or 255 alpha and inside the 48-colour master palette
##  - ferrum_slash_1_pl is the twin of ferrum_slash_1: its holds sum to startup + active + recovery, the arc starts on the smear drawing,
##    the whoosh is on that frame and the hit on the contact frame
##  - with the switch ON the hero wears HeroPLVisual (PixelLab drawings only), idle and run show their own clips, the air holds a flight drawing,
##    and a sword swing shows the drawing the holds say on every tick, from idle and from a run
##  - with the switch OFF (the default) the hero is still the pixelfx rig

const FLOOR_Y: float = MoveKit.FLOOR_Y
const HOLDS: Array[int] = [3, 1, 1, 3, 3, 3, 3, 5]  ## Run 07 A rule 3 + GG 9 Nov 11:45 ("a little too fast", about 20% slower): hit 1 lands on tick 6 (anticipation 3 + 1, smear, then the 3 tick contact)
const TWIN: String = "res://data/attacks/ferrum_slash_1_pl.tres"

var _hero: Hero


func before_test() -> void:
	F2Tunables.clear_for_test()
	# R63K begin: the flip's old-default pin (this suite proves Run 62's pace / hook keep / class gates; FEEL > R63 COMBAT and SKILLS > R63 THREE
	# WEAPONS ON turn it red: K's flip scans, 05:14 / 05:49), value-only
	R63Scope.register_f2()  # the rows exist first: a later register (the lab's Loadout setup) would set an unregistered row to its default
	F2Tunables.set_value(&"r63_combat", false)
	F2Tunables.set_value(&"r63_three_weapons", false)
	# R63K end
	HeroHud.enabled = false


func after_test() -> void:
	for a: StringName in [&"jump", &"move_right", &"move_left", &"attack_a"]:
		Input.action_release(a)
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	HeroHud.enabled = true
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _new_body(on: bool) -> void:
	Hero.body_new()  # registers the toggle
	F2Tunables.set_value(&"hero_body_new", on)
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y - 30.0), "crisp")
	_hero.combat.set_slot(&"a", &"ferrum")


func _pl() -> HeroPLVisual:
	return _hero.visual as HeroPLVisual


func _json(path: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(path)) as Dictionary


func _master() -> Dictionary:
	var out: Dictionary = {}
	var pal: Dictionary = _json("res://art/palette.json")
	for m: Variant in (pal["master"] as Array):
		out[Color((m as Dictionary)["hex"] as String).to_html(false)] = true
	return out


func test_the_clip_strips_are_clean_pixel_art_inside_the_master_palette() -> void:
	var master: Dictionary = _master()
	for clip: String in ["idle", "run", "sword_hit1"]:
		var info: Dictionary = _json("res://data/anim/hero_pl/%s.json" % clip)
		var cell: Array = info["cell"]
		var img: Image = Image.load_from_file(ProjectSettings.globalize_path("res://assets/approved/hero_pl/%s.png" % clip))
		assert_object(img).override_failure_message("%s.png did not load" % clip).is_not_null()
		var n: int = (info["holds"] as Array).size()
		assert_int(img.get_width()).is_equal(int(cell[0]) * n)
		assert_int(img.get_height()).is_equal(int(cell[1]))
		var bad_alpha: int = 0
		var off_palette: int = 0
		var opaque: int = 0
		for y: int in img.get_height():
			for x: int in img.get_width():
				var c: Color = img.get_pixel(x, y)
				if c.a > 0.0 and c.a < 1.0:
					bad_alpha += 1
				if c.a >= 1.0:
					opaque += 1
					if not master.has(c.to_html(false)):
						off_palette += 1
		assert_int(bad_alpha).override_failure_message("%s: partial alpha pixels" % clip).is_equal(0)
		assert_int(off_palette).override_failure_message("%s: pixels outside the master palette" % clip).is_equal(0)
		assert_int(opaque).is_greater(500)


func test_the_twin_is_the_sword_hit_1_with_a_body_clip_and_its_frame_plan() -> void:
	var twin: AttackData = load(TWIN) as AttackData
	assert_object(twin).is_not_null()
	var base: AttackData = load("res://data/attacks/ferrum_slash_1.tres") as AttackData
	assert_str(String(twin.id)).is_equal(String(base.id) + "_pl")
	assert_str(String(twin.next_id)).is_equal(String(base.next_id))  # the next hit is named by its BASE id
	assert_str(String(twin.type)).is_equal("ferrum")
	assert_str(String(twin.body_clip)).is_equal("sword_hit1")
	assert_str(String(twin.sprite_anim)).is_equal("sword_hit1")
	var sum: int = 0
	for h: int in twin.body_holds:
		sum += h
	assert_int(sum).is_equal(twin.startup_f + twin.active_f + twin.recovery_f)
	assert_array(Array(twin.body_holds)).is_equal(HOLDS)
	assert_int(twin.drawing_map.size()).is_equal(sum)
	# Run 07 A: anticipation 3 frames, the smear drawing 1 frame (the arc and the whoosh start on it), the contact drawing is the first active frame
	assert_int(HOLDS[0] + HOLDS[1]).is_equal(4)
	assert_int(twin.arc_f).is_equal(4)
	assert_int(twin.arc_f + HOLDS[2]).is_equal(twin.startup_f)
	assert_str(String(twin.arc_fx)).is_equal("arc_r7_sword_hit1")  # the arc baked from the sword keys (it follows the blade)
	assert_int(twin.events.size()).is_equal(2)
	var whoosh: Dictionary = twin.events[0]
	var hit: Dictionary = twin.events[1]
	assert_int(int(whoosh["frame"])).is_equal(twin.arc_f)
	assert_str(String(whoosh["sound"])).is_equal("whoosh_ferrum_slash_1")
	assert_float(float(whoosh["db"])).is_equal(-8.0)
	assert_int(int(hit["frame"])).is_equal(twin.startup_f)
	assert_str(String(hit["sound"])).is_equal("hit_ferrum_slash_1")
	assert_int(twin.hit_rects.size()).is_equal(twin.active_f)


func test_with_the_switch_off_the_hero_is_still_the_rig() -> void:
	_new_body(false)
	await _wait(2)
	assert_bool(_hero.visual is HeroRigVisual).is_true()
	assert_bool(_hero.visual is HeroPLVisual).is_false()


func test_with_the_switch_on_the_hero_wears_the_pixellab_body_and_the_combat_plays_the_twin() -> void:
	_new_body(true)
	await _wait(40)  # let the hero land
	assert_bool(_hero.visual is HeroPLVisual).is_true()
	var base: AttackData = _hero.combat.attacks[&"ferrum_slash_1"] as AttackData
	assert_str(String(_hero.combat.resolve(base).id)).is_equal("ferrum_slash_1_pl")
	assert_bool(_pl().has_anim(&"sword_hit1")).is_true()
	# idle on the floor: the idle clip, feet where the hero's feet are
	assert_str(String(_pl().debug_state()["anim"])).is_equal("idle")
	assert_str(String(_pl().debug_state()["body"])).is_equal("pixellab")
	var tex: Texture2D = _pl().current_texture()
	assert_object(tex).is_not_null()


func test_run_and_the_air_hold_pixellab_drawings_never_the_rig() -> void:
	_new_body(true)
	await _wait(40)
	Input.action_press(&"move_right")
	await _wait(20)
	assert_str(String(_pl().debug_state()["anim"])).is_equal("run")
	Input.action_release(&"move_right")
	Input.action_press(&"jump")
	await _wait(6)
	Input.action_release(&"jump")
	var seen: Dictionary = {}
	for i: int in 50:
		await _wait(1)
		seen[String(_pl().debug_state()["anim"])] = true
	assert_bool(seen.has("jump_rise") or seen.has("jump_fall") or seen.has("hold_apex")).override_failure_message("the air shows %s" % str(seen.keys())).is_true()
	for k: Variant in seen.keys():
		assert_bool(["idle", "run", "jump_rise", "hold_apex", "jump_fall", "jump_land", "hold_dash", "apex", "skid", "run_start", "land_hard", "double_jump", "hurt_air", "jump_fall_old"].has(String(k))).override_failure_message("unexpected animation %s" % str(k)).is_true()


## The drawing the holds put on screen at tick t of the swing.
func _expected_drawing(t: int) -> int:
	var acc: int = 0
	for i: int in HOLDS.size():
		acc += HOLDS[i]
		if t < acc:
			return i
	return HOLDS.size() - 1


func _swing_from(run: bool) -> Array[Dictionary]:
	_new_body(true)
	await _wait(40)  # let the hero land
	if run:
		Input.action_press(&"move_right")
		await _wait(25)
	var rows: Array[Dictionary] = []
	Input.action_press(&"attack_a")
	await _wait(1)
	Input.action_release(&"attack_a")
	for i: int in 34:
		var st: Dictionary = _pl().debug_state()
		rows.append({"anim": String(st["anim"]), "frame": int(st["frame"]), "state": String(_hero.state), "move": String(_hero.combat.runner.data.id) if _hero.combat.runner.data != null else "", "mf": _hero.combat.runner.frame})
		await _wait(1)
	Input.action_release(&"move_right")
	return rows


func _check_swing(rows: Array[Dictionary], what: String) -> void:
	var first: int = -1
	for i: int in rows.size():
		if rows[i]["anim"] == "sword_hit1" or rows[i]["anim"] == "sword_hit1_run":  # Run 07 A1: running into hit 1 plays its running version (same drawings count and holds)
			first = i
			break
	assert_int(first).override_failure_message("%s: the swing never showed sword_hit1 (%s)" % [what, str(rows.slice(0, 6))]).is_greater_equal(0)
	for t: int in 22:
		if first + t >= rows.size():
			break
		var r: Dictionary = rows[first + t]
		assert_bool(String(r["anim"]) == "sword_hit1" or String(r["anim"]) == "sword_hit1_run").override_failure_message("%s: tick %d shows %s" % [what, t, str(r)]).is_true()
		assert_int(int(r["frame"])).override_failure_message("%s: tick %d shows drawing %d, the holds say %d" % [what, t, int(r["frame"]), _expected_drawing(t)]).is_equal(_expected_drawing(t))


func test_a_sword_swing_from_idle_shows_the_drawing_the_holds_say_on_every_tick() -> void:
	var rows: Array[Dictionary] = await _swing_from(false)
	_check_swing(rows, "from idle")


func test_a_sword_swing_from_a_run_shows_the_same_drawings() -> void:
	var rows: Array[Dictionary] = await _swing_from(true)
	_check_swing(rows, "from a run")
