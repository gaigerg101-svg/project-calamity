extends GdUnitTestSuite
## Run 11 A5 (GG 10 Nov: "the sword doesn't feel threatening or powerful"): the sword's attack sounds play the new set (B by default, GG to
## confirm on proofs/sfx_pick_sword/index.html), only sword ids are remapped (everything else is locked), the old set is F2 SOUND > SWORD
## SOUND NEW OFF, a higher tier plays louder, and every new file is loudness-matched (report.json from tools/sound/r11_sword_build.py).

const LAB: String = "res://rooms/combat/combat_lab.tscn"
const FLOOR_Y: float = 320.0
const SWORD_PREFIXES: Array[String] = ["whoosh_ferrum_", "hit_ferrum_", "alt_spin_", "alt_cleave_", "alt_reaper_", "hit_light", "hit_heavy", "hit_crit"]

var _lab: Node
var _hero: Hero


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroCombat.showcase_only = true
	WeaponTiers.clear_forced()


func after_test() -> void:
	for a: StringName in InputSampler.ACTIONS:
		Input.action_release(a)
	if is_instance_valid(_lab):
		_lab.queue_free()
	_lab = null
	WeaponTiers.clear_forced()
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _map() -> Dictionary:
	return (JSON.parse_string(FileAccess.get_file_as_string(SwordSfx.PATH)) as Dictionary)["ids"] as Dictionary


func test_only_sword_ids_are_remapped_and_every_event_has_real_files() -> void:
	var events: Dictionary = (JSON.parse_string(FileAccess.get_file_as_string("res://data/sfx_map.json")) as Dictionary)["events"] as Dictionary
	for id: String in _map().keys():
		var ok: bool = false
		for p: String in SWORD_PREFIXES:
			ok = ok or id.begins_with(p)
		assert_bool(ok).override_failure_message("%s is not a sword sound (locked)" % id).is_true()
		for s: String in ["b", "c"]:
			var ev: String = "r11_sword_%s_%s" % [String(_map()[id]), s]
			assert_bool(events.has(ev)).override_failure_message("missing event %s" % ev).is_true()
			for layer: Variant in (events[ev] as Dictionary)["layers"]:
				for f: Variant in (layer as Dictionary)["files"]:
					assert_str(MoveRunner.sfx_path(StringName(String(f)))).override_failure_message("no file %s" % f).is_not_empty()


func test_the_new_files_are_loudness_matched_and_never_clip() -> void:
	var rep: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://proofs/sfx_pick_sword/report.json")) as Dictionary
	for kind: String in (rep["kinds"] as Dictionary).keys():
		var k: Dictionary = (rep["kinds"] as Dictionary)[kind] as Dictionary
		for s: String in ["b", "c"]:
			for f: Variant in k[s]:
				var r: Dictionary = f as Dictionary
				assert_float(absf(float(r["lufs"]) - float(k["target_lufs"]))).override_failure_message("%s %.1f LUFS, target %.1f" % [r["id"], r["lufs"], k["target_lufs"]]).is_less_equal(0.5)
				assert_float(float(r["peak"])).override_failure_message("%s peaks at %.1f dB" % [r["id"], r["peak"]]).is_less_equal(-0.9)
	# hit 3 and the Cleave are the biggest
	var t: Dictionary = rep["kinds"] as Dictionary
	assert_float(float((t["hit_heavy"] as Dictionary)["target_lufs"])).is_greater(float((t["hit_light"] as Dictionary)["target_lufs"]))
	assert_float(float((t["cleave_slam"] as Dictionary)["target_lufs"])).is_greater_equal(float((t["hit_heavy"] as Dictionary)["target_lufs"]))


func test_a_sword_swing_plays_the_new_set_and_off_plays_the_old() -> void:
	_lab = (load(LAB) as PackedScene).instantiate()
	get_tree().root.add_child(_lab)
	_hero = _lab.get_node("Hero") as Hero
	(_lab.get("turret") as TurretDummy).enabled = false
	_hero.position = Vector2(200.0, FLOOR_Y)
	_hero.combat.select_weapon(&"ferrum")
	await _wait(6)
	SoundCues.log.clear()
	Input.action_press(&"attack_a")
	await _wait(3)
	Input.action_release(&"attack_a")
	await _wait(20)
	var got: Array = SoundCues.log.duplicate()
	assert_bool(got.has(&"r11_sword_whoosh_light_b")).override_failure_message("log %s" % str(got)).is_true()
	# Run 22 (R22-L8): SWORD SOUND NEW retired (always on): no OFF half


func test_set_c_and_a_higher_tier_plays_louder() -> void:
	F2Tunables.set_value(&"r11a_sword_sfx_set", 2.0)
	assert_str(String(SwordSfx.event_for(&"hit_ferrum_slash_3"))).is_equal("r11_sword_hit_heavy_c")
	assert_str(String(SwordSfx.event_for(&"cast_sagitta_quick"))).is_equal("cast_sagitta_quick")  # a bow sound is never touched
	var t1: float = SwordSfx.tier_db()
	WeaponTiers.forced[&"ferrum"] = 6
	assert_float(SwordSfx.tier_db()).is_greater(t1)
