extends GdUnitTestSuite
## Run 52 lead (step 0 item 7): the five R52 rows exist OFF and start with register_r48(); R52 RIMEFANG (bit 32) lays lane R's file over the table
## AFTER R51's and comes back OFF; the one enemy art hook loads the shipped sheet with the row OFF and the R52 sheet with it ON (a committed 1 px
## fixture), with a cache-key suffix only then; the timing overlay is OFF-safe, deep, and wins over R45 (R52 > R45 > base); the Seren spar's slot key
## is the key get_for builds.

const TMP: String = "user://tests/r52_lead_overlay.json"
const FIX_ART: String = "res://tests/fixtures/r52"
const FIX_DATA: String = "res://tests/fixtures/r52/data"
var _old_path: String = ""
var _old_art: String = ""
var _old_data: String = ""


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.register_r49()
	F2Tunables.register_r50()
	F2Tunables.register_r51()
	F2Tunables.register_r52()
	R45mAttacks.register_f2()
	for id: StringName in [F2Tunables.R52_RIMEFANG, F2Tunables.R52_SNOW_ENEMIES, F2Tunables.R52_FOREST_ENEMIES, F2Tunables.R52_SNOW_ROOMS, F2Tunables.R52_FOREST_ROOMS]:
		F2Tunables.set_value(id, false)
	_old_path = RimefangR46.r52_data_path
	_old_art = EnemyArt.r52_art_root
	_old_data = IchorEnemy.r52_data_root
	RimefangR46._r50_cached_key = -1
	EnemyArt._r52_has.clear()
	DirAccess.make_dir_recursive_absolute("user://tests")


func after_test() -> void:
	RimefangR46.r52_data_path = _old_path
	RimefangR46._r50_cached_key = -1
	EnemyArt.r52_art_root = _old_art
	IchorEnemy.r52_data_root = _old_data
	EnemyArt._r52_has.clear()
	for k: String in EnemyArt._cache.keys():
		if k.begins_with("snow_pilgrim|"):
			EnemyArt._cache.erase(k)
	F2Tunables.end_test()


func test_rows_registered_off() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.register_r48()
	assert_bool(F2Tunables.get_b(F2Tunables.R52_RIMEFANG, not F2Tunables.R52_RIMEFANG_DEFAULT)).is_equal(F2Tunables.R52_RIMEFANG_DEFAULT)
	assert_bool(F2Tunables.get_b(F2Tunables.R52_SNOW_ENEMIES, not F2Tunables.R52_SNOW_ENEMIES_DEFAULT)).is_equal(F2Tunables.R52_SNOW_ENEMIES_DEFAULT)
	assert_bool(F2Tunables.get_b(F2Tunables.R52_SNOW_ROOMS, not F2Tunables.R52_SNOW_ROOMS_DEFAULT)).is_equal(F2Tunables.R52_SNOW_ROOMS_DEFAULT)
	# R58 begin: ON by default since Run 58 (was: the showcase rule kept the Forest rows OFF)
	assert_bool(F2Tunables.get_b(F2Tunables.R52_FOREST_ENEMIES, false)).is_true()
	assert_bool(F2Tunables.get_b(F2Tunables.R52_FOREST_ROOMS, false)).is_true()
	# R58 end


func test_rimefang_overlay_follows_the_row() -> void:
	var f: FileAccess = FileAccess.open(TMP, FileAccess.WRITE)
	f.store_string(JSON.stringify({"floors": {"tell_learned": 88}, "_note": "x"}))
	f.close()
	RimefangR46.r52_data_path = TMP
	F2Tunables.set_value(F2Tunables.R51_STRINGS, true)
	var before: int = int((RimefangR46.r46_data()["floors"] as Dictionary).get("tell_learned", -1))
	assert_int(before).is_not_equal(88)
	F2Tunables.set_value(F2Tunables.R52_RIMEFANG, true)
	assert_int(RimefangR46.r50_key() & 32).is_equal(32)
	assert_int(int((RimefangR46.r46_data()["floors"] as Dictionary)["tell_learned"])).is_equal(88)
	assert_int(int((RimefangR46.r49_data()["floors"] as Dictionary)["tell_learned"])).is_equal(88)
	F2Tunables.set_value(F2Tunables.R52_RIMEFANG, false)
	assert_int(int((RimefangR46.r46_data()["floors"] as Dictionary)["tell_learned"])).is_equal(before)


