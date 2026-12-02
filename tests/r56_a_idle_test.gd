extends GdUnitTestSuite
## Run 56 lane A: Seren and Corvin breathe on rigid parts (WORLD > R56 FIRST-MINUTES ANIM; tools/r56a/idle56.py):
##   * the new sheets' standing clips have 6 drawings, none held over 12 ticks (the old: 2 drawings at 12 / 26-40 ticks);
##   * the parts below the waist never change between the drawings (no boil: only whole parts move by whole pixels);
##   * NpcArt picks the new sheet only while R56Scope.anim() acts (the row ON in a first-minutes place); OFF it is seren28 / corvin28 exactly.

const SEREN56: String = "res://assets/npc/seren56/seren56"
const CORVIN56: String = "res://assets/npc/corvin56/corvin56"
const VILLAGER: String = "res://assets/npc/villager"


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.register_r56()
	NpcArt._cache.clear()


func after_test() -> void:
	R55Scope.force = -1
	R56Scope.force_place = "-"
	NpcArt._cache.clear()
	F2Tunables.end_test()


func _meta(base: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(base + ".json")) as Dictionary


## Pixels of `rows_from..` (cell y; columns under `cols_to`: what the hand holds moves with the torso) that differ between drawing 0 and drawing k of `clip`.
func _below_changed(base: String, clip: String, rows_from: int, cols_to: int = 999) -> int:
	var m: Dictionary = _meta(base)
	var cell: Array = m["cell"] as Array
	var cw: int = int(cell[0])
	var ch: int = int(cell[1])
	var cd: Dictionary = (m["clips"] as Dictionary)[clip] as Dictionary
	var img: Image = (load(base + ".png") as Texture2D).get_image()
	img.decompress()
	var row: int = int(cd["row"])
	var changed: int = 0
	for k: int in range(1, int(cd["frames"])):
		for y: int in range(rows_from, ch):
			for x: int in mini(cw, cols_to):
				if img.get_pixel(x, row * ch + y) != img.get_pixel(k * cw + x, row * ch + y):
					changed += 1
	return changed


func test_the_new_standing_clips_have_six_drawings_none_held_over_12() -> void:
	for pair: Array in [[SEREN56, "idle"], [CORVIN56, "sit"], [CORVIN56, "idle"], [VILLAGER + "1" + "56/villager156", "idle"],
			[VILLAGER + "2" + "56/villager256", "idle"], [VILLAGER + "3" + "56/villager356", "idle"]]:
		var cd: Dictionary = (_meta(String(pair[0]))["clips"] as Dictionary)[String(pair[1])] as Dictionary
		assert_int(int(cd["frames"])).override_failure_message("%s %s drawings" % pair).is_equal(6)
		for h: Variant in cd["holds"] as Array:
			assert_int(int(h)).override_failure_message("%s %s: a drawing held over 12 ticks" % pair).is_less_equal(12)


func test_below_the_waist_nothing_changes_no_boil() -> void:
	assert_int(_below_changed(SEREN56, "idle", 60, 49)).override_failure_message("Seren's legs and coat hem never change").is_equal(0)
	assert_int(_below_changed(CORVIN56, "sit", 52)).override_failure_message("Corvin's legs and stool never change").is_equal(0)


func test_the_sheet_is_picked_only_while_the_row_acts() -> void:
	R55Scope.force = 3
	R56Scope.force_place = "home"
	F2Tunables.set_value(F2Tunables.R56_ANIM, false)  # the row is ON by default since 19:52: the OFF side pinned
	var seren_off: String = NpcArt.base_of(&"seren")
	var corvin_off: String = NpcArt.base_of(&"corvin28")
	assert_str(corvin_off).override_failure_message("OFF: corvin28 exactly").is_equal("res://assets/npc/corvin28/corvin28")
	assert_str(NpcArt.base_of(&"villager2")).override_failure_message("OFF: villager2 exactly").is_equal("res://assets/npc/villager2/villager2")
	assert_bool(seren_off.ends_with("56")).override_failure_message("OFF: never seren56").is_false()
	F2Tunables.set_value(F2Tunables.R56_ANIM, true)
	assert_str(NpcArt.base_of(&"corvin28")).override_failure_message("ON in home: corvin56").is_equal(CORVIN56)
	assert_str(NpcArt.base_of(&"villager2")).override_failure_message("ON: the town's people too").is_equal(VILLAGER + "256/villager256")
	if Story.seren28():
		assert_str(NpcArt.base_of(&"seren")).override_failure_message("ON in home: seren56").is_equal(SEREN56)
	R55Scope.force = 4  # the finale: no R56 row acts there
	assert_str(NpcArt.base_of(&"corvin28")).is_equal("res://assets/npc/corvin28/corvin28")
