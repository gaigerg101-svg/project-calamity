extends GdUnitTestSuite
## Run 04B A5 (GG, 8 Nov: "remove the gold thing on the dash"): a dash spawns no gold. Every effect node in the Effects layer is read
## frame by frame (its sprite sheet pixels), the after-images and speed lines are checked for the Ichor colours, and the awakening flash,
## the halo and the gold eye flash must not fire. Measured with the Rampart Sigil on (its force-field flash used to be gold), the awakened
## look on (the trail used to turn gold) and the sword's dash slash. The ONE moment that flashes gold is GameState.awaken().

const FLOOR_Y: float = MoveKit.FLOOR_Y
const GOLD: Array[Color] = [Color("e08a14"), Color("ffc934"), Color("fff08a")]  ## ichor_2..4 (ichor_1 is shared with the Umbra and Hunger ramps)

var _hero: Hero


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false
	GameState.awakening = 0


func after_test() -> void:
	for a: StringName in [&"dash", &"jump", &"move_right", &"move_left", &"attack_a"]:
		Input.action_release(a)
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	GameState.awakening = 0
	HeroHud.enabled = true
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _is_gold(c: Color) -> bool:
	for g: Color in GOLD:
		if absf(c.r - g.r) < 0.02 and absf(c.g - g.g) < 0.02 and absf(c.b - g.b) < 0.02:
			return true
	return false


## Gold pixels in the frame an effect sprite shows now.
func _gold_px(s: AnimatedSprite2D) -> int:
	if s.sprite_frames == null or not s.sprite_frames.has_animation(s.animation):
		return 0
	var tex: Texture2D = s.sprite_frames.get_frame_texture(s.animation, s.frame)
	if tex == null:
		return 0
	var img: Image = tex.get_image()
	var n: int = 0
	for y: int in img.get_height():
		for x: int in img.get_width():
			var c: Color = img.get_pixel(x, y)
			if c.a > 0.5 and _is_gold(c):
				n += 1
	return n


## Everything gold on screen right now outside the hero's own sheets: effect sheets, after-image inks, speed-line colours.
func _gold_now() -> Dictionary:
	var out: Dictionary = {}
	for n: Node in get_tree().root.find_children("*", "AnimatedSprite2D", true, false):
		var s: AnimatedSprite2D = n as AnimatedSprite2D
		if s.get_parent() != null and s.get_parent().name == &"Effects" and s.visible:
			var g: int = _gold_px(s)
			if g > 0:
				out[String(s.name)] = g
	for im: Sprite2D in _hero.trail.images:
		if is_instance_valid(im):
			var ink: Color = (im.material as ShaderMaterial).get_shader_parameter(&"ink") as Color
			if _is_gold(ink):
				out["afterimage ink"] = 1
	if _hero.trail.streak != null and is_instance_valid(_hero.trail.streak):
		if _is_gold(_hero.trail.streak.new_c) or _is_gold(_hero.trail.streak.old_c):
			out["speed lines"] = 1
	return out


func _rv() -> HeroRigVisual:
	return _hero.visual as HeroRigVisual


func _dash_and_watch(variant: int, air: bool, with_attack: bool) -> Dictionary:
	F2Tunables.set_value(&"r3_dash_fx", variant)
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y), "crisp")
	_hero.relics.set_from(["rampart", "sigh"])  # the Rampart Sigil's flash was gold
	_hero.awakened = true  # the awakened trail was gold
	GameState.awakening = 4  # stage 4: gold hand lines (the static look; no flash)
	await _wait(8)
	_hero.combat.set_slot(&"a", &"ferrum")
	if air:
		_hero.global_position = Vector2(0.0, FLOOR_Y - 120.0)
		_hero.velocity = Vector2.ZERO
		_hero.set_state(&"air")
		await _wait(2)
	var rv: HeroRigVisual = _rv()
	var halos0: int = rv.halos_spawned
	var found: Dictionary = {}
	var dashed: bool = false
	var flash_max: int = 0
	var eye_max: int = 0
	Input.action_press(&"move_right")
	Input.action_press(&"dash")
	for i: int in 40:
		if i == 2:
			Input.action_release(&"dash")
		if with_attack and i == 5:
			Input.action_press(&"attack_a")
		if with_attack and i == 7:
			Input.action_release(&"attack_a")
		await _wait(1)
		dashed = dashed or _hero.state == &"dash"
		flash_max = maxi(flash_max, rv.flash_f)
		eye_max = maxi(eye_max, rv.eye_f)
		found.merge(_gold_now())
	Input.action_release(&"move_right")
	return {"found": found, "dashed": dashed, "halos": rv.halos_spawned - halos0, "flash": flash_max, "eyes": eye_max}


func _check(r: Dictionary, what: String) -> void:
	assert_bool(bool(r["dashed"])).override_failure_message("%s: the hero never dashed" % what).is_true()
	assert_dict(r["found"] as Dictionary).override_failure_message("%s: gold on a dash: %s" % [what, str(r["found"])]).is_empty()
	assert_int(int(r["halos"])).override_failure_message("%s: an awakening halo on a dash" % what).is_equal(0)
	assert_int(int(r["flash"])).override_failure_message("%s: the gold hair flash on a dash" % what).is_equal(0)
	assert_int(int(r["eyes"])).override_failure_message("%s: the gold eye flash on a dash" % what).is_equal(0)


func test_a_ground_dash_in_every_dash_fx_variant_spawns_no_gold() -> void:
	for v: int in 4:
		var r: Dictionary = await _dash_and_watch(v, false, false)
		_check(r, "ground dash, DASH FX %d" % v)
		MoveKit.drop(_hero)
		_hero = null


func test_an_air_dash_in_every_dash_fx_variant_spawns_no_gold() -> void:
	for v: int in 4:
		var r: Dictionary = await _dash_and_watch(v, true, false)
		_check(r, "air dash, DASH FX %d" % v)
		MoveKit.drop(_hero)
		_hero = null


func test_the_sword_dash_slash_spawns_no_gold_and_no_eye_flash() -> void:
	for v: int in [1, 2]:
		var r: Dictionary = await _dash_and_watch(v, false, true)
		_check(r, "dash slash, DASH FX %d" % v)
		MoveKit.drop(_hero)
		_hero = null


func test_the_trail_colours_are_never_ichor_gold() -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y), "crisp")
	await _wait(3)
	for awake: bool in [false, true]:
		_hero.awakened = awake
		for slot: StringName in [&"ferrum", &"arcanum"]:
			_hero.combat.set_slot(&"a", slot)
			for c: Color in _hero.trail.shades_now():
				assert_bool(_is_gold(c)).override_failure_message("awakened %s, %s: shade %s is gold" % [str(awake), slot, c.to_html()]).is_false()


func test_the_ram_flash_is_off_at_the_dash_start_and_the_awakening_still_flashes_gold() -> void:
	assert_bool(Rampart.DASH_START_FLASH).is_false()
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y), "crisp")
	await _wait(4)
	var rv: HeroRigVisual = _rv()
	assert_int(rv.halos_spawned).is_equal(0)
	GameState.awaken(1)  # the one moment that flashes gold
	assert_int(rv.halos_spawned).is_equal(1)
	assert_int(rv.flash_f).is_greater(0)
