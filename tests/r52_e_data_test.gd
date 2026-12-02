extends GdUnitTestSuite
## Run 52 lane E: the DATA test for every enemy at the full bar except the pilgrim (own suite): with F2 WORLD > R52 SNOW ENEMIES ON, every attack's tell / active / recover ticks, hitbox
## rect, knock and every other number are EXACTLY the shipped ones (the row OFF = Run 51 + R45); the R52 sheet's raw tick holds add up to those ticks (a looping tail: no more than
## the state's ticks); the tell has at least ceil((tell_f - freeze) / 4) + 1 drawings; the strike 3-4; idle never holds a drawing over 4 ticks.
## To add an enemy: its id + the attack ids below.

const ENEMIES: Dictionary = {
	&"snow_warden": [&"beam"],
	&"snow_cub": [&"pounce"],
	&"snow_bell": [&"toll"],
	&"snow_wisp": [&"needle"],
	&"snow_ram": [&"charge"],
	&"snow_stump": [&"bite"],
	&"forest_mawroot": [&"bite"],
	&"snow_tortoise": [&"snap"],
	&"forest_rot_crow": [&"dive"],
}

## The CHEAPER PASS (tools/r52e/cheap_pass.py): id -> attack ids. No overlay, no numbers changed; the sheet's holds add up to the data ticks, the tell ends in a 10-14 tick freeze, the recovery
## starts with a 10-14 tick end pose, a clip with fewer than 4 drawings keeps its shipped fps (never re-timed: a 2-drawing clip at 4 ticks strobes), a 4+ drawing idle / walk holds a drawing <= 6 ticks.
const CHEAP: Dictionary = {
	&"forest_gold_bloom": [&"seed"],
}
## The Forest enemies whose tell is a BASE clip (played by fps, a one-shot holds its last drawing): id -> [attack id, tell clip]; the clip's fps leaves its last drawing held 8-14 ticks (the freeze).
const FOREST_FPS: Dictionary = {
	&"forest_hanging_husk": [&"drop", &"tell"],
	&"forest_lantern_bloom": [&"seed", &"tell"],
	&"forest_logroller": [&"heave", &"heave"],
	&"forest_root_thrall": [&"lunge", &"coil"],
	&"forest_sap_lurker": [&"geyser", &"tell"],
}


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
	R45mAttacks.register_f2()
	F2Tunables.set_value(R61Scope.ROW_SNOW, false)  # Run 61 D (the flip's red, 14:10): this proof is about Run 52's own sheets and numbers; WORLD > R61 SNOW (ON since the Run 61 flip) lays the R61 sheets and reach over them: pinned OFF here (value only); tests/r61_d_kinds_test.gd is their proof
	EnemyArt._r52_has.clear()


func after_test() -> void:
	EnemyArt._r52_has.clear()
	F2Tunables.end_test()


func _rows(id: StringName, on: bool) -> void:
	var s: String = String(id)
	if s.begins_with("snow_"):
		F2Tunables.set_value(F2Tunables.R52_SNOW_ENEMIES, on)
	else:
		F2Tunables.set_value(F2Tunables.R52_FOREST_ENEMIES, on)


## {data, attacks: {id: attack_data}, overlay: bool} as the game runs it with the id's R52 row `on`.
func _effective(id: StringName, on: bool) -> Dictionary:
	_rows(id, on)
	var e: IchorEnemy = IchorEnemy.new()
	e.data = IchorEnemy.load_data(id)
	e.r45_on = R45mAttacks.kind_on(e.data)
	if e.r45_on:
		e.data.merge(((e.data.get("r45m", {}) as Dictionary).get("data", {}) as Dictionary), true)
	e._r52_ov = IchorEnemy.r52_overlay(id)
	if not e._r52_ov.is_empty():
		e.data = IchorEnemy.r52_deep_merge(e.data, e._r52_ov.get("data", {}) as Dictionary)
	var atk: Dictionary = {}
	for a: Variant in (e.data.get("attacks", {}) as Dictionary).keys():
		atk[String(a)] = e.attack_data(StringName(String(a))).duplicate(true)
	var out: Dictionary = {"data": e.data.duplicate(true), "attacks": atk, "overlay": not e._r52_ov.is_empty()}
	_free_enemy(e)
	return out


