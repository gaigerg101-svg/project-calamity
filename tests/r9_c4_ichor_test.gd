extends GdUnitTestSuite
## Run 09 C4: the Ichor loop. A drop flies to the hero and pays on arrival (purse up, the pickup flash on his chest, a log line);
## a spend in the Grimoire queues the unlock beam, which plays BEHIND him (z -1) when the book closes.

var _hero: Hero


func before_test() -> void:
	F2Tunables.clear_for_test()
	Loadout.reset_to_defaults()
	Loadout.persist = false
	Inventory.reset_to_defaults()
	HeroHud.enabled = false
	HeroCombat.showcase_only = true
	IchorDrop.log_lines.clear()
	IchorDrop.beam_pending = false


func after_test() -> void:
	get_tree().paused = false
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	HeroHud.enabled = true
	Loadout.reset_to_defaults()
	Inventory.reset_to_defaults()
	F2Tunables.end_test()


func test_a_drop_flies_to_him_and_pays_on_arrival() -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	Loadout.ichor = 0
	var d: IchorDrop = IchorDrop.spawn(get_tree(), _hero.global_position + Vector2(90.0, -30.0), 2)
	assert_object(d).is_not_null()
	var paid_at: int = -1
	for i: int in 120:
		await get_tree().physics_frame
		if paid_at < 0 and Inventory.ichor() == 2:
			paid_at = i
			assert_object(_hero.get_node_or_null(^"Ichor_pickup")).override_failure_message("the pickup flash plays on his chest").is_not_null()
	assert_int(Inventory.ichor()).is_equal(2)
	assert_int(paid_at).override_failure_message("hang %d + fly <= %d ticks" % [IchorDrop.HANG_F, IchorDrop.FLY_MAX_F]).is_less_equal(IchorDrop.HANG_F + IchorDrop.FLY_MAX_F + 2)
	assert_bool(IchorDrop.log_lines.size() > 0 and IchorDrop.log_lines[0].begins_with("pickup +2")).is_true()


func test_a_spend_in_the_grimoire_queues_the_beam_behind_him_for_when_it_closes() -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	var s: SkillTreeScreen = SkillTreeScreen.attach(_hero)
	s.open()
	Loadout.ichor = 10
	assert_str(String(s.take(&"gitem:ember_greaves"))).is_equal("bought")
	assert_int(Inventory.ichor()).override_failure_message("the purse goes down on a buy").is_equal(10 - int(Inventory.item(&"ember_greaves")["ichor_cost"]))
	assert_bool(IchorDrop.beam_pending).is_true()
	assert_object(_hero.get_node_or_null(^"Ichor_unlock")).override_failure_message("no beam while the book covers him").is_null()
	s.close()
	var beam: AnimatedSprite2D = _hero.get_node_or_null(^"Ichor_unlock") as AnimatedSprite2D
	assert_object(beam).is_not_null()
	assert_int(beam.z_index).override_failure_message("the beam is drawn behind him").is_less(0)
	assert_bool(IchorDrop.beam_pending).is_false()
