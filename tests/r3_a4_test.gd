extends GdUnitTestSuite
## Run 03 A4: weapon tiers (8 per weapon, 4 weapons).
##   data/weapon_tiers.json loads 8 tiers x 4 weapons; every colour is a master palette colour; palettes differ tier to tier; stats and the
##   held DPS rise in small steps (DPS per tier is printed)
##   a tier change swaps the palette (the hero's weapon overlay and the effect palette) and the stats (damage with a carried remainder, reach)
##   tier 4 swaps the sprite set (the bigger weapon masks) and the attack look (<id>_t4 sheets); the hit rect matches the bigger arc
##   the tier-4 magic bolt splits in two; the F2 tab TIERS has a slider per weapon

var _hero: Hero
var _dummy: StrawDummy


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false
	WeaponTiers.clear_forced()


func after_test() -> void:
	for a: StringName in [&"attack_a", &"attack_b", &"dash", &"jump", &"move_right"]:
		Input.action_release(a)
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	_dummy = null
	WeaponTiers.clear_forced()
	HeroHud.enabled = true
	HeroCombat.showcase_only = true
	F2Tunables.end_test()


func _arena(weapon: StringName) -> Hero:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	HeroCombat.showcase_only = false
	_hero.combat.set_slot(&"a", weapon)
	_hero.input.mouse_override = _hero.global_position + InputSampler.CHEST + Vector2(110.0, 0.0)
	return _hero


func _add_dummy(x: float) -> StrawDummy:
	_dummy = StrawDummy.new()
	_dummy.position = Vector2(x, MoveKit.FLOOR_Y)
	_hero.get_parent().add_child(_dummy)
	_dummy.knockable = false
	return _dummy


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _master() -> Dictionary:
	var out: Dictionary = {}
	var pal: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://art/palette.json")) as Dictionary
	for c: Variant in (pal["master"] as Array):
		out[String((c as Dictionary)["hex"]).to_lower()] = true
	return out


# ------------------------------------------------------------------ the data
func test_eight_tiers_for_each_of_the_four_weapons_with_palette_colours_only() -> void:
	var master: Dictionary = _master()
	for w: StringName in WeaponTiers.WEAPONS:
		for t: int in range(1, 9):
			var r: Dictionary = WeaponTiers.row(w, t)
			assert_bool(r.is_empty()).override_failure_message("%s tier %d has no row" % [w, t]).is_false()
			assert_int(int(r["tier"])).is_equal(t)
			assert_str(String(r["name"])).is_not_empty()
			assert_int((r["palette"] as Array).size()).is_equal(12)
			assert_int((r["fx"] as Array).size()).is_equal(4)
			for hex: Variant in (r["palette"] as Array) + (r["fx"] as Array):
				assert_bool(master.has(String(hex).to_lower())).override_failure_message("%s tier %d: %s is not a master palette colour" % [w, t, hex]).is_true()
		assert_bool(bool(WeaponTiers.row(w, 4)["big"])).is_true()
		assert_bool(bool(WeaponTiers.row(w, 8)["big"])).is_true()
		assert_bool(bool(WeaponTiers.row(w, 5)["big"])).is_false()


func test_each_tier_has_its_own_palette_and_gold_only_on_the_top_tiers() -> void:
	for w: StringName in WeaponTiers.WEAPONS:
		var seen: Dictionary = {}
		for t: int in range(1, 9):
			var key: String = ",".join(WeaponTiers.row(w, t)["palette"] as Array)
			assert_bool(seen.has(key)).override_failure_message("%s tier %d repeats the palette of tier %d" % [w, t, int(seen.get(key, 0))]).is_false()
			seen[key] = t
		# the blade's edge (class hi) is Ichor gold at tiers 6 and up, never below
		for t: int in range(2, 6):
			var hi: String = String((WeaponTiers.row(w, t)["palette"] as Array)[0]).to_lower()
			assert_bool(hi == "#fff08a" or hi == "#ffc934").override_failure_message("%s tier %d has a gold edge too early" % [w, t]).is_false()
		var top: String = String((WeaponTiers.row(w, 7)["palette"] as Array)[0]).to_lower()
		assert_str(top).is_equal("#fff08a")


