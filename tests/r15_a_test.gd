extends GdUnitTestSuite
## Run 15 lane A (docs/design/DESIRE_FIGHT.md): the wide Chamber, the Palm Reach (the template attack), the parry reward and the one-at-a-time unlocks.

const ROOM: String = "res://rooms/finale/finale.tscn"
const ACTIONS: Array[StringName] = [&"move_left", &"move_right", &"move_up", &"move_down", &"jump", &"dash", &"attack_a", &"attack_b", &"parry", &"grapple", &"skill"]

var _room: FinaleRoom
var _hero: Hero
var _d: DesireFinale


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.set_value(&"tall_form_r18", false)  # Run 18 A: this suite pins the pre-Run 18 phases (the R18 forms have their own suites)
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


func _parry_hit() -> HitInfo:
	var hit: HitInfo = HitInfo.new()
	hit.attacker = _d
	return hit


## GG: "the room for the Desire fight is WAY too small!" At least the whole screen: about 600 px of floor, a higher ceiling, the camera fixed on it.
func test_the_chamber_is_at_least_the_whole_screen() -> void:
	await _load(1)
	var floor_row: int = int(FinaleRoom.FLOOR_Y) / FinaleRoom.TILE
	var open: int = 0
	for x: int in range(0, 40):
		if _room.solid.get_cell_source_id(Vector2i(x, floor_row - 1)) == -1:
			open += 1
	assert_int(open * FinaleRoom.TILE).override_failure_message("floor %d px" % (open * FinaleRoom.TILE)).is_greater_equal(600)
	var tall: int = 0
	for y: int in range(floor_row - 1, -1, -1):
		if _room.solid.get_cell_source_id(Vector2i(20, y)) != -1:
			break
		tall += 1
	assert_int(tall * FinaleRoom.TILE).override_failure_message("ceiling %d px over the floor" % (tall * FinaleRoom.TILE)).is_greater_equal(272)
	assert_float(_room.cam.room_rect.size.x).is_greater_equal(640.0)  # Run 16 C: the hall is wider than the screen now (1152 with its walls; tests/r16_c_arena_test.gd)
	assert_float(_room.cam.room_rect.position.x).is_equal(0.0)
	# both start inside the hall, apart, and her bounds span the floor
	assert_float(_hero.global_position.x).is_between(16.0, 624.0)
	assert_float(_d.global_position.x).is_between(16.0, 624.0)
	assert_float(_d.bounds.y - _d.bounds.x).is_greater_equal(500.0)
	# no lab tiles show: the stone shell draws the room
	assert_float(_room.solid.self_modulate.a).is_equal(0.0)
	assert_bool(is_instance_valid(_room.stone)).is_true()


## The wall still breaks into a real opening where the walk starts.
func test_the_east_wall_breaks_open_to_the_walk() -> void:
	await _load(1)
	_room._break_wall()
	for y: int in range(15, 19):
		assert_int(_room.solid.get_cell_source_id(Vector2i(FinaleRoom.CH_X1 + 1, y))).is_equal(-1)
	assert_int(_room.solid.get_cell_source_id(Vector2i(FinaleRoom.CH_X1 + 3, 19))).is_not_equal(-1)  # the walk's floor


## Rule 5: she opens with the Palm Reach alone; the rest join one at a time as her health falls.
func test_attacks_unlock_one_at_a_time() -> void:
	await _load(1)
	var ids: Array[String] = []
	for e: Dictionary in _d.unlocked_table():
		if (e.get("phases", []) as Array).has(1):
			ids.append(String(e["id"]))
	assert_array(ids).contains_exactly(["reach"])
	_d.health.hp = int(float(_d.health.max_hp) * 0.7)
	ids.clear()
	for e: Dictionary in _d.unlocked_table():
		if (e.get("phases", []) as Array).has(1):
			ids.append(String(e["id"]))
	assert_array(ids).contains_exactly_in_any_order(["reach", "fan"])
	_d.health.hp = int(float(_d.health.max_hp) * 0.45)
	ids.clear()
	for e: Dictionary in _d.unlocked_table():
		if (e.get("phases", []) as Array).has(1):
			ids.append(String(e["id"]))
	assert_array(ids).contains_exactly_in_any_order(["reach", "fan", "pillars", "tele", "gift1"])


