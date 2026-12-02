extends GdUnitTestSuite
## Run 13 lane A: Desire's finale wired end to end in the real room: each stage's ending fires on the verb it tested, the transitions land, checkpoints restart, and the
## choice cannot be mashed. Beats are off in a headless run (Beats.play returns false), which is the path that must never strand the story.

const ROOM: String = "res://rooms/finale/finale.tscn"
const ACTIONS: Array[StringName] = [&"move_left", &"move_right", &"move_up", &"move_down", &"jump", &"dash", &"attack_a", &"attack_b", &"parry", &"grapple", &"skill"]

var _room: FinaleRoom
var _hero: Hero
var _d: DesireFinale


func before_test() -> void:
	F2Tunables.clear_for_test()
	# Run 18 A: these pin Run 13-17's phases (the crawler Hall, the hovering Cloister, the old Fall); Run 18's forms are behind their F2
	# switches and have their own suites (r18_a_tall_test, r18_a_crawl_test, r18_a_sky_test)
	F2Tunables.set_value(&"tall_form_r18", false)
	F2Tunables.set_value(&"crawl_r18", false)
	F2Tunables.set_value(&"sky_r18", false)
	HeroHud.enabled = false
	GameState.reset()
	Projectile.clear_pool()
	FinaleRoom.start_checkpoint = 1
	FinaleRoom.skip_beats = true


func after_test() -> void:
	for a: StringName in ACTIONS:
		Input.action_release(a)
	if is_instance_valid(_room):
		_room.get_parent().remove_child(_room)
		_room.queue_free()
	_room = null
	_hero = null
	_d = null
	# Run 51 Q: the finale builds its ride and its Bottom ahead and holds them in the root (EndingShot / RideShot / DropShot.prepare); freeing the room
	# does not free them, and a later suite's EndingShot.play() got this suite's Bottom (built with its rows): the Run 50 gate flake in r48_a_lying_test
	for p: Variant in [EndingShot._prepared, RideShot._prepared, DropShot._prepared]:
		if is_instance_valid(p):
			(p as Node).free()
	EndingShot._prepared = null
	RideShot._prepared = null
	DropShot._prepared = null
	FinaleRoom.start_checkpoint = 1
	FinaleRoom.skip_beats = false
	HeroHud.enabled = true
	GameState.reset()
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _load(cp: int = 1) -> void:
	var old: Node = get_tree().root.get_node_or_null("World")
	if old != null:
		get_tree().root.remove_child(old)
		old.queue_free()
	FinaleRoom.start_checkpoint = cp
	FinaleRoom.skip_beats = true
	_room = (load(ROOM) as PackedScene).instantiate() as FinaleRoom
	_room.name = "World"
	get_tree().root.add_child(_room)
	_hero = _room.hero
	_d = _room.desire
	await _wait(3)


func _no_ai() -> void:
	F2Tunables.set_value(&"desire_ai", false)


func test_starts_in_the_chamber_behind_the_shield() -> void:
	await _load(1)
	assert_str(String(_room.stage)).is_equal("chamber")
	assert_bool(_d.shield_up).is_true()
	assert_int(_d.phase).is_equal(1)
	assert_int(_d.health.max_hp).is_equal(int(DesireMoves.finale_json()["chamber_hp"]))


func test_every_finale_attack_warns_at_least_22_frames_and_has_a_colour() -> void:
	for id: StringName in DesireMoves.FINALE_ATTACKS:
		var a: AttackData = DesireMoves.build(id)
		assert_int(a.startup_f).override_failure_message("%s tells for %d" % [id, a.startup_f]).is_greater_equal(22)
		var kind: String = String(DesireMoves.attack_json(id).get("kind", ""))
		assert_bool(kind in ["gold", "red", "none"]).override_failure_message("%s kind %s" % [id, kind]).is_true()
		assert_bool(a.parryable).override_failure_message("%s: parryable must follow its colour" % id).is_equal(kind == "gold")


