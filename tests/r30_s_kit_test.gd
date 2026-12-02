extends GdUnitTestSuite
## Run 30 lane S: start with nothing, earn everything (game/hero/kit.gd, F2 STORY > R30 START WITH NOTHING). Every gated power: refused
## before its unlock, works after. The HUD grows with the story; Tab is dead before the shrine; no glow before the awakening; outside
## BEGIN's story (TRIALS, THE HALL, CONTINUE past the card, the old suites) the full kit.

const LAB: String = "res://rooms/combat/combat_lab.tscn"
const FLOOR_Y: float = 320.0

var _lab: Node = null
var _hero: Hero = null
var _seen: Array[String] = []
var _changed: Array[StringName] = []


func before_test() -> void:
	F2Tunables.clear_for_test()
	GameState.reset()
	Kit.reset_for_test()
	HeroCombat.showcase_only = true
	Inventory.reset_to_defaults()
	Loadout.reset_to_defaults()
	Story.headless_on = true
	Story.reset_for_test()
	Story.name_path = "user://tests/r30_s_kit.cfg"
	Chain.chain_path = "user://tests/r30_s_kit_chain.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Chain.chain_path))
	_seen.clear()
	_changed.clear()
	var h: Callable = func(p: String) -> void: _seen.append(p)
	Trials.scene_handler = h
	Showcase.scene_handler = h
	Chain.scene_handler = h
	Story.scene_handler = h
	Story.register_f2()


func after_test() -> void:
	for a: StringName in InputSampler.ACTIONS:
		Input.action_release(a)
	if is_instance_valid(_lab):
		_lab.free()
	_lab = null
	_hero = null
	Chain.leave()
	Chain.scene_handler = Callable()
	Chain.chain_path = "user://chain.cfg"
	Trials.scene_handler = Callable()
	Showcase.scene_handler = Callable()
	Story.scene_handler = Callable()
	Showcase.begin_run = false
	Showcase.stop()
	Trials.active = false
	Trials.chain = false
	Story.reset_for_test()
	Story.headless_on = false
	Story.name_path = "user://story.cfg"
	var w: Node = get_tree().root.get_node_or_null(^"StoryWatch")
	if w != null:
		w.free()
	Kit.reset_for_test()
	Loadout.reset_to_defaults()
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _lab_hero() -> void:
	Hero.body_new()
	F2Tunables.set_value(&"hero_body_new", true)
	_lab = (load(LAB) as PackedScene).instantiate()
	get_tree().root.add_child(_lab)
	_hero = _lab.get_node("Hero") as Hero
	(_lab.get("turret") as TurretDummy).enabled = false
	_hero.position = Vector2(200.0, FLOOR_Y)
	_hero.facing = 1
	await _wait(8)


## A gated run without a chain behind it (the hero tests): the keys as BEGIN's story starts them.
func _gated() -> void:
	Kit.reset_story()
	Kit.force_active = 1


func _tap(a: StringName, hold: int = 2) -> void:
	Input.action_press(a)
	await _wait(hold)
	Input.action_release(a)


# ------------------------------------------------------------------ the run
func test_outside_begin_every_key_is_owned() -> void:
	assert_bool(Kit.active()).is_false()
	for k: StringName in Kit.KEYS:
		assert_bool(Kit.has(k)).override_failure_message("outside BEGIN's story: %s owned" % k).is_true()
	assert_bool(Kit.unlock(&"dash")).override_failure_message("nothing to earn outside the story").is_false()


func test_begin_story_starts_with_nothing() -> void:
	Showcase.start_chain(get_tree())
	assert_bool(Story.route28()).is_true()
	assert_bool(Kit.active()).override_failure_message("BEGIN's story is gated").is_true()
	for k: StringName in Kit.KEYS:
		assert_bool(Kit.has(k)).override_failure_message("%s is earned, not given" % k).is_false()
	assert_bool(Kit.has(&"jump")).override_failure_message("walk and one jump from the start").is_true()
	assert_bool(Progression.unlocked(&"double_jump")).is_false()
	assert_bool(Progression.unlocked(&"float")).is_false()
	assert_bool(Progression.unlocked(&"grapple")).is_false()
	assert_bool(Progression.unlocked(&"ferrum")).override_failure_message("no weapon before the awakening").is_false()
	assert_bool(EmptyHands.story_unarmed()).is_true()


