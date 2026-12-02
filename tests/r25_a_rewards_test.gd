extends GdUnitTestSuite
## Run 25 lane A (item 1), cut by GG live (15 Nov, RETIRE_LIST R25-A3: "there shouldn't be a new upgrade after every single room"): BEGIN
## has ONE reward (data/chain.json "rewards"), the Anchor Greaves at the Chapel, from data/gear.json as it is. Given once (the altar, or the
## door when walked past), worn at once in a free slot or kept in the Grimoire when the slot is full; no other room has one; only in BEGIN
## (TRIALS gives none); the chain takes it back when it ends (and at the next start after a game closed mid-chain); CONTINUE from a later
## room backfills it (an old chain.cfg has none). Never an item that adds reach or eases the tuned finale. Scene changes go through the
## scene handlers; the chain file is a temp path.

const BANNED: Array[String] = ["gale_quill", "skystep_anklet", "grip_gauntlets", "veil_hollow", "seraph_wings", "gale_boots", "veilwalkers", "ember_greaves"]

var _seen: Array[String] = []


class FakeRoom extends Node:
	var exit_open: bool = false
	var hero: Node2D = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.set_value(&"r34u_short_hints", false)  # Run 34 U: this old suite pins Run 33's key card / card text, the OFF side of F2 FEEL > R34 SHORT HINTS (the ON side: tests/r34_u_hints_test.gd)
	GameState.reset()
	Inventory.reset_to_defaults()
	Chain.chain_path = "user://tests/r25_a_rewards_test.cfg"
	DirAccess.remove_absolute(Chain.chain_path)
	Chain.log.clear()
	Chain.reward_lines.clear()
	BigMoment.reset_for_test()
	Trials.active = false
	Trials.chain = false
	Trials.room_index = -1
	Trials.run_no = 0
	_seen.clear()
	var h: Callable = func(p: String) -> void: _seen.append(p)
	Trials.scene_handler = h
	Showcase.scene_handler = h
	Chain.scene_handler = h


func after_test() -> void:
	Chain.leave()
	Chain.scene_handler = Callable()
	Chain.chain_path = "user://chain.cfg"
	Trials.scene_handler = Callable()
	Showcase.scene_handler = Callable()
	Showcase.begin_run = false
	Trials.active = false
	Trials.chain = false
	Trials.room_index = -1
	Inventory.reset_to_defaults()
	Loadout.set_value("accessory:0", &"")
	Loadout.set_value("accessory:1", &"")
	F2Tunables.end_test()


func _begin() -> void:
	Showcase.start_chain(get_tree())
	Chain.after_opening(get_tree())


func _table() -> Dictionary:
	return Chain.data().get("rewards", {}) as Dictionary


## The chain's room index of a room id.
func _index_of(id: String) -> int:
	return Chain.room_index_of(id, -1)


func _go_to(id: String) -> void:
	var guard: int = 0
	while Trials.chain_mode() and Chain.room_id(Trials.room_index) != id and guard < 20:
		guard += 1
		Trials.room_done(get_tree())


func test_one_reward_the_chapels_boots_none_that_adds_reach() -> void:
	var t: Dictionary = _table()
	assert_int(t.size()).is_equal(1)
	assert_str(String(t.get("chapel", ""))).is_equal("anchor_greaves")
	for v: Variant in t.values():
		var id: String = String(v)
		var row: Dictionary = Inventory.item(StringName(id))
		assert_bool(row.is_empty()).is_false()
		assert_bool(BANNED.has(id)).is_false()
		assert_bool(bool(row.get("hidden", false))).is_false()
		var st: Dictionary = row.get("stats", {}) as Dictionary
		assert_bool(st.has("air_jumps") or st.has("flight_time")).is_false()
		assert_float(float(st.get("run_speed_mult", 1.0))).is_less_equal(1.15)
		assert_float(float(st.get("damage_taken_mult", 1.0))).is_greater_equal(1.0)
		assert_str(String(BigMoment.CARDS.get(StringName(id), ""))).is_not_empty()