func test_the_director_only_picks_each_stage_s_attacks() -> void:
	await _load(1)
	# Run 15 A: the Palm Reach opens the Chamber
	var want: Dictionary = {1: ["reach", "tele", "fan", "pillars", "gift1"], 2: ["dive_bomb", "columns", "sunburst", "fan", "wing_sweep", "gale"], 3: ["shard_ring", "debris_throw", "wing_slash", "sky_lance", "grab"]}
	for ph: int in want:
		_d.director.forget()
		for i: int in 60:
			var id: StringName = _d.director.pick(ph, 150.0, 0.0, 9999, false)
			assert_bool(String(id) in (want[ph] as Array)).override_failure_message("phase %d picked %s" % [ph, id]).is_true()


func test_a_late_parry_cracks_the_shield_too() -> void:
	await _load(1)
	var hit: HitInfo = HitInfo.new()
	hit.attacker = _d
	Events.parried.emit(_hero, hit, false)
	assert_int(_d.shield_cracks).is_equal(1)


func test_three_gifts_parried_heal_a_point_and_break_the_shield() -> void:
	await _load(1)
	_no_ai()
	_hero.hp = 3
	_d.start_attack(&"gift1")
	var hit: HitInfo = HitInfo.new()
	hit.attacker = _d
	for g: StringName in DesireFinale.GIFTS:
		_d.attack_id = g
		_d._crack_cd = 0
		Events.parried.emit(_hero, hit, true)
		if g != &"gift3":
			assert_bool(_d.shield_up).is_true()
	assert_int(_hero.hp).is_equal(4)
	assert_bool(_d.shield_up).is_false()
	assert_str(String(_d.state)).is_equal("exposed")


func test_at_zero_the_last_gift_repeats_until_parried_then_the_wall_breaks() -> void:
	await _load(1)
	_d.shield_up = false
	_d.shield.set_up(false)
	_d.health.hp = 0
	_d._check_end()
	assert_bool(_d.last_gift_on).is_true()
	_hero.global_position = Vector2(216.0, FinaleRoom.FLOOR_Y)
	_hero.invulnerable = true
	for i: int in 400:
		await _wait(1)
		if _d.last_gifts >= 2:
			break
	assert_str(String(_d.attack_id)).is_equal("last_gift")
	assert_int(_d.last_gifts).override_failure_message("it should have repeated, %d" % _d.last_gifts).is_greater_equal(2)
	assert_str(String(_room.stage)).is_equal("chamber")
	_d.set_state(&"attack")
	_d.attack_id = &"last_gift"
	var hit: HitInfo = HitInfo.new()
	hit.attacker = _d
	Events.parried.emit(_hero, hit, true)
	await _wait(2)
	_hero.invulnerable = false
	assert_str(String(_room.stage)).is_equal("walk")
	assert_int(_room.solid.get_cell_source_id(Vector2i(32, 16))).override_failure_message("the wall should be broken").is_equal(-1)
	assert_bool(_hero.input.enabled).override_failure_message("control comes back for the walk").is_true()


func test_a_pit_on_the_ledge_costs_no_hit_and_puts_him_back_safe() -> void:
	await _load(2)
	_no_ai()
	await _wait(2)
	_room.sections[1].crack(1)
	await _wait(3)
	var hp0: int = _hero.hp
	# Run 17 C: a crumbled stretch leaves a rope bridge (he lands on it); the pit is under it: Down drops him through
	_hero.global_position = Vector2(float(FinaleRoom.LEDGE_X0 + FinaleRoom.SECTION_W) + float(FinaleRoom.SECTION_W) * 0.5, float(FinaleRoom.LEDGE_Y) - 20.0)
	await _wait(20)
	Input.action_press(&"move_down")
	for i: int in 160:
		await _wait(1)
		if _room.pit_falls > 0:
			break
	Input.action_release(&"move_down")
	assert_int(_room.pit_falls).is_equal(1)
	assert_int(_hero.hp).override_failure_message("LEDGE PIT HURTS is off by default: a pit costs no hit").is_equal(hp0)
	assert_bool(_hero.invulnerable).override_failure_message("a short safe time after the pit").is_true()
	assert_bool(_room.sections[0].solid()).is_true()
	await _wait(80)
	assert_bool(_hero.invulnerable).is_false()


