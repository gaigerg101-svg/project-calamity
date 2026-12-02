extends GdUnitTestSuite
## Run 11 lead (GG's screenshot 1, 10 Nov: flames, an orange dither cloud and speed lines behind him): the Ember Greaves no longer set the
## dash on fire. F2 FX > GREAVES FIRE DASH (default OFF) brings the old look back; DASH LOOK FORCE 5 still shows it for comparing.


func before_test() -> void:
	Loadout.reset_to_defaults()
	Loadout.persist = false
	F2Tunables.set_value(&"r6b_dash_force", 0.0)
	F2Tunables.set_value(&"r11_greaves_fire_dash", false)


func after_test() -> void:
	Loadout.reset_to_defaults()
	F2Tunables.set_value(&"r6b_dash_force", 0.0)
	F2Tunables.set_value(&"r11_greaves_fire_dash", false)


func test_greaves_equipped_dash_has_no_fire_by_default() -> void:
	Loadout.set_value("accessory:0", "ember_greaves")
	assert_bool(Loadout.has_accessory(&"ember_greaves")).override_failure_message("could not equip the greaves for the test").is_true()
	assert_bool(DashLook.ember_now()).override_failure_message("the greaves still set the dash on fire").is_false()


func test_old_fire_dash_is_one_f2_row_away() -> void:
	Loadout.set_value("accessory:0", "ember_greaves")
	F2Tunables.set_value(&"r11_greaves_fire_dash", true)
	assert_bool(DashLook.ember_now()).is_true()


func test_force_5_still_shows_the_ember_look() -> void:
	F2Tunables.set_value(&"r6b_dash_force", 5.0)
	assert_bool(DashLook.ember_now()).is_true()