func test_damage_and_held_dps_rise_in_small_steps_within_bounds() -> void:
	var line: String = ""
	for w: StringName in WeaponTiers.WEAPONS:
		var prev: float = 0.0
		var dps1: float = WeaponTiers.dps(w, 1)
		assert_float(dps1).override_failure_message("%s tier 1 DPS" % w).is_between(7.5, 9.5)  # the balance band of docs/design/TYPES_BALANCE.md
		line += "\n  %s:" % w
		for t: int in range(1, 9):
			var d: float = WeaponTiers.damage_mult(w, t)
			var dps: float = WeaponTiers.dps(w, t)
			line += " T%d %.2f" % [t, dps]
			assert_float(d).override_failure_message("%s tier %d damage must not fall" % [w, t]).is_greater_equal(prev)
			if prev > 0.0:
				assert_float(d / prev).override_failure_message("%s tier %d is a jump of more than 20%%" % [w, t]).is_less_equal(1.2)
			prev = d
			assert_float(dps).is_between(dps1 * 0.99, dps1 * 2.2)
		assert_float(WeaponTiers.damage_mult(w, 8)).is_between(1.8, 2.2)
		assert_float(WeaponTiers.damage_mult(w, 1)).is_equal(1.0)
	print("A4 held DPS per tier (x damage over the tier-1 band):" + line)


func test_the_big_tiers_reach_further_but_only_for_the_melee_weapons() -> void:
	assert_float(WeaponTiers.reach_mult(&"ferrum", 1)).is_equal(1.0)
	assert_float(WeaponTiers.reach_mult(&"ferrum", 4)).is_greater_equal(1.15)
	assert_float(WeaponTiers.reach_mult(&"umbra", 4)).is_greater_equal(1.15)
	assert_float(WeaponTiers.reach_mult(&"sagitta", 4)).is_equal(1.0)
	assert_float(WeaponTiers.reach_mult(&"arcanum", 8)).is_equal(1.0)


# ------------------------------------------------------------------ the sprite masks
func test_the_tier_4_masks_hold_a_bigger_weapon_than_the_tier_1_masks() -> void:
	# page 3 of each set, every 3rd pixel each way (the whole sheet is 5 pages of 4 million pixels: too slow for GDScript)
	var counts: Array[int] = [0, 0]
	var names: Array[String] = ["upper_wpn", "upper_wpn4"]
	for k: int in 2:
		var file: String = "res://assets/approved/hero_rig/%s_3.png" % names[k]  # page 3 holds the aimed sword and bow drawings
		var img: Image = Image.load_from_file(ProjectSettings.globalize_path(file))
		assert_object(img).is_not_null()
		for y: int in range(0, img.get_height(), 3):
			for x: int in range(0, img.get_width(), 3):
				var a: float = img.get_pixel(x, y).a
				assert_bool(a == 0.0 or a == 1.0).override_failure_message("%s has a translucent pixel" % file).is_true()
				if a > 0.5:
					counts[k] += 1
	print("A4 weapon mask pixels (page 3, sampled): tier 1-3 set %d, tier 4+ set %d (x%.2f)" % [counts[0], counts[1], float(counts[1]) / float(maxi(counts[0], 1))])
	assert_int(counts[0]).is_greater(2000)
	assert_float(float(counts[1]) / float(counts[0])).is_greater(1.25)


func test_a_tier_change_swaps_the_weapon_overlay_palette_and_sprite_set() -> void:
	var hero: Hero = _arena(&"ferrum")
	var vis: HeroRigVisual = hero.visual as HeroRigVisual
	assert_object(vis).is_not_null()
	assert_object(vis.weapon_ov).override_failure_message("the weapon overlay is not built (are the masks imported?)").is_not_null()
	# a sword swing brings the weapon out
	Input.action_press(&"attack_a")
	await _wait(6)
	assert_bool(vis.weapon_ov.visible).override_failure_message("tier 1 draws the plain sprite (no overlay)").is_false()
	WeaponTiers.forced[&"ferrum"] = 3
	await _wait(3)
	assert_int(vis.wpn_tier_shown).is_equal(3)
	assert_bool(vis.weapon_ov.visible).is_true()
	assert_bool(vis.wpn_big_shown).is_false()
	var set_small: SpriteFrames = vis.weapon_ov.sprite_frames
	var m: ShaderMaterial = vis.weapon_ov.material as ShaderMaterial
	var pal3: Array[Color] = WeaponTiers.palette(&"ferrum", 3)
	assert_bool((m.get_shader_parameter(&"c0") as Color).is_equal_approx(pal3[0])).override_failure_message("the overlay carries the tier 3 palette").is_true()
	WeaponTiers.forced[&"ferrum"] = 4
	await _wait(3)
	assert_bool(vis.wpn_big_shown).override_failure_message("tier 4 shows the big sprite set").is_true()
	assert_bool(vis.weapon_ov.sprite_frames != set_small).override_failure_message("tier 4 swaps the sprite set").is_true()
	assert_bool(vis.weapon_edge.visible).override_failure_message("the big weapon has a glowing edge").is_true()
	var pal4: Array[Color] = WeaponTiers.palette(&"ferrum", 4)
	assert_bool(((vis.weapon_ov.material as ShaderMaterial).get_shader_parameter(&"c1") as Color).is_equal_approx(pal4[1])).is_true()
	assert_bool(not pal3[1].is_equal_approx(pal4[1])).is_true()
	Input.action_release(&"attack_a")


