extends GdUnitTestSuite
## Run 30 F item 4 (GG note 20; F2 STORY > R30 HALL ARRIVAL, ON): the climb out's far edge -> the Cairnspire card (the rest of the kit:
## Kit.unlock_rest) -> the Hall's entrance (the finale's first checkpoint); the Processional is never played. Kit forced active: before the
## card the grapple (one of "the rest") is not his; after it, it is.

var _seen: Array[String] = []


func before_test() -> void:
	F2Tunables.clear_for_test()
	GameState.reset()
	Story.headless_on = true
	Story.reset_for_test()
	Story.name_path = "user://tests/r30_f_route.cfg"
	Chain.chain_path = "user://tests/r30_f_route_chain.cfg"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://tests"))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Chain.chain_path))
	Chain.log.clear()
	ForestRoute.log.clear()
	ForestRoute.leaving = false
	ShowcaseRoute.log.clear()
	_seen.clear()
	var h: Callable = func(p: String) -> void: _seen.append(p)
	Trials.scene_handler = h
	Showcase.scene_handler = h
	Chain.scene_handler = h
	Story.scene_handler = h
	ForestRoute.scene_handler = h
	Story.register_f2()
	ShowcaseRoute.register_f2()
	Sapheart.register_f2()
	_r60_pin_rows()  # Run 60 flip proof


func after_test() -> void:
	_r60_unpin_rows()  # Run 60 flip proof
	Chain.leave()
	Chain.scene_handler = Callable()
	Chain.chain_path = "user://chain.cfg"
	Trials.scene_handler = Callable()
	Showcase.scene_handler = Callable()
	Story.scene_handler = Callable()
	ForestRoute.scene_handler = Callable()
	ForestRoute.leaving = false
	ForestRoute.log.clear()
	Showcase.begin_run = false
	Showcase.stop()
	Trials.active = false
	Trials.chain = false
	Trials.room_index = -1
	Story.reset_for_test()
	Story.headless_on = false
	Story.bot_class = &""
	F2Tunables.clear_for_test()


## BEGIN through the story to the Forest (the pick: magic).
func _to_forest() -> void:
	Showcase.start_chain(get_tree())
	for s: StringName in [&"shots", &"home", &"town", &"evening", &"card", &"road"]:
		Story.next(get_tree(), s)
	Story.pick(&"magic")
	Story.to_forest(get_tree())


## The ids of the chain's rooms as the chain plays them.
func _chain_ids() -> Array[String]:
	var out: Array[String] = []
	for r: Variant in Chain._chain_rooms():
		out.append(String((r as Dictionary).get("id", "")))
	return out


func test_climb_out_card_then_the_hall() -> void:
	F2Tunables.set_value(ShowcaseRoute.F2_ROW, true)
	F2Tunables.set_value(Sapheart.SWITCH_ROW, true)
	_to_forest()
	Kit.force_active = 1
	Kit.reset_story()
	Kit.log.clear()
	Kit._run = true
	ForestRoute.leave(get_tree())
	ForestRoute.to_card(get_tree())
	assert_str(_seen[_seen.size() - 1]).is_equal(ShowcaseRoute.JOIN_SCENE)
	ShowcaseRoute.join_done(get_tree())
	assert_str(_seen[_seen.size() - 1]).is_equal(ForestRoute.CARD_SCENE)
	assert_bool(Kit.has(&"grapple")).override_failure_message("the rest is not his before the card").is_false()
	var card: Node = (load(ForestRoute.CARD_SCENE) as PackedScene).instantiate()
	add_child(card)
	assert_array(Kit.log).override_failure_message("the card gives the rest (Kit.unlock_rest)").contains(["rest"])
	card.free()
	ForestRoute.after_card(get_tree())
	assert_str(_seen[_seen.size() - 1]).is_equal(Showcase.SCENES[&"finale"])
	assert_array(_seen).not_contains([Trials.ROOM_SCENE])
	assert_array(Chain.log).contains(["finale"])
	Kit.force_active = -1
	Kit.leave()


# Run 60 flip proof (the lead's helper, docs/goal60/FLIP_PROOF.md): this suite reads the OLD (OFF) side of these rows; pinned OFF for each case, restored after.
const _R60_PINNED: Array[StringName] = [&"r59_final_boss"]
var _r60_saved: Dictionary = {}


func _r60_pin_rows() -> void:
	for id: StringName in _R60_PINNED:
		_r60_saved[id] = F2Tunables.value(id)
		F2Tunables.set_value(id, false)


func _r60_unpin_rows() -> void:
	for id: StringName in _r60_saved:
		var v: Variant = _r60_saved[id]
		F2Tunables.set_value(id, v if v != null else _r60_default(id))
	_r60_saved.clear()


func _r60_default(id: StringName) -> bool:
	match id:
		&"r60_opening": return F2Tunables.R60_OPENING_DEFAULT
		&"r60_frame": return F2Tunables.R60_FRAME_DEFAULT
		&"r60_checkpoints": return F2Tunables.R60_CHECKPOINTS_DEFAULT
		&"r60_upgrades": return F2Tunables.R60_UPGRADES_DEFAULT
		&"r60_sfx": return F2Tunables.R60_SFX_DEFAULT
		&"r60_music": return F2Tunables.R60_MUSIC_DEFAULT
		&"r59_final_boss": return F2Tunables.R59_FINAL_BOSS_DEFAULT
	return false
