extends GdUnitTestSuite
## Run 52 lead (step 0, OFF proof for lane E; REDTEAM 6: structural, not pixels): with F2 WORLD > R52 SNOW ENEMIES and R52 FOREST ENEMIES OFF, every
## Snow and Forest enemy id's EnemyArt clip frames (an MD5 of every drawing's pixels, per clip) and its effective data (the data file, R45's merge,
## every attack through attack_data) equal the values recorded at step 0 of Run 52 on main (= v3-r51-final plus the lead's OFF-only hooks) in
## tests/fixtures/r52/e_off_baseline.json. To record (lead only, once): CALAMITY_R52_WRITE_BASE=1.

const BASE: String = "res://tests/fixtures/r52/e_off_baseline.json"


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.register_r52()
	F2Tunables.register_r55()  # Run 55 lead (02:35): this suite proves Run 52's own clips (its side is a whole system: kept); the R55 rows, ON by default since Build 1, are pinned OFF here (the Snow kinds got _r55 twins); tests/r55_a_anim_test.gd is their proof
	for r55_id: StringName in [&"r55_attack_sets", &"r55_enemy_anim", &"r55_new_enemies", &"r55_world_art", &"r55_begin"]:
		F2Tunables.set_value(r55_id, false)
	F2Tunables.register_r56()  # Run 56 lead (Run 55 lesson 3): this proof is about the older rows; the R56 rows are pinned OFF here; tests/r56_off_test.gd is their proof
	for r56_id: StringName in [&"r56_tutorial", &"r56_ghost", &"r56_recap", &"r56_backgrounds", &"r56_anim", &"r56_assets"]:
		F2Tunables.set_value(r56_id, false)
	R57Scope.register_f2()  # Run 57 lead (Run 55 lesson 3): this proof is about the older rows; the R57 rows are pinned OFF here; tests/r57_off_test.gd is their proof
	R57Scope.register_story()
	for r57_id: StringName in [&"r57_boss", &"r57_no_fall", &"r57_moonshot", &"r57_lines"]:
		F2Tunables.set_value(r57_id, false)
	R58Scope.register_f2()  # Run 58 lead (Run 55 lesson 3): this proof is about the older rows; the R58 rows are pinned OFF here; tests/r58_off_test.gd is their proof
	R58Ridge.register_f2()  # R58: the Ridge row is ON by default since Build 1 (MIGRATIONS[21]): pinned OFF with the other R58 rows
	for r58_id: StringName in [&"r58_tutorial", &"r58_boss_std", &"r58_flow", &"r58_ridge"]:
		F2Tunables.set_value(r58_id, false)
	# R58 begin: the seven old rows ON by default since Run 58 (MIGRATIONS[21]) are pinned OFF here (Run 54 lesson 4): this proof is about the older OFF side
	for r58_old: StringName in [&"r55_world_art", &"r26c_yard_sky", &"r52_forest_enemies", &"r55_begin", &"r52_forest_rooms", &"r54_begin", &"r53_flow_begin"]:
		F2Tunables.set_value(r58_old, false)
	# R58 end
	# R59 begin: the six R59 rows pinned OFF (Run 55 lesson 3): this proof is about the older rows; tests/r59_off_test.gd is their proof
	R59Scope.register_f2()
	for r59_id: StringName in R59Scope.ROWS:
		F2Tunables.set_value(r59_id, false)
	# R59 end
	# R60 begin: the six R60 rows pinned OFF (Run 55 lesson 3): this proof is about the older rows; tests/r60_off_test.gd is their proof
	R60Scope.register_f2()
	for r60_id: StringName in R60Scope.ROWS:
		F2Tunables.set_value(r60_id, false)
	# R60 end
	# R61 begin: the eight R61 rows pinned OFF (Run 55 lesson 3): this proof is about the older rows; tests/r61_off_test.gd is their proof
	R61Scope.register_f2()
	for r61_id: StringName in R61Scope.ROWS:
		F2Tunables.set_value(r61_id, false)
	# R61 end
	# R62 begin: the seven R62 rows pinned OFF (Run 55 lesson 3): this proof is about the older rows; tests/r62_off_test.gd is their proof
	R62Scope.register_f2()
	for r62_id: StringName in R62Scope.ROWS:
		F2Tunables.set_value(r62_id, false)
	# R62 end
	# R63 begin: the twelve R63 rows pinned OFF (Run 55 lesson 3): this proof is about the older rows; tests/r63_off_test.gd is their proof
	R63Scope.register_f2()
	for r63_id: StringName in R63Scope.ROWS:
		F2Tunables.set_value(r63_id, false)
	# R63 end
	# R64 begin: the two R64 rows pinned OFF (Run 55 lesson 3): this proof is about the older rows; tests/r64_off_test.gd is their proof
	R64Scope.register_f2()
	for r64_id: StringName in R64Scope.ROWS:
		F2Tunables.set_value(r64_id, false)
	# R64 end
	R45mAttacks.register_f2()
	F2Tunables.set_value(F2Tunables.R52_SNOW_ENEMIES, false)
	F2Tunables.set_value(F2Tunables.R52_FOREST_ENEMIES, false)
	EnemyArt._r52_has.clear()


