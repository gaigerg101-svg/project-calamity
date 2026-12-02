extends GdUnitTestSuite
## Run 04B A5, the red box (GG, 8 Nov: "remove the red rectangle hitbox"). With the default settings nothing draws a hit rectangle in normal play:
## SHOW REACH defaults to off, the reach and hitbox overlays do not exist after a full sword combo, and no node in the scene is a ReachOverlay or
## a HitboxOverlay. (The red box GG saw was a capture that saved SHOW REACH on into his F2 file; main set it back off. A tape run never writes the file.)

const FLOOR_Y: float = MoveKit.FLOOR_Y

var _hero: Hero


func before_test() -> void:
	F2Tunables.clear_for_test()  # defaults only: no saved F2 file
	HeroHud.enabled = false


func after_test() -> void:
	Input.action_release(&"attack_a")
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	HeroHud.enabled = true
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func test_show_reach_is_off_by_default() -> void:
	HitFeel.register_reach_f2()
	assert_bool(F2Tunables.get_b(&"show_reach", true)).override_failure_message("SHOW REACH must default to off").is_false()


func test_no_reach_or_hitbox_overlay_exists_after_a_full_sword_combo() -> void:
	HitFeel.register_reach_f2()
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y), "crisp")
	await _wait(6)
	_hero.combat.set_slot(&"a", &"ferrum")
	Input.action_press(&"attack_a")
	for i: int in 90:
		await _wait(1)
		assert_int(get_tree().root.find_children("*", "ReachOverlay", true, false).size()).override_failure_message("a ReachOverlay exists at tick %d" % i).is_equal(0)
		assert_int(get_tree().root.find_children("*", "HitboxOverlay", true, false).size()).override_failure_message("a HitboxOverlay exists at tick %d" % i).is_equal(0)
	Input.action_release(&"attack_a")
