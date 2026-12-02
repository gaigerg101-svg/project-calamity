extends GdUnitTestSuite
## Run 05 main (GG, 8 Nov: "reopen hero and aim. Make HERO BODY NEW ... the default now, switching instantly"):
##  - F2 BODY > HERO BODY NEW is ON by default for the player (the suites themselves keep the rig unless they turn it on)
##  - flipping the row swaps the body on the live hero at once: same position and state, the old body's nodes gone, no leftovers after
##    several flips, and the hero keeps running on the new body

const FLOOR_Y: float = MoveKit.FLOOR_Y

var _hero: Hero


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false


func after_test() -> void:
	Input.action_release(&"move_right")
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	HeroHud.enabled = true
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _named(n: String) -> int:
	var c: int = 0
	for ch: Node in _hero.get_children():
		if ch.name == n:
			c += 1
	return c


func test_the_pixellab_body_is_the_default_for_the_player() -> void:
	Hero.body_new()  # registers the row (headless, as here, it defaults OFF so the old suites keep the rig)
	assert_bool(Hero.BODY_NEW_DEFAULT).override_failure_message("HERO BODY NEW defaults ON in the game (GG, 8 Nov)").is_true()
	assert_bool(F2Tunables.has(&"hero_body_new")).is_true()


func test_flipping_the_row_swaps_the_live_hero_at_once_and_leaves_nothing_behind() -> void:
	Hero.body_new()
	F2Tunables.set_value(&"hero_body_new", false)
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y - 30.0), "crisp")
	_hero.combat.set_slot(&"a", &"ferrum")
	await _wait(10)
	assert_bool(_hero.wears_pl_body()).is_false()
	assert_int(_named("Legs")).override_failure_message("the rig has its legs layer").is_equal(1)
	var pos: Vector2 = _hero.global_position
	F2Tunables.set_value(&"hero_body_new", true)
	assert_bool(_hero.wears_pl_body()).override_failure_message("the body changed on the same tick").is_true()
	assert_bool(_hero.visual is HeroPLVisual).is_true()
	assert_int(_named("Legs")).override_failure_message("the rig's legs went with it").is_equal(0)
	assert_vector(_hero.global_position).is_equal(pos)
	var pl_children: int = _hero.get_child_count()
	F2Tunables.set_value(&"hero_body_new", false)
	assert_bool(_hero.wears_pl_body()).is_false()
	assert_int(_named("Legs")).is_equal(1)
	F2Tunables.set_value(&"hero_body_new", true)
	assert_int(_hero.get_child_count()).override_failure_message("no leftovers after three flips").is_equal(pl_children)
	assert_int(_named("Visual")).is_equal(1)
	# the hero runs on the new body and shows its own drawings
	var x0: float = _hero.global_position.x
	Input.action_press(&"move_right")
	await _wait(30)
	Input.action_release(&"move_right")
	assert_float(_hero.global_position.x - x0).override_failure_message("he still runs after the swap").is_greater(40.0)
	var sp: AnimatedSprite2D = _hero.get_node("Sprite") as AnimatedSprite2D
	assert_bool(sp.sprite_frames.has_animation(sp.animation)).is_true()
	assert_bool(_hero.visual is HeroPLVisual).is_true()
