extends GdUnitTestSuite
## Night 02 A2: data/skills.json and the SkillTree. Nodes unlock in order, UNLOCK ALL is the night default, a locked skill is really off
## in play (double jump, grapple, glide, the ram, and the weapon specials), the F2 SKILLS tab has one toggle per node and the toggles
## are saved between runs.

const SCRATCH: String = "user://a2_skills_scratch.cfg"

var _hero: Hero


func before_test() -> void:
	F2Tunables.clear_for_test()
	SkillTree.reset()
	HeroHud.enabled = false
	HeroCombat.showcase_only = true


func after_test() -> void:
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	for a: StringName in [&"jump", &"attack_b"]:
		Input.action_release(a)
	HeroCombat.showcase_only = true
	HeroHud.enabled = true
	F2Tunables.save_path = F2Tunables.SAVE_PATH
	F2Tunables.disk_in_headless = false
	F2Tunables.end_test()
	SkillTree.reset()
	if FileAccess.file_exists(SCRATCH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SCRATCH))


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func test_the_file_has_the_four_moves_and_a_special_plus_an_upgrade_for_each_weapon() -> void:
	var ids: Array[StringName] = SkillTree.ids()
	for id: StringName in [&"double_jump", &"grapple", &"glide", &"ram"]:
		assert_bool(ids.has(id)).override_failure_message("missing move skill %s" % id).is_true()
	for w: StringName in [&"ferrum", &"arcanum", &"sagitta", &"umbra"]:
		var nodes: Array[StringName] = SkillTree.branch_nodes(w)
		assert_int(nodes.size()).override_failure_message("%s: one special and one upgrade" % w).is_equal(2)
		assert_str(String(SkillTree.node(nodes[0])["kind"])).is_equal("special")
		assert_str(String(SkillTree.node(nodes[1])["kind"])).is_equal("upgrade")
		var sp: Dictionary = SkillTree.special_def(w)
		assert_bool(ResourceLoader.exists("res://data/attacks/%s.tres" % sp["attack"])).override_failure_message("%s special move file" % w).is_true()
	# the movement skills are tied to the relics the hero already has
	assert_bool(SkillTree.relic_allowed(&"sigh")).is_true()
	assert_str(String(SkillTree.node(&"double_jump")["relic"])).is_equal("sigh")
	assert_str(String(SkillTree.node(&"glide")["relic"])).is_equal("wings")
	assert_str(String(SkillTree.node(&"ram")["relic"])).is_equal("rampart")


func test_unlock_all_is_on_by_default_and_unlocks_every_node() -> void:
	SkillTree.register_f2()
	assert_bool(SkillTree.unlock_all()).is_true()
	for id: StringName in SkillTree.ids():
		assert_bool(SkillTree.is_unlocked(id)).is_true()
	assert_bool(F2Tunables.get_b(SkillTree.ALL_ID, false)).is_true()


func test_without_unlock_all_nothing_is_unlocked_and_nodes_unlock_in_order() -> void:
	SkillTree.register_f2()
	F2Tunables.set_value(SkillTree.ALL_ID, false)
	for id: StringName in SkillTree.ids():
		assert_bool(SkillTree.is_unlocked(id)).override_failure_message("%s unlocked with nothing switched on" % id).is_false()
	assert_str(String(SkillTree.next_locked(&"movement"))).is_equal("double_jump")
	SkillTree.unlock(&"glide")  # the third node: the two before it come on with it
	assert_bool(SkillTree.is_unlocked(&"double_jump")).is_true()
	assert_bool(SkillTree.is_unlocked(&"grapple")).is_true()
	assert_bool(SkillTree.is_unlocked(&"glide")).is_true()
	assert_bool(SkillTree.is_unlocked(&"ram")).is_false()
	assert_str(String(SkillTree.next_locked(&"movement"))).is_equal("ram")
	SkillTree.lock(&"double_jump")  # the first one off: the ones after it go off with it
	assert_bool(SkillTree.is_unlocked(&"grapple")).is_false()
	assert_bool(SkillTree.is_unlocked(&"glide")).is_false()
	# an upgrade needs its special
	SkillTree.unlock(&"ferrum_upgrade")
	assert_bool(SkillTree.is_unlocked(&"ferrum_special")).is_true()
	assert_float(SkillTree.mod(&"ferrum", &"hit_refund_add")).is_equal(2.0)
	SkillTree.lock(&"ferrum_special")
	assert_float(SkillTree.mod(&"ferrum", &"hit_refund_add")).is_equal(0.0)