func test_every_number_is_the_shipped_one() -> void:
	for id: StringName in ENEMIES.keys():
		var off: Dictionary = _effective(id, false)
		var on: Dictionary = _effective(id, true)
		assert_bool(bool(on["overlay"])).override_failure_message(String(id) + ": the overlay must load with the row ON").is_true()
		assert_bool(bool(off["overlay"])).is_false()
		for a: StringName in ENEMIES[id]:
			var x: Dictionary = (off["attacks"] as Dictionary)[String(a)] as Dictionary
			var y: Dictionary = (on["attacks"] as Dictionary)[String(a)] as Dictionary
			for k: String in ["tell_f", "active_f", "recover_f", "rect", "knock", "damage", "tell_at", "tell", "clip_tell", "clip_attack", "clip_recover"]:
				assert_str(str(y.get(k))).override_failure_message("%s %s %s changed: %s != %s" % [String(id), String(a), k, str(y.get(k)), str(x.get(k))]).is_equal(str(x.get(k)))
			assert_str(JSON.stringify(y, "", true)).is_equal(JSON.stringify(x, "", true))
		assert_str(JSON.stringify(on["data"], "", true)).override_failure_message(String(id) + ": data changed").is_equal(JSON.stringify(off["data"], "", true))
		assert_str(JSON.stringify(on["attacks"], "", true)).is_equal(JSON.stringify(off["attacks"], "", true))


func test_the_sheets_ticks_equal_the_data() -> void:
	for id: StringName in ENEMIES.keys():
		_rows(id, true)
		var art: EnemyArt = EnemyArt.get_for(id, Color.WHITE)
		assert_bool(art.ok).is_true()
		assert_str(EnemyArt.key_for(id, Color.WHITE)).override_failure_message(String(id) + ": the R52 sheet must be what loaded").ends_with("|r52")
		for a: StringName in ENEMIES[id]:
			var at: Dictionary = (_effective(id, true)["attacks"] as Dictionary)[String(a)] as Dictionary
			for pair: Array in [["clip_tell", "tell_f"], ["clip_attack", "active_f"], ["clip_recover", "recover_f"]]:
				var cn: StringName = StringName(String(at[pair[0]]))
				assert_bool(art.has_clip(cn)).override_failure_message("%s: no clip %s" % [String(id), String(cn)]).is_true()
				var cd: Dictionary = art.clips[cn] as Dictionary
				assert_bool(bool(cd.get("raw", false))).override_failure_message(String(cn) + " must carry raw tick holds").is_true()
				var holds: Array = cd["holds"] as Array
				assert_int(holds.size()).is_equal(art.frame_count(cn))
				var sum: int = 0
				for h: Variant in holds:
					sum += int(h)
				var ticks: int = int(at[pair[1]])
				if int(cd.get("loop_from", -1)) >= 0:
					assert_int(sum).override_failure_message("%s %s: looping holds %d > %s %d" % [String(id), String(cn), sum, String(pair[1]), ticks]).is_less_equal(ticks)
				else:
					assert_int(sum).override_failure_message("%s %s: holds %d != %s %d" % [String(id), String(cn), sum, String(pair[1]), ticks]).is_equal(ticks)
			var th: Array = (art.clips[StringName(String(at["clip_tell"]))] as Dictionary)["holds"] as Array
			var freeze: int = 0
			for h: Variant in th:
				freeze = maxi(freeze, int(h))
			assert_int(freeze).is_between(10, 14)
			assert_int(th.size()).is_greater_equal(ceili(float(int(at["tell_f"]) - freeze) / 4.0) + 1)
			var strike: Dictionary = art.clips[StringName(String(at["clip_attack"]))] as Dictionary
			assert_int((strike["holds"] as Array).size()).is_between(3, 4)
			var rh: Array = (art.clips[StringName(String(at["clip_recover"]))] as Dictionary)["holds"] as Array
			assert_int(int(rh[0])).is_between(10, 14)  # the end pose
			for i: int in range(1, rh.size()):
				assert_int(int(rh[i])).is_less_equal(4)


