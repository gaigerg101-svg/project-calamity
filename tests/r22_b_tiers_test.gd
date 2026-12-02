extends GdUnitTestSuite
## Run 22 lane B (GG G8 / B1: "weapons that change colour and deal more damage", tiers you can see): the Grimoire shows the next tier's numbers and
## colours before you buy; buying a tier plays the tier-up moment when the book closes (a burst in the tier's own colours, a one-line card, lane A's
## hook Loadout.tier_moment, no gold beam); and the weapon wears its new colours at once.

var _hero: Hero
var _screen: SkillTreeScreen


func before_test() -> void:
	F2Tunables.clear_for_test()
	Loadout.reset_to_defaults()
	Loadout.persist = false
	Inventory.reset_to_defaults()
	HeroHud.enabled = false
	HeroCombat.showcase_only = true
	WeaponTiers.clear_forced()
	Loadout.moment.clear_card()
	TierUpMoment.pending.clear()
	TierUpMoment.plays = 0
	TierUpMoment.log_lines.clear()
	IchorDrop.beam_pending = false
	IchorDrop.log_lines.clear()


func after_test() -> void:
	if is_instance_valid(_screen):
		_screen.close()
	get_tree().paused = false
	_screen = null
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	HeroHud.enabled = true
	Loadout.reset_to_defaults()
	Inventory.reset_to_defaults()
	WeaponTiers.clear_forced()
	F2Tunables.end_test()


func _open() -> SkillTreeScreen:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	_screen = SkillTreeScreen.attach(_hero)
	_screen.open()
	return _screen


func test_the_next_tier_shows_its_numbers_and_colours_before_you_buy() -> void:
	var i: Dictionary = TierPreview.info(&"ferrum", 2)
	assert_bool(bool(i["owned"])).is_false()
	assert_float(float(i["dmg_now"])).is_equal_approx(1.0, 0.0001)
	assert_float(float(i["dmg"])).is_equal_approx(1.08, 0.0001)
	var ls: Array[Array] = TierPreview.lines(&"ferrum", 2)
	assert_str(String(ls[0][0])).is_equal("Damage x1.00 > x1.08")
	for w: StringName in [&"ferrum", &"arcanum", &"sagitta"]:
		for t: int in range(2, 9):
			var inf: Dictionary = TierPreview.info(w, t)
			var cols: Array = inf["colours"] as Array
			assert_bool(cols.size() >= 1 and cols.size() <= 5).override_failure_message("%s tier %d chips %d" % [w, t, cols.size()]).is_true()
			assert_float(float(inf["dmg"])).override_failure_message("%s tier %d climbs" % [w, t]).is_greater(float(TierPreview.info(w, t - 1)["dmg"]) - 0.0001)
			assert_bool(bool(inf["glow"])).is_equal(String(WeaponLook.look(w, t).get("glow", "")) != "")
			assert_bool(bool(inf["sparks"])).is_equal(bool(WeaponLook.look(w, t).get("particle", false)))
	# the colours an EFFECT of a tier may use: never gold or brown (gold means parry only), whatever the tier
	for w2: StringName in [&"ferrum", &"arcanum", &"sagitta"]:
		for t2: int in range(1, 9):
			for c: Color in TierPreview.usable_colours(w2, t2):
				assert_bool(c.s > 0.3 and c.h > 0.05 and c.h < 0.17).override_failure_message("%s tier %d effect colour %s is gold or brown" % [w2, t2, c.to_html(false)]).is_false()
			for row: Variant in TierUpMoment.palette(w2, t2):
				assert_int((row as Array).size()).is_equal(3)


func test_the_info_box_lines_for_a_tier_and_the_upgrade_button_say_now_and_then() -> void:
	var s: SkillTreeScreen = _open()
	s.select(&"gitem:ferrum")
	var up: Dictionary = s.node_of(&"gupgrade")
	assert_bool(not up.is_empty()).is_true()
	# the F2 row off = Run 21: the box says only the tier's own words
	F2Tunables.add_toggle("SKILLS", TierPreview.ROW, "R22 TIER PREVIEW", "probe", true)
	assert_bool(TierPreview.on()).is_true()
	F2Tunables.set_value(TierPreview.ROW, false)
	assert_bool(TierPreview.on()).is_false()


func test_a_tier_bought_in_the_book_plays_its_moment_when_it_closes_and_replaces_the_gold_beam() -> void:
	var s: SkillTreeScreen = _open()
	var got: Array[String] = []
	var cb: Callable = func(w: StringName, t: int) -> void: got.append("%s:%d" % [w, t])
	Loadout.tier_moment.connect(cb)
	Loadout.ichor = 5
	s.select(&"gitem:ferrum")
	assert_str(String(s.take(&"gupgrade"))).is_equal("upgraded")
	assert_int(Inventory.tier_of(&"ferrum")).is_equal(2)
	assert_int(TierUpMoment.plays).override_failure_message("nothing plays while the book covers him").is_equal(0)
	assert_int(TierUpMoment.pending.size()).is_equal(1)
	assert_array(got).is_empty()
	s.close()
	assert_int(TierUpMoment.plays).is_equal(1)
	assert_array(got).is_equal(["ferrum:2"])
	assert_str(TierUpMoment.last_card).is_equal("FERRUM TIER 2: TEMPERED")
	# lane A's tier-up look (F2 FX > R22 TIER-UP LOOKS, ON) takes over from this burst; with it OFF the burst is the look
	assert_bool(_hero.get_node_or_null(^"LevelBurst") != null).override_failure_message("the burst is the look exactly when lane A's look is not on").is_equal(TierUpMoment.default_fx)
	assert_bool(IchorDrop.beam_pending).override_failure_message("a tier-up replaces the gold unlock beam").is_false()
	assert_object(_hero.get_node_or_null(^"Ichor_unlock")).is_null()
	Loadout.tier_moment.disconnect(cb)