func test_unlock_all_does_not_switch_the_upgrades_on() -> void:
	SkillTree.register_f2()
	assert_bool(SkillTree.is_unlocked(&"ferrum_upgrade")).is_true()
	assert_float(SkillTree.mod(&"ferrum", &"hit_refund_add")).override_failure_message("the base numbers must be what GG feels by default").is_equal(0.0)
	SkillTree.unlock(&"ferrum_upgrade")  # its own row switched on
	assert_float(SkillTree.mod(&"ferrum", &"hit_refund_add")).is_equal(2.0)
	assert_float(SkillTree.mod(&"arcanum", &"mana_max_add")).is_equal(0.0)


func test_a_locked_movement_skill_is_really_off_in_play() -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	_hero.relics.set_from(["sigh", "line", "rampart", "wings"])
	await _wait(2)
	assert_bool(_hero.has_double_jump).is_true()
	assert_bool(_hero.grapple.enabled()).is_true()
	assert_bool(_hero.rampart.enabled()).is_true()
	assert_bool(_hero.relics.has(&"wings")).is_true()
	F2Tunables.set_value(SkillTree.ALL_ID, false)
	assert_bool(_hero.has_double_jump).override_failure_message("double jump with its skill locked").is_false()
	assert_bool(_hero.grapple.enabled()).is_false()
	assert_bool(_hero.rampart.enabled()).is_false()
	assert_bool(_hero.relics.has(&"wings")).is_false()
	SkillTree.unlock(&"grapple")  # grapple needs double jump before it: both come on
	assert_bool(_hero.has_double_jump).is_true()
	assert_bool(_hero.grapple.enabled()).is_true()
	assert_bool(_hero.rampart.enabled()).is_false()
	F2Tunables.set_value(SkillTree.ALL_ID, true)
	assert_bool(_hero.rampart.enabled()).is_true()


func test_a_locked_special_is_off_and_an_unlocked_one_works_without_unlock_all() -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	await _wait(2)
	F2Tunables.set_value(SkillTree.ALL_ID, false)
	assert_dict(SkillTree.special_for(&"ferrum")).is_empty()
	assert_str(String(SkillTree.special_def(&"ferrum")["attack"])).is_equal("ferrum_dash_slash")
	SkillTree.unlock(&"ferrum_special")
	assert_str(String(SkillTree.special_for(&"ferrum")["attack"])).is_equal("ferrum_dash_slash")
	assert_dict(SkillTree.special_for(&"arcanum")).is_empty()
	Input.action_press(&"attack_b")
	await _wait(3)
	Input.action_release(&"attack_b")
	assert_int(_hero.combat.specials).is_equal(1)