func test_walking_up_the_ramp_starts_the_ledge() -> void:
	await _load(1)
	_room._break_wall()
	_d.thrown_out()
	_room._view(FinaleRoom.OUTSIDE_VIEW)
	_room._set_stage(&"walk")
	_hero.global_position = Vector2(740.0, FinaleRoom.FLOOR_Y)
	Input.action_press(&"move_right")
	var ok: bool = false
	for i: int in 360:
		await _wait(1)
		if _room.stage == &"ledge":
			ok = true
			break
	assert_bool(ok).override_failure_message("never reached the ledge: x %d y %d" % [int(_hero.global_position.x), int(_hero.global_position.y)]).is_true()
	assert_int(_room.checkpoint).is_equal(2)
	assert_int(_d.phase).is_equal(2)
	assert_int(_d.anchors.size()).is_equal(0)  # Run 18 A: no hooks in phase 2 (GG)


func test_the_ledge_crumbles_in_order_and_keeps_the_cliff() -> void:
	await _load(2)
	_no_ai()
	await _wait(2)
	for hp_share: float in [0.74, 0.49, 0.24]:
		_d.health.hp = int(float(_d.health.max_hp) * hp_share)
		await _wait(70)
	var fallen: int = 0
	for s: LedgeSection in _room.sections:
		if not s.solid():
			fallen += 1
	assert_int(fallen).is_equal(FinaleRoom.MAX_CRUMBLED)  # Run 17 C (the lead): at most two stretches crumble; most of the walkway stays stone
	assert_bool(_room.sections[3].solid()).override_failure_message("the two sections at the cliff stay").is_true()
	assert_bool(_room.sections[4].solid()).is_true()


## Run 18 A (GG: no hooks in phase 2): the Cloister ends on a blow that lands on it at the edge, not on a grapple to its chest ring.
func test_ledge_ends_with_a_blow_at_the_edge_then_the_fall() -> void:
	await _load(2)
	_no_ai()
	_d.health.hp = 0
	_d._check_end()
	var shown: bool = false
	for i: int in 400:
		await _wait(1)
		if _d.state == &"cracked" and _d.cracked_f > 0:
			shown = true
			break
	assert_bool(shown).override_failure_message("never at the edge: %s at %s" % [_d.state, str(_d.global_position)]).is_true()
	assert_bool(_d.chest_ring.visible).override_failure_message("no chest ring to grapple").is_false()
	assert_str(String(_room.stage)).is_equal("offer")
	var info: HitInfo = HitInfo.new()
	info.attacker = _hero
	info.damage = 5
	_d._on_hit(info)
	var fell: bool = false
	for i: int in 60:
		await _wait(1)
		if _room.stage == &"fall":
			fell = true
			break
	assert_bool(fell).override_failure_message("stage %s" % _room.stage).is_true()
	assert_object(_hero.fall_frame).is_not_null()
	assert_int(_d.phase).is_equal(3)
	assert_bool(FinaleRoom.FALL_BOX.has_point(_hero.global_position)).is_true()


func test_left_alone_she_dive_bombs_and_offers_again() -> void:
	await _load(2)
	_d.health.hp = 0
	_d._check_end()
	await _wait(200)  # Run 16 C: the Cloister is 1600 px now (was 1040): it needs up to 165 ticks to reach the Edge at 8 px a tick (was 120)
	_d.cracked_f = 470
	var dived: bool = false
	for i: int in 30:
		await _wait(1)
		if _d.state == &"attack" and _d.attack_id in [&"dive_bomb", &"stoop"]:  # Run 16 A: on the brain its dive is the Stoop
			dived = true
			break
	assert_bool(dived).is_true()
	assert_bool(_d.chest_ring.visible).is_false()
	_hero.invulnerable = true
	await _wait(420)  # Run 16 C: the dive and the way back to the Edge are longer in the 1600 px Cloister (was 240)
	assert_bool(_d.state == &"cracked" and _d.cracked_f > 0).override_failure_message("it should be back at the edge, state %s" % _d.state).is_true()  # Run 18 A: no chest ring (no hooks)


func test_depth_is_her_health() -> void:
	await _load(3)
	_no_ai()
	await _wait(2)
	assert_int(_room.depth_m).is_equal(3000)
	_d.health.hp = _d.health.max_hp / 2
	await _wait(2)
	assert_int(_room.depth_m).override_failure_message("the counter runs down, it never jumps").is_greater(2900)
	await _wait(260)
	assert_int(_room.depth_m).is_equal(1500)


