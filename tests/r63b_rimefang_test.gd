extends GdUnitTestSuite
## Run 63 lane B, B2 (BOSSES > R63 FOREST + SNOW BOSS, `r63_boss_fs`): Rimefang's table with the row pinned on both sides.
##   * row OFF: no bit 64 in the overlay key, no `ice_shards` move, the pounce's px a tick is the table's (today);
##   * row ON: `ice_shards` (kind lances + shards, a tell >= 30 first met), the pounce 7.5 / 8.5 / 9.5 by phase, the health x2.3 (the den 230 -> 529), and the pit's
##     numbers (2 damage, the far rim's i-frames 60, 40 quiet ticks).
## (The pit's death, the far rim and the no-death-loop are probed by tools/r63b/pit_stage.gd: R1 and R6.)


func before_test() -> void:
	F2Tunables.clear_for_test()
	R63BBoss._d = {}
	RimefangR46._r50_raw = {}
	RimefangR46._r50_cached_key = -1


func after_test() -> void:
	R63BBoss.force = -1
	RimefangR46._r50_raw = {}
	RimefangR46._r50_cached_key = -1
	F2Tunables.end_test()


func test_row_off_is_today() -> void:
	R63BBoss.force = 0
	assert_int(RimefangR46.r50_key() & 64).is_equal(0)
	var t: Dictionary = RimefangR46.r50_data(true)
	assert_bool((t.get("moves", {}) as Dictionary).has("ice_shards")).is_false()


func test_row_on_adds_the_shards_and_the_health() -> void:
	R63BBoss.force = 1
	assert_int(RimefangR46.r50_key() & 64).is_equal(64)
	var t: Dictionary = RimefangR46.r50_data(true)
	var mv: Dictionary = (t.get("moves", {}) as Dictionary).get("ice_shards", {}) as Dictionary
	assert_bool(mv.is_empty()).is_false()
	assert_str(String(mv.get("kind", ""))).is_equal("lances")
	assert_bool(bool(mv.get("shards", false))).is_true()
	assert_int(int((mv.get("tell", [0]) as Array)[0])).is_greater_equal(30)
	assert_float(float(t.get("r50_hp_mult", 1.0))).is_equal(2.3)
	var px: Array = R63BBoss.part("rimefang").get("flight_px_f", []) as Array
	assert_array(px).is_equal([7.5, 8.5, 9.5])
	assert_int(int(R63BBoss.part("rimefang").get("pit_damage", 0))).is_equal(2)
	var pit: Dictionary = R63BBoss.part("rimefang").get("pit", {}) as Dictionary
	assert_int(int(pit.get("iframes_f", 0))).is_equal(60)
	assert_int(int(pit.get("quiet_f", 0))).is_equal(40)