func test_the_glide_slows_the_fall_only_while_jump_is_held() -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y - 400.0), "crisp")
	_hero.relics.set_from(["wings"])
	await _wait(2)
	_hero.set_state(&"air")
	_hero.velocity = Vector2.ZERO
	var free_vy: float = 0.0
	for i: int in 30:
		await _wait(1)
		free_vy = _hero.velocity.y
	_hero.global_position.y = MoveKit.FLOOR_Y - 400.0
	_hero.velocity = Vector2.ZERO
	Input.action_press(&"jump")
	var glide_vy: float = 0.0
	for i: int in 30:
		await _wait(1)
		glide_vy = maxf(glide_vy, _hero.velocity.y)
	Input.action_release(&"jump")
	assert_float(free_vy).override_failure_message("the free fall was only %.0f px/s" % free_vy).is_greater(150.0)
	assert_float(glide_vy).override_failure_message("glide fall %.0f px/s" % glide_vy).is_less_equal(60.5)
	F2Tunables.set_value(SkillTree.ALL_ID, false)  # glide locked: holding jump no longer slows the fall
	Hero.float_on()
	F2Tunables.set_value(&"r12a_float", false)  # Run 12 A5: a held Jump is the float now; this pins the glide relic alone
	_hero.global_position.y = MoveKit.FLOOR_Y - 400.0
	_hero.velocity = Vector2.ZERO
	Input.action_press(&"jump")
	var locked_vy: float = 0.0
	for i: int in 30:
		await _wait(1)
		locked_vy = maxf(locked_vy, _hero.velocity.y)
	Input.action_release(&"jump")
	assert_float(locked_vy).is_greater(150.0)


func test_the_f2_skills_tab_has_a_toggle_per_node_and_leaves_the_hidden_weapons_out() -> void:
	SkillTree.register_f2()
	var ids: Array = F2Tunables.rows(SkillTree.TAB).map(func(r: Dictionary) -> StringName: return r["id"])
	assert_bool(ids.has(SkillTree.ALL_ID)).is_true()
	for id: StringName in [&"double_jump", &"grapple", &"glide", &"ram", &"ferrum_special", &"ferrum_upgrade", &"arcanum_special", &"arcanum_upgrade"]:
		assert_bool(ids.has(SkillTree.toggle_id(id))).override_failure_message("no F2 toggle for %s" % id).is_true()
		assert_str(String(F2Tunables.row(SkillTree.toggle_id(id))["kind"])).is_equal("toggle")
	assert_bool(ids.has(SkillTree.toggle_id(&"sagitta_special"))).override_failure_message("the hidden bow is in the tab").is_false()
	HeroCombat.showcase_only = false
	SkillTree.register_f2()
	ids = F2Tunables.rows(SkillTree.TAB).map(func(r: Dictionary) -> StringName: return r["id"])
	assert_bool(ids.has(SkillTree.toggle_id(&"sagitta_special"))).is_true()
	assert_bool(ids.has(SkillTree.toggle_id(&"umbra_upgrade"))).is_true()


func test_the_toggles_are_saved_between_runs() -> void:
	F2Tunables.save_path = SCRATCH
	F2Tunables.disk_in_headless = true
	F2Tunables.persist = true
	SkillTree.register_f2()
	F2Tunables.set_value(SkillTree.ALL_ID, false)
	SkillTree.unlock(&"grapple")
	assert_bool(FileAccess.file_exists(SCRATCH)).is_true()
	# the next launch: everything forgotten, the file read again
	F2Tunables.end_test()
	F2Tunables.save_path = SCRATCH
	F2Tunables.disk_in_headless = true
	SkillTree.register_f2()
	assert_bool(SkillTree.unlock_all()).is_false()
	assert_bool(SkillTree.is_unlocked(&"grapple")).is_true()
	assert_bool(SkillTree.is_unlocked(&"double_jump")).is_true()
	assert_bool(SkillTree.is_unlocked(&"glide")).is_false()


func test_a_headless_run_never_reads_what_gg_saved() -> void:
	F2Tunables.end_test()  # the real defaults: persist on, headless
	assert_bool(F2Tunables.disk_in_headless).is_false()
	F2Tunables.add_toggle("SCRATCH", &"a2_scratch_probe", "PROBE", "probe", true)
	F2Tunables.set_value(&"a2_scratch_probe", false)
	F2Tunables.end_test()
	assert_bool(F2Tunables.get_b(&"a2_scratch_probe", true)).override_failure_message("a headless run wrote to the saved file").is_true()
