extends GdUnitTestSuite
## Run 23 lead (the Run 22 critic: "the level bar is a hairline"): the HUD's level rail is at least 3 px tall, on the plate's last rows
## (the plate does not grow), below the mana bar, and its "LV n" is drawn in the body font at its native size.


func test_the_level_bar_is_at_least_3_px() -> void:
	assert_int(HeroHud.LEVEL_BAR_H).is_greater_equal(3)


func test_the_bar_sits_on_the_plates_lower_edge_below_the_mana_bar() -> void:
	var plate_bottom: float = HeroHud.AT_PLATE.y + 30.0  # r21_plate.png is 154 x 30
	assert_float(HeroHud.AT_LEVEL.y + float(HeroHud.LEVEL_BAR_H)).override_failure_message("the rail ends on the plate's last row").is_equal(plate_bottom)
	assert_float(HeroHud.AT_LEVEL.y).override_failure_message("the rail starts under the mana bar (19 + 10)").is_greater_equal(HeroHud.AT_MANA.y + 10.0)
	var tex: Texture2D = UiStyle.hud("r21_plate")
	assert_int(tex.get_height()).override_failure_message("the plate did not grow").is_equal(30)


func test_lv_text_is_the_native_body_size() -> void:
	var src: String = FileAccess.get_file_as_string("res://game/ui/hero_hud.gd")
	var i: int = src.find("\"LV %d\" % Loadout.level(), arms)")
	assert_int(i).override_failure_message("LV n drawn with UiStyle.text's default (m5x7 at its native 16)").is_greater(0)
	assert_int(UiStyle.BODY_SIZE).is_equal(16)