func after_test() -> void:
	EnemyArt._r52_has.clear()
	F2Tunables.end_test()


static func ids() -> Array[String]:
	var out: Array[String] = []
	for f: String in DirAccess.get_files_at("res://data/enemies"):
		if f.begins_with("snow_") and f.ends_with(".json"):
			out.append(f.get_basename())
	for f: String in DirAccess.get_files_at("res://game/enemies/forest"):
		if f.begins_with("forest_") and f.ends_with(".json"):
			out.append(f.get_basename())
	out.sort()
	return out


static func _md5(b: PackedByteArray) -> String:
	var h: HashingContext = HashingContext.new()
	h.start(HashingContext.HASH_MD5)
	h.update(b)
	return h.finish().hex_encode()


## {id: {"clips": {clip: md5 of every drawing}, "data": md5 of the effective data}}
static func snapshot() -> Dictionary:
	var out: Dictionary = {}
	for id: String in ids():
		var d: Dictionary = IchorEnemy.load_data(StringName(id))
		var e: IchorEnemy = IchorEnemy.new()
		e.data = d.duplicate(true)
		e.r45_on = R45mAttacks.kind_on(e.data)
		if e.r45_on:
			e.data.merge(((e.data.get("r45m", {}) as Dictionary).get("data", {}) as Dictionary), true)
		e._r52_ov = IchorEnemy.r52_overlay(StringName(id))
		if not e._r52_ov.is_empty():
			e.data = IchorEnemy.r52_deep_merge(e.data, e._r52_ov.get("data", {}) as Dictionary)
		var atk: Dictionary = {}
		var names: Array = (e.data.get("attacks", {}) as Dictionary).keys()
		names.sort()
		for a: Variant in names:
			atk[String(a)] = e.attack_data(StringName(String(a)))
		var data_md5: String = JSON.stringify({"data": e.data, "attacks": atk}, "", true).md5_text()
		free_enemy(e)
		var art: EnemyArt = EnemyArt.get_for(StringName(id), Color(String(d.get("aura", "#ffffff"))))
		var clips: Dictionary = {}
		var cn: Array = art.clips.keys()
		cn.sort()
		for c: Variant in cn:
			var acc: PackedByteArray = PackedByteArray()
			for t: Texture2D in ((art.clips[c] as Dictionary)["frames"] as Array):
				acc.append_array(t.get_image().get_data())
			clips[String(c)] = _md5(acc) + ":%d" % ((art.clips[c] as Dictionary)["frames"] as Array).size()
		out[id] = {"clips": clips, "data": data_md5}
	return out


func test_rows_off_equal_the_run51_baseline() -> void:
	var now: Dictionary = snapshot()
	if OS.get_environment("CALAMITY_R52_WRITE_BASE") == "1":
		var f: FileAccess = FileAccess.open(ProjectSettings.globalize_path(BASE), FileAccess.WRITE)
		f.store_string(JSON.stringify(now, " ", true) + "\n")
		f.close()
	assert_bool(FileAccess.file_exists(BASE)).is_true()
	var base: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(BASE)) as Dictionary
	assert_int(now.size()).is_equal(base.size())
	for id: String in base.keys():
		assert_bool(now.has(id)).override_failure_message("missing id " + id).is_true()
		if not now.has(id):
			continue
		assert_str(String((now[id] as Dictionary)["data"])).override_failure_message(id + ": data changed with the rows OFF").is_equal(String((base[id] as Dictionary)["data"]))
		var bc: Dictionary = (base[id] as Dictionary)["clips"] as Dictionary
		var nc: Dictionary = (now[id] as Dictionary)["clips"] as Dictionary
		assert_int(nc.size()).override_failure_message(id + ": clip count changed").is_equal(bc.size())
		for c: String in bc.keys():
			assert_str(String(nc.get(c, ""))).override_failure_message("%s %s: drawings changed with the rows OFF" % [id, c]).is_equal(String(bc[c]))


## An IchorEnemy made with new() (never in the tree) owns member nodes its _ready would add: free them with it (no orphans).
static func free_enemy(e: IchorEnemy) -> void:
	for v: Variant in [e.health, e.hurtbox, e.hitbox, e.poise, e.visual, e.body_sprite, e.aura_sprite, e.paint_sprite]:
		if v is Node and is_instance_valid(v) and (v as Node).get_parent() == null:
			(v as Node).free()
	e.free()
