extends GdUnitTestSuite
## Run 61 lane B, N11 (GG 1 Dec: "sometimes game will keep with you base attack no mana attacks when you switch rooms or jump quick").
## Cause 1 (a plain defect fix, no row): every room builds a NEW hero whose hand is the default sword; the class weapon came back only when
## Loadout.autoapply was set at boot. Loadout.r61b_keep_hand puts the owned loadout weapon, else the class's, in the new hero's hand inside
## BEGIN's chain. (Cause 2, the sword's dash slash in place, is FEEL > R61 FEEL: tests/r61_b_feel_test.gd.)
## Seen red: with Loadout.r61b_off (the red run) the new hero holds "ferrum" (test_red_without_the_repair).
## Pins: no row (a plain defect fix); Chain.active, Story.picked, Loadout.weapon / autoapply set and restored here.

const HERO_SCENE: String = "res://game/actors/hero.tscn"
var _hero: Hero = null
var _w0: StringName = &"ferrum"
var _auto0: bool = false


func before_test() -> void:
	F2Tunables.clear_for_test()
	R61Scope.register_f2()
	Loadout.persist = false
	_w0 = Loadout.weapon
	_auto0 = Loadout.autoapply
	Loadout.autoapply = false  # a fresh profile's first session
	Loadout.r61b_off = false
	Loadout.r61b_repairs = 0
	HeroHud.enabled = false
	Story.headless_on = true
	Chain._begin_common()
	Kit.force_active = 0


func after_test() -> void:
	if is_instance_valid(_hero):
		_hero.free()
	_hero = null
	Loadout.weapon = _w0
	Loadout.autoapply = _auto0
	Loadout.r61b_off = false
	Story.picked = &""
	Story.class_call(&"reset")
	Story.headless_on = false
	Chain.leave()
	Chain.active = false
	Kit.force_active = -1
	F2Tunables.end_test()


func _pick(cls: String) -> void:
	Story.from_checkpoint({"class": cls})


func _spawn() -> Hero:
	_hero = (load(HERO_SCENE) as PackedScene).instantiate() as Hero
	add_child(_hero)
	await get_tree().process_frame
	return _hero


func test_a_new_hero_holds_the_class_weapon() -> void:
	for cls: String in ["magic", "bow"]:
		_pick(cls)
		var h: Hero = await _spawn()
		assert_str(String(h.combat.weapon)).is_equal(String(Story.weapon_of(StringName(cls))))
		_hero.free()
		_hero = null
	assert_int(Loadout.r61b_repairs).is_equal(2)


func test_red_without_the_repair() -> void:
	Loadout.r61b_off = true
	_pick("magic")
	var h: Hero = await _spawn()
	assert_str(String(h.combat.weapon)).is_equal("ferrum")  # Run 60: the sword in a magic player's hand after a room change


func test_an_unowned_loadout_falls_back_to_the_class() -> void:
	_pick("magic")
	Loadout.weapon = &"sagitta"  # the Tab book paged to a weapon he does not own (F's lead, GG's save)
	Loadout.autoapply = true  # a profile with a save: apply_to runs first and is refused
	var h: Hero = await _spawn()
	assert_str(String(h.combat.weapon)).is_equal("arcanum")
	assert_str(String(Loadout.weapon)).is_equal("arcanum")


func test_an_owned_other_weapon_is_kept() -> void:
	_pick("magic")
	Chain.grant(&"sagitta")  # a shrine gave the bow and he chose it
	Loadout.weapon = &"sagitta"
	var h: Hero = await _spawn()
	assert_str(String(h.combat.weapon)).is_equal("sagitta")


func test_outside_the_chain_nothing_changes() -> void:
	Chain.active = false
	_pick("magic")
	Story.picked = &"magic"
	var h: Hero = await _spawn()
	assert_str(String(h.combat.weapon)).is_equal("ferrum")
	assert_int(Loadout.r61b_repairs).is_equal(0)

