extends GdUnitTestSuite
## Run 05 lane C, C3 (first slice): the upgrade paths as data (data/upgrade_paths.json) behind UpgradePaths, the contract lane B calls. Tiers 1-3 = base,
## the pick at tier 4, tiers 5-7 grow it, tier 8 = the Ichor version. Magic: Storm = the chain, Starfall = the missiles (their count and jumps grow with the tier).
## Finisher art that is not drawn yet is skipped (the base finisher plays): the tests inject a catalog entry to prove the swap.

const LAB: String = "res://rooms/combat/combat_lab.tscn"
const FLOOR_Y: float = 320.0

var _lab: Node
var _hero: Hero


func before_test() -> void:
	F2Tunables.clear_for_test()
	UpgradePaths.register_f2()
	UpgradePaths.clear_picks()
	WeaponTiers.clear_forced()
	HeroHud.enabled = false
	HeroCombat.showcase_only = false


func after_test() -> void:
	UpgradePaths.clear_picks()
	WeaponTiers.clear_forced()
	FxSpawner.reload()
	if is_instance_valid(_lab):
		_lab.queue_free()
	_lab = null
	Projectile.clear_pool()
	HeroCombat.showcase_only = false
	HeroHud.enabled = true
	F2Tunables.end_test()


func _tier(weapon: StringName, t: int) -> void:
	WeaponTiers.forced[weapon] = t


## Makes `ids` exist in the fx catalog (a stand-in entry), as if the art were drawn.
func _fake_art(ids: Array[StringName]) -> void:
	FxSpawner.fx_entry(&"hit_impact")  # load the real catalog first
	for id: StringName in ids:
		FxSpawner._catalog[String(id)] = {"sprite_frames": "", "angles": [0], "size": [8, 8], "pivot": [0, 0]}


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _setup() -> void:
	_lab = (load(LAB) as PackedScene).instantiate()
	get_tree().root.add_child(_lab)
	_hero = _lab.get_node("Hero") as Hero
	(_lab.get("turret") as TurretDummy).enabled = false
	_lab.call("apply_tape", {"walker": false})
	_hero.position = Vector2(80.0, FLOOR_Y)
	_hero.facing = 1
	_hero.combat.set_slot(&"a", &"arcanum")
	F2Tunables.set_value(&"mana_regen", 100.0)
	(_lab.get_node("StrawA") as StrawDummy).global_position = Vector2(2000.0, FLOOR_Y)  # out of the way
	(_lab.get_node("StrawB") as StrawDummy).global_position = Vector2(2100.0, FLOOR_Y)
	await _wait(6)


func _shoot() -> Projectile:
	var d: AttackData = load("res://data/attacks/arcanum_bolt_r.tres") as AttackData
	return Projectile.spawn_hero(get_tree(), d, _hero.global_position + Vector2(14.0, -30.0), 1, _hero, 1.0, Callable())