func test_idle_never_holds_a_drawing_over_four_ticks() -> void:
	for id: StringName in ENEMIES.keys():
		_rows(id, true)
		var art: EnemyArt = EnemyArt.get_for(id, Color.WHITE)
		var cn: StringName = &"idle_r45" if art.has_clip(&"idle_r45") else &"idle"  # the clip the game plays (R45 REAL ATTACKS swaps idle for its idle_r45 twin)
		var cd: Dictionary = art.clips[cn] as Dictionary
		assert_bool(bool(cd["loop"])).is_true()
		var n: int = art.frame_count(cn)
		assert_int(n).is_greater_equal(6)
		var run: int = 0
		var last: int = -1
		var longest: int = 0
		for t: int in n * 4 * 3:
			var f: int = art.frame_at(cn, t)
			run = run + 1 if f == last else 1
			last = f
			longest = maxi(longest, run)
		assert_int(longest).override_failure_message("%s %s: a drawing held %d ticks" % [String(id), String(cn), longest]).is_less_equal(4)


func test_cheap_pass_holds_equal_the_data_with_a_freeze_and_an_end_pose() -> void:
	for id: StringName in CHEAP.keys():
		_rows(id, true)
		var art: EnemyArt = EnemyArt.get_for(id, Color.WHITE)
		assert_bool(art.ok).is_true()
		assert_str(EnemyArt.key_for(id, Color.WHITE)).override_failure_message(String(id) + ": the R52 sheet must be what loaded").ends_with("|r52")
		var eff: Dictionary = _effective(id, true)
		assert_bool(bool(eff["overlay"])).override_failure_message(String(id) + ": a cheaper-pass enemy has no overlay").is_false()
		for a: StringName in CHEAP[id]:
			var at: Dictionary = (eff["attacks"] as Dictionary)[String(a)] as Dictionary
			for pair: Array in [["clip_tell", "tell_f"], ["clip_attack", "active_f"], ["clip_recover", "recover_f"]]:
				var cn: StringName = StringName(String(at[pair[0]]))
				var cd: Dictionary = art.clips[cn] as Dictionary
				assert_bool(bool(cd.get("raw", false))).override_failure_message("%s %s: raw holds" % [String(id), String(cn)]).is_true()
				var sum: int = 0
				for h: Variant in (cd["holds"] as Array):
					sum += int(h)
				var ticks: int = int(at[pair[1]])
				if int(cd.get("loop_from", -1)) >= 0:
					assert_int(sum).override_failure_message("%s %s: looping holds %d > %d" % [String(id), String(cn), sum, ticks]).is_less_equal(ticks)
				else:
					assert_int(sum).override_failure_message("%s %s: holds %d != %d" % [String(id), String(cn), sum, ticks]).is_equal(ticks)
			var th: Array = (art.clips[StringName(String(at["clip_tell"]))] as Dictionary)["holds"] as Array
			assert_int(int(th[th.size() - 1])).override_failure_message(String(id) + ": the tell must end in a freeze").is_between(10, 14)
			var rh: Array = (art.clips[StringName(String(at["clip_recover"]))] as Dictionary)["holds"] as Array
			assert_int(int(rh[0])).override_failure_message(String(id) + ": the recovery must start with an end pose").is_between(10, 14)


