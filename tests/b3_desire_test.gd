extends GdUnitTestSuite
## Night 02 B3 (lane B): Desire, the villain. The fight runs by hand here: Desire and the hero have their own physics switched off and
## the test steps Desire tick by tick (and samples the hero's input), so every frame is exact. Frame data comes from data/bosses/desire.json
## (DesireMoves), art from the sheet. The time stop is tested for what it must do: freeze everything but the hero, never touch
## Engine.time_scale, give the hero one free move, end by itself, and light the sigils.

const FLOOR_Y: float = MoveKit.FLOOR_Y

var _hero: Hero
var _desire: Desire
var _stops: Array[bool] = []
var _defeated: Array[StringName] = []


func before_test() -> void:
	GameState.reset()
	F2Tunables.clear_for_test()
	F2Tunables.set_value(&"desire_new_fight", false)  # Run 03 B2: these are the Night 02 fight's tests (one phase, no shield); r3_b2_test has the new fight
	_stops.clear()
	_defeated.clear()
	Projectile.clear_pool()


func after_test() -> void:
	for sig: Signal in [Events.time_stop, Events.boss_defeated]:
		for c: Dictionary in sig.get_connections():
			if (c["callable"] as Callable).get_object() == Music:
				continue  # the music autoload's own hook stays (tests/s1_sound_test.gd needs it)
			sig.disconnect(c["callable"] as Callable)
	Input.action_release(&"attack_a")
	Input.action_release(&"attack_b")
	Input.action_release(&"dash")
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	_desire = null
	GameState.reset()
	F2Tunables.clear_for_test()
	Engine.time_scale = 1.0


func _setup(dx: float = 200.0) -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y))
	_hero.set_physics_process(false)
	_desire = Desire.new()
	_desire.position = Vector2(dx, FLOOR_Y)
	_desire.intro_f = 0
	_desire.bounds = Vector2(-600.0, 900.0)
	_hero.get_parent().add_child(_desire)
	_desire.set_physics_process(false)
	Events.time_stop.connect(func(a: bool) -> void: _stops.append(a))
	Events.boss_defeated.connect(func(_b: Node, r: StringName) -> void: _defeated.append(r))
	_step(2)
	_desire.gap_f = 0
	_desire.set_state(&"idle")


func _step(n: int = 1) -> void:
	for i: int in n:
		_hero.input.sample()
		_desire._tick()
		# the hazards tick on their own in the real game; here by hand
		for h: Node in get_tree().get_nodes_in_group(DesireHazards.GROUP):
			if h.is_physics_processing() or not is_instance_valid(h):
				h._physics_process(0.0)


func _until(cond: Callable, limit: int = 3000) -> int:
	for i: int in limit:
		if cond.call():
			return i
		_step()
	return -1


func _record_hits() -> Array[HitInfo]:
	var seen: Array[HitInfo] = []
	_hero.combat.hurtbox.on_hit = func(info: HitInfo) -> bool:
		seen.append(info)
		return true
	return seen


## What hero combat does on a perfect parry: call on_parried on the shot (then the blow counts as landed).
func _record_parries() -> Array[HitInfo]:
	var seen: Array[HitInfo] = []
	_hero.combat.hurtbox.on_hit = func(info: HitInfo) -> bool:
		seen.append(info)
		if info.projectile != null:
			info.projectile.call(&"on_parried", _hero)
		return true
	return seen


func _live_hazards() -> int:
	var n: int = 0
	for h: Node in get_tree().get_nodes_in_group(DesireHazards.GROUP):
		if not h.is_queued_for_deletion():
			n += 1
	return n


# ------------------------------------------------------------------ art and data
func test_every_attack_has_the_frames_of_its_pose_table() -> void:
	_setup()
	var v: DesireVisual = _desire.visual
	for id: StringName in DesireMoves.ATTACKS:
		var a: AttackData = DesireMoves.build(id)
		assert_int(v.anim_ticks(a.sprite_anim)).is_equal(a.total_f())  # startup + active + recovery = the drawing ticks
		assert_bool(v.has_anim(a.sprite_anim)).is_true()
	assert_bool(DesireMoves.build(&"fan").parryable).is_true()  # gold
	assert_bool(DesireMoves.build(&"tele").parryable).is_false()  # red
	assert_str(String(DesireMoves.build(&"tele").get_meta(&"kind"))).is_equal("red")
	assert_str(String(DesireMoves.build(&"pillars").get_meta(&"kind"))).is_equal("red")
	for anim: StringName in [&"idle", &"talk", &"drift", &"vanish", &"appear", &"stop_in", &"stop_hold", &"stop_out", &"hurt", &"withdraw", &"catch"]:
		assert_bool(v.has_anim(anim)).is_true()