func test_every_fall_attack_runs_clean() -> void:
	await _load(3)
	_no_ai()
	_hero.invulnerable = true
	for id: StringName in [&"shard_ring", &"debris_throw", &"wing_slash", &"sky_lance", &"grab"]:
		_d.start_attack(id)
		for i: int in 150:
			await _wait(1)
			if _d.state != &"attack":
				break
		assert_str(String(_d.state)).override_failure_message("%s never finished" % id).is_not_equal("attack")
	assert_int(_d.attacks_started.size()).is_equal(5)


## Every attack that throws something really throws it (a bug once had them all waiting for frame 0, which the runner never hands out).
func test_every_attack_that_throws_something_spawns_it() -> void:
	for pair: Array in [[3, &"shard_ring"], [3, &"debris_throw"], [3, &"wing_slash"], [3, &"sky_lance"], [2, &"wing_sweep"], [2, &"dive_bomb"]]:
		await _load(int(pair[0]))
		_no_ai()
		_hero.invulnerable = true
		_d.start_attack(pair[1] as StringName)
		var seen: int = 0
		for i: int in 60:
			await _wait(1)
			seen = maxi(seen, get_tree().get_nodes_in_group(DesireHazards.GROUP).size())
		assert_int(seen).override_failure_message("%s spawned nothing" % pair[1]).is_greater(0)


func test_every_ledge_attack_runs_clean() -> void:
	await _load(2)
	_no_ai()
	_hero.invulnerable = true
	for id: StringName in [&"dive_bomb", &"wing_sweep", &"gale", &"columns", &"sunburst", &"fan"]:
		_d.start_attack(id)
		for i: int in 150:
			await _wait(1)
			if _d.state != &"attack":
				break
		assert_str(String(_d.state)).override_failure_message("%s never finished" % id).is_not_equal("attack")


## GG: parry stays in the fall. A shard of her halo, launched at him, parried: it flies back where he aims (at her) and hurts her.
func test_a_shard_parried_in_the_fall_flies_back_at_the_aim_and_hurts_her() -> void:
	await _load(3)
	_no_ai()
	await _wait(2)
	_d._fx = _hero.global_position.x + 170.0
	_d._fy = _hero.global_position.y + 10.0
	_d._snap()
	var hp0: int = _d.health.hp
	_hero.input.mouse_override = _d.global_position + Vector2(0.0, -44.0)
	var s: DesireFinaleHazards.Shard = DesireFinaleHazards.Shard.make(get_tree(), _d, 0.0, 34.0, 3.5, 200, 1, 14)
	s.launch(_hero.global_position + Vector2(0.0, -24.0))
	var pressed: bool = false
	var hold: Vector2 = _hero.global_position
	for i: int in 120:
		await _wait(1)
		if not pressed:
			_hero.global_position = hold  # he waits for it (a hero sinking past it would just dodge it)
			_hero.velocity = Vector2.ZERO
		_hero.input.mouse_override = _d.global_position + Vector2(0.0, -44.0)
		if not pressed and is_instance_valid(s) and s.global_position.distance_to(_hero.global_position + Vector2(0.0, -24.0)) < 30.0:
			Input.action_press(&"parry")
			pressed = true
		elif pressed:
			Input.action_release(&"parry")
		if not is_instance_valid(s) or _d.reflects_taken > 0:
			break
	assert_int(_hero.combat.parries).override_failure_message("the shard was not parried").is_greater(0)
	assert_int(_d.reflects_taken).override_failure_message("the parried shard never came back to her").is_equal(1)
	assert_int(_d.health.hp).is_less(hp0)
	assert_int(_hero.hp).is_equal(_hero.max_hp)


func test_a_parried_grab_clashes_and_opens_her() -> void:
	await _load(3)
	_no_ai()
	_d.start_attack(&"grab")
	await _wait(2)
	var hit: HitInfo = HitInfo.new()
	hit.attacker = _d
	Events.parried.emit(_hero, hit, true)
	assert_str(String(_d.state)).is_equal("open")
	assert_int(_d.clashes).is_equal(1)
	assert_bool(_d.hurtbox.enabled).is_true()