func test_cheap_pass_never_retimes_a_short_clip_and_holds_loops_to_six_ticks() -> void:
	for id: StringName in CHEAP.keys():
		_rows(id, true)
		var art: EnemyArt = EnemyArt.get_for(id, Color.WHITE)
		var nm: String = String(id).trim_prefix("snow_").trim_prefix("forest_")
		var world: String = "snow" if String(id).begins_with("snow_") else "forest"
		var shipped: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/%s/%s/%s.json" % [world, nm, nm])) as Dictionary
		for cn: Variant in (shipped["clips"] as Dictionary).keys():
			var sc: Dictionary = (shipped["clips"] as Dictionary)[cn] as Dictionary
			if not art.clips.has(StringName(String(cn))):
				continue
			var now: Dictionary = art.clips[StringName(String(cn))] as Dictionary
			if int(sc["frames"]) < 4:
				assert_int(int(now["fps"])).override_failure_message("%s %s: a %d-drawing clip was re-timed" % [String(id), String(cn), int(sc["frames"])]).is_equal(int(sc["fps"]))
			if bool(sc["loop"]) and int(sc["frames"]) >= 4 and (cn == "idle" or cn == "walk"):
				var longest: int = 0
				var run: int = 0
				var last: int = -1
				for t: int in art.frame_count(StringName(String(cn))) * 8 * 3:
					var f: int = art.frame_at(StringName(String(cn)), t)
					run = run + 1 if f == last else 1
					last = f
					longest = maxi(longest, run)
				assert_int(longest).override_failure_message("%s %s: a drawing held %d ticks" % [String(id), String(cn), longest]).is_less_equal(6)


## The Root Thrall's script (thrall_lancer.gd, shared with the Hall's Lancer) picks its own drawings: the deep lunge strains 8 / 7 every 6 ticks through lunge_hold_f, drawing 6 for 8 ticks, then the
## guard stance (drawing 0) for the rest of the recovery. With R52 FOREST ENEMIES ON lunge_hold_f is 40 (the guard held 6 ticks, was 12); OFF it is 34 exactly; no number of the fight changes.
func test_root_thrall_recovery_never_holds_a_drawing_over_ten_ticks() -> void:
	var off: Dictionary = _effective(&"forest_root_thrall", false)
	var on: Dictionary = _effective(&"forest_root_thrall", true)
	assert_int(int((off["data"] as Dictionary)["lunge_hold_f"])).is_equal(34)
	assert_int(int((on["data"] as Dictionary)["lunge_hold_f"])).is_equal(40)
	var a_off: Dictionary = (off["attacks"] as Dictionary)["lunge"] as Dictionary
	var a_on: Dictionary = (on["attacks"] as Dictionary)["lunge"] as Dictionary
	assert_str(JSON.stringify(a_on, "", true)).is_equal(JSON.stringify(a_off, "", true))
	var hold: int = int((on["data"] as Dictionary)["lunge_hold_f"])
	var rec: int = int(a_on["recover_f"])
	assert_int(rec - (hold + 8)).override_failure_message("the guard stance is held %d ticks" % (rec - (hold + 8))).is_between(1, 10)
	var d_off: Dictionary = off["data"] as Dictionary
	var d_on: Dictionary = on["data"] as Dictionary
	for k: Variant in d_off.keys():  # every other number of the data is the same
		if String(k) != "lunge_hold_f":
			assert_str(str(d_on.get(k))).override_failure_message("data %s changed" % String(k)).is_equal(str(d_off[k]))