## Bot, full run: with one pattern unlocked the director's no-third-repeat rule fell back to the old arena's tele / fan / pillars (even in
## the Fall). One pattern alone repeats now.
func test_one_unlocked_pattern_repeats_instead_of_old_attacks() -> void:
	await _load(1)
	_hero.global_position = Vector2(_d.global_position.x - 150.0, FinaleRoom.FLOOR_Y)
	for i: int in 6:
		_d.choose_attack()
		assert_str(String(_d.attack_id)).is_equal("reach")
		_d.runner.exit()
		_d.set_state(&"idle")


## DESIRE_FIGHT.md section 4: the Three Gifts come first, once, when her Chamber health reaches 50%.
func test_three_gifts_are_forced_at_half() -> void:
	await _load(1)
	_hero.global_position = Vector2(_d.global_position.x - 150.0, FinaleRoom.FLOOR_Y)
	_d.health.hp = int(float(_d.health.max_hp) * 0.49)
	_d.choose_attack()
	assert_str(String(_d.attack_id)).is_equal("gift1")
	assert_bool(_d.gifts_forced).is_true()


## The Palm Reach: a long body tell (lean, gold, glide), the glide STOPS before the palm (the read), the palm lands on a hero who stands still.
func test_palm_reach_reads_then_lands() -> void:
	await _load(1)
	_hero.global_position = Vector2(_d.global_position.x - 200.0, FinaleRoom.FLOOR_Y)  # inside her reach band (range_px 0-250)
	_d.forced_next = &"reach"
	_d.gap_f = 0
	var hp0: int = _hero.hp
	var started: int = -1
	var palm: int = -1
	for i: int in 200:
		await _wait(1)
		if started < 0 and _d.attack_id == &"reach" and _d.state == &"attack":
			started = i
		if started >= 0 and palm < 0 and _d.runner.running and _d.runner.frame == _d.runner.data.startup_f:
			palm = i
			assert_float(absf(_d.global_position.x - _hero.global_position.x)).override_failure_message("palm from %.0f px" % absf(_d.global_position.x - _hero.global_position.x)).is_between(40.0, 70.0)
		if palm >= 0 and i > palm + 8:
			break
	assert_int(started).is_greater_equal(0)
	assert_int(palm - started).override_failure_message("wind-up %d ticks" % (palm - started)).is_greater_equal(48)
	assert_int(_d.reach_glide_end_f).is_greater(0)
	assert_int(DesireMoves.build(&"reach").startup_f - _d.reach_glide_end_f).is_greater_equal(4)  # she stops moving, then the palm comes
	assert_int(_hero.hp).is_less(hp0)
	assert_array(_d.hooks).contains([&"dsr_reach_windup", &"dsr_reach_hit"])


## Parry = the big reward: she reels open for 90 ticks, hits do the punish share, and the punish window is announced.
func test_a_parried_reach_opens_her() -> void:
	await _load(1)
	_hero.global_position = Vector2(200.0, FinaleRoom.FLOOR_Y)
	_d.start_attack(&"reach")
	await _wait(10)
	var opened: Array[bool] = []
	var cb: Callable = func(_b: Node, on: bool) -> void: opened.append(on)
	Events.boss_punish.connect(cb)
	Events.parried.emit(_hero, _parry_hit(), true)
	Events.boss_punish.disconnect(cb)
	assert_str(String(_d.state)).is_equal("open")
	assert_int(_d.open_left).is_equal(int((DesireMoves.finale_json()["parry"] as Dictionary)["open_f"]))
	assert_int(_d.parry_opens).is_equal(1)
	assert_array(opened).contains([true])
	var hp: int = _d.health.hp
	var info: HitInfo = HitInfo.new()
	info.damage = 8
	info.attacker = _hero
	_d._on_hit(info)
	assert_int(hp - _d.health.hp).is_equal(12)  # 8 at 150% (OPEN PUNISH %)
	# lead, on the parry sheet: no glowing disc by her head while she kneels open (no ball on her, ever)
	await _wait(2)
	assert_float(_d.halo_light.energy).is_equal(0.0)
	assert_float(_d.visual.glow.self_modulate.r).is_less_equal(1.0)
	await _wait(98)
	assert_float(_d.visual.glow.self_modulate.r).is_greater(1.0)  # the bloom is back once she is up
	assert_str(String(_d.state)).override_failure_message("still open after 100 ticks, open_left %d" % _d.open_left).is_not_equal("open")


