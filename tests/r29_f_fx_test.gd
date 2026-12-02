extends GdUnitTestSuite
## Run 29 lane F: the pixelfx pass (F2 FX > R29 PIXELFX, ON). Every sheet the pass spawns is in the catalog and loads; the crunch picks its
## spark by tier (heavy / kill / punch / kick; light keeps Run 28's) ON and Run 28's single spark OFF; a Sapheart root bursts in bark debris
## ON and Run 28's dust OFF; its kill spawns the leaf storm instead of the code bits ON.

const FLOOR_Y: float = MoveKit.FLOOR_Y
const IDS: Array[StringName] = [&"r29f_hit_light", &"r29f_hit_heavy", &"r29f_hit_kill", &"r29f_punch", &"r29f_kick_rise", &"r29f_kick_land",
	&"r29f_dash_dust", &"r29f_dash_wind", &"r29f_ricochet", &"r29f_drip", &"r29f_leaf", &"r29f_root_burst",
	&"r29f_pod_thorns", &"r29f_tear", &"r29f_kill_leaves", &"r29f_spare_bloom", &"r29f_maw_bite", &"r29f_log_land", &"r29f_crow_dive",
	&"r29f_husk_burst", &"r29f_bark_death"]

var _hero: Hero
var _boss: Sapheart


func before_test() -> void:
	R29Fx._use = {}
	GameState.reset()
	F2Tunables.clear_for_test()
	Sapheart.register_f2()
	FxSpawner.reload()
	_free_leftover_sheets()


## Run 51 Q (the Run 50 gate flake: "root bursts ... was 0", passes alone): r36_b_attack_table_test's serpent erupts with no World in the tree, so its
## r29f_root_burst lands in /root (FxSpawner's last resort) and is still playing when this suite counts; it finished (freed) between the count before and
## the count after, so a new burst read as +0. Free every pass sheet an earlier suite left playing before counting.
func _free_leftover_sheets() -> void:
	for n: Node in get_tree().root.find_children("r29f_*", "AnimatedSprite2D", true, false):
		n.free()


func after_test() -> void:
	if is_instance_valid(_boss):
		_boss.free()
	if is_instance_valid(_hero):
		ForestHazards.clear(get_tree())
		MoveKit.drop(_hero)
	_hero = null
	_boss = null
	GameState.reset()
	F2Tunables.clear_for_test()


func test_every_pass_sheet_is_in_the_catalog_and_loads() -> void:
	for id: StringName in IDS:
		assert_bool(FxSpawner.has_fx(id)).override_failure_message("%s not in a catalog" % id).is_true()
		var e: Dictionary = FxSpawner.fx_entry(id)
		assert_bool(ResourceLoader.exists(String(e.get("sprite_frames", "")))).override_failure_message("%s has no SpriteFrames" % id).is_true()


func test_the_crunch_follows_the_data_and_off_is_run_28() -> void:
	# the lead's critic (14:15): the crunch tiers and the fist kit are back to Run 28's spark; the crow dive and the drip are off (data)
	assert_bool(R29Fx.on()).is_true()
	for k: String in ["light", "finisher", "kill", "boss_big", "punch", "kick", "bolt"]:
		var want: String = String((R29Fx.use()["crunch"] as Dictionary).get(k, "hit_spark"))
		assert_str(String(R29Fx.crunch_spark(k, &"hit_spark"))).is_equal(want)
	assert_bool(R29Fx.ships(&"r29f_crow_dive")).is_false()
	assert_bool(R29Fx.ships(&"r29f_drip")).is_false()
	assert_bool(R29Fx.ships(&"r29f_root_burst")).is_true()
	F2Tunables.set_value(R29Fx.ROW, false)
	assert_str(String(R29Fx.crunch_spark("kill", &"hit_spark"))).is_equal("hit_spark")
	assert_str(String(R29Fx.pick(&"dash_kick", &"r29f_dash_dust"))).is_equal("dash_kick")


func _setup() -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(300.0, FLOOR_Y))
	_boss = Sapheart.new()
	_boss.name = "Sapheart"
	_boss.floor_y = FLOOR_Y
	_boss.bounds = Vector2(32.0, 608.0)
	_boss.rest = Vector2(462.0, FLOOR_Y - 172.0)
	_hero.get_parent().add_child(_boss)
	_boss._pos = _boss.rest
	_boss.intro_f = 1
	_boss.opening_left.clear()
	_boss.gap_f = 9999
	for i: int in 4:
		await get_tree().physics_frame


func _count(id: String) -> int:
	return get_tree().root.find_children(id + "*", "AnimatedSprite2D", true, false).size()


func _root_row() -> int:
	await _setup()
	var before: int = _count("r29f_root_burst")
	_boss.forced_queue = [&"root_row"]
	_boss.gap_f = 0
	_boss.set_state(&"idle")
	for i: int in int(Sapheart.move(&"root_row")["tell_f"]) + 4:
		await get_tree().physics_frame
	return _count("r29f_root_burst") - before


func test_a_root_bursts_in_bark_debris_on() -> void:
	assert_int(await _root_row()).is_greater_equal(1)


func test_a_root_bursts_as_run_28_off() -> void:
	F2Tunables.set_value(R29Fx.ROW, false)
	assert_int(await _root_row()).is_equal(0)


func test_the_kill_throws_the_leaf_storm_not_code_bits() -> void:
	await _setup()
	_boss.health.hp = 1
	_boss._begin_plea()
	_boss._begin_kill()
	assert_int(_count("r29f_kill_leaves")).is_greater_equal(1)
	assert_int(_boss._bits.size()).is_equal(0)


## Leftover: a Forest enemy dies in bark flakes (ON), none OFF; an enemy of another place never does.
func test_a_forest_enemy_dies_in_bark_flakes() -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(200.0, FLOOR_Y))
	var e: IchorEnemy = (load("res://game/enemies/forest/mawroot.tscn") as PackedScene).instantiate() as IchorEnemy
	_hero.get_parent().add_child(e)
	e.global_position = Vector2(300.0, FLOOR_Y)
	for i: int in 3:
		await get_tree().physics_frame
	var before: int = _count("r29f_bark_death")
	e.die()
	await get_tree().physics_frame
	assert_int(_count("r29f_bark_death") - before).is_equal(1)