func _to_choice() -> void:
	# Run 20 C (gate triage, RETIRE_LIST R15): Run 19's drawn ride + drawn Bottom read the choice themselves; the room's own
	# hold-to-choose is now the fallback behind those two F2 rows, so these cases pin the fallback with both rows off.
	F2Tunables.set_value(RideShot.ROW, false)
	F2Tunables.set_value(EndingShot.ROW, false)
	await _load(3)
	_no_ai()
	await _wait(2)
	_d.health.hp = 1
	_d._check_end()
	assert_str(String(_d.state)).is_equal("spent")
	_room.spent_f = FinaleRoom.TRUE_FORM_SEEN_F  # Run 16 E (C4): the 90 ticks in which its change into the true form is seen are not this helper's subject
	_hero.global_position = _d.global_position + Vector2(0.0, -60.0)
	await _wait(3)
	assert_str(String(_room.stage)).override_failure_message("stage %s hero %s her %s" % [_room.stage, str(_hero.global_position), str(_d.global_position)]).is_equal("freeze")


func test_input_is_ignored_for_45_ticks_so_mashing_cannot_choose() -> void:
	await _to_choice()
	Input.action_press(&"attack_a")
	await _wait(FinaleRoom.CHOICE_LOCK_F - 6)
	assert_str(String(_room.stage)).is_equal("freeze")
	assert_int(_room.hold_attack_f).is_equal(0)


func test_hold_attack_is_kill() -> void:
	await _to_choice()
	await _wait(FinaleRoom.CHOICE_LOCK_F + 4)
	assert_str(String(_room.stage)).is_equal("choose")
	Input.action_press(&"attack_a")
	await _wait(FinaleRoom.CHOICE_HOLD_F - 8)
	assert_str(String(_room.stage)).override_failure_message("chose too soon").is_equal("choose")
	await _wait(12)
	assert_str(String(_room.result)).is_equal("killed")
	assert_str(String(GameState.desire_result)).is_equal("killed")
	assert_int(GameState.awakening).is_greater_equal(GameState.AWAKEN_MAX_VISIBLE)
	assert_object(_hero.fall_frame).is_null()


func test_hold_grapple_is_spare() -> void:
	await _to_choice()
	await _wait(FinaleRoom.CHOICE_LOCK_F + 4)
	Input.action_press(&"grapple")
	await _wait(FinaleRoom.CHOICE_HOLD_F + 4)
	assert_str(String(_room.result)).is_equal("spared")
	assert_str(String(GameState.desire_result)).is_equal("spared")
	assert_int(GameState.awakening).is_equal(0)


func test_letting_go_resets_the_hold() -> void:
	await _to_choice()
	await _wait(FinaleRoom.CHOICE_LOCK_F + 4)
	Input.action_press(&"attack_a")
	await _wait(20)
	Input.action_release(&"attack_a")
	await _wait(2)
	assert_int(_room.hold_attack_f).is_equal(0)
	assert_str(String(_room.stage)).is_equal("choose")


func test_a_death_restarts_the_phase_with_beats_skipped() -> void:
	await _load(2)
	_room.checkpoint = 2
	FinaleRoom.start_checkpoint = 1
	FinaleRoom.skip_beats = false
	var r: FinaleRoom = _room
	r.checkpoint = 2
	# what restart_from_checkpoint records, without reloading the test's scene
	FinaleRoom.start_checkpoint = r.checkpoint
	FinaleRoom.skip_beats = true
	await _load(FinaleRoom.start_checkpoint)
	assert_str(String(_room.stage)).is_equal("ledge")
	assert_bool(FinaleRoom.skip_beats).is_false()


## A beat that is refused (another is playing, or the gap rule) is tried again, then the story lands without it: never stuck.
func test_beats_play_when_on_and_the_story_still_lands() -> void:
	Beats.headless_on = true
	await _load(1)
	_d.shield_up = false
	_d.shield.set_up(false)
	_d.health.hp = 0
	_d._check_end()
	await _wait(35)
	_d.set_state(&"attack")
	_d.attack_id = &"last_gift"
	var hit: HitInfo = HitInfo.new()
	hit.attacker = _d
	Events.parried.emit(_hero, hit, true)
	await _wait(2)
	assert_str(String(_room.stage)).override_failure_message("beat log %s" % str(Beats.log.slice(-3))).is_equal("t1")
	var ok: bool = false
	for i: int in 900:  # Run 18 B: t1 is now the drawn transformation (~480 ticks + the C2 tail), not Run 16's 4 s flight
		await _wait(1)
		if _room.stage == &"walk":
			ok = true
			break
	Beats.headless_on = false
	Beats.clear()
	assert_bool(ok).is_true()