func test_the_magic_has_no_weapon_overlay() -> void:
	var hero: Hero = _arena(&"arcanum")
	var vis: HeroRigVisual = hero.visual as HeroRigVisual
	WeaponTiers.forced[&"arcanum"] = 5
	await _wait(4)
	assert_bool(vis.weapon_ov.visible).is_false()


# ------------------------------------------------------------------ the attack look
func test_tier_4_swaps_every_weapons_attack_sheet_and_tier_5_to_8_recolour_it() -> void:
	var ids: Dictionary = {&"ferrum": &"ferrum_arc_s1", &"sagitta": &"sagitta_arrow", &"umbra": &"umbra_cut_l", &"arcanum": &"arcanum_laser"}
	for w: StringName in ids:
		var id: StringName = ids[w]
		assert_str(String(WeaponTiers.fx_id(id))).is_equal(String(id))  # tier 1: its own sheet
		WeaponTiers.forced[w] = 3
		assert_str(String(WeaponTiers.fx_id(id))).is_equal(String(id))
		WeaponTiers.forced[w] = 4
		var big: StringName = WeaponTiers.fx_id(id)
		assert_str(String(big)).override_failure_message("%s tier 4 has no _t4 attack sheet" % w).is_equal(String(id) + "_t4")
		var a: Dictionary = FxSpawner.fx_entry(id)
		var b: Dictionary = FxSpawner.fx_entry(big)
		assert_bool(a["sprite_frames"] != b["sprite_frames"]).is_true()
		var sp: AnimatedSprite2D = AnimatedSprite2D.new()
		add_child(sp)
		var anim: StringName = FxSpawner.configure(sp, id, 1, 0.0)
		assert_bool(anim != &"").is_true()
		assert_bool(sp.sprite_frames == load(String(b["sprite_frames"]))).override_failure_message("%s: configure() uses the tier 4 sheet" % w).is_true()
		if w != &"arcanum":  # Run 09 A4: the magic's tier 4 bolt takes the tier recolour (checked below); the others' tier 4 sheet is its own
			assert_object(sp.material).override_failure_message("%s tier 4 has its own sheet, no palette swap needed" % w).is_null()
		WeaponTiers.forced[w] = 6
		FxSpawner.configure(sp, id, 1, 0.0)
		assert_object(sp.material).override_failure_message("%s tier 6 recolours its effect" % w).is_not_null()
		WeaponTiers.forced[w] = 1
		FxSpawner.configure(sp, id, 1, 0.0)
		assert_object(sp.material).override_failure_message("%s tier 1 is plain again" % w).is_null()
		assert_bool(sp.sprite_frames == load(String(a["sprite_frames"]))).is_true()
		sp.queue_free()
	# Run 09 A4: the magic tier 4 bolt is recoloured to its data/weapon_looks.json look, tier 1 stays plain
	var mag: AnimatedSprite2D = AnimatedSprite2D.new()
	add_child(mag)
	WeaponTiers.forced[&"arcanum"] = 4
	assert_bool(FxSpawner.configure(mag, &"arcanum_laser", 1, 0.0) != &"").is_true()
	assert_object(mag.material).override_failure_message("arcanum tier 4 takes the Run 09 recolour look").is_not_null()
	WeaponTiers.forced[&"arcanum"] = 1
	FxSpawner.configure(mag, &"arcanum_laser", 1, 0.0)
	assert_object(mag.material).override_failure_message("arcanum tier 1 is plain").is_null()
	mag.queue_free()




