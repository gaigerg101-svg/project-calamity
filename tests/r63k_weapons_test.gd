extends GdUnitTestSuite
## Run 63 lane K (C3, SKILLS > R63 THREE WEAPONS; GG 1 Dec: "you unlock all wepaons at the start from sister you just click each of the 3 to activate").
##   OFF: Run 62: the pick gives ONE weapon; the other two are locked in the chain and Tab says ANOTHER CLASS.
##   ON: the stage's three takes (R63Weapons.take): during the stage only the taken ones are his; after the third all three; the first take is the
##   story's pick (ClassPick / Story), each take puts that weapon in hand. An OLD save (a Run 62 checkpoint with one class) is all three at once
##   (nothing written: the rule reads the kit). His own save copy (calamity-saves-backup/r63_start, copied into user://tests/) loads unchanged.

const HIS_COPY: String = "C:/Users/gaige/calamity-saves-backup/r63_start/chain.cfg"

var _seen: Array[String] = []


func before_test() -> void:
	F2Tunables.clear_for_test()
	GameState.reset()
	Kit.reset_for_test()
	HeroCombat.showcase_only = true
	Inventory.reset_to_defaults()
	Loadout.reset_to_defaults()
	Story.headless_on = true
	Story.reset_for_test()
	Story.name_path = "user://tests/r63k_weapons_story.cfg"
	Chain.chain_path = "user://tests/r63k_weapons_chain.cfg"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://tests"))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Chain.chain_path))
	_seen.clear()
	var h: Callable = func(p: String) -> void: _seen.append(p)
	Trials.scene_handler = h
	Showcase.scene_handler = h
	Chain.scene_handler = h
	Story.scene_handler = h
	Story.register_f2()
	ClassPick.reset()


func after_test() -> void:
	Chain.leave()
	Chain.active = false
	Chain.scene_handler = Callable()
	Chain.chain_path = "user://chain.cfg"
	Trials.scene_handler = Callable()
	Showcase.scene_handler = Callable()
	Story.scene_handler = Callable()
	Showcase.begin_run = false
	Showcase.stop()
	Trials.active = false
	Trials.chain = false
	Story.reset_for_test()
	Story.headless_on = false
	Story.name_path = "user://story.cfg"
	var w: Node = get_tree().root.get_node_or_null(^"StoryWatch")
	if w != null:
		w.free()
	ClassPick.reset()
	Kit.reset_for_test()
	F2Tunables.end_test()


func _row(on: bool) -> void:
	F2Tunables.set_value(R63Scope.ROW_THREE_WEAPONS, on)


func test_off_the_pick_gives_one_weapon() -> void:
	_row(false)
	Showcase.start_chain(get_tree())
	Story.pick(&"magic")
	assert_bool(Progression.unlocked(&"arcanum")).is_true()
	assert_bool(Progression.unlocked(&"sagitta")).is_false()
	assert_bool(R61TabWhy.weapon_not_his(&"sagitta")).is_true()
	R63Weapons.take(&"bow")  # the stage's call does nothing to ownership with the row OFF
	assert_bool(R63Weapons.owns(&"sagitta")).is_false()


func test_on_the_stage_takes_each_then_all_three_are_his() -> void:
	_row(true)
	Showcase.start_chain(get_tree())
	R63Weapons.take(&"bow")
	assert_bool(R63Weapons.picking).is_true()
	assert_str(String(ClassPick.current())).is_equal("bow")
	assert_str(String(Loadout.weapon)).is_equal("sagitta")
	assert_bool(Progression.unlocked(&"sagitta")).is_true()
	assert_bool(Progression.unlocked(&"ferrum")).override_failure_message("not taken yet: not his during the stage").is_false()
	R63Weapons.take(&"sword")
	R63Weapons.take(&"sword")  # a second press on a taken one does nothing
	assert_int(R63Weapons.taken_n()).is_equal(2)
	assert_str(String(Loadout.weapon)).is_equal("ferrum")
	R63Weapons.take(&"magic")
	assert_bool(R63Weapons.all_taken()).is_true()
	assert_bool(R63Weapons.picking).is_false()
	for w: StringName in [&"ferrum", &"arcanum", &"sagitta"]:
		assert_bool(Progression.unlocked(w)).override_failure_message("%s after the stage" % w).is_true()
		assert_bool(R61TabWhy.weapon_not_his(w)).is_false()
	assert_str(String(ClassPick.current())).override_failure_message("the first take is the story's class").is_equal("bow")


func test_on_an_old_one_class_save_has_all_three_at_once() -> void:
	_row(false)
	Showcase.start_chain(get_tree())
	Story.pick(&"magic")
	var cp: Dictionary = Story.to_checkpoint()  # a Run 62 checkpoint: one class, the weapon in the kit
	Chain.leave()
	_row(true)
	Chain.active = true
	Kit.from_checkpoint(cp)
	Story.from_checkpoint(cp)
	for w: StringName in [&"ferrum", &"arcanum", &"sagitta"]:
		assert_bool(Progression.unlocked(w)).override_failure_message("%s from an old save" % w).is_true()
	assert_str(String(Loadout.weapon)).is_equal("arcanum")


func test_on_a_fresh_profile_owns_none_before_the_pick() -> void:
	_row(true)
	Showcase.start_chain(get_tree())
	for w: StringName in [&"ferrum", &"arcanum", &"sagitta"]:
		assert_bool(R63Weapons.owns(w)).override_failure_message("%s before the pick" % w).is_false()


func test_a_switch_crosses_a_scene_change_only_with_the_row_on() -> void:
	var h: Hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	for on: bool in [false, true]:
		_row(on)
		Loadout.set_value("weapon", &"ferrum")
		h.combat.select_weapon(&"ferrum")
		assert_bool(h.combat.select_weapon(&"sagitta")).is_true()
		assert_str(String(h.combat.weapon)).is_equal("sagitta")
		assert_str(String(Loadout.weapon)).override_failure_message("row %s" % str(on)).is_equal("sagitta" if on else "ferrum")
	MoveKit.drop(h)


func test_his_save_copy_loads_and_is_never_written() -> void:
	if not FileAccess.file_exists(HIS_COPY):
		return  # the backup is on GG's PC only
	var dst: String = "user://tests/r63k_his_chain.cfg"
	var src_txt: String = FileAccess.get_file_as_string(HIS_COPY)
	var f: FileAccess = FileAccess.open(dst, FileAccess.WRITE)
	f.store_string(src_txt)
	f.close()
	Chain.chain_path = dst
	_row(true)
	var cp: Dictionary = Chain.load_checkpoint()
	if not cp.is_empty():  # a checkpoint: CONTINUE restores the kit; past the pick all three are his
		Chain.active = true
		Kit.from_checkpoint(cp)
		Story.from_checkpoint(cp)
		if Kit.has(&"weapon"):
			for w: StringName in [&"ferrum", &"arcanum", &"sagitta"]:
				assert_bool(Progression.unlocked(w)).is_true()
	assert_str(FileAccess.get_file_as_string(dst)).override_failure_message("the copy is read, never written").is_equal(src_txt)