func test_the_data_is_complete_for_all_four_weapons() -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(UpgradePaths.PATH)) as Dictionary
	assert_int(int(d["pick_tier"])).is_equal(4)
	assert_int(int(d["ichor_tier"])).is_equal(8)
	for w: StringName in UpgradePaths.WEAPONS:
		var row: Dictionary = (d["weapons"] as Dictionary)[String(w)] as Dictionary
		for p: String in ["a", "b"]:
			var path: Dictionary = row[p] as Dictionary
			assert_str(String(path["name"])).is_not_empty()
			assert_bool((path["finisher"] as Dictionary).has("4") and (path["finisher"] as Dictionary).has("8")).override_failure_message("%s %s needs a tier 4 and a tier 8 finisher" % [w, p]).is_true()
			assert_bool((path["pixelfx"] as Array).size() > 0).is_true()
			var grow: Dictionary = path["grow"] as Dictionary
			var last: float = 0.0
			for t: int in range(4, 9):
				assert_float(float(grow[str(t)])).override_failure_message("%s %s grows every tier" % [w, p]).is_greater(last)
				last = float(grow[str(t)])
			for t_key: Variant in (path["status_hits"] as Dictionary).keys():
				for h: Variant in ((path["status_hits"] as Dictionary)[t_key] as Array):
					assert_int(int(h)).is_between(1, 3)
	# the brief's table: names and the status each path carries
	var names: Dictionary = {}
	for w: StringName in UpgradePaths.WEAPONS:
		var row: Dictionary = UpgradePaths.row_of(w)
		names[String(w)] = "%s/%s" % [(row["a"] as Dictionary)["name"], (row["b"] as Dictionary)["name"]]
	assert_dict(names).is_equal({"ferrum": "Blood/Ember", "arcanum": "Storm/Starfall", "umbra": "Shadow/Venom", "sagitta": "Frost/Spirit"})
	assert_str(String((UpgradePaths.row_of(&"ferrum")["a"] as Dictionary)["status"])).is_equal("bleeding")
	assert_str(String((UpgradePaths.row_of(&"ferrum")["b"] as Dictionary)["status"])).is_equal("burning")
	assert_str(String((UpgradePaths.row_of(&"umbra")["a"] as Dictionary)["status"])).is_equal("cursed")
	assert_str(String((UpgradePaths.row_of(&"umbra")["b"] as Dictionary)["status"])).is_equal("poisoned")
	assert_str(String((UpgradePaths.row_of(&"sagitta")["a"] as Dictionary)["status"])).is_equal("frozen")


func test_tiers_1_to_3_are_the_base_weapon_everywhere() -> void:
	for w: StringName in UpgradePaths.WEAPONS:
		for t: int in range(1, 4):
			_tier(w, t)
			assert_str(String(UpgradePaths.path_of(w))).is_equal("")
			assert_str(String(UpgradePaths.finisher(w, &"base_fin"))).is_equal("base_fin")
			assert_array(UpgradePaths.finisher_extras(w)).is_empty()
			for hit: int in range(1, 4):
				assert_str(String(UpgradePaths.status_on_hit(w, hit))).is_equal("")
			assert_float(UpgradePaths.finisher_grow(w)).is_equal(1.0)
	assert_int(ProjectileMotion.magic_variant()).is_equal(0)


func test_the_pick_at_tier_4_and_the_status_growing_over_tiers_5_to_7() -> void:
	_tier(&"ferrum", 4)
	assert_str(String(UpgradePaths.path_of(&"ferrum"))).is_equal("a")  # the F2 row default: Blood
	assert_array([UpgradePaths.status_on_hit(&"ferrum", 1), UpgradePaths.status_on_hit(&"ferrum", 2), UpgradePaths.status_on_hit(&"ferrum", 3)]).is_equal([&"", &"", &"bleeding"])
	_tier(&"ferrum", 5)
	assert_array([UpgradePaths.status_on_hit(&"ferrum", 1), UpgradePaths.status_on_hit(&"ferrum", 2), UpgradePaths.status_on_hit(&"ferrum", 3)]).is_equal([&"", &"bleeding", &"bleeding"])
	for t: int in [6, 7, 8]:
		_tier(&"ferrum", t)
		assert_array([UpgradePaths.status_on_hit(&"ferrum", 1), UpgradePaths.status_on_hit(&"ferrum", 2), UpgradePaths.status_on_hit(&"ferrum", 3)]).is_equal([&"bleeding", &"bleeding", &"bleeding"])
	UpgradePaths.pick(&"ferrum", &"b")  # a menu pick wins over the F2 row
	assert_str(String(UpgradePaths.path_of(&"ferrum"))).is_equal("b")
	assert_str(String(UpgradePaths.status_on_hit(&"ferrum", 3))).is_equal("burning")
	UpgradePaths.clear_picks()
	F2Tunables.set_value(&"r5c_path_ferrum", 2.0)
	assert_str(String(UpgradePaths.path_of(&"ferrum"))).is_equal("b")
	F2Tunables.set_value(&"r5c_path_ferrum", 0.0)
	assert_str(String(UpgradePaths.path_of(&"ferrum"))).is_equal("")  # no pick: base
	assert_float(UpgradePaths.finisher_grow(&"ferrum")).is_equal(1.0)