func test_row_off_is_run_29() -> void:
	F2Tunables.set_value(Kit.F2_ROW, false)
	Showcase.start_chain(get_tree())
	assert_bool(Kit.active()).is_false()
	assert_bool(Kit.has(&"dash")).is_true()


func test_unlock_emits_once_and_gives_its_bundle() -> void:
	_gated()
	Kit.earned.connect(_on_changed)
	assert_bool(Kit.unlock(&"weapon", Vector2(10, 20))).is_true()
	assert_bool(Kit.unlock(&"weapon")).override_failure_message("the second time is not new").is_false()
	assert_bool(Kit.has(&"weapon")).is_true()
	assert_bool(Kit.has(&"mana")).is_true()
	assert_bool(Kit.has(&"glow")).is_true()
	assert_bool(Kit.has(&"dash")).is_false()
	assert_array(_changed).contains_exactly([&"weapon", &"mana", &"glow"])
	assert_vector(Kit.last_at).is_equal(Vector2(10, 20))
	Kit.earned.disconnect(_on_changed)


func _on_changed(k: StringName) -> void:
	_changed.append(k)


func test_the_pick_gives_weapon_mana_and_glow() -> void:
	Showcase.start_chain(get_tree())
	Story.awaken_mark(&"ignite")
	assert_bool(Kit.has(&"glow")).is_true()
	assert_bool(Kit.has(&"weapon")).is_false()
	Story.pick(&"magic")
	assert_bool(Kit.has(&"weapon")).is_true()
	assert_bool(Kit.has(&"mana")).is_true()
	assert_bool(Progression.unlocked(&"arcanum")).is_true()


func test_unlock_rest_is_the_full_kit_and_ends_the_gate() -> void:
	Showcase.start_chain(get_tree())
	Kit.unlock_rest()
	assert_bool(Kit.active()).is_false()
	for k: StringName in Kit.KEYS:
		assert_bool(Kit.has(k)).is_true()


func test_leaving_the_chain_is_the_full_kit() -> void:
	Showcase.start_chain(get_tree())
	assert_bool(Kit.has(&"dash")).is_false()
	Chain.leave()
	assert_bool(Kit.has(&"dash")).override_failure_message("TRIALS / THE HALL after BEGIN: full kit").is_true()


func test_checkpoint_keeps_the_earned_keys_and_an_old_one_is_full() -> void:
	Showcase.start_chain(get_tree())
	Kit.unlock(&"parry")
	var cp: Dictionary = Story.to_checkpoint()
	assert_bool(cp.has("kit")).is_true()
	Chain.leave()
	Chain.active = true
	Kit.from_checkpoint(cp)
	assert_bool(Kit.has(&"parry")).is_true()
	assert_bool(Kit.has(&"dash")).is_false()
	Kit.from_checkpoint({"step": "room"})
	assert_bool(Kit.has(&"dash")).override_failure_message("CONTINUE from an old checkpoint: full kit").is_true()
	Chain.active = false


# ------------------------------------------------------------------ each gated power: refused before, works after
func test_dash_refused_before_and_works_after() -> void:
	await _lab_hero()
	_gated()
	await _tap(&"dash")
	await _wait(2)
	assert_str(String(_hero.state)).override_failure_message("no dash before it is earned").is_not_equal("dash")
	await _wait(30)
	Kit.unlock(&"dash")
	await _tap(&"dash")
	assert_str(String(_hero.state)).override_failure_message("the dash after its unlock").is_equal("dash")


func test_parry_refused_before_and_works_after() -> void:
	await _lab_hero()
	_gated()
	Kit.unlock(&"weapon")
	await _tap(&"parry")
	assert_bool(_hero.combat.is_busy()).override_failure_message("no parry before the Mawroot").is_false()
	await _wait(20)
	Kit.unlock(&"parry")
	await _tap(&"parry")
	assert_bool(_hero.combat.is_busy()).override_failure_message("the parry after its unlock").is_true()


func test_double_jump_float_and_grapple_gated() -> void:
	await _lab_hero()
	_gated()
	_hero.has_double_jump = true
	assert_int(_hero.air_jump_max()).is_equal(0)
	assert_bool(Progression.unlocked(&"float")).is_false()
	Kit.unlock(&"double_jump")
	assert_int(_hero.air_jump_max()).override_failure_message("the Sapheart's double jump").is_greater(0)
	Kit.unlock(&"float")
	assert_bool(Progression.unlocked(&"float")).is_true()
	Kit.unlock(&"grapple")
	assert_bool(Progression.unlocked(&"grapple")).is_true()


