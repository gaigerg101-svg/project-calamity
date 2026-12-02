extends GdUnitTestSuite
## Run 10 lane D: the Grimoire's gear half reads at a glance (owned and for-sale groups apart, equipped items say where they are worn,
## empty slots show what fits), one-style icons for every item, pooled damage numbers (three drawn sizes, stacking, blink out),
## the new sound events exist (silent until they have files) and the loudness trims never touch a locked id.


func before_test() -> void:
	F2Tunables.clear_for_test()


func after_test() -> void:
	F2Tunables.end_test()


func test_owned_and_for_sale_are_two_groups_that_never_overlap() -> void:
	var own: Array[StringName] = GearPanel.owned_items()
	var sale: Array[StringName] = GearPanel.sale_items()
	var shown: int = Inventory.items().filter(func(r: Dictionary) -> bool: return not bool(r.get("hidden", false)) and not r.has("weapon")).size()  # Run 11 D: hidden rows; Run 12 D: forms are on ARMS
	assert_int(own.size() + sale.size()).is_equal(shown)
	var rects: Array[Rect2] = []
	for i: int in GearPanel.grid_items().size():
		var r: Rect2 = GearPanel.grid_rect(i)
		for q: Rect2 in rects:
			assert_bool(r.intersects(q)).override_failure_message("cell %d overlaps" % i).is_false()
		assert_bool(GearPanel.PANEL.encloses(r)).override_failure_message("cell %d at %s outside the panel" % [i, r]).is_true()
		assert_bool(r.end.y <= GearPanel.INFO.position.y).override_failure_message("cell %d runs into the info box" % i).is_true()
		rects.append(r)


func test_an_equipped_item_names_its_slot() -> void:
	var worn: StringName = Inventory.equipped_in(&"weapon_main")
	assert_str(String(worn)).is_not_empty()
	assert_str(String(GearPanel.worn_slot(worn))).is_equal("weapon_main")
	assert_str(GearPanel.slot_label(&"boots")).is_equal("Boots")
	for s: StringName in GearPanel.SLOTS:
		assert_object(GearPanel.silhouette(s)).override_failure_message("no silhouette for %s" % s).is_not_null()


func test_every_item_has_a_one_style_icon() -> void:
	for r: Dictionary in Inventory.items():
		var id: StringName = StringName(str(r["id"]))
		var t: Texture2D = UiStyle.item_icon(id)
		assert_object(t).override_failure_message("no icon for %s" % id).is_not_null()
		assert_str(t.resource_path).override_failure_message("%s uses an old icon" % id).contains("/icons/r10/")
		assert_int(t.get_width()).is_equal(16)


func test_damage_numbers_pool_stack_and_go() -> void:
	var dn: DamageNumbers = DamageNumbers.of_tree(get_tree())
	var before: int = dn.live_count()
	dn.add(Vector2(100, 100), 3, Color.WHITE)
	dn.add(Vector2(100, 100), 3, Color.WHITE)
	assert_int(dn.live_count()).is_equal(before + 2)
	var ys: Array[float] = []
	for d: Dictionary in dn._live.slice(dn._live.size() - 2):
		ys.append((d["pos"] as Vector2).y)
	assert_float(ys[1]).override_failure_message("the second number stacks above the first").is_less(ys[0])
	for i: int in 40:
		dn.add(Vector2(float(i * 30), 50), 2, Color.WHITE)
	assert_int(dn.live_count()).is_less_equal(DamageNumbers.POOL)
	for i: int in DamageNumbers.LIFE_F + 2:
		await get_tree().physics_frame
	assert_int(dn.live_count()).is_equal(0)
	assert_int(DamageNumbers.rise(6)).is_equal(6)
	assert_int(DamageNumbers.rise(12)).is_equal(8)


func test_damage_number_spawn_forwards_to_the_pool() -> void:
	var dn: DamageNumbers = DamageNumbers.of_tree(get_tree())
	var n0: int = dn.spawned
	var old: DamageNumber = DamageNumber.spawn(get_tree(), Vector2(10, 10), 4)
	assert_object(old).override_failure_message("R10 DAMAGE NUMBERS on: no old label node").is_null()
	assert_int(dn.spawned).is_equal(n0 + 1)


func test_the_new_sound_events_exist_and_locked_ids_have_no_trim() -> void:
	var m: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/sfx_map.json")) as Dictionary
	var evs: Dictionary = m["events"] as Dictionary
	for ev: StringName in SoundCues.NEW_EVENTS:
		assert_bool(evs.has(String(ev))).override_failure_message("no event %s" % ev).is_true()
	var locks: Dictionary = (JSON.parse_string(FileAccess.get_file_as_string("res://data/gg_locks.json")) as Dictionary)["sounds"] as Dictionary
	for k: Variant in locks.keys():
		if String(k).begins_with("_"):
			continue
		# Run 11: the trims GG heard with a sound are locked with it (value.trim_db); a locked id may not gain a NEW trim.
		var want: float = float(((locks[k] as Dictionary)["value"] as Dictionary).get("trim_db", 0.0))
		assert_float(SoundCues.trim_db(StringName(String(k)))).override_failure_message("locked %s has a trim that is not its locked one" % k).is_equal_approx(want, 0.001)


func test_the_greaves_and_warp_signals_play_their_events_once() -> void:
	SoundCues.register_f2()
	SoundCues.reset_voices()
	SoundCues.id_log.clear()
	Events.greaves_top_speed.emit(true)
	Events.greaves_top_speed.emit(false)
	Events.warp_out.emit(Vector2.ZERO, Vector2.RIGHT)
	Events.warp_in.emit(Vector2.ZERO)
	var ids: Array[String] = []
	for e: Dictionary in SoundCues.id_log:
		ids.append(String(e["id"]))
	assert_int(ids.count("greaves_kick")).override_failure_message("ids %s" % [ids]).is_equal(1)
	assert_int(ids.count("warp_out")).is_equal(1)
	assert_int(ids.count("warp_in")).is_equal(1)
