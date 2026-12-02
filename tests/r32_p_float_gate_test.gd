extends GdUnitTestSuite
## Run 32 P (GG 18 Nov: "you shouldn't start out with the float"): GG's own F2 lab file (user://playtest.cfg) keeps the glide relic
## (wings=true); the menu re-applies it to every new hero, so BEGIN's first rooms glided on a held Jump. Inside BEGIN's gated story the
## glide waits for Kit "float" (the card to Cairnspire); outside it (TRIALS, THE HALL, the labs) the relic glides as before.

const FLOOR_Y: float = MoveKit.FLOOR_Y

var _hero: Hero


func before_test() -> void:
	Loadout.reset_to_defaults()
	Loadout.persist = false
	F2Tunables.clear_for_test()
	HeroHud.enabled = false
	Kit.reset_for_test()


func after_test() -> void:
	Input.action_release(&"jump")
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	Kit.reset_for_test()
	Loadout.reset_to_defaults()
	HeroHud.enabled = true
	F2Tunables.end_test()


func _glided(kit_active: int) -> int:
	Kit.force_active = kit_active
	Hero.body_new()
	F2Tunables.set_value(&"hero_body_new", true)
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y - 900.0), "crisp")
	Loadout.set_value("accessory:0", &"seraph_wings")  # the relic's other door (RelicSet.has: worn Seraph Wings = the glide)
	F2Tunables.set_value(&"r9b_wing_flight", false)  # the plain glide (no wing flight first: a held Jump glides as soon as he falls)
	Input.action_press(&"jump")
	var n: int = 0
	for i: int in 70:
		await get_tree().physics_frame
		if _hero.is_gliding():
			n += 1
	Input.action_release(&"jump")
	MoveKit.drop(_hero)
	_hero = null
	return n


func test_no_glide_in_begin_before_the_card() -> void:
	assert_int(await _glided(1)).override_failure_message("he glided inside BEGIN's gated story (the float from the start)").is_equal(0)


func test_the_glide_stays_outside_begin() -> void:
	assert_int(await _glided(0)).override_failure_message("the glide relic stopped working outside BEGIN (Kit.active %s, has float %s)" % [Kit.active(), Kit.has(&"float")]).is_greater(10)