## Critic, end of Run 13: the shield is gold only from a gold attack's tell to the end of its strike; feathers still flying do not keep it gold.
func test_the_shield_is_gold_only_from_the_tell_to_the_strike() -> void:
	await _load(1)
	_no_ai()
	_hero.invulnerable = true
	await _wait(2)
	assert_str(String(_d.shield.sheet)).is_equal("world_desire_shield_ivory")
	_d.start_attack(&"fan")
	var gold_seen: int = 0
	var ivory_with_feathers: int = 0
	var gold_after_strike: int = 0
	for i: int in 140:
		await _wait(1)
		var live: int = get_tree().get_nodes_in_group(DesireHazards.GROUP).size()
		var gold: bool = _d.shield.sheet == &"world_desire_shield"
		if gold:
			gold_seen += 1
		var after: bool = not _d.runner.running or _d.runner.frame >= _d.runner.data.startup_f + _d.runner.data.active_f + 1
		if after and gold:
			gold_after_strike += 1
		if after and live > 0 and not gold:
			ivory_with_feathers += 1
	assert_int(gold_seen).override_failure_message("never gold during the fan's tell").is_greater(10)
	assert_int(gold_after_strike).override_failure_message("gold after the strike").is_equal(0)
	assert_int(ivory_with_feathers).override_failure_message("no ivory tick with feathers in the air").is_greater(0)


## Critic, end of Run 13: on the Ledge she hovers low and close, within about 140 px of him, and inside the frame.
func test_on_the_ledge_she_stays_close_and_in_frame() -> void:
	await _load(2)
	_hero.invulnerable = true
	_hero.global_position = Vector2(1420.0, float(FinaleRoom.LEDGE_Y))  # Run 16 E: checkpoint 2 is the Lip now, outside its bounds; the measure starts once he is down on the deck
	F2Tunables.set_value(&"desire_stop_on", false)
	var near: int = 0
	var total: int = 0
	var out: int = 0
	for leg: int in 3:
		if leg > 0:
			_hero.global_position.x = clampf(_hero.global_position.x + 180.0, 1400.0, 2200.0)
		for i: int in 160:
			_d.gap_f = 9999
			await _wait(1)
			if i < 100:
				continue
			total += 1
			var chest: Vector2 = _hero.global_position + Vector2(0.0, -24.0)
			if _d.global_position.distance_to(chest) <= 140.0:
				near += 1
			var c: Vector2 = _room.cam.get_screen_center_position()
			if absf(_d.global_position.x - c.x) > 300.0 or _d.global_position.y - 40.0 < c.y - 180.0:
				out += 1
	assert_float(float(near) / float(total)).override_failure_message("close on %d of %d ticks" % [near, total]).is_greater_equal(0.9)
	assert_int(out).override_failure_message("out of frame %d ticks" % out).is_equal(0)


## Critic, end of Run 13: she closes in between attacks instead of idling far off (Run 15 A: in the wide hall, to near_px 180, never under back_px).
func test_in_the_chamber_she_closes_in_between_attacks() -> void:
	await _load(1)
	_hero.invulnerable = true
	F2Tunables.set_value(&"desire_stop_on", false)
	for i: int in 240:
		_d.gap_f = 9999
		await _wait(1)
	var ch: Dictionary = DesireMoves.finale_json().get("chamber", {}) as Dictionary
	var gap: float = absf(_d.global_position.x - _hero.global_position.x)
	var near: float = float(ch.get("near_px", 180))
	var back: float = float(ch.get("back_px", 110))
	if DesireBrain.on():  # Run 16 A: the new brain breathes at its circle band (DESIRE_FIGHT.md v2, 2.1: 150-220 px), not Run 15's near / back pair
		var c: Array = DesireMoves.brain_json().get("circle_px", [150, 220]) as Array
		back = float(c[0])
		near = float(c[1])
	assert_float(gap).is_less_equal(near + 2.0)
	assert_float(gap).is_greater_equal(back - 2.0)