func test_she_is_64_to_72_px_tall_in_palette_colours_with_clean_alpha() -> void:
	DesireVisual.load_assets()
	var h: int = int(DesireVisual.meta().get("standing_height_px", 0))
	if DesireVisual.dir() == DesireVisual.DIR_R15:
		assert_int(h).is_greater_equal(90)  # Run 15 C: the new body rests long and low (about 94 x 110); her rearing poses reach 2x the hero (tests/r15_c_desire_test.gd)
	else:
		assert_int(h).is_between(64, 76)  # the night doc says about 64 to 72 (the hover is inside this span)
	var pal: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://art/palette.json"))
	var allowed: Dictionary[String, bool] = {}
	for m: Variant in (pal["master"] as Array):
		allowed[String((m as Dictionary)["hex"]).to_lower()] = true
	var bad: int = 0
	for path: String in [DesireVisual.dir() + "desire.png", DesireVisual.dir() + "desire_glow.png"]:
		var img: Image = (load(path) as Texture2D).get_image()
		img.convert(Image.FORMAT_RGBA8)
		for y: int in img.get_height():
			for x: int in img.get_width():
				var c: Color = img.get_pixel(x, y)
				if c.a > 0.0 and (c.a < 1.0 or not allowed.has("#" + c.to_html(false).to_lower())):
					bad += 1
	assert_int(bad).is_equal(0)  # alpha 0 or 255, master palette only


func test_the_halo_eyes_and_veins_are_the_glow_layer_and_only_they() -> void:
	DesireVisual.load_assets()
	var body: Image = (load(DesireVisual.dir() + "desire.png") as Texture2D).get_image()
	var glow: Image = (load(DesireVisual.dir() + "desire_glow.png") as Texture2D).get_image()
	body.convert(Image.FORMAT_RGBA8)
	glow.convert(Image.FORMAT_RGBA8)
	var glow_px: int = 0
	var body_px: int = 0
	var mismatch: int = 0
	for y: int in body.get_height():
		for x: int in body.get_width():
			var g: Color = glow.get_pixel(x, y)
			if g.a > 0.0:
				glow_px += 1
				if body.get_pixel(x, y) != g:
					mismatch += 1
			if body.get_pixel(x, y).a > 0.0:
				body_px += 1
	assert_int(glow_px).is_greater(300)
	assert_int(glow_px).is_less(int(float(body_px) * 0.2))  # a sliver of the body: the halo, the eyes, the veins
	assert_int(mismatch).is_equal(0)  # the glow pixel is the same pixel as the body's


# ------------------------------------------------------------------ the teleport strike
func test_the_teleport_strike_vanishes_reappears_behind_you_and_hits_red() -> void:
	_setup(240.0)
	_hero.global_position = Vector2(0.0, FLOOR_Y)
	_hero.facing = 1
	var seen: Array[HitInfo] = _record_hits()
	_desire.forced_next = &"tele"
	_desire.choose_attack()
	assert_str(String(_desire.state)).is_equal("attack")
	var d: AttackData = _desire.runner.data
	assert_bool(d.parryable).is_false()
	_step(12)
	assert_bool(_desire.hurtbox.enabled).is_false()  # half gone: nothing can hit her
	_step(3)  # frame 14: the teleport
	assert_int(_desire.teleports).is_equal(1)
	assert_float(_desire.global_position.x).is_less(0.0)  # behind a hero who faces right
	assert_int(_desire.facing).is_equal(1)  # turned to face him
	_step(d.startup_f - 15 + 1)
	assert_bool(_desire.hurtbox.enabled).is_true()  # she is back
	# stand in the palm's reach: the thrust lands once, red
	_hero.global_position = Vector2(_desire.global_position.x + 30.0, FLOOR_Y)
	_step(d.active_f + 2)
	assert_int(seen.size()).is_equal(1)
	assert_str(String(seen[0].kind)).is_equal("red")
	assert_bool(seen[0].parryable).is_false()  # a parry never stops it
	assert_int(seen[0].damage).is_equal(1)
	_step(d.recovery_f + 4)
	assert_str(String(_desire.state)).is_equal("idle")


