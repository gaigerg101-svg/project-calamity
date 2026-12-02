extends GdUnitTestSuite
## Run 12 lane D (gear, progression and the look of gear): the Grimoire's two test switches (ALLOW ALL UPGRADES, LIMITED ICHOR).

var _hero: Hero
var _screen: SkillTreeScreen


func before_test() -> void:
	GameSettings.reset_store()
	F2Tunables.clear_for_test()
	Loadout.reset_to_defaults()
	Loadout.persist = false
	Inventory.reset_to_defaults()
	SkillNodes.reset_for_test()
	GrimoireToggles.reset_for_test()
	HeroHud.enabled = false
	Loadout.register_f2()


func after_test() -> void:
	if is_instance_valid(_screen):
		_screen.close()
	get_tree().paused = false
	_screen = null
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	HeroHud.enabled = true
	GrimoireToggles.reset_for_test()
	Loadout.reset_to_defaults()
	Inventory.reset_to_defaults()
	SkillNodes.reset_for_test()
	GameSettings.reset_store()
	F2Tunables.end_test()


func _open() -> SkillTreeScreen:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	_screen = SkillTreeScreen.attach(_hero)
	_screen.open()
	return _screen


# ------------------------------------------------------------------ 1. the two test switches, bottom right of the Grimoire
func test_switches_sit_bottom_right_left_of_unlock_all_and_never_overlap() -> void:
	var s: SkillTreeScreen = _open()
	var a: Rect2 = s.toggle_rect(&"allow_all")
	var l: Rect2 = s.toggle_rect(&"limited")
	var u: Rect2 = s.unlock_all_rect()
	assert_bool(a.has_area() and l.has_area()).is_true()
	assert_float(a.end.x).is_less_equal(l.position.x)
	assert_float(l.end.x).is_less_equal(u.position.x)
	assert_float(a.position.x).is_greater(float(UiStyle.width("ARROWS  CLICK TAKE  WHEEL PAGES  TAB CLOSE")) + 18.0)  # clear of the footer
	assert_float(a.position.y).is_greater(330.0)  # the bottom row
	assert_float(u.end.x).is_less_equal(640.0)


func test_allow_all_is_test_mode_and_limited_is_real_prices_with_the_real_purse() -> void:
	var s: SkillTreeScreen = _open()
	Loadout.set_value("ichor", 7)
	assert_bool(GrimoireToggles.limited()).is_true()  # the start: the game as it ships
	assert_bool(GrimoireToggles.allow_all()).is_false()
	s.press(s.toggle_rect(&"allow_all").get_center())  # a click
	assert_bool(Loadout.test_mode).is_true()
	assert_bool(F2Tunables.get_b(&"loadout_test_mode", false)).is_true()  # the same state as Esc > CHEATS > TEST MODE
	assert_bool(GrimoireToggles.limited()).is_false()
	assert_bool(Inventory.can_afford(500)).is_true()
	s.press(s.toggle_rect(&"limited").get_center())  # LIMITED back on: test mode off
	assert_bool(Loadout.test_mode).is_false()
	assert_bool(GrimoireToggles.limited()).is_true()
	assert_int(Inventory.ichor()).is_equal(7)
	assert_bool(Inventory.can_afford(500)).is_false()


func test_both_off_keeps_the_purse_full_and_limited_gives_the_real_purse_back() -> void:
	var s: SkillTreeScreen = _open()
	Loadout.set_value("ichor", 7)
	s.flip_toggle(&"limited")  # LIMITED off, ALLOW ALL off: real prices, unlimited Ichor
	assert_bool(GrimoireToggles.unlimited()).is_true()
	assert_int(Inventory.ichor()).is_equal(GrimoireToggles.UNLIMITED_PURSE)
	assert_str(GrimoireToggles.purse_text()).is_equal("UNLIMITED ICHOR")
	assert_bool(Loadout.spend(300)).is_true()  # a real price is paid ...
	assert_int(Inventory.ichor()).is_equal(GrimoireToggles.UNLIMITED_PURSE)  # ... and the purse is full again
	Inventory.add_ichor(3)  # a pickup while unlimited counts towards the real purse
	s.flip_toggle(&"limited")
	assert_bool(GrimoireToggles.limited()).is_true()
	assert_int(Inventory.ichor()).is_equal(10)


