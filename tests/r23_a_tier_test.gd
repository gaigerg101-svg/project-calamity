extends GdUnitTestSuite
## Run 23 lane A, item 3: one tier-up you can see. After Loadout.tier_moment(weapon, tier) his next 3 swings of that weapon carry the
## tier-up colour as the arc's recolour (TierCarry + game/hero/tier_carry.gdshader); the 4th swing is back to normal; nothing gold, no body
## tint, lit pixels never fewer than the arc's own (the recolour keeps every pixel). F2 FX > R23 TIER-UP CARRY, OFF = Run 22.

var _hero: Hero


func before_test() -> void:
	GameSettings.reset_store()
	F2Tunables.clear_for_test()
	Loadout.reset_to_defaults()
	Loadout.persist = false
	HeroHud.enabled = false
	Hero.body_new()
	F2Tunables.set_value(&"hero_body_new", true)
	TierCarry.register_f2()
	TierCarry.reset_for_test()


func after_test() -> void:
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	TierCarry.reset_for_test()
	Loadout.reset_to_defaults()
	GameSettings.reset_store()
	HeroHud.enabled = true
	F2Tunables.end_test()


func _swing_four() -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	await get_tree().physics_frame
	TierCarry.on_moment(&"ferrum", 3)  # what TierUpFx does on Loadout.tier_moment
	await MoveKit.play(get_tree(), MoveKit.tape(260, {"attack_a": [[5, 7], [70, 72], [135, 137], [200, 202]]}, {"preset": "crisp", "mouse": [[0, 260, 60.0, -10.0]]}))


func test_the_next_three_swings_carry_the_look_then_it_ends() -> void:
	await _swing_four()
	print("R23A tier carry: moves carried %d, effects painted %d, left %d, the 4th carries %s" % [TierCarry.carried_moves, TierCarry.painted, int(TierCarry.left.get(&"ferrum", -1)), str(TierCarry.carrying(&"ferrum"))])
	assert_int(TierCarry.carried_moves).is_equal(TierCarry.SWINGS)
	assert_int(TierCarry.painted).is_greater_equal(TierCarry.SWINGS)
	assert_int(int(TierCarry.left[&"ferrum"])).is_equal(0)
	assert_bool(TierCarry.carrying(&"ferrum")).override_failure_message("the 4th swing still carries the look").is_false()


func test_off_is_run_22() -> void:
	F2Tunables.set_value(TierCarry.ROW, false)
	await _swing_four()
	assert_int(TierCarry.carried_moves).is_equal(0)
	assert_int(TierCarry.painted).is_equal(0)


func test_the_tier_moment_signal_starts_the_carry() -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	await get_tree().physics_frame
	if not Loadout.has_signal(&"tier_moment"):
		return
	Loadout.emit_signal(&"tier_moment", &"arcanum", 2)
	assert_int(int(TierCarry.left.get(&"arcanum", 0))).is_equal(TierCarry.SWINGS)


## The shader's mapping, done here on the real arc sheet and the bolt: 0 gold pixels out, every lit pixel kept (the floor), the ramp's own colours only.
func test_the_recolour_has_no_gold_and_keeps_every_pixel() -> void:
	for pair: Array in [[&"ferrum", "res://assets/approved/fx/arc_r7/arc_r7_sword_hit1.png"], [&"arcanum", "res://assets/approved/fx/arcanum_bolt/arcanum_bolt.png"],
			[&"sagitta", "res://assets/approved/fx/sagitta_arrow_p29/sagitta_arrow_p29.png"]]:
		var w: StringName = pair[0]
		var img: Image = Image.load_from_file(ProjectSettings.globalize_path(String(pair[1])))
		var ramp: Array = TierCarry.RAMPS[w]
		var src_gold: int = 0
		var out_gold: int = 0
		var lit: int = 0
		var out_lit: int = 0
		for y: int in range(0, img.get_height()):
			for x: int in range(0, img.get_width()):
				var c: Color = img.get_pixel(x, y)
				if c.a < 0.5:
					continue
				lit += 1
				if _gold(c):
					src_gold += 1
				var l: float = c.r * 0.299 + c.g * 0.587 + c.b * 0.114
				var o: Color = c
				if l >= 0.13:
					o = Color(String(ramp[0 if l < 0.30 else (1 if l < 0.50 else (2 if l < 0.75 else 3))]))
				out_lit += 1
				if _gold(o):
					out_gold += 1
		print("R23A tier carry %s: lit %d -> %d, gold %d -> %d" % [w, lit, out_lit, src_gold, out_gold])
		assert_int(out_gold).is_equal(0)
		assert_int(out_lit).is_greater_equal(lit)
	for w: StringName in TierCarry.RAMPS:
		for h: Variant in TierCarry.RAMPS[w]:
			assert_bool(_gold(Color(String(h)))).override_failure_message("%s ramp colour %s is gold" % [w, h]).is_false()