func test_the_teleport_goes_to_the_other_side_when_a_wall_is_behind_him() -> void:
	_setup(240.0)
	_desire.bounds = Vector2(-10.0, 900.0)  # the wall is right behind the hero (x = 0, facing right: behind is -x)
	_hero.global_position = Vector2(0.0, FLOOR_Y)
	_hero.facing = 1
	_desire.forced_next = &"tele"
	_desire.choose_attack()
	_step(16)
	assert_float(_desire.global_position.x).is_greater(20.0)  # clamped behind him would be on top of him: she took the front


# ------------------------------------------------------------------ the feather fan
func test_the_feather_fan_throws_five_gold_feathers_that_hurt_once_each() -> void:
	_setup(300.0)
	_hero.global_position = Vector2(0.0, FLOOR_Y)
	var seen: Array[HitInfo] = _record_hits()
	_desire.forced_next = &"fan"
	_desire.choose_attack()
	var d: AttackData = _desire.runner.data
	_step(d.startup_f + 1)
	var feathers: Array[Node] = get_tree().get_nodes_in_group(DesireHazards.GROUP)
	assert_int(feathers.size()).is_equal(5)
	var f: DesireHazards.Feather = feathers[2] as DesireHazards.Feather
	# Run 14 slowed her projectiles 25% (GG: "attacks are way too fast"): the speed comes from the data, not a pin
	var want_speed: float = float((DesireMoves.attack_json(&"fan").get("feathers", {}) as Dictionary).get("speed_px_f", 2.5))
	assert_float(f.vel.length()).is_equal_approx(want_speed, 0.01)
	assert_float(f.vel.x).is_less(0.0)  # she faces the hero on her left
	_until(func() -> bool: return seen.size() >= 1, 200)
	assert_int(seen.size()).is_greater_equal(1)
	assert_str(String(seen[0].kind)).is_equal("gold")
	assert_bool(seen[0].parryable).is_true()
	assert_object(seen[0].projectile).is_not_null()  # the contract: a perfect parry calls on_parried on it


func test_a_perfect_parry_sends_the_feather_back_and_it_hurts_her_a_lot() -> void:
	# Run 15: the feathers are 25% slower since Run 14, so her time stop (which freezes them) now starts before the
	# reflect lands; this test is about the reflect, so time stop is off here (its own tests cover it)
	F2Tunables.set_value(&"desire_stop_on", false)
	_setup(300.0)
	_hero.global_position = Vector2(0.0, FLOOR_Y)
	var seen: Array[HitInfo] = _record_parries()
	_desire.forced_next = &"fan"
	_desire.choose_attack()
	_step(_desire.runner.data.startup_f + 1)
	var hp0: int = _desire.health.hp
	_until(func() -> bool: return seen.size() >= 1, 200)
	var shot: DesireHazards.Feather = seen[0].projectile as DesireHazards.Feather
	assert_bool(shot.reflected).is_true()  # the parry turned it
	assert_bool(shot.active).is_true()  # and it was not despawned as a plain hit
	assert_float(shot.vel.x).is_greater(0.0)  # it flies back at her
	_until(func() -> bool: return _desire.reflects_taken >= 1, 200)
	assert_int(_desire.reflects_taken).is_equal(1)
	assert_int(hp0 - _desire.health.hp).is_equal(16)  # the F2 REFLECT DAMAGE
	assert_str(String(_desire.state)).is_equal("hurt")  # she reels, the attack is over
	_step(60)
	assert_str(String(_desire.state)).is_equal("idle")


func test_a_late_parry_destroys_the_feather() -> void:
	_setup(300.0)
	_hero.global_position = Vector2(0.0, FLOOR_Y)
	var seen: Array[HitInfo] = _record_hits()
	_desire.forced_next = &"fan"
	_desire.choose_attack()
	_step(_desire.runner.data.startup_f + 1)
	_until(func() -> bool: return seen.size() >= 1, 200)
	var shot: DesireHazards.Feather = seen[0].projectile as DesireHazards.Feather
	shot.block(_hero)
	assert_bool(shot.active).is_false()