func test_art_hook_old_sheet_off_r52_sheet_on() -> void:
	EnemyArt.r52_art_root = FIX_ART
	var off: EnemyArt = EnemyArt.get_for(&"snow_pilgrim", Color.WHITE)
	assert_bool(off.ok).is_true()
	assert_int(off.cell.x).is_equal(64)
	assert_str(EnemyArt.key_for(&"snow_pilgrim", Color.WHITE)).is_equal("snow_pilgrim|ffffff")
	F2Tunables.set_value(F2Tunables.R52_SNOW_ENEMIES, true)
	assert_str(EnemyArt.key_for(&"snow_pilgrim", Color.WHITE)).is_equal("snow_pilgrim|ffffff|r52")
	var on: EnemyArt = EnemyArt.get_for(&"snow_pilgrim", Color.WHITE)
	assert_bool(on.ok).is_true()
	assert_int(on.cell.x).is_equal(1)
	assert_bool(on != off).is_true()
	# the Forest row does not reach a Snow id, and an id with no R52 sheet keeps its Run 51 key
	F2Tunables.set_value(F2Tunables.R52_SNOW_ENEMIES, false)
	F2Tunables.set_value(F2Tunables.R52_FOREST_ENEMIES, true)
	assert_str(EnemyArt.key_for(&"snow_pilgrim", Color.WHITE)).is_equal("snow_pilgrim|ffffff")
	F2Tunables.set_value(F2Tunables.R52_SNOW_ENEMIES, true)
	assert_str(EnemyArt.key_for(&"snow_warden", Color.WHITE)).is_equal("snow_warden|ffffff")
	assert_str(EnemyArt.key_for(&"gilt_duelist", Color.WHITE)).is_equal("gilt_duelist|ffffff")


func test_overlay_off_safe_deep_and_over_r45() -> void:
	IchorEnemy.r52_data_root = FIX_DATA
	assert_bool(IchorEnemy.r52_overlay(&"snow_pilgrim").is_empty()).is_true()
	F2Tunables.set_value(F2Tunables.R52_SNOW_ENEMIES, true)
	var ov: Dictionary = IchorEnemy.r52_overlay(&"snow_pilgrim")
	assert_bool(ov.has("attacks")).is_true()
	var e: IchorEnemy = IchorEnemy.new()
	e.data = IchorEnemy.load_data(&"snow_pilgrim")
	e.r45_on = R45mAttacks.kind_on(e.data)
	assert_bool(e.r45_on).is_true()
	var r45: Dictionary = e.attack_data(&"shove")
	assert_int(int(r45["tell_f"])).is_equal(36)  # R45 over base (30)
	e._r52_ov = ov
	var r52: Dictionary = e.attack_data(&"shove")
	assert_int(int(r52["tell_f"])).is_equal(99)  # R52 over R45
	assert_int(int(r52["active_f"])).is_equal(int(r45["active_f"]))  # a deep merge keeps the rest
	assert_float(float(r52["lunge_px_s"])).is_equal(float(r45["lunge_px_s"]))
	var d: Dictionary = IchorEnemy.r52_deep_merge({"a": {"b": 1, "c": 2}}, {"a": {"c": 3}, "_n": 1})
	assert_int(int((d["a"] as Dictionary)["b"])).is_equal(1)
	assert_int(int((d["a"] as Dictionary)["c"])).is_equal(3)
	assert_bool(d.has("_n")).is_false()
	free_enemy(e)


func test_seren_spar_slot_key_matches_get_for() -> void:
	F2Tunables.set_value(F2Tunables.R52_SNOW_ENEMIES, true)
	F2Tunables.set_value(F2Tunables.R52_FOREST_ENEMIES, true)
	var src: String = FileAccess.get_file_as_string("res://game/npc/seren_spar.gd")
	assert_bool(src.contains("EnemyArt.key_for(enemy_id, Color.WHITE)")).is_true()
	assert_str(EnemyArt.key_for(&"gilt_duelist", Color.WHITE)).is_equal("%s|%s" % [&"gilt_duelist", Color.WHITE.to_html(false)])


## An IchorEnemy made with new() (never in the tree) owns member nodes its _ready would add: free them with it (no orphans).
static func free_enemy(e: IchorEnemy) -> void:
	for v: Variant in [e.health, e.hurtbox, e.hitbox, e.poise, e.visual, e.body_sprite, e.aura_sprite, e.paint_sprite]:
		if v is Node and is_instance_valid(v) and (v as Node).get_parent() == null:
			(v as Node).free()
	e.free()
