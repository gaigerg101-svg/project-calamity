extends GdUnitTestSuite
## Run 41 lane E (reserve 1: the lead's picks by eye, proofs/fx_pick/r41_hits.html; data/config.json r41e "hit_picks"): ONE shape per hit kind.
##   * the sword's light blow shows `hit_impact` (calamity/hit-impact) every time (no cycling pool); its finisher / heavy the compact starburst `hit_r22a_ferrum_big`;
##   * the bow's blow the pierce-through `hit_r24a_sagitta_big`; magic is unchanged (its pool still cycles);
##   * a blow on a guard shows the steel cross flare `hit_impact_steel`, never the ring look;
##   * the flag OFF = Run 40 (the cycling pool, the R23 fan, the steel ring).

func before_test() -> void:
	F2Tunables.clear_for_test()
	HitVariety.reset_for_test()
	HitVariety.force_old_for_test = false


func after_test() -> void:
	HitVariety.reset_for_test()
	HitVariety.force_old_for_test = false
	F2Tunables.end_test()


func _data(type: StringName, tier: StringName = &"") -> AttackData:
	var d: AttackData = AttackData.new()
	d.id = &"test_blow"
	d.type = type
	if tier != &"":
		d.impact_tier = tier
	return d


func test_the_sword_light_blow_is_always_the_small_diamond_and_the_finisher_the_starburst() -> void:
	var seen: Dictionary = {}
	for _i: int in 12:
		seen[HitVariety.pick(&"hit_impact", _data(&"ferrum"))] = true
	assert_int(seen.size()).override_failure_message("the light blow must be ONE shape, got %s" % str(seen.keys())).is_equal(1)
	assert_bool(seen.has(HitVariety.R41_LIGHT_FERRUM)).is_true()
	assert_object(HitVariety.pick(&"hit_impact", _data(&"ferrum", &"finisher"))).is_equal(HitVariety.R41_BIG_FERRUM)


func test_the_bow_blow_is_the_pierce_and_magic_is_unchanged() -> void:
	assert_object(HitVariety.pick(&"hit_impact_sagitta", _data(&"sagitta"))).is_equal(HitVariety.R41_BOW)
	assert_object(HitVariety.pick(&"hit_impact_sagitta", _data(&"sagitta", &"finisher"))).is_equal(HitVariety.R41_BOW)
	var arc: Dictionary = {}
	for _i: int in 8:
		arc[HitVariety.pick(&"hit_impact_arcanum", _data(&"arcanum"))] = true
	assert_int(arc.size()).override_failure_message("magic keeps its cycling pool").is_greater(1)


func test_a_blow_on_a_guard_is_the_steel_cross_flare() -> void:
	var info: HitInfo = HitInfo.new()
	info.set_meta(&"guarded", true)
	assert_object(HitVariety.blocked_look(&"hit_impact", info)).is_equal(HitVariety.R41_TINK)


func test_flag_off_is_run_40() -> void:
	HitVariety.force_old_for_test = true
	var seen: Dictionary = {}
	for _i: int in 12:
		seen[HitVariety.pick(&"hit_impact", _data(&"ferrum"))] = true
	assert_int(seen.size()).override_failure_message("the old cycling pool shows more than one look").is_greater(1)
	var info: HitInfo = HitInfo.new()
	info.set_meta(&"guarded", true)
	assert_object(HitVariety.blocked_look(&"hit_impact", info)).is_equal(HitVariety.BLOCK_FX)