## The hurt pose shows which way the blow came from: every full-bar sheet (the pilgrim too) has a hurt_back of the same length as its hurt (4 drawings, 4 ticks each: a front blow throws the
## head back, a blow from behind lurches the body forward), and IchorEnemy._show plays it for a blow from behind (from_front false) while a blow from the front plays the hurt clip; with the row
## OFF there is no hurt_back (Run 51 plays its one hurt for both sides).
func test_every_full_bar_sheet_has_a_hurt_back_and_a_blow_from_behind_plays_it() -> void:
	var ids: Array[StringName] = [&"snow_pilgrim"]
	for k: Variant in ENEMIES.keys():
		ids.append(k as StringName)
	for id: StringName in ids:
		_rows(id, false)
		assert_bool(EnemyArt.get_for(id, Color.WHITE).has_clip(&"hurt_back")).override_failure_message("%s: the row OFF must not have hurt_back" % String(id)).is_false()
		_rows(id, true)
		var art: EnemyArt = EnemyArt.get_for(id, Color.WHITE)
		assert_bool(art.ok).is_true()
		assert_bool(art.has_clip(&"hurt_back")).override_failure_message("%s has no hurt_back" % String(id)).is_true()
		var hn: StringName = &"hurt_r45" if art.has_clip(&"hurt_r45") else &"hurt"
		assert_int(art.frame_count(&"hurt_back")).override_failure_message("%s hurt_back drawings" % String(id)).is_equal(art.frame_count(hn))
		var hb: Dictionary = art.clips[&"hurt_back"] as Dictionary
		assert_int(int(hb["fps"])).is_equal(int((art.clips[hn] as Dictionary)["fps"]))
		assert_bool(bool(hb["loop"])).is_false()
		var e: IchorEnemy = IchorEnemy.new()
		e.art = art
		e.r45_on = true
		e._r52_hit_behind = false
		e._show(&"hurt")
		assert_str(String(e.clip)).override_failure_message("%s: a blow from the front must play its hurt" % String(id)).is_equal(String(hn) if art.has_clip(&"hurt_r45") else "hurt")
		e.clip = &"idle"
		e._r52_hit_behind = true
		e._show(&"hurt")
		assert_str(String(e.clip)).override_failure_message("%s: a blow from behind must play hurt_back" % String(id)).is_equal("hurt_back")
		_free_enemy(e)


func test_forest_base_tells_end_in_a_freeze_and_their_loops_are_fast() -> void:
	for id: StringName in FOREST_FPS.keys():
		_rows(id, true)
		var art: EnemyArt = EnemyArt.get_for(id, Color.WHITE)
		assert_bool(art.ok).is_true()
		assert_str(EnemyArt.key_for(id, Color.WHITE)).override_failure_message(String(id) + ": the R52 sheet must be what loaded").ends_with("|r52")
		var at: Dictionary = (_effective(id, true)["attacks"] as Dictionary)[String((FOREST_FPS[id] as Array)[0])] as Dictionary
		var cn: StringName = StringName(String((FOREST_FPS[id] as Array)[1]))
		var cd: Dictionary = art.clips[cn] as Dictionary
		var n: int = art.frame_count(cn)
		assert_bool(bool(cd["loop"])).is_false()
		var tpd: int = 60 / int(cd["fps"])
		var freeze: int = int(at["tell_f"]) - (n - 1) * tpd  # the last drawing is held from tick (n - 1) * tpd to the end of the tell
		assert_int(freeze).override_failure_message("%s %s: a freeze of %d ticks (%d drawings at %d ticks, tell %d)" % [String(id), String(cn), freeze, n, tpd, int(at["tell_f"])]).is_between(8, 14)
		for lp: String in ["idle", "walk", "idle_log", "walk_log"]:
			if art.has_clip(StringName(lp)) and bool((art.clips[StringName(lp)] as Dictionary)["loop"]) and art.frame_count(StringName(lp)) >= 4:
				var longest: int = 0
				var run: int = 0
				var last: int = -1
				for t: int in art.frame_count(StringName(lp)) * 8 * 3:
					var f: int = art.frame_at(StringName(lp), t)
					run = run + 1 if f == last else 1
					last = f
					longest = maxi(longest, run)
				assert_int(longest).override_failure_message("%s %s: a drawing held %d ticks" % [String(id), lp, longest]).is_less_equal(6)


## An IchorEnemy made with new() (never in the tree) owns member nodes its _ready would add: free them with it (no orphans).
static func _free_enemy(e: IchorEnemy) -> void:
	for v: Variant in [e.health, e.hurtbox, e.hitbox, e.poise, e.visual, e.body_sprite, e.aura_sprite, e.paint_sprite]:
		if v is Node and is_instance_valid(v) and (v as Node).get_parent() == null:
			(v as Node).free()
	e.free()