func test_a_gear_buy_still_gets_the_gold_beam_and_no_tier_moment() -> void:
	var s: SkillTreeScreen = _open()
	Loadout.ichor = 10
	assert_str(String(s.take(&"gitem:ember_greaves"))).is_equal("bought")
	s.close()
	assert_int(TierUpMoment.plays).is_equal(0)
	assert_object(_hero.get_node_or_null(^"Ichor_unlock")).override_failure_message("a plain buy keeps Run 21's beam").is_not_null()


func test_the_off_switch_is_run_21() -> void:
	F2Tunables.add_toggle("SKILLS", TierUpMoment.ROW, "R22 TIER-UP MOMENT", "probe", true)
	F2Tunables.set_value(TierUpMoment.ROW, false)
	var s: SkillTreeScreen = _open()
	Loadout.ichor = 5
	s.select(&"gitem:ferrum")
	s.take(&"gupgrade")
	s.close()
	assert_int(TierUpMoment.plays).is_equal(0)
	assert_object(_hero.get_node_or_null(^"Ichor_unlock")).override_failure_message("OFF keeps the gold beam").is_not_null()


func test_test_mode_tier_slider_is_silent() -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	Loadout.test_mode = true
	TreePages.set_tier(&"ferrum", 5)
	assert_int(TierUpMoment.plays).is_equal(0)
	assert_int(TierUpMoment.pending.size()).is_equal(0)


func test_the_weapon_wears_the_new_colours_at_once() -> void:
	Hero.body_new()
	F2Tunables.set_value(&"hero_body_new", true)  # the PixelLab body (the suites wear the rig otherwise): it carries the sword layer
	var lab: Node = (load("res://rooms/combat/combat_lab.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(lab)
	_hero = lab.get_node("Hero") as Hero
	for i: int in 8:
		await get_tree().physics_frame
	var v: HeroPLVisual = _hero.visual as HeroPLVisual
	v.show_drawing(&"sword_hit1", 2)
	assert_bool(v.sword.visible).override_failure_message("the sword layer is up in a swing").is_true()
	assert_bool(v.sword.has_meta(WeaponLook.META)).override_failure_message("tier 1 wears no recolour").is_false()
	Loadout.ichor = 5
	assert_bool(Inventory.upgrade(&"ferrum")).is_true()
	v.show_drawing(&"sword_hit1", 2)  # the very next drawing after the buy
	assert_bool(v.sword.has_meta(WeaponLook.META)).override_failure_message("the sword carries the tier-2 look on the next drawing").is_true()
	var tos: PackedVector3Array = v.sword.material.get_shader_parameter(&"to_c") as PackedVector3Array
	var want: Color = Color(String((WeaponLook.look(&"ferrum", 2).get("to", []) as Array)[0]))
	assert_float(tos[0].x).is_equal_approx(want.r, 0.01)
	assert_float(tos[0].z).is_equal_approx(want.b, 0.01)
	v.release_drawing()
	lab.queue_free()
	_hero = null


func test_the_shrine_call_opens_the_heros_own_grimoire_and_says_when_it_closes() -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	var hud: HeroHud = HeroHud.attach(_hero)
	var seen: Array[int] = [0]
	var s: SkillTreeScreen = SkillTreeScreen.open_for(_hero)
	_screen = s
	assert_object(s).override_failure_message("the HUD's own Grimoire, not a second one").is_same(hud.screen)
	assert_bool(s.is_open).is_true()
	assert_object(SkillTreeScreen.open_for(_hero)).is_same(s)
	s.closed.connect(func() -> void: seen[0] += 1)
	s.close()
	assert_int(seen[0]).is_equal(1)
	assert_bool(s.is_open).is_false()


func test_with_lane_as_look_off_the_moment_draws_its_own_burst_in_the_tier_colours() -> void:
	F2Tunables.add_toggle("FX", &"r22a_tierup_looks", "R22 TIER-UP LOOKS", "probe", true)
	F2Tunables.set_value(&"r22a_tierup_looks", false)
	var s: SkillTreeScreen = _open()
	Loadout.ichor = 5
	s.select(&"gitem:ferrum")
	s.take(&"gupgrade")
	s.close()
	assert_bool(TierUpMoment.default_fx).is_true()
	assert_object(_hero.get_node_or_null(^"LevelBurst")).override_failure_message("A's look off: this burst plays").is_not_null()
	TierUpMoment.default_fx = true


func test_a_tier_set_while_paused_by_something_else_never_waits_for_a_book() -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	assert_int(SkillTreeScreen.books_open).is_equal(0)
	get_tree().paused = true  # the F2 menu, say
	TreePages.set_tier(&"ferrum", 3)
	assert_int(TierUpMoment.pending.size()).override_failure_message("a plain pause is not the book").is_equal(0)
	get_tree().paused = false
	var s: SkillTreeScreen = SkillTreeScreen.open_for(_hero)
	_screen = s
	assert_int(SkillTreeScreen.books_open).is_equal(1)
	TreePages.set_tier(&"ferrum", 4)
	assert_int(TierUpMoment.pending.size()).override_failure_message("with the book open it waits").is_equal(1)
	s.close()
	assert_int(SkillTreeScreen.books_open).is_equal(0)
	assert_int(TierUpMoment.plays).is_equal(1)