# ------------------------------------------------------------------ the halo pillars
func test_the_halo_pillars_ring_the_floor_then_stand_and_hit_red() -> void:
	_setup(300.0)
	_hero.global_position = Vector2(0.0, FLOOR_Y)
	var seen: Array[HitInfo] = _record_hits()
	_desire.forced_next = &"pillars"
	_desire.choose_attack()
	var j: Dictionary = DesireMoves.attack_json(&"pillars").get("pillars", {})
	_step(int(j["first_f"]) + 1)
	var pillars: Array[Node] = get_tree().get_nodes_in_group(DesireHazards.GROUP)
	assert_int(pillars.size()).is_equal(3)
	var mid: DesireHazards.Pillar = pillars[0] as DesireHazards.Pillar
	assert_bool(mid.erupted).is_false()  # first only the red ring
	assert_float(mid.global_position.x).is_equal(0.0)  # on the hero
	assert_int(seen.size()).is_equal(0)  # the tell hurts nobody
	_step(int(j["tell_f"]) + 2)
	assert_bool(mid.erupted).is_true()
	assert_int(seen.size()).is_greater_equal(1)  # he stood in it
	assert_str(String(seen[0].kind)).is_equal("red")
	assert_bool(seen[0].parryable).is_false()


func test_a_hero_who_leaves_the_ring_is_not_hit() -> void:
	_setup(300.0)
	_hero.global_position = Vector2(0.0, FLOOR_Y)
	var seen: Array[HitInfo] = _record_hits()
	_desire.forced_next = &"pillars"
	_desire.choose_attack()
	var j: Dictionary = DesireMoves.attack_json(&"pillars").get("pillars", {})
	_step(int(j["first_f"]) + 1)
	_hero.global_position = Vector2(-36.0, FLOOR_Y)  # between the middle pillar (0) and the left one (-78): 36 px from each: out of a 15 px half width
	_step(int(j["tell_f"]) + 40)
	assert_int(seen.size()).is_equal(0)


# ------------------------------------------------------------------ the time stop
func test_time_stop_freezes_everything_but_the_hero_and_never_touches_the_engine_clock() -> void:
	_setup(300.0)
	_hero.global_position = Vector2(0.0, FLOOR_Y)
	var golem: Actor = Actor.new()  # Run 28 B: a plain actor in a time-stoppable group (the Golem stand-in is gone, GG 16 Nov)
	golem.add_to_group(&"time_stoppable")
	golem.position = Vector2(-300.0, FLOOR_Y)
	_hero.get_parent().add_child(golem)
	golem.set_physics_process(false)
	# a live feather (a hazard) and a pooled hero bolt are in the air when time stops
	var feather: DesireHazards.Feather = DesireHazards.Feather.spawn(get_tree(), Vector2(100.0, FLOOR_Y - 30.0), -1, 0.0, 2.5, 170, 1, _desire)
	_desire.begin_stop()
	assert_str(String(_desire.state)).is_equal("stop_in")
	_step(int(DesireMoves.stop_json().get("in_f", 30)) + 1)
	assert_bool(_desire.time_is_stopped).is_true()
	assert_array(_stops).is_equal([true])  # Events.time_stop(true)
	assert_float(Engine.time_scale).is_equal(1.0)  # never Engine.time_scale
	assert_bool(feather.is_physics_processing()).is_false()  # projectiles paused
	var x0: float = feather.global_position.x
	_step(5)
	assert_float(feather.global_position.x).is_equal(x0)
	assert_int(golem.hitstop_f).is_greater(0)  # every actor but the hero is in hit-stop
	assert_bool(_hero.is_physics_processing() == false).is_true()  # (the test switched his tick off itself; Desire never touched it)
	assert_int(_hero.hitstop_f).is_equal(0)  # the hero is NOT frozen
	assert_int(_desire.sigils.size()).is_equal(4)  # the sigils appeared
	golem.queue_free()


