extends GdUnitTestSuite
## Run 45 W (GG 22 Nov: "remove the old skill tree and switch to that new one and have that one fully working, including the test mode"): ONE tree. Whatever way he came into the game, Tab (the
## real `skills` action, through the HUD) opens the R38 book and nothing else: BEGIN's story (after the shrine), THE HALL, TRIALS (FREE MODE off, gated), F2 test mode, FREE MODE, and a JUMP TO beat's kit.
## In test mode the book carries its own strip (UNLOCK ALL, ALLOW ALL UPGRADES, LIMITED ICHOR); there is no TEST tab to an older screen; outside test mode there is no strip.

var _hero: Hero = null


func before_test() -> void:
	GameSettings.reset_store()
	F2Tunables.clear_for_test()
	Loadout.reset_to_defaults()
	Loadout.persist = false
	Inventory.reset_to_defaults()
	SkillNodes.reset_for_test()
	R38Nodes.reset_for_test()
	R38Nodes.save_path = "user://tests/r45_w_paths_nodes.cfg"
	Kit.reset_for_test()
	UpgradePaths.clear_picks()
	WeaponTiers.clear_forced()
	Progression.register_f2()
	R38Tree.headless_on = true
	HeroHud.enabled = false


func after_test() -> void:
	for a: StringName in InputSampler.ACTIONS:
		Input.action_release(a)
	get_tree().paused = false
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	R38Tree.headless_on = false
	Kit.force_active = -1
	Kit.reset_for_test()
	UpgradePaths.clear_picks()
	WeaponTiers.clear_forced()
	HeroHud.enabled = true
	Loadout.reset_to_defaults()
	Inventory.reset_to_defaults()
	SkillNodes.reset_for_test()
	R38Nodes.reset_for_test()
	GameSettings.reset_store()
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


## Tab as the player presses it: the real action, through the hero's HUD. Returns the screen.
func _tab() -> SkillTreeScreen:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	var hud: HeroHud = HeroHud.attach(_hero)
	if hud.screen == null:
		hud.screen = SkillTreeScreen.open_for(_hero)
		if hud.screen.is_open:
			hud.screen.close()
	await _wait(3)
	Input.action_press(&"skills")
	await _wait(3)
	Input.action_release(&"skills")
	await _wait(2)
	return hud.screen


func _expect_the_one_book(s: SkillTreeScreen, path: String) -> void:
	assert_bool(s.is_open).override_failure_message("%s: Tab did not open the book" % path).is_true()
	assert_bool(s.tree_on).override_failure_message("%s: the tree face is not the one on" % path).is_true()
	assert_bool(s._tree is R38TreeFace).override_failure_message("%s: the face is not R38TreeFace" % path).is_true()
	assert_bool(s.simple_on).override_failure_message("%s: the simple Tab is showing" % path).is_false()


func test_begin_after_the_shrine() -> void:
	Kit.force_active = 1
	Kit.reset_story()
	Kit.unlock(&"weapon")
	Kit.unlock(&"tab")
	var s: SkillTreeScreen = await _tab()
	_expect_the_one_book(s, "BEGIN")


func test_the_hall_with_the_whole_kit() -> void:
	Kit.force_active = 0  # outside the story every key is owned (the Hall, the finale, a CONTINUE past the card)
	F2Tunables.set_value(Progression.FREE_ID, true)
	var s: SkillTreeScreen = await _tab()
	_expect_the_one_book(s, "THE HALL")


func test_trials_with_free_mode_off() -> void:
	Kit.force_active = 0
	F2Tunables.set_value(Progression.FREE_ID, false)  # TRIALS plays the gated progression
	var s: SkillTreeScreen = await _tab()
	_expect_the_one_book(s, "TRIALS")


func test_f2_test_mode_has_the_strip_and_no_old_tab() -> void:
	Loadout.test_mode = true
	var s: SkillTreeScreen = await _tab()
	_expect_the_one_book(s, "F2 test mode")
	var face: R38TreeFace = s._tree as R38TreeFace
	var ids: Array[StringName] = []
	for b: Dictionary in face.test_buttons():
		ids.append(b["id"] as StringName)
		assert_bool((b["rect"] as Rect2).end.y <= 360.0).override_failure_message("a test button is off the screen").is_true()
	assert_array(ids).contains_exactly([&"unlock_all", &"limited", &"allow_all"])
	# the strip works inside the book: a switch flips, UNLOCK ALL owns every skill, the book stays open on the same face
	var before: bool = GrimoireToggles.allow_all()
	assert_bool(before).is_true()  # ALLOW ALL UPGRADES is test mode itself
	face.press_test(&"allow_all")
	assert_bool(GrimoireToggles.allow_all()).is_false()
	assert_int(face.test_buttons().size()).override_failure_message("the strip must stay to switch it back").is_equal(3)
	face.press_test(&"allow_all")
	assert_bool(GrimoireToggles.allow_all()).is_true()
	face.press_test(&"unlock_all")
	assert_bool(s.is_open and s._tree == face).is_true()
	assert_bool(face.has_method(&"show_test_view")).is_false()
	assert_bool(s.has_method(&"show_test_view")).is_false()  # the hop to the Run 9 pages is gone


func test_outside_test_mode_there_is_no_strip() -> void:
	var s: SkillTreeScreen = await _tab()
	_expect_the_one_book(s, "FREE MODE")
	assert_int((s._tree as R38TreeFace).test_buttons().size()).is_equal(0)


func test_free_mode() -> void:
	F2Tunables.set_value(Progression.FREE_ID, true)
	Kit.force_active = 0
	var s: SkillTreeScreen = await _tab()
	_expect_the_one_book(s, "FREE MODE")


func test_jump_to_a_beat_kit() -> void:
	Kit.force_active = 1
	Kit.reset_story()
	JumpTo.give_kit(JumpTo.kit_keys(JumpTo.beat("hall")))  # what a JUMP TO beat hands the hero (game/test/jump_to.gd)
	Kit.unlock(&"tab")
	var s: SkillTreeScreen = await _tab()
	_expect_the_one_book(s, "JUMP TO")


func test_no_old_tree_class_or_row_is_left() -> void:
	for gone: String in ["r35u_skill_tree", "r36k_tree_v2", "r38u_tree"]:
		assert_bool(F2Tunables.has(StringName(gone))).override_failure_message("the F2 row %s is still registered" % gone).is_false()
	Loadout.register_f2()
	for gone2: String in ["r35u_skill_tree", "r36k_tree_v2", "r38u_tree"]:
		assert_bool(F2Tunables.has(StringName(gone2))).override_failure_message("the F2 row %s is still registered by the Loadout" % gone2).is_false()
	assert_bool(FileAccess.file_exists("res://game/ui/tree/r36_tree_face.gd")).is_false()
	assert_bool(FileAccess.file_exists("res://game/ui/tree/r35_tree_face.gd")).is_false()