func test_only_the_chapel_gives_one_once_and_wears_it() -> void:
	_begin()
	var got: Array[String] = []
	var guard: int = 0
	while Trials.chain_mode() and guard < 20:
		guard += 1
		var i: int = Trials.room_index
		var rid: String = Chain.room_id(i)
		if rid == "chapel":
			assert_bool(Chain.reward_pending(i)).is_true()
			assert_bool(Chain.take_reward(i)).is_true()
			assert_bool(Chain.take_reward(i)).is_false()  # once
			got.append(String(Chain.reward_of(i)))
		else:
			assert_bool(Chain.reward_pending(i)).override_failure_message("%s has a reward" % rid).is_false()
			assert_bool(Chain.take_reward(i)).is_false()
		Trials.room_done(get_tree())
	assert_array(got).is_equal(["anchor_greaves"])
	assert_int(BigMoment.plays).is_equal(1)
	assert_str(String(Inventory.equipped_in(&"boots"))).is_equal("anchor_greaves")
	for id: StringName in [&"storm_choker", &"well_stone_1", &"whisper_rapier"]:
		assert_bool(Inventory.owns(id)).is_false()
	assert_str(String(Chain.where)).is_equal("finale")


func test_a_reward_walked_past_comes_through_the_door() -> void:
	_begin()
	_go_to("chapel")
	Trials.room_done(get_tree())
	assert_bool(Inventory.owns(&"anchor_greaves")).is_true()
	assert_bool(Chain.reward_lines.back().ends_with(":quiet")).is_true()
	assert_int(BigMoment.plays).is_equal(0)


func test_a_full_slot_keeps_it_in_the_grimoire() -> void:
	_begin()
	Inventory.give(&"gale_boots")  # the player's own boots (not a reward)
	Inventory.equip(&"gale_boots")
	var ci: int = _index_of("chapel")
	assert_bool(Chain.give_reward(ci, true)).is_true()
	assert_bool(Inventory.owns(&"anchor_greaves")).is_true()
	assert_bool(Inventory.wears(&"anchor_greaves")).is_false()
	assert_str(BigMoment.last_card).is_equal("ANCHOR GREAVES: IN THE GRIMOIRE, TAB")
	assert_str(String(Inventory.equipped_in(&"boots"))).is_equal("gale_boots")  # his own stay on


func test_trials_gives_none() -> void:
	Trials.start(get_tree())
	assert_bool(Trials.active).is_true()
	assert_bool(Chain.active).is_false()
	for i: int in Trials.room_count():
		assert_bool(Chain.reward_pending(i)).is_false()
		assert_bool(Chain.take_reward(i)).is_false()
	assert_bool(Inventory.owns(&"anchor_greaves")).is_false()


func test_leaving_the_chain_takes_it_back() -> void:
	_begin()
	Chain.give_reward(_index_of("chapel"), false)
	assert_bool(Inventory.wears(&"anchor_greaves")).is_true()
	Chain.leave()
	assert_bool(Inventory.owns(&"anchor_greaves")).is_false()
	assert_bool(Inventory.wears(&"anchor_greaves")).is_false()


func test_a_game_closed_mid_chain_leaves_nothing_behind() -> void:
	_begin()
	Chain.give_reward(_index_of("chapel"), false)
	var cf: ConfigFile = ConfigFile.new()
	cf.load(Chain.chain_path)
	assert_array(cf.get_value(Chain.OUTSIDE, "reward_items", []) as Array).contains(["anchor_greaves"])
	# the game closes: nothing runs leave(); the next start resets the bag and puts the player's own things back
	Chain.active = false
	Inventory.reset_to_defaults()
	Inventory.give(&"anchor_greaves")  # (as if it had been carried over)
	Inventory.equip(&"anchor_greaves")
	Chain.restore_outside()
	assert_bool(Inventory.owns(&"anchor_greaves")).is_false()
	cf.load(Chain.chain_path)
	assert_array(cf.get_value(Chain.OUTSIDE, "reward_items", []) as Array).is_empty()