# ------------------------------------------------------------------ 2. the HUD's cast-slow hint (lane C's HeroCombat.cast_slow_frac)
func test_the_cast_cue_hint_follows_the_same_four_steps_as_the_hand_sign() -> void:
	assert_int(HeroHud.cue_stage_of(0.0)).is_equal(0)
	assert_int(HeroHud.cue_stage_of(0.39)).is_equal(0)
	assert_int(HeroHud.cue_stage_of(0.4)).is_equal(1)
	assert_int(HeroHud.cue_stage_of(0.8)).is_equal(2)
	assert_int(HeroHud.cue_stage_of(1.0)).is_equal(3)
	HeroHud.cue_force = 0.9
	var hud: HeroHud = HeroHud.new()
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	hud.hero = _hero
	assert_float(hud.cast_slow_frac()).is_equal_approx(0.9, 0.001)
	HeroHud.cue_force = -1.0
	hud.free()


# ------------------------------------------------------------------ 3. the living aura (contract 5)
func _wear(id: StringName) -> void:
	Loadout.test_mode = true
	if not Inventory.owns(id):
		Inventory.buy(id)
	Inventory.equip(id)


## Run 16 D (GG: "Aura: remove it from the body entirely"): the elements are still read from what he wears (the Grimoire shows them), and nothing
## hangs a body aura on him any more. The two Run 12 aura tests that stood here are retired with it.
func test_worn_accessories_give_their_elements_and_no_body_aura() -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	await get_tree().physics_frame
	_wear(&"storm_choker")
	_wear(&"veil_hollow")
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_array(AccessoryFx.worn_elements()).contains_exactly_in_any_order([&"storm", &"void"])
	assert_object(Aura.of(_hero)).is_null()


func test_no_element_is_gold_gold_only_means_parry() -> void:
	for e: StringName in [&"fire", &"frost", &"storm", &"void", &"blood", &"holy", &"wind"]:
		assert_str(Aura.ELEMENT_RAMP[e]).is_not_equal("ichor").is_not_equal("mercy")


func test_float_and_the_grip_gauntlets_are_in_the_data() -> void:
	assert_array(Progression.steps()).contains([&"float"])
	assert_bool(Inventory.item(&"grip_gauntlets").is_empty()).is_false()
	assert_str(String(Inventory.item(&"grip_gauntlets").get("slot", ""))).is_equal("acc")


# ------------------------------------------------------------------ 4. Ichor pickups: from all angles, never stacked copies
func test_several_ichor_pickups_come_from_different_angles_some_mirrored() -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	await get_tree().physics_frame
	IchorDrop.flashes.clear()
	var drops: Array[IchorDrop] = []
	for i: int in 6:
		drops.append(IchorDrop.spawn(get_tree(), _hero.global_position + Vector2(90.0, -30.0), 1))
	var seen: Array[Vector2] = []
	for t: int in 30:
		await get_tree().physics_frame
		if t == 22:
			for d: IchorDrop in drops:
				seen.append(d.global_position)
	var distinct: Dictionary = {}
	for v: Vector2 in seen:
		distinct[v] = true
	assert_int(distinct.size()).is_greater_equal(5)  # same spot, same tick: they have spread
	for t2: int in 100:
		await get_tree().physics_frame
	assert_int(IchorDrop.flashes.size()).is_equal(6)
	var offs: Dictionary = {}
	var flips: int = 0
	for f: Dictionary in IchorDrop.flashes:
		offs[f["offset"]] = true
		if bool(f["flip"]):
			flips += 1
	assert_int(offs.size()).is_greater_equal(4)  # not stacked on one pixel
	assert_int(flips).is_equal(3)


# ------------------------------------------------------------------ 5. weapon forms, Well Stones, cloaks
func test_a_form_changes_only_its_weapon_and_comes_off_again() -> void:
	Loadout.test_mode = true
	assert_float(WeaponForms.damage(&"ferrum")).is_equal(1.0)
	Inventory.buy(&"grave_cleaver")
	Inventory.equip(&"grave_cleaver")
	assert_str(String(Inventory.form_of(&"ferrum"))).is_equal("grave_cleaver")
	assert_float(WeaponForms.damage(&"ferrum")).is_equal_approx(1.35, 0.001)
	assert_float(WeaponForms.speed(&"ferrum")).is_equal_approx(0.85, 0.001)
	assert_float(WeaponForms.damage(&"sagitta")).is_equal(1.0)
	assert_float(Inventory.stat(&"damage", 0.0)).is_equal(0.0)  # never a worn stat
	assert_float(WeaponTiers.damage_mult(&"ferrum", 1)).is_equal_approx(1.35, 0.001)
	assert_object(WeaponForms.sword_sheet()).is_not_null()
	Inventory.unwear(&"grave_cleaver")
	assert_float(WeaponForms.damage(&"ferrum")).is_equal(1.0)
	assert_object(WeaponForms.sword_sheet()).is_null()


