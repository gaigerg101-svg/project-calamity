extends GdUnitTestSuite
## Run 11 lane C (FEEL_SPECS C11): the hit-feedback API on the bosses. The flash keeps the outline and shows the SAME tick as the contact,
## the victim jitters while frozen and is put back, the victim freeze follows the weight table (the hero is never touched), a boss's
## hurt layer plays at most every 20 ticks, damage numbers never sit on the hero, Desire and the worm break their poise into a 90-tick
## punish window (poise_broken, boss_punish open / close, the meter grows), the boss bar's chunk holds 30 ticks after the last hit then
## drains, the shake falls off, and every R11 row OFF gives the Run 10 behaviour.

const FLOOR_Y: float = MoveKit.FLOOR_Y

var _hero: Hero
var _desire: Desire
var _events: Array[String] = []


func before_test() -> void:
	GameState.reset()
	F2Tunables.clear_for_test()
	F2Tunables.set_value(&"r28_crunch", false)  # Run 28 F: this suite pins Run 27's hits (F2 FEEL > R28 CRUNCH OFF); the crunch is tests/r28_f_crunch_test.gd
	HitFeedback.log.clear()
	SoundCues.id_log.clear()
	SoundCues.reset_voices()
	_events.clear()
	Projectile.clear_pool()
	Events.poise_broken.connect(_on_broken)
	Events.boss_punish.connect(_on_punish)


func after_test() -> void:
	Events.poise_broken.disconnect(_on_broken)
	Events.boss_punish.disconnect(_on_punish)
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	_desire = null
	HeroCombat.showcase_only = true
	GameState.reset()
	F2Tunables.clear_for_test()


func _on_broken(v: Node) -> void:
	_events.append("broken:%s" % v.name)


func _on_punish(b: Node, open: bool) -> void:
	_events.append("punish:%s:%s" % [b.name, open])


func _setup_desire(dx: float = 200.0) -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y))
	_hero.set_physics_process(false)
	_desire = Desire.new()
	_desire.name = "Desire"
	_desire.position = Vector2(dx, FLOOR_Y)
	_desire.intro_f = 0
	_desire.bounds = Vector2(-600.0, 900.0)
	_hero.get_parent().add_child(_desire)
	_desire.set_physics_process(false)
	for i: int in 2:
		_desire._tick()


func _blow(tier: StringName, damage: int, at: Vector2) -> HitInfo:
	var info: HitInfo = HitInfo.new()
	info.attacker = _hero
	info.damage = damage
	info.team = &"hero"
	info.tier = tier
	info.contact = at
	info.knockback = Vector2(100, -40)
	info.hitstop_f = Impact.hitstop(tier, &"ferrum") if tier != &"" else 0
	return info


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


# ------------------------------------------------------------------ the table
func test_victim_freeze_follows_the_weight_table_and_never_drops_below_the_tier() -> void:
	assert_array([HitFeedback.band(1), HitFeedback.band(3), HitFeedback.band(5), HitFeedback.band(8), HitFeedback.band(3, true)]).is_equal([0, 1, 2, 3, 2])
	assert_int(HitFeedback.victim_freeze(3, &"light", false, 0)).is_equal(3)
	assert_int(HitFeedback.victim_freeze(12, &"light", false, 0)).is_equal(8)
	assert_int(HitFeedback.victim_freeze(2, &"boss", false, 0)).is_equal(1)
	assert_int(HitFeedback.victim_freeze(5, &"boss", false, 0)).is_equal(4)
	assert_int(HitFeedback.victim_freeze(3, &"boss", false, 10)).is_equal(10)  # a finisher's own 10 frames stay
	var rows: Array[String] = []
	for w: StringName in HitFeedback.WEIGHTS:
		rows.append("%s %s" % [w, str(HitFeedback.FREEZE[w])])
	print("r11c freeze table (chip / normal / heavy / huge): %s" % ", ".join(rows))


# ------------------------------------------------------------------ the numbers (Run 28 B: the Golem cases retired, GG 16 Nov)
func test_numbers_never_land_on_the_hero() -> void:
	_setup_desire()  # Run 28 B: was the Golem (gone, GG 16 Nov); the number placement only needs the hero
	var chest: Vector2 = _hero.global_position + Vector2(4, -30)
	var p: Vector2 = DamageNumbers.safe_point(get_tree(), chest)
	var hb: Rect2 = Rect2(_hero.global_position + DamageNumbers.HERO_BOX.position, DamageNumbers.HERO_BOX.size)
	var nb: Rect2 = Rect2(p.x - DamageNumbers.NUM_BOX_W * 0.5, p.y - DamageNumbers.NUM_BOX_H, DamageNumbers.NUM_BOX_W, DamageNumbers.NUM_BOX_H)
	assert_bool(hb.intersects(nb)).override_failure_message("a number at %s still covers him" % p).is_false()
	assert_float(p.x).is_greater(_hero.global_position.x)  # it steps to the side it came from
	var far: Vector2 = _hero.global_position + Vector2(120, -60)
	assert_vector(DamageNumbers.safe_point(get_tree(), far)).is_equal(far)