func test_continue_after_the_chapel_backfills_its_boots() -> void:
	_begin()
	var pi: int = _index_of("processional")
	# an old checkpoint (no "rewards" key) at the Processional, as Run 24 wrote it
	Chain.save_checkpoint({"step": "room", "room": pi, "room_id": "processional"})
	var cf: ConfigFile = ConfigFile.new()
	cf.load(Chain.chain_path)
	cf.erase_section_key(Chain.SECTION, "rewards")
	cf.save(Chain.chain_path)
	Chain.leave()
	assert_bool(Inventory.owns(&"anchor_greaves")).is_false()
	assert_bool(Chain.continue_run(get_tree())).is_true()
	assert_int(Trials.room_index).is_equal(pi)
	assert_bool(Inventory.wears(&"anchor_greaves")).is_true()
	assert_int(BigMoment.plays).is_equal(0)  # backfills are quiet


func test_continue_at_the_chapel_leaves_it_on_the_altar() -> void:
	_begin()
	var ci: int = _index_of("chapel")
	Chain.save_checkpoint({"step": "room", "room": ci, "room_id": "chapel"})
	Chain.leave()
	Chain.continue_run(get_tree())
	assert_bool(Chain.reward_pending(ci)).is_true()
	assert_bool(Inventory.owns(&"anchor_greaves")).is_false()


func test_continue_keeps_it_when_it_was_taken_in_the_saved_room() -> void:
	_begin()
	var ci: int = _index_of("chapel")
	Chain.save_checkpoint({"step": "room", "room": ci, "room_id": "chapel"})
	_go_to("chapel")
	Chain.take_reward(ci)
	Chain.leave()
	Chain.continue_run(get_tree())
	assert_bool(Inventory.owns(&"anchor_greaves")).is_true()
	assert_bool(Chain.reward_pending(ci)).is_false()


func test_the_altar_fires_on_a_clear_room_when_he_stands_on_it() -> void:
	_begin()
	_go_to("chapel")
	var ci: int = Trials.room_index
	var room: FakeRoom = FakeRoom.new()
	var h: Node2D = Node2D.new()
	room.add_child(h)
	room.hero = h
	add_child(room)
	var at: Vector2 = Vector2(400.0, 320.0)
	var n: Node = Chain.add_reward_altar(room, ci, at)
	h.global_position = at
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_bool(Chain.reward_pending(ci)).is_true()  # the room is not clear: the altar is not lit
	room.exit_open = true
	h.global_position = at + Vector2(40.0, 0.0)
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_bool(Chain.reward_pending(ci)).is_true()  # too far
	h.global_position = at + Vector2(-10.0, -2.0)
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_bool(Chain.reward_pending(ci)).is_false()
	assert_bool(bool(n.get(&"fired"))).is_true()
	assert_int(BigMoment.plays).is_equal(1)
	room.queue_free()


## The glyph over the altar (and in the big moment): every weapon's and reward's drawing with its light rim, never a gold pixel.
func test_every_glyph_is_drawn_and_never_gold() -> void:
	var keys: Array[StringName] = [&"grapple", &"arcanum", &"sagitta"]
	for v: Variant in _table().values():
		keys.append(StringName(String(v)))
	for k: StringName in keys:
		var tex: Texture2D = BigMoment.glyph(k)
		assert_object(tex).override_failure_message("%s has no glyph" % k).is_not_null()
		var img: Image = tex.get_image()
		var solid: int = 0
		var gold: int = 0
		for y: int in img.get_height():
			for x: int in img.get_width():
				var c: Color = img.get_pixel(x, y)
				if c.a > 0.5:
					solid += 1
					assert_float(c.a).is_equal(1.0)
					if BigMoment._goldish(c):
						gold += 1
		assert_int(solid).is_greater(20)
		assert_int(gold).override_failure_message("%s: %d gold px" % [k, gold]).is_equal(0)
		for c: Color in BigMoment.ramp(k):
			assert_bool(BigMoment._goldish(c)).is_false()
