extends GdUnitTestSuite
## Run 24 lane A, item 1: the three weapon moments. Progression.grant(grapple / arcanum / sagitta) -> Events.step_granted -> WeaponMoment:
## each grant plays its moment once (one card with the item's name, no "UNLOCKED" toast on top), nothing it draws is gold, the hero keeps
## control (no hit-stop, no input lock, no pause; a run is the same with or without a moment), it is over inside 2 s, and F2 FX > R24 WEAPON
## MOMENTS is registered in setup (OFF = a plain card, no look).

var _hero: Hero
var _toasts: Array[String] = []


func before_test() -> void:
	GameSettings.reset_store()
	F2Tunables.clear_for_test()
	R59Scope.register_f2()  # R59F: Run 59 F pins STORY > R59 TALK KEY OFF (this suite presses Space / attack through lines and cards as in Run 58)
	F2Tunables.set_value(R59Scope.ROW_TALK_KEY, false)
	F2Tunables.set_value(&"r34u_short_hints", false)  # Run 34 lead (gate): this old suite pins Run 33's card text, the OFF side of F2 FEEL > R34 SHORT HINTS (ON side: tests/r34_u_hints_test.gd)
	F2Tunables.set_value(BigMoment.ROW, false)  # Run 25 A (RETIRE_LIST R25-A1): this suite pins the Run 24 moments = F2 FX > R25 BIG MOMENTS OFF
	Loadout.reset_to_defaults()
	Loadout.persist = false
	HeroHud.enabled = false
	Hero.body_new()
	F2Tunables.set_value(&"hero_body_new", true)
	TierUpFx.register_f2()
	Progression.register_f2()
	Progression.reset_steps()
	WeaponMoment.reset_for_test()
	if Loadout.moment != null:
		Loadout.moment.clear_card()
	_toasts.clear()
	Events.hud_toast.connect(_on_toast)


func after_test() -> void:
	if Events.hud_toast.is_connected(_on_toast):
		Events.hud_toast.disconnect(_on_toast)
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	Progression.reset_steps()
	WeaponMoment.reset_for_test()
	if Loadout.moment != null:
		Loadout.moment.clear_card()
	Loadout.reset_to_defaults()
	GameSettings.reset_store()
	HeroHud.enabled = true
	F2Tunables.end_test()


func _on_toast(text: String, _kind: StringName) -> void:
	_toasts.append(text)


func _arena() -> Hero:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	return _hero


## What the moment hangs on him: the column, the drawing, the gathering motes, the burst (not the WeaponMoment node itself).
static func _parts(h: Node) -> Array[Node]:
	var out: Array[Node] = []
	for pat: String in ["WeaponColumn*", "WeaponIcon*", "WeaponGather*", "LevelBurst*"]:
		out.append_array(h.find_children(pat, "", true, false))
	return out


static func _gold(c: Color) -> bool:  # the Run 23 rule (tests/r23_a_tier_test.gd): warm, saturated, red and green both high over blue
	return c.a > 0.5 and c.r > 0.55 and c.g > 0.35 and c.b < c.g * 0.75 and c.r - c.b > 0.3 and absf(c.h * 360.0 - 42.0) < 22.0


static func _gold_in(img: Image) -> int:
	var n: int = 0
	for y: int in img.get_height():
		for x: int in img.get_width():
			if _gold(img.get_pixel(x, y)):
				n += 1
	return n


func test_the_row_is_registered_in_setup() -> void:
	F2Tunables.clear_for_test()
	HitVariety.register_f2()  # what AccessoryFx's setup calls (it registers the tier-up rows, this one with them)
	assert_bool(F2Tunables.has(WeaponMoment.ROW)).is_true()
	assert_bool(WeaponMoment.on()).is_true()


func test_each_grant_plays_its_moment_once() -> void:
	var h: Hero = _arena()
	await get_tree().physics_frame
	for k: StringName in WeaponMoment.KEYS:
		Progression.grant(k)
		await get_tree().physics_frame
		assert_int(int(WeaponMoment.plays_by_key.get(k, 0))).override_failure_message("%s played %d times" % [k, int(WeaponMoment.plays_by_key.get(k, 0))]).is_equal(1)
		assert_str(WeaponMoment.last_card).is_equal(WeaponMoment.CARDS[k])
		assert_bool(WeaponMoment.last_parts.size() >= 2).override_failure_message("%s drew %s" % [k, str(WeaponMoment.last_parts)]).is_true()
		Progression.grant(k)  # the same grant again at once (a shrine and its door in the same second): still one moment
		await get_tree().physics_frame
		assert_int(int(WeaponMoment.plays_by_key.get(k, 0))).is_equal(1)
		for _i: int in 130:
			await get_tree().physics_frame
	print("R24A moments: plays %d %s, toasts %s, log %s" % [WeaponMoment.plays, str(WeaponMoment.plays_by_key), str(_toasts), str(WeaponMoment.log_lines)])
	assert_int(WeaponMoment.plays).is_equal(3)
	for t: String in _toasts:
		assert_bool(t.ends_with("UNLOCKED")).override_failure_message("a toast on top of the moment's card: " + t).is_false()
	assert_object(h).is_not_null()