# ------------------------------------------------------------------ the poise break (two bosses)
func test_desire_breaks_in_phase_2_and_falls_for_the_punish_window() -> void:
	_setup_desire()
	_desire.enter_phase2_now()
	_desire.gap_f = 0
	_desire.set_state(&"idle")
	_hero.global_position = Vector2(-400, FLOOR_Y)  # far away: no melee stagger of her own
	for i: int in 5:
		_desire.hurtbox.receive(_blow(&"finisher", 3, _desire.global_position + Vector2(0, -40)))
	assert_str(String(_desire.state)).is_equal("stagger")
	assert_int(_desire.poise_breaks).is_equal(1)
	assert_int(_desire._stagger_left).is_equal(90)
	assert_array(_events).is_equal(["broken:Desire", "punish:Desire:true"])


func test_desire_phase_1_break_keeps_her_window_open_for_the_punish_window() -> void:
	_setup_desire()
	_desire.shield_up = false
	_desire.set_state(&"exposed")
	_desire.window_f = 20
	for i: int in 5:
		_desire.hurtbox.receive(_blow(&"special", 2, _desire.global_position + Vector2(0, -40)))
	assert_int(_desire.poise_breaks).is_equal(1)
	assert_int(_desire.window_f).is_greater_equal(90)


func test_the_worm_breaks_during_an_attack_and_hangs_jaw_open_for_the_punish_window() -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y))
	_hero.set_physics_process(false)
	var worm: Veinwyrm = Veinwyrm.new()
	worm.name = "Worm"
	worm.position = Vector2(300, FLOOR_Y)
	worm.floor_y = FLOOR_Y
	worm.bounds = Vector2(-200.0, 800.0)
	worm.intro_f = 0
	_hero.get_parent().add_child(worm)
	worm.set_physics_process(false)
	for i: int in 2:
		worm._tick()
	worm.gap_f = 0
	worm.forced_next = &"arch"
	worm.choose_attack()
	var seg: int = -1
	for i: int in 200:
		worm._tick()
		for j: int in range(2, worm.segs.size()):
			if j < worm.lit.size() and not worm.hidden(j) and not worm.lit[j]:
				seg = j
				break
		if seg >= 0:
			break
	assert_str(String(worm.state)).is_equal("attack")
	assert_int(seg).override_failure_message("no segment above the floor").is_greater_equal(0)
	for i: int in 4:
		worm._frame_n += 60  # a new swing each time (plain blows count once per swing)
		worm._on_seg_hit(_blow(&"finisher", 3, worm.pts[seg]), seg)
	assert_int(worm.poise_breaks).is_equal(1)
	assert_str(String(worm.state)).is_equal("stun")
	assert_bool(worm.mouth_open).is_true()
	assert_array(_events).is_equal(["broken:Worm", "punish:Worm:true"])
	var head: Vector2 = worm.pts[0]
	for i: int in 89:
		worm._tick()
	assert_str(String(worm.state)).is_equal("stun")
	assert_float(worm.pts[0].distance_to(head)).override_failure_message("the head moved while stunned").is_less_equal(3.0)
	worm._tick()
	assert_str(String(worm.state)).is_equal("idle")
	assert_bool(_events.has("punish:Worm:false")).is_true()


# ------------------------------------------------------------------ the shake
func test_the_shake_falls_off_to_one_pixel() -> void:
	var cam: PixelCamera = PixelCamera.new()
	add_child(cam)
	cam.shake(4, 16)
	for i: int in 16:
		cam.snap_now()
	var amps: Array[int] = []
	for v: Vector2i in cam.shake_log:
		amps.append(v.x)
	assert_int(amps[0]).is_equal(4)
	assert_int(amps[amps.size() - 1]).is_equal(1)
	for i: int in amps.size() - 1:
		assert_bool(amps[i + 1] <= amps[i]).is_true()
	print("r11c shake 4 px 16 f: %s" % str(amps))
	cam.queue_free()