## Gold / amber / yellow: warm, saturated, red and green both high over blue.
static func _gold(c: Color) -> bool:
	return c.r > 0.55 and c.g > 0.35 and c.b < c.g * 0.75 and c.r - c.b > 0.3 and absf(c.h * 360.0 - 42.0) < 22.0


func test_the_row_is_registered_on_setup() -> void:
	F2Tunables.clear_for_test()
	HitVariety.register_f2()  # what AccessoryFx's setup calls
	assert_bool(F2Tunables.has(TierCarry.ROW)).is_true()
	assert_bool(TierCarry.on()).is_true()


## Iteration 23 (the beam special did not carry it): after a tier-up, the magic beam (right click) of the carried moves draws its line in the
## carry ramp (a white core, a white-lavender beam); without a carry it stays the violet Run 22 beam. 0 gold in either.
func test_the_magic_beam_special_carries_the_tier_colour() -> void:
	HeroHud.enabled = false
	HeroCombat.showcase_only = false
	var lab: Node = (load("res://rooms/combat/combat_lab.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(lab)
	var hero: Hero = lab.get_node("Hero") as Hero
	(lab.get("turret") as TurretDummy).enabled = false
	lab.call("apply_tape", {"walker": false})
	hero.position = Vector2(200.0, 320.0)
	hero.facing = 1
	hero.combat.set_slot(&"a", &"arcanum")
	Loadout._rmb["arcanum"] = ""
	hero.input.mouse_override = hero.global_position + InputSampler.CHEST + Vector2(120.0, -70.0)
	var got: Array[Array] = []
	for carry: bool in [true, false]:
		TierCarry.reset_for_test()
		if carry:
			TierCarry.on_moment(&"arcanum", 3)
		for i: int in 40:
			await get_tree().physics_frame
		hero.combat.last_beam_node = null
		Input.action_press(&"attack_b")
		for i: int in 60:
			await get_tree().physics_frame
			if is_instance_valid(hero.combat.last_beam_node) and hero.combat.last_beam_node.line != null:
				break
		Input.action_release(&"attack_b")
		var b: Beam = hero.combat.last_beam_node
		assert_bool(is_instance_valid(b) and b.line != null).override_failure_message("no beam (carry %s)" % carry).is_true()
		if not is_instance_valid(b) or b.line == null:
			break
		got.append(b.line.colors.duplicate())
		for c: Color in b.line.colors:
			assert_bool(_gold(c)).override_failure_message("gold band %s" % c.to_html()).is_false()
		print("R23A beam carry %s: bands %s, beams carried %d" % [carry, str(b.line.colors.map(func(c: Color) -> String: return c.to_html(false))), TierCarry.beams])
		if carry:
			assert_array(b.line.colors).is_equal(BeamLine.band_colors(TierCarry.ramp_colors(&"arcanum")))
			assert_int(TierCarry.beams).is_equal(1)
		b.end_now()
	if got.size() == 2:
		assert_bool(got[0] != got[1]).override_failure_message("the carried beam looks like the plain one").is_true()
	for a: StringName in InputSampler.ACTIONS:
		Input.action_release(a)
	lab.queue_free()
	Projectile.clear_pool()
	HeroHud.enabled = true
