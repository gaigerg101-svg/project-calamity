extends GdUnitTestSuite
## Run 27 lane T (GG's DECIDE default, 16 Nov): a level-up moment (beam, chime, card) only when a level gives something you can see (health,
## mana: never damage %, never a ring-2 stat), and at most one a room. The stats still apply silently. Nothing here writes GG's files.

var _room: Node
var _was: Node


func before_test() -> void:
	Loadout.xp_in_headless = true
	F2Tunables.clear_for_test()
	Loadout.reset_to_defaults()
	Loadout.persist = false
	Inventory.reset_to_defaults()
	HeroHud.enabled = false
	LevelUpMoment.log_lines.clear()
	LevelUpMoment.plays = 0
	LevelUpMoment.skipped = 0
	Loadout.moment.clear_card()


func after_test() -> void:
	Loadout.xp_in_headless = false
	HeroHud.enabled = true
	Loadout.moment.clear_card()
	Loadout.reset_to_defaults()
	Inventory.reset_to_defaults()
	F2Tunables.end_test()
	if is_instance_valid(_room):
		if get_tree().current_scene == _room:
			get_tree().current_scene = _was
		_room.free()
	_room = null


func test_a_damage_level_is_quiet_but_its_stat_applies() -> void:
	Loadout.xp = Levels.xp_at(3)
	Loadout.add_xp(Levels.xp_at(4) - Levels.xp_at(3))  # level 4: +4% damage
	assert_int(Loadout.level()).is_equal(4)
	assert_int(LevelUpMoment.plays).override_failure_message("a damage level shows no card").is_equal(0)
	assert_int(LevelUpMoment.skipped).is_equal(1)
	assert_float(Loadout.level_stat(&"damage_pct")).override_failure_message("the stat still applies").is_equal(4.0)


func test_one_card_a_room_and_a_new_room_gets_its_own() -> void:
	Loadout.add_xp(8)  # level 2: +1 health: shown
	assert_int(LevelUpMoment.plays).is_equal(1)
	Loadout.add_xp(12)  # level 3: +10 mana: visible, but this room already had its card
	assert_int(Loadout.level()).is_equal(3)
	assert_int(LevelUpMoment.plays).override_failure_message("one card a room").is_equal(1)
	assert_float(Loadout.level_stat(&"max_mana")).is_equal(10.0)
	_room = Node.new()
	get_tree().root.add_child(_room)
	_was = get_tree().current_scene
	get_tree().current_scene = _room  # the next room
	Loadout.add_xp(Levels.xp_at(5) - Loadout.xp)  # through level 4 (damage, quiet) to level 5 (+1 health, shown)
	assert_int(Loadout.level()).is_equal(5)
	assert_int(LevelUpMoment.plays).override_failure_message("the new room's health level shows").is_equal(2)
	assert_str(LevelUpMoment.last_card).is_equal("LEVEL 5: +1 HEALTH")
	get_tree().current_scene = _was


func test_the_card_stats_are_health_and_mana_only() -> void:
	assert_array(LevelUpMoment.card_stats()).contains_exactly_in_any_order(["max_hp", "max_mana"])
