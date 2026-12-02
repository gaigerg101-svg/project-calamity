extends GdUnitTestSuite
## (Run 30 F: tests/r30_f_route_test.gd copies this harness for R30 HALL ARRIVAL.)
## Run 29 W: BEGIN's showcase route (F2 STORY > R29 SHOWCASE ROUTE, ON): ... the awakening -> the Forest -> the Sapheart (when its row is
## on) -> the climb out (rooms/forest/join_hall.tscn) -> the Hall's gate (the Processional, the only chain room) -> the finale. The Yard and
## the Gallery are not on it. OFF: Run 28's BEGIN exactly (the Cairnspire card, then every Trials room in file order). TRIALS unchanged.
## Scene changes go through the handlers: nothing is loaded for real.

var _seen: Array[String] = []


func before_test() -> void:
	F2Tunables.clear_for_test()
	GameState.reset()
	Story.headless_on = true
	Story.reset_for_test()
	Story.name_path = "user://tests/r29_w_route.cfg"
	Chain.chain_path = "user://tests/r29_w_route_chain.cfg"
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


func test_route_on_forest_sapheart_join_hall_gate_finale() -> void:
	F2Tunables.set_value(ShowcaseRoute.F2_ROW, true)
	F2Tunables.set_value(ShowcaseRoute.ARRIVAL_ROW, false)  # Run 30: this case pins R30 HALL ARRIVAL's OFF side (the Processional)
	F2Tunables.set_value(Sapheart.SWITCH_ROW, true)
	_to_forest()
	assert_bool(ShowcaseRoute.on()).is_true()
	assert_array(_seen).contains([Story.FOREST])
	ForestRoute.leave(get_tree())  # the Forest's far edge: the Sapheart
	assert_str(_seen[_seen.size() - 1]).is_equal(ForestRoute.BOSS_SCENE)
	ForestRoute.to_card(get_tree())  # the arena's exit after the kill or the spare: the climb out, never the card
	assert_str(_seen[_seen.size() - 1]).is_equal(ShowcaseRoute.JOIN_SCENE)
	assert_array(_seen).not_contains([ForestRoute.CARD_SCENE])
	assert_array(_chain_ids()).is_equal(["processional"])
	ShowcaseRoute.join_done(get_tree())  # the climb's far edge: the Hall's gate
	assert_str(_seen[_seen.size() - 1]).is_equal(Trials.ROOM_SCENE)
	assert_int(Trials.room_count()).is_equal(1)
	assert_str(String(Trials.room(Trials.room_index).get("id", ""))).is_equal("processional")
	for k: StringName in [&"ferrum", &"sagitta", &"grapple"]:  # the shrines the route skips gave their steps (the pick was magic)
		assert_bool(Chain.owns(k)).override_failure_message("owns %s" % k).is_true()
	Trials.room_done(get_tree())  # the Processional's door: the Hall
	assert_str(_seen[_seen.size() - 1]).is_equal(Showcase.SCENES[&"finale"])
	for no: String in ["room:yard", "room:gallery"]:
		assert_array(Chain.log).not_contains([no])
	assert_array(Chain.log).contains(["join", "finale"])


func test_route_on_without_the_sapheart_goes_forest_join_hall() -> void:
	F2Tunables.set_value(ShowcaseRoute.F2_ROW, true)
	F2Tunables.set_value(ShowcaseRoute.ARRIVAL_ROW, false)  # Run 30: this case pins R30 HALL ARRIVAL's OFF side (the Processional)
	F2Tunables.set_value(Sapheart.SWITCH_ROW, false)  # lane F's call: the boss off on the route
	_to_forest()
	ForestRoute.leave(get_tree())
	assert_str(_seen[_seen.size() - 1]).is_equal(ShowcaseRoute.JOIN_SCENE)
	assert_array(_seen).not_contains([ForestRoute.BOSS_SCENE, ForestRoute.CARD_SCENE])
	ShowcaseRoute.join_done(get_tree())
	Trials.room_done(get_tree())
	assert_str(_seen[_seen.size() - 1]).is_equal(Showcase.SCENES[&"finale"])


func test_route_off_is_run28_card_then_every_room() -> void:
	F2Tunables.set_value(ShowcaseRoute.F2_ROW, false)
	F2Tunables.set_value(Sapheart.SWITCH_ROW, false)
	_to_forest()
	assert_bool(ShowcaseRoute.on()).is_false()
	ForestRoute.leave(get_tree())
	assert_str(_seen[_seen.size() - 1]).is_equal(ForestRoute.CARD_SCENE)
	ForestRoute.after_card(get_tree())
	var file_ids: Array[String] = []
	for r: Variant in (Trials.data().get("rooms", []) as Array):
		file_ids.append(String((r as Dictionary).get("id", "")))
	assert_array(_chain_ids()).is_equal(file_ids)
	assert_str(String(Trials.room(Trials.room_index).get("id", ""))).is_equal("yard")
	assert_bool(Chain.owns(&"sagitta")).override_failure_message("OFF: no step given before its shrine").is_false()
	assert_array(ShowcaseRoute.log).is_empty()


func test_trials_entry_is_untouched_by_the_route() -> void:
	F2Tunables.set_value(ShowcaseRoute.F2_ROW, true)
	Trials.start(get_tree())
	var ids: Array[String] = []
	for r: Variant in Trials.rooms():
		ids.append(String((r as Dictionary).get("id", "")))
	assert_array(ids).contains(["yard", "gallery", "loft"])
	assert_array(ids).not_contains(["processional"])


func test_the_row_is_registered_at_setup() -> void:
	assert_bool(F2Tunables.get_b(ShowcaseRoute.F2_ROW, false)).override_failure_message("R29 SHOWCASE ROUTE defaults ON").is_true()
	var title_src: String = FileAccess.get_file_as_string("res://rooms/showcase/title.gd")
	assert_bool(title_src.contains("ShowcaseRoute.register_f2()")).is_true()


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