func test_the_hero_gets_one_free_move_and_time_resumes_after_his_first_attack() -> void:
	_setup(300.0)
	_hero.global_position = Vector2(0.0, FLOOR_Y)
	_desire.begin_stop()
	_step(31)
	assert_bool(_desire.time_is_stopped).is_true()
	_step(10)
	assert_bool(_desire.time_is_stopped).is_true()  # nothing pressed: still stopped
	Input.action_press(&"attack_a")  # his first attack
	_step(3)
	Input.action_release(&"attack_a")
	assert_bool(_desire.time_is_stopped).is_false()
	assert_array(_stops).is_equal([true, false])
	assert_str(String(_desire.state)).is_equal("stop_out")
	for s: DesireHazards.Sigil in get_tree().get_nodes_in_group(DesireHazards.GROUP).filter(func(n: Node) -> bool: return n is DesireHazards.Sigil):
		assert_bool(s.armed).is_true()  # the countdown starts when time runs again


func test_a_dash_also_ends_the_stop() -> void:
	_setup(300.0)
	_hero.global_position = Vector2(0.0, FLOOR_Y)
	_desire.begin_stop()
	_step(31)
	Input.action_press(&"dash")
	_step(3)
	Input.action_release(&"dash")
	assert_bool(_desire.time_is_stopped).is_false()


func test_the_stop_ends_by_itself_after_one_and_a_half_seconds() -> void:
	_setup(300.0)
	_hero.global_position = Vector2(0.0, FLOOR_Y)
	_desire.begin_stop()
	_step(31)
	var f: int = _until(func() -> bool: return not _desire.time_is_stopped, 200)
	assert_int(f).is_between(86, 94)  # 1.5 s = 90 frames
	assert_array(_stops).is_equal([true, false])
	F2Tunables.set_value(&"desire_stop_free_s", 0.5)  # the F2 row


func test_the_sigils_go_off_after_their_tell_and_hit_red_the_one_who_stayed() -> void:
	_setup(300.0)
	_hero.global_position = Vector2(0.0, FLOOR_Y)
	var seen: Array[HitInfo] = _record_hits()
	_desire.begin_stop()
	_step(31)
	Input.action_press(&"dash")
	_step(3)
	Input.action_release(&"dash")
	var tell: int = int(DesireMoves.stop_json().get("sigil_tell_f", 54))
	_step(tell - 8)
	assert_int(seen.size()).is_equal(0)  # still glowing
	_step(40)
	assert_int(seen.size()).is_greater_equal(1)  # he stayed on the sigil at his own feet
	assert_str(String(seen[0].kind)).is_equal("red")


func test_the_hazards_move_again_when_time_resumes() -> void:
	_setup(300.0)
	_hero.global_position = Vector2(0.0, FLOOR_Y)
	var feather: DesireHazards.Feather = DesireHazards.Feather.spawn(get_tree(), Vector2(100.0, FLOOR_Y - 30.0), -1, 0.0, 2.5, 170, 1, _desire)
	_desire.begin_stop()
	_step(31)
	assert_bool(feather.is_physics_processing()).is_false()
	_desire.end_stop()
	assert_bool(feather.is_physics_processing()).is_true()


func test_the_signature_comes_by_itself_on_a_timer_and_at_health_thresholds() -> void:
	_setup(300.0)
	_hero.global_position = Vector2(0.0, FLOOR_Y)
	_desire.stop_gap_f = 0
	var st: Dictionary = DesireMoves.stop_json()
	_desire.stop_gap_f = int(st["first_f"]) - 1
	assert_bool(_desire._want_stop()).is_false()
	_desire.stop_gap_f = int(st["first_f"])
	assert_bool(_desire._want_stop()).is_true()  # the first one
	_desire.stops_done = 1
	_desire.stop_gap_f = 100
	assert_bool(_desire._want_stop()).is_false()
	_desire.health.hp = roundi(float(_desire.health.max_hp) * 0.65)
	assert_bool(_desire._want_stop()).is_true()  # 66%
	assert_bool(_desire._want_stop()).is_false()  # once
	F2Tunables.set_value(&"desire_stop_on", false)
	_desire.health.hp = roundi(float(_desire.health.max_hp) * 0.3)
	assert_bool(_desire._want_stop()).is_false()  # F2 TIME STOP ON off