func test_a_step_that_is_not_a_weapon_plays_no_moment() -> void:
	_arena()
	await get_tree().physics_frame
	Progression.grant(&"double_jump")
	await get_tree().physics_frame
	assert_int(WeaponMoment.plays).is_equal(0)
	assert_bool(_toasts.has("DOUBLE JUMP UNLOCKED")).override_failure_message("toasts " + str(_toasts)).is_true()


func test_the_new_weapon_goes_into_his_hand() -> void:
	var h: Hero = _arena()
	F2Tunables.set_value(Progression.FREE_ID, false)
	await get_tree().physics_frame
	assert_str(String(h.combat.weapon)).is_equal("ferrum")
	Progression.grant(&"arcanum")
	await get_tree().physics_frame
	assert_str(String(h.combat.weapon)).is_equal("arcanum")
	Progression.grant(&"grapple")
	await get_tree().physics_frame
	assert_str(String(h.combat.weapon)).override_failure_message("the grapple is a key, not a weapon in hand").is_equal("arcanum")


## Nothing gold: the three columns, the three drawings, the burst and card colours.
func test_nothing_it_draws_is_gold() -> void:
	var total: int = 0
	for k: StringName in WeaponMoment.KEYS:
		var sheet: Texture2D = load(WeaponMoment.COLUMN % String(k)) as Texture2D
		assert_object(sheet).override_failure_message("no column for %s" % k).is_not_null()
		var g_col: int = _gold_in(sheet.get_image())
		var icon: Texture2D = WeaponMoment.icon_texture(k)
		assert_object(icon).is_not_null()
		var g_icon: int = _gold_in(icon.get_image())
		var g_pal: int = 0
		for row: Variant in WeaponMoment.palette(k):
			for c: Variant in (row as Array):
				g_pal += int(_gold(c as Color))
		for c: Variant in WeaponMoment.hue(k):
			g_pal += int(_gold(c as Color))
		print("R24A moment %s: gold px column %d, drawing %d, colours %d" % [k, g_col, g_icon, g_pal])
		total += g_col + g_icon + g_pal
	assert_int(total).is_equal(0)


## Live: while each moment plays, the pixels it adds next to him are never gold (the frame with the moment minus the same frame without).
func test_the_live_moment_adds_no_gold() -> void:
	var h: Hero = _arena()
	await get_tree().physics_frame
	var lit: int = 0
	for k: StringName in WeaponMoment.KEYS:
		WeaponMoment.reset_for_test()
		assert_bool((h.get_node("WeaponMoment") as WeaponMoment).play(k)).is_true()
		for t: int in 70:
			await get_tree().physics_frame
			for n: Node in _parts(h):
				if n is AnimatedSprite2D:
					var s: AnimatedSprite2D = n as AnimatedSprite2D
					var img: Image = s.sprite_frames.get_frame_texture(s.animation, s.frame).get_image()
					assert_int(_gold_in(img)).is_equal(0)
					lit += 1
	assert_int(lit).override_failure_message("no column frame was seen").is_greater(0)


## The game never stops: no hit-stop, no input lock, no pause; a run right goes exactly as far with a moment as without one; all of it is
## gone inside 2 s.
func test_the_hero_keeps_control_and_it_ends_inside_2_s() -> void:
	var tape: Dictionary = MoveKit.tape(130, {"move_right": [[0, 130]], "jump": [[40, 52]]}, {"preset": "crisp"})
	var h: Hero = _arena()
	await get_tree().physics_frame
	var rows_plain: Array[Dictionary] = await MoveKit.play(get_tree(), tape)
	var x_plain: float = h.global_position.x
	MoveKit.drop(h)
	await get_tree().physics_frame
	h = _arena()
	await get_tree().physics_frame
	var stops: Array[int] = [0, 0, 0]
	var seen: Array[int] = [0]
	var watch: Callable = func() -> void:
		stops[0] += int(h.hitstop_f > 0)
		stops[1] += int(h.input.is_locked())
		stops[2] += int(get_tree().paused)
		seen[0] = maxi(seen[0], _parts(h).size())
	get_tree().physics_frame.connect(watch)
	Progression.grant(&"sagitta")
	var rows: Array[Dictionary] = await MoveKit.play(get_tree(), tape)
	get_tree().physics_frame.disconnect(watch)
	var left: int = _parts(h).size()
	print("R24A control: x plain %.1f with %.1f, hitstop %d lock %d pause %d, parts seen %d, left after 130 ticks %d" % [x_plain, h.global_position.x, stops[0], stops[1], stops[2], seen[0], left])
	assert_int(WeaponMoment.plays).is_equal(1)
	assert_int(seen[0]).override_failure_message("the moment drew nothing").is_greater(0)
	assert_int(stops[0] + stops[1] + stops[2]).is_equal(0)
	assert_float(h.global_position.x).is_equal_approx(x_plain, 0.5)
	assert_int(rows.size()).is_equal(rows_plain.size())
	assert_int(left).override_failure_message("the moment is still on him after 2 s").is_equal(0)


func test_off_is_a_plain_card() -> void:
	var h: Hero = _arena()
	await get_tree().physics_frame
	F2Tunables.set_value(WeaponMoment.ROW, false)
	Progression.grant(&"arcanum")
	await get_tree().physics_frame
	assert_int(WeaponMoment.plays).is_equal(1)
	assert_str(WeaponMoment.last_card).is_equal(WeaponMoment.CARDS[&"arcanum"])
	assert_array(WeaponMoment.last_parts).is_empty()
	assert_int(_parts(h).size()).is_equal(0)
