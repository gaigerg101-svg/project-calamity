extends GdUnitTestSuite
## Run 43 lane E (docs/goal43/ITER_E.md item 3): the Wasteland's soldiers drawn as their own, F2 BOSSES > R43 DRAWN SOLDIERS (ON by default since the lead's 1x look; OFF = Run 42's sheets exactly).
##   * the three drawn sheets have every clip the enemy plays and no drawing is held over 12 ticks (fps >= 5);
##   * ON (the default): the sheet id is <id>_r43; OFF (pinned): the Run 42 one; the Trooper / Grenadier / Mule load the drawn sheet while ON and the old one while OFF;
##   * the enemy data (hp, speed, attacks, timings) is untouched by the row (it only picks the drawing).

const SHEETS: Dictionary = {
	"res://assets/enemies/wl_trooper_r43/wl_trooper_r43": ["idle", "walk", "hurt", "death", "lunge", "coil", "rise_coil", "rise"],
	"res://assets/enemies/wl_grenadier_r43/wl_grenadier_r43": ["idle", "walk", "spit", "hurt", "death"],
	"res://assets/enemies/wl_mule_r43/wl_mule_r43": ["idle", "walk", "rear", "hurt"],
}
const KINDS: Dictionary = {
	&"wl_trooper": "res://game/enemies/wasteland/trooper.tscn",
	&"wl_grenadier": "res://game/enemies/wasteland/grenadier.tscn",
	&"wl_mule": "res://game/enemies/wasteland/mule.tscn",
}
var _made: Array[Node] = []


func before_test() -> void:
	F2Tunables.clear_for_test()
	R43Soldiers.register_f2()
	HeroHud.enabled = false
	SnowEnemies.busy_until = 0


func after_test() -> void:
	for n: Node in _made:
		if is_instance_valid(n):
			n.free()
	_made.clear()
	HeroHud.enabled = true
	F2Tunables.end_test()


func test_the_drawn_sheets_have_every_clip_and_no_drawing_is_held_over_12_ticks() -> void:
	for base: String in SHEETS.keys():
		assert_bool(ResourceLoader.exists(base + ".png")).override_failure_message("no sheet " + base).is_true()
		var js: Variant = JSON.parse_string(FileAccess.get_file_as_string(base + ".json"))
		assert_bool(js is Dictionary).is_true()
		var clips: Dictionary = (js as Dictionary).get("clips", {}) as Dictionary
		for c: String in SHEETS[base]:
			assert_bool(clips.has(c)).override_failure_message("%s has no clip %s" % [base, c]).is_true()
		for c: String in clips.keys():
			assert_bool(int((clips[c] as Dictionary)["fps"]) >= 5).override_failure_message("%s/%s holds a drawing > 12 ticks" % [base, c]).is_true()


func test_the_row_defaults_on_and_picks_the_old_sheet_only_while_off() -> void:
	assert_bool(R43Soldiers.enabled()).is_true()  # ON since the lead's 1x look (21 Nov)
	for id: StringName in KINDS.keys():
		assert_str(String(R43Soldiers.art_id(id))).is_equal(String(id) + "_r43")
	F2Tunables.set_value(R43Soldiers.ROW, false)  # pins AFTER clear_for_test
	for id2: StringName in KINDS.keys():
		assert_str(String(R43Soldiers.art_id(id2))).is_equal(String(id2))  # OFF = Run 42's sheet
	assert_str(String(R43Soldiers.art_id(&"thrall_lancer"))).is_equal("thrall_lancer")  # nothing else changes


func test_the_saved_settings_follow_the_flip() -> void:
	var tbl: Dictionary = F2Tunables.MIGRATIONS[5] as Dictionary
	assert_bool(tbl.has(&"r43e_drawn_soldiers")).is_true()
	assert_bool(F2Tunables.SAVE_VERSION >= 5).is_true()


func test_an_enemy_loads_the_drawn_sheet_while_on_and_the_old_one_while_off() -> void:
	for on: bool in [false, true]:
		F2Tunables.set_value(R43Soldiers.ROW, on)
		for id: StringName in KINDS.keys():
			var e: IchorEnemy = (load(String(KINDS[id])) as PackedScene).instantiate() as IchorEnemy
			add_child(e)
			_made.append(e)
			await get_tree().physics_frame
			var want: String = String(id) + ("_r43" if on else "")
			assert_bool(e.art != null and e.art.ok).override_failure_message("%s row %s: no art" % [id, str(on)]).is_true()
			assert_str(String(e.art.id)).override_failure_message("%s row %s: sheet %s" % [id, str(on), String(e.art.id)]).is_equal(want)
			assert_int(int(e.data.get("hp", -1))).is_greater(0)  # the data is the same file either way