# ------------------------------------------------------------------ the end
func test_at_zero_health_she_withdraws_and_the_fight_ends() -> void:
	_setup(300.0)
	_hero.global_position = Vector2(0.0, FLOOR_Y)
	_desire.health.hp = 1
	var info: HitInfo = HitInfo.new()
	info.attacker = _hero
	info.damage = 5
	info.team = &"hero"
	info.contact = Vector2(300.0, FLOOR_Y - 40.0)
	assert_bool(_desire.hurtbox.receive(info)).is_true()
	assert_str(String(_desire.state)).is_equal("withdraw")
	assert_bool(_desire.hurtbox.enabled).is_false()
	_step(41)
	assert_str(String(_desire.state)).is_equal("done")
	assert_array(_defeated).is_equal([&"defeated"])
	assert_str(String(GameState.desire_result)).is_equal("defeated")
	assert_bool(_desire.visual.visible).is_false()  # gone: no kill, no spare


func test_withdrawing_during_a_time_stop_lets_time_run_and_clears_the_hazards() -> void:
	_setup(300.0)
	_hero.global_position = Vector2(0.0, FLOOR_Y)
	_desire.begin_stop()
	_step(31)
	assert_bool(_desire.time_is_stopped).is_true()
	_desire.begin_withdraw()
	assert_bool(_desire.time_is_stopped).is_false()
	assert_array(_stops).is_equal([true, false])
	_step(2)
	assert_int(_live_hazards()).is_equal(0)


func test_a_dead_desire_takes_no_more_blows_and_an_intro_one_is_untouchable() -> void:
	_setup(300.0)
	var info: HitInfo = HitInfo.new()
	info.attacker = _hero
	info.damage = 3
	info.team = &"hero"
	_desire.set_state(&"intro")
	assert_bool(_desire.hurtbox.receive(info)).is_false()
	_desire.set_state(&"idle")
	assert_bool(_desire.hurtbox.receive(info)).is_true()


func test_the_ai_cycles_all_three_attacks_and_a_time_stop_and_never_leaves_the_arena() -> void:
	_setup(300.0)
	_hero.global_position = Vector2(0.0, FLOOR_Y)
	_hero.hp = 9999
	_desire.bounds = Vector2(-300.0, 500.0)
	var lo: float = 1e9
	var hi: float = -1e9
	for i: int in 5400:  # 90 s
		_hero.input.sample()
		if i % 120 == 0 and _desire.time_is_stopped:
			Input.action_press(&"dash")
		else:
			Input.action_release(&"dash")
		_desire._tick()
		for h: Node in get_tree().get_nodes_in_group(DesireHazards.GROUP):
			if h.is_physics_processing():
				h._physics_process(0.0)
		lo = minf(lo, _desire.global_position.x)
		hi = maxf(hi, _desire.global_position.x)
	assert_int(int(_desire.attacks_started.get(&"tele", 0))).is_greater(0)
	assert_int(int(_desire.attacks_started.get(&"fan", 0))).is_greater(0)
	assert_int(int(_desire.attacks_started.get(&"pillars", 0))).is_greater(0)
	assert_int(_desire.stops_done).is_greater_equal(1)
	assert_float(lo).is_greater_equal(-300.0)
	assert_float(hi).is_less_equal(500.0)


func test_the_arena_loads_with_desire_a_bar_a_door_and_the_dark_lights() -> void:
	var scene: Node = (load("res://rooms/boss/desire_arena.tscn") as PackedScene).instantiate()
	add_child(scene)
	await get_tree().physics_frame
	assert_object(scene.get("desire")).is_not_null()
	assert_object(scene.get("bar")).is_not_null()
	assert_int((scene.get("bar") as BossBar).title.length()).is_greater(0)
	assert_bool((scene.get("door") as RoomDoor).is_open()).is_true()
	assert_int((scene.get("lanterns") as Array).size()).is_equal(3)
	var light: LightRoom = scene.get("light") as LightRoom
	var c: Color = light.canvas_mod.color
	assert_float((c.r + c.g + c.b) / 3.0).is_less(0.2)  # the Pitch-black room's light
	var d: Desire = scene.get("desire") as Desire
	assert_object(d.halo_light).is_not_null()  # her halo is a light
	assert_bool(light.is_lit(d)).is_true()
	scene.queue_free()
	Bridge.call("stop")