func test_a_tier_hits_harder_and_the_remainder_is_carried() -> void:
	var runner: MoveRunner = MoveRunner.new()
	runner.team = &"hero"
	runner.tier_mult = 1.0
	assert_int(runner.tier_damage(3, 1.0)).is_equal(3)
	runner.tier_mult = 1.16
	var total: int = 0
	for i: int in 100:
		total += runner.tier_damage(3, 1.0)
	assert_float(float(total) / 100.0).override_failure_message("100 hits of 3 at x1.16").is_between(3.44, 3.52)
	# live: the same held sword on a dummy, tier 1 against tier 8
	F2Tunables.set_value(&"r5c_path_ferrum", 0.0)  # Run 05 C3 / Run 22 (R22-L6): no path picked, so tier 8 adds no path finisher (more blows); this tests the tier multiplier alone
	var dealt: Dictionary = {}
	for t: int in [1, 8]:
		var hero: Hero = _arena(&"ferrum")
		WeaponTiers.forced[&"ferrum"] = t
		var dummy: StrawDummy = _add_dummy(30.0)
		await _wait(10)
		Input.action_press(&"attack_a")
		await _wait(150)
		Input.action_release(&"attack_a")
		dealt[t] = dummy.total_damage_taken
		assert_object(hero).is_not_null()
		_drop()
	print("A4 held sword on the dummy, 150 ticks: tier 1 %d damage, tier 8 %d damage" % [dealt[1], dealt[8]])
	assert_int(int(dealt[1])).is_greater(0)
	assert_float(float(dealt[8]) / float(dealt[1])).override_failure_message("tier 8 hits about twice as hard").is_between(1.6, 2.5)


func _drop() -> void:
	for a: StringName in [&"attack_a", &"dash", &"jump", &"move_right"]:
		Input.action_release(a)
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	_dummy = null


func test_the_tier_4_bolt_splits_in_two_and_the_plain_bolt_does_not() -> void:
	F2Tunables.set_value(&"r5c_path_arcanum", 0.0)  # Run 05 C3 / Run 22 (R22-L6): no path picked: tier 4 magic is the split bolt, not the Storm chain / Starfall
	var splits: Dictionary = {}
	for t: int in [1, 4]:
		var hero: Hero = _arena(&"arcanum")
		WeaponTiers.forced[&"arcanum"] = t
		hero.combat.mana = 100.0
		var before: int = Projectile.splits_spawned
		await _wait(6)
		Input.action_press(&"attack_a")
		await _wait(8)
		Input.action_release(&"attack_a")
		await _wait(150)  # the bolt flies out to its range and ends
		splits[t] = Projectile.splits_spawned - before
		assert_object(hero).is_not_null()
		_drop()
	print("A4 split bolts: tier 1 %d halves, tier 4 %d halves" % [splits[1], splits[4]])
	assert_int(int(splits[1])).is_equal(0)
	assert_int(int(splits[4])).is_greater_equal(2)
	assert_int(int(splits[4]) % 2).is_equal(0)


func test_the_bolt_splits_from_tier_4_and_not_before() -> void:
	WeaponTiers.forced[&"arcanum"] = 5
	assert_bool(WeaponTiers.split_bolts()).is_true()
	WeaponTiers.forced[&"arcanum"] = 3
	assert_bool(WeaponTiers.split_bolts()).is_false()


# ------------------------------------------------------------------ F2
func test_the_f2_tab_tiers_has_a_slider_per_weapon() -> void:
	var hero: Hero = _arena(&"ferrum")
	assert_object(hero).is_not_null()
	for w: StringName in WeaponTiers.WEAPONS:
		var r: Dictionary = F2Tunables.row(StringName("tier_%s" % w))
		assert_bool(r.is_empty()).override_failure_message("no F2 row tier_%s" % w).is_false()
		assert_float(float(r["lo"])).is_equal(1.0)
		assert_float(float(r["hi"])).is_equal(8.0)
	assert_str(F2Tunables.section_of(WeaponTiers.TAB)).is_equal("COMBAT")
	for id: StringName in [&"tier_big_look", &"tier_split_bolts", &"tier_palette", &"tier_stats", &"r9a_tier_recolour"]:
		assert_bool(F2Tunables.row(id).is_empty()).override_failure_message("%s is retired (Run 22 B1): no F2 row" % id).is_true()
	# the slider reads live
	F2Tunables.set_value(&"tier_umbra", 6.0)
	assert_int(WeaponTiers.tier_of(&"umbra")).is_equal(6)
	assert_int(WeaponTiers.tier_of(&"ferrum")).is_equal(1)