func test_the_finisher_grows_each_tier_and_tier_8_is_the_gold_one_with_smite() -> void:
	_fake_art([&"path_blood", &"path_blood_t8", &"path_smite", &"path_ichor_sigil"])
	var last: float = 0.0
	for t: int in range(4, 9):
		_tier(&"ferrum", t)
		var g: float = UpgradePaths.finisher_grow(&"ferrum")
		assert_float(g).is_greater(last)
		last = g
	assert_float(last).is_equal_approx(1.6, 0.001)
	_tier(&"ferrum", 4)
	assert_str(String(UpgradePaths.finisher(&"ferrum", &"base_fin"))).is_equal("path_blood")
	assert_array(UpgradePaths.finisher_extras(&"ferrum")).is_empty()
	_tier(&"ferrum", 7)
	assert_str(String(UpgradePaths.finisher(&"ferrum", &"base_fin"))).is_equal("path_blood_g3")  # session 2: one baked size per tier (tests/r5_c3_art_test.gd checks them all)
	assert_array(UpgradePaths.finisher_extras(&"ferrum")).is_empty()
	_tier(&"ferrum", 8)
	assert_str(String(UpgradePaths.finisher(&"ferrum", &"base_fin"))).is_equal("path_blood_t8")
	assert_array(UpgradePaths.finisher_extras(&"ferrum")).is_equal([&"path_ichor_sigil"])  # Run 12 D: pick 49 B (GG: the thin vertical beam)
	F2Tunables.set_value(&"r12d_ichor_sigil", false)  # F2 FX > ICHOR SIGIL OFF: the Run 05 gold column
	assert_array(UpgradePaths.finisher_extras(&"ferrum")).is_equal([&"path_smite"])
	F2Tunables.set_value(&"r12d_ichor_sigil", true)


func test_a_path_whose_art_is_not_drawn_yet_plays_the_base_finisher() -> void:
	_tier(&"umbra", 8)  # the daggers paths had no finisher art in Run 05 (session 2 drew sword and magic)
	FxSpawner.fx_entry(&"hit_impact")
	for art: String in ["path_shadow", "path_shadow_t8", "path_venom", "path_venom_t8"]:
		FxSpawner._catalog.erase(art)  # Run 06 B s3 drew these sheets; the fallback to the base finisher is what this case tests, so they are taken out of the catalog for it
	assert_str(String(UpgradePaths.finisher(&"umbra", &"base_fin"))).is_equal("base_fin")
	FxSpawner._catalog.erase("path_ichor_sigil")  # and with the Ichor extra's sheet missing the extras are skipped too (Run 12 D: pick 49 B)
	assert_array(UpgradePaths.finisher_extras(&"umbra")).is_empty()
	assert_str(String(UpgradePaths.status_on_hit(&"umbra", 3))).is_equal("cursed")  # the status needs no art




func test_the_magic_paths_choose_the_shot_storm_is_the_chain_starfall_the_missiles() -> void:
	_tier(&"arcanum", 3)
	assert_int(ProjectileMotion.magic_variant()).is_equal(0)
	_tier(&"arcanum", 4)
	assert_str(String(UpgradePaths.projectile_kind(&"arcanum"))).is_equal("chain")  # path A by default
	assert_int(ProjectileMotion.magic_variant()).is_equal(2)
	UpgradePaths.pick(&"arcanum", &"b")
	assert_str(String(UpgradePaths.projectile_kind(&"arcanum"))).is_equal("missile")
	assert_int(ProjectileMotion.magic_variant()).is_equal(1)
	assert_str(String(UpgradePaths.status_on_hit(&"arcanum", 1))).is_equal("")  # Starfall carries no status
	UpgradePaths.pick(&"arcanum", &"a")
	assert_str(String(UpgradePaths.status_on_hit(&"arcanum", 1))).is_equal("shocked")
	F2Tunables.set_value(&"r5c_magic_shot", 1.0)  # the lab row wins over the path
	assert_int(ProjectileMotion.magic_variant()).is_equal(1)