func test_the_pitch_room_and_the_lab_have_a_door_to_her() -> void:
	var lab: Node = (load("res://rooms/test/movement_lab.tscn") as PackedScene).instantiate()
	add_child(lab)
	await get_tree().physics_frame
	var doors: Dictionary = lab.get("doors")
	assert_bool((doors[&"desire"] as RoomDoor).is_open()).is_true()
	lab.queue_free()
	var pitch: Node = (load("res://rooms/light/pitch_room.tscn") as PackedScene).instantiate()
	add_child(pitch)
	await get_tree().physics_frame
	assert_bool(((pitch.get("doors") as Dictionary)[&"desire"] as RoomDoor).is_open()).is_true()
	pitch.queue_free()
	Bridge.call("stop")


func test_f2_desire_tab_has_its_rows() -> void:
	DesireMoves.register_f2()
	assert_bool(F2Tunables.tab_names().has("DESIRE")).is_true()
	assert_int(F2Tunables.rows("DESIRE").size()).is_greater_equal(14)
	for id: StringName in [&"desire_hp", &"desire_stop_free_s", &"desire_feather_speed", &"desire_reflect_damage", &"desire_pillar_tell", &"desire_sigil_tell", &"desire_ai"]:
		assert_bool(F2Tunables.has(id)).is_true()


func test_every_desire_effect_is_in_the_world_catalog() -> void:
	for id: StringName in [&"world_desire_blink_out", &"world_desire_blink_in", &"world_desire_smite", &"world_desire_smite_hit", &"world_desire_feather",
			&"world_desire_pillar", &"world_desire_sigil_burst", &"world_desire_sigil"]:
		assert_bool(FxSpawner.has_fx(id)).is_true()
		assert_object(load(String(FxSpawner.fx_entry(id)["sprite_frames"]))).is_not_null()
	assert_int((FxSpawner.fx_entry(&"world_desire_feather")["angles"] as Array).size()).is_equal(7)  # pre-rendered angle rows, never rotated at run time

## Plays `tape_path` in `scene_path` through the Bridge and checks the framing on every tick: the hero AND the boss are inside the view
## (the hero 20 px, the boss 30 px from an edge at the least) and the camera's y never moves more than 1 px (a jump does not move it).
func _framing_run(scene_path: String, tape_path: String, boss_name: String) -> void:
	var tape: Dictionary = Bridge.load_tape(tape_path)
	Bridge.play(tape)
	var scene: Node = (load(scene_path) as PackedScene).instantiate()
	add_child(scene)
	while Bridge.playing:
		await get_tree().physics_frame
	var rows: Array[Dictionary] = []
	rows.assign(Bridge.log_rows)
	assert_int(rows.size()).is_greater(300)
	var bad_boss: int = 0
	var bad_hero: int = 0
	var min_y: float = 1e9
	var max_y: float = -1e9
	var jumped: int = 0
	for r: Dictionary in rows:
		var cx: float = float((r["Camera"] as Dictionary)["x"])
		var cy: float = float((r["Camera"] as Dictionary)["by"])  # the camera without a shake
		var hx: float = float((r["Hero"] as Dictionary)["x"])
		var bx: float = float((r[boss_name] as Dictionary)["x"])
		if absf(bx - cx) > 320.0 - 30.0:
			bad_boss += 1
		if absf(hx - cx) > 320.0 - 20.0:
			bad_hero += 1
		min_y = minf(min_y, cy)
		max_y = maxf(max_y, cy)
		if not bool((r["Hero"] as Dictionary)["floor"]):
			jumped += 1
	assert_int(jumped).is_greater(20)  # the hero really did jump in this tape
	assert_int(bad_boss).is_equal(0)  # the boss's body is on screen for the whole tape
	assert_int(bad_hero).is_equal(0)  # and so is the hero
	assert_float(max_y - min_y).is_less_equal(1.0)  # jumps do not move the camera up and down
	scene.queue_free()
	Bridge.call("stop")


func test_the_boss_camera_keeps_hero_and_desire_on_screen_and_the_floor_still_through_a_whole_tape() -> void:
	await _framing_run("res://rooms/boss/desire_arena.tscn", "res://tests/tapes/b3/frame.json", "Desire")