func test_every_form_sheet_is_the_same_shape_as_the_base() -> void:
	for id: String in ["whisper_rapier", "grave_cleaver"]:
		var t: Texture2D = load(str(Inventory.item(StringName(id))["sprite"])) as Texture2D
		assert_int(t.get_width()).is_equal(1536)
		assert_int(t.get_height()).is_equal(192)
	var info: Dictionary = BowLayer.read_json(BowLayer.INFO_JSON)
	for id2: String in ["recurve_bow", "war_bow"]:
		for st: Variant in (info["states"] as Dictionary).keys():
			assert_bool(ResourceLoader.exists(str(Inventory.item(StringName(id2))["sprite"]) + "bow_%s.png" % String(st))).override_failure_message("%s %s" % [id2, st]).is_true()


func test_well_stones_add_mana_for_good_and_in_order() -> void:
	Inventory.add_ichor(100)
	assert_bool(Inventory.buy(&"well_stone_2")).is_false()  # the first one first
	assert_bool(Inventory.buy(&"well_stone_1")).is_true()
	assert_bool(Inventory.buy(&"well_stone_2")).is_true()
	assert_float(Inventory.stat(&"max_mana", 0.0)).is_equal(40.0)


func test_cloak_tiers_give_defence_and_mana_and_the_arms_row_clears_the_page() -> void:
	Loadout.test_mode = true
	Inventory.buy(&"sovereign_cloak")
	Inventory.equip(&"sovereign_cloak")
	assert_float(Inventory.stat(&"max_mana", 0.0)).is_equal(40.0)
	assert_float(Inventory.stat(&"mana_regen", 0.0)).is_equal(5.0)
	assert_float(Inventory.stat(&"damage_taken_mult", 1.0)).is_equal_approx(0.8, 0.001)
	var s: SkillTreeScreen = _open()
	s.set_page(TreePages.ARMS_PAGE)
	assert_int(s.form_nodes().size()).is_equal(10)  # 3 plain + 2 swords + 2 bows + 3 foci
	for f: Dictionary in s.form_nodes():
		for n: Dictionary in s.tree_nodes():
			assert_bool((f["rect"] as Rect2).intersects(n["rect"] as Rect2)).override_failure_message("%s overlaps %s" % [f["id"], n["id"]]).is_false()


# ------------------------------------------------------------------ 6. the skill key's rows on the ARMS page
func test_the_arms_page_shows_and_sells_the_skill_key_and_its_elements() -> void:
	Inventory.add_ichor(20)
	var s: SkillTreeScreen = _open()
	s.set_page(TreePages.ARMS_PAGE)
	var rows: Array[Dictionary] = s.tree_nodes()
	assert_int(rows.size()).is_equal(18)  # 3 weapons x (skill + 5 elements)
	for i: int in rows.size():
		for j: int in range(i + 1, rows.size()):
			assert_bool((rows[i]["rect"] as Rect2).intersects(rows[j]["rect"] as Rect2)).is_false()
		assert_float((rows[i]["rect"] as Rect2).end.x).is_less_equal(GearPanel.PANEL.position.x)
		assert_float((rows[i]["rect"] as Rect2).end.y).is_less_equal(335.0)
	var before: int = Inventory.ichor()
	assert_bool(SkillNodes.is_owned(&"sword_skill_fire")).is_false()
	s.press((s.node_of(&"sn:sword_skill_fire")["rect"] as Rect2).get_center())
	assert_bool(SkillNodes.is_owned(&"sword_skill_fire")).is_true()
	assert_int(Inventory.ichor()).is_less(before)
	assert_str(String(SkillNodes.equipped_skill(&"ferrum"))).is_equal("sword_skill_fire")


func test_gear_mana_reaches_the_pool() -> void:
	Loadout.test_mode = true
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	await get_tree().physics_frame
	var base: float = _hero.combat.mana_max
	Inventory.buy(&"well_stone_1")
	Inventory.buy(&"sovereign_cloak")
	Inventory.equip(&"sovereign_cloak")
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_float(_hero.combat.mana_max).is_equal_approx(base + 60.0, 0.01)