func test_a_cast_at_tier_4_on_the_storm_path_is_a_chain_bolt_and_the_jumps_grow() -> void:
	await _setup()
	_tier(&"arcanum", 4)
	var p: Projectile = _shoot()
	assert_str(String(p.data.id)).is_equal("proj_chain")
	assert_int(p.chain_left).is_equal(2)
	Projectile.clear_pool()
	_tier(&"arcanum", 6)
	assert_int(_shoot().chain_left).is_equal(3)
	Projectile.clear_pool()
	_tier(&"arcanum", 8)
	assert_int(_shoot().chain_left).is_equal(4)


func test_a_cast_on_the_starfall_path_is_a_volley_that_grows_and_stays_in_its_fan() -> void:
	await _setup()
	UpgradePaths.pick(&"arcanum", &"b")
	var expect: Dictionary = {4: 3, 5: 3, 6: 4, 7: 4, 8: 5}
	for t: int in expect.keys():
		Projectile.clear_pool()
		_tier(&"arcanum", t)
		var lead: Projectile = _shoot()
		assert_object(lead).is_not_null()
		var shots: Array[Projectile] = Projectile.active_of(&"hero")
		assert_int(shots.size()).override_failure_message("tier %d: %d missiles, want %d" % [t, shots.size(), int(expect[t])]).is_equal(int(expect[t]))
		var worst: float = 0.0
		for s: Projectile in shots:
			worst = maxf(worst, absf(rad_to_deg(s.vel.angle())))
		assert_float(worst).is_less(50.0)  # the widest missile of five is about 44 deg off the aim


func test_the_paths_rows_exist() -> void:
	for id: StringName in [&"r5c_path_ferrum", &"r5c_path_arcanum", &"r5c_path_sagitta", &"r5c_path_umbra"]:  # Run 22 (R22-L6): UPGRADE PATHS retired
		assert_bool(F2Tunables.has(id)).override_failure_message("missing F2 row %s" % id).is_true()
	assert_bool(UpgradePaths.enabled()).is_true()
	assert_int(F2Tunables.rows(UpgradePaths.TAB).size()).is_equal(4)


func _aim(offset: Vector2) -> void:
	_hero.input.mouse_override = _hero.global_position + InputSampler.CHEST + offset


func _arrow_at_a_dummy_above_the_aim(path: StringName) -> int:
	await _setup()
	_hero.combat.set_slot(&"a", &"sagitta")
	_tier(&"sagitta", 4)
	UpgradePaths.pick(&"sagitta", path)
	var straw: StrawDummy = StrawDummy.new()
	straw.name = "Target"
	_lab.add_child(straw)
	straw.global_position = Vector2(_hero.global_position.x + 200.0, FLOOR_Y)
	_aim(Vector2(198.0, -46.0))
	await _wait(2)
	_aim(Vector2(200.0, -48.0))  # the pointer moves once, then aims 48 px above the chest: a straight arrow flies over the dummy
	await _wait(2)
	var d: AttackData = load("res://data/attacks/sagitta_quick.tres").duplicate() as AttackData
	d.projectile_angle_deg = -rad_to_deg(atan2(48.0, 200.0))  # the aimed direction, as HeroCombat sets it
	Projectile.spawn_hero(get_tree(), d, _hero.global_position + Vector2(14.0, -30.0), 1, _hero, 1.0, Callable())
	for k: int in 30:
		await _wait(1)
	await _wait(30)
	return straw.hit_count


func test_the_spirit_path_arrows_steer_onto_a_body_in_the_cone() -> void:
	var spirit: int = await _arrow_at_a_dummy_above_the_aim(&"b")
	assert_int(spirit).override_failure_message("a Spirit arrow should have steered onto the dummy").is_equal(1)


func test_the_frost_path_arrows_fly_straight_and_miss_the_same_dummy() -> void:
	var frost: int = await _arrow_at_a_dummy_above_the_aim(&"a")
	assert_int(frost).override_failure_message("a straight arrow aimed 48 px above the dummy must miss").is_equal(0)