func test_weapon_gated_he_fights_bare_handed() -> void:
	_gated()
	assert_bool(EmptyHands.story_unarmed()).is_true()
	Kit.unlock(&"weapon")
	assert_bool(EmptyHands.story_unarmed()).is_false()


func test_no_glow_before_the_awakening() -> void:
	await _lab_hero()
	_gated()
	var e: EyeTrail = EyeTrail.attach(_hero)
	await _wait(3)
	assert_bool(e.visible).override_failure_message("no eye glow before the awakening").is_false()
	Kit.unlock(&"glow")
	await _wait(3)
	assert_bool(e.visible or not EyeTrail.on()).override_failure_message("the eye lit after the ignite").is_true()


# ------------------------------------------------------------------ the HUD and Tab
func test_the_hud_grows_with_the_story() -> void:
	_gated()
	assert_bool(HeroHud.part_shown(&"HealthBar")).override_failure_message("health from the start").is_true()
	for p: StringName in [&"ManaBar", &"IchorCounter", &"LevelBar", &"WeaponIcon", &"SpecialIcon"]:
		assert_bool(HeroHud.part_shown(p)).override_failure_message("%s hidden at the start" % p).is_false()
	Kit.unlock(&"weapon")
	assert_bool(HeroHud.part_shown(&"ManaBar")).override_failure_message("mana at the awakening").is_true()
	assert_bool(HeroHud.part_shown(&"IchorCounter")).is_false()
	Kit.unlock(&"ichor")
	assert_bool(HeroHud.part_shown(&"IchorCounter")).override_failure_message("Ichor at the first drop").is_true()
	assert_bool(HeroHud.part_shown(&"LevelBar")).is_false()
	Kit.unlock(&"tab")
	assert_bool(HeroHud.part_shown(&"LevelBar")).override_failure_message("the level at the shrine").is_true()
	Kit.force_active = 0
	for p2: StringName in HeroHud.PART_KIT.keys():
		assert_bool(HeroHud.part_shown(p2)).override_failure_message("outside the story every part").is_true()


func test_tab_is_dead_before_the_shrine() -> void:
	await _lab_hero()
	_gated()
	var hud: HeroHud = HeroHud.attach(_hero)
	if hud.screen == null:
		hud.screen = SkillTreeScreen.open_for(_hero)
		if hud.screen.is_open:
			hud.screen.close()
	await _wait(2)
	await _tap(&"skills")
	await _wait(2)
	assert_bool(hud.screen.is_open).override_failure_message("Tab does nothing before the shrine").is_false()
	Kit.unlock(&"tab")
	await _tap(&"skills")
	await _wait(2)
	assert_bool(hud.screen.is_open).override_failure_message("Tab opens the Grimoire after the shrine").is_true()
	hud.screen.close()
	get_tree().paused = false


func test_each_unlock_shows_its_key_cap_until_used() -> void:
	await _lab_hero()
	_gated()
	KitMoment.enabled = true
	KitMoment.shown.clear()
	Kit.unlock(&"parry")
	assert_array(KitMoment.shown).override_failure_message("parry's cap is lane F's (the Mawroot)").not_contains([&"parry"])
	Kit.unlock(&"double_jump")
	assert_array(KitMoment.shown).contains([&"double_jump"])
	var layer: Node = _hero.get_parent().get_node_or_null(^"KitMomentLayer")
	assert_object(layer).is_not_null()
	if layer != null:
		await _wait(25)
		await _tap(&"jump")
		await _wait(3)
		assert_bool(is_instance_valid(layer) and not layer.is_queued_for_deletion()).override_failure_message("the cap goes once he uses it").is_false()
	KitMoment.enabled = false


func test_the_first_grimoire_in_the_story_has_no_text_guide() -> void:
	_gated()
	Kit.unlock(&"tab")
	assert_bool(SkillTreeScreen.intro_allowed()).override_failure_message("the shrine teaches it: no 4-card guide in the story").is_false()
	Kit.force_active = 0
	assert_bool(SkillTreeScreen.intro_allowed()).override_failure_message("outside the story the guide as before").is_true()