## Three parries in a row heal one; a hit on him in between starts the count again.
func test_three_parries_in_a_row_heal_and_a_hit_resets() -> void:
	await _load(1)
	F2Tunables.set_value(&"desire_ai", false)
	_hero.hp = 3
	Events.parried.emit(_hero, _parry_hit(), true)
	Events.parried.emit(_hero, _parry_hit(), true)
	Events.hero_hurt.emit(_hero.global_position, 1)
	assert_int(_d.parry_streak).is_equal(0)
	Events.parried.emit(_hero, _parry_hit(), true)
	Events.parried.emit(_hero, _parry_hit(), true)
	assert_int(_hero.hp).is_equal(3)
	Events.parried.emit(_hero, _parry_hit(), true)
	assert_int(_hero.hp).is_equal(4)
	assert_int(_d.streak_heals).is_equal(1)
	assert_int(_d.parry_streak).is_equal(0)


## Templated from the Palm Reach: in the finale her other Chamber attacks take DESIRE_FIGHT.md's longer tells and her pose chains; the old
## arena (no finale Desire in the tree) keeps its own numbers.
func test_chamber_attacks_take_the_longer_tells_in_the_finale_only() -> void:
	var old_fan: int = DesireMoves.build(&"fan").startup_f
	await _load(1)
	assert_bool(DesireMoves.finale_on).is_true()
	var want: Dictionary = {&"fan": 44, &"pillars": 56, &"gift1": 48, &"last_gift": 70}
	for id: StringName in want:
		var a: AttackData = DesireMoves.build(id)
		assert_int(a.startup_f).override_failure_message("%s wind-up %d" % [id, a.startup_f]).is_equal(int(want[id]))
		assert_str(String(a.sprite_anim)).is_equal("pose:" + String(id))
		var m: PackedInt32Array = _d.pose_tickmap(id, [a.startup_f, a.active_f, a.recovery_f])
		assert_int(m.size()).is_equal(a.startup_f + a.active_f + a.recovery_f)
	assert_int(old_fan).is_equal(int(DesireMoves.attack_json(&"fan")["startup_f"]))


## For lane B's camera: the Ledge frame holds both of them.
func test_ledge_frame_holds_both() -> void:
	await _load(2)
	await _wait(30)
	var r: Rect2 = _room.ledge_frame()
	assert_bool(r.has_point(_hero.global_position + Vector2(0.0, -20.0))).is_true()
	assert_bool(r.encloses(_d.body_rect())).is_true()


## Her poses: wind-up, strike and recovery laid over the attack's own ticks; a pose not drawn yet falls back to a held old drawing.
func test_pose_chain_covers_the_attack() -> void:
	await _load(1)
	var a: AttackData = DesireMoves.build(&"reach")
	var m: PackedInt32Array = _d.pose_tickmap(&"reach", [a.startup_f, a.active_f, a.recovery_f])
	assert_int(m.size()).is_equal(a.startup_f + a.active_f + a.recovery_f)
	assert_bool(_d.runner.has_anim_cb.call(&"pose:reach")).is_true()
	# F2 rows lengthen the tell (GG: a longer tell, never a nerf)
	F2Tunables.set_value(&"fin_reach_windup", 70.0)
	assert_int(DesireMoves.build(&"reach").startup_f).is_equal(70)
