extends GdUnitTestSuite
## Run 16 lane A, Build 2: the Hall's new attack set in the game (the Rake, the Backhand, the Maul string, the Grasp, the Volley, the Feast, the
## Last Snatch), with no Run 15 attack left, and the brain's answers (hop back, counter, the stage break, rising to face him).

const ROOM: String = "res://rooms/finale/finale.tscn"
const ACTIONS: Array[StringName] = [&"move_left", &"move_right", &"move_up", &"move_down", &"jump", &"dash", &"attack_a", &"attack_b", &"parry", &"grapple", &"skill"]
const OLD: Array[StringName] = [&"reach", &"fan", &"pillars", &"tele", &"gift1", &"gift2", &"gift3", &"columns", &"sunburst"]

var _room: FinaleRoom
var _hero: Hero
var _d: DesireFinale
var _moves: Array[StringName] = []
var _move_ticks: Array[int] = []
var _punish: Array[bool] = []
var _t: int = 0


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
	_moves.clear()
	_move_ticks.clear()
	_punish.clear()
	_t = 0
	Events.boss_move_started.connect(_on_move)
	Events.boss_punish.connect(_on_punish)


func after_test() -> void:
	Events.boss_move_started.disconnect(_on_move)
	Events.boss_punish.disconnect(_on_punish)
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


func _on_move(_b: Node, id: StringName) -> void:
	_moves.append(id)
	_move_ticks.append(_t)


func _on_punish(_b: Node, on: bool) -> void:
	_punish.append(on)


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame
		_t += 1


func _load() -> void:
	var old: Node = get_tree().root.get_node_or_null("World")
	if old != null:
		get_tree().root.remove_child(old)
		old.queue_free()
	_room = (load(ROOM) as PackedScene).instantiate() as FinaleRoom
	_room.name = "World"
	get_tree().root.add_child(_room)
	_hero = _room.hero
	_d = _room.desire
	await _wait(3)


func _place(gap: float) -> void:
	_d._fx = 600.0
	_d._snap()
	_hero.global_position = Vector2(600.0 - gap, FinaleRoom.FLOOR_Y)
	await _wait(2)


## GG: "I don't like the attacks at all". Nothing from Run 15 is left in the Hall: the table holds contract moves only, and a long soak across the
## whole health range starts none of the old ones.
func test_the_hall_has_no_run_15_attacks_left() -> void:
	await _load()
	for e: Variant in _d.brain.table():
		var id: StringName = StringName(String((e as Dictionary)["id"]))
		assert_bool(DesireMoves.has_move(id) and DesireMoves.built(id)).override_failure_message("%s is not a contract move" % id).is_true()
		assert_bool((e as Dictionary).has("legacy")).is_false()
	_hero.max_hp = 999
	_hero.hp = 999
	_hero.global_position = Vector2(500.0, FinaleRoom.FLOOR_Y)
	for share: float in [1.0, 0.75, 0.6, 0.45, 0.3]:
		_d.health.hp = int(float(_d.health.max_hp) * share)
		await _wait(700)
	var seen: Dictionary[StringName, bool] = {}
	for id: StringName in _moves:
		seen[id] = true
		if DesireMoves.has_move(id):
			seen[DesireMoves.base_of(id)] = true  # a variant counts as its move
		assert_bool(OLD.has(id)).override_failure_message("a Run 15 attack started: %s" % id).is_false()
		assert_bool(String(id).begins_with("feast") or String(id).begins_with("starve") or DesireMoves.has_move(id)).override_failure_message("%s is not in the contract" % id).is_true()
	for want: StringName in [&"lunge", &"rake", &"grasp", &"volley"]:  # Run 17 A: the Feast is cut from the Hall
		assert_bool(seen.has(want)).override_failure_message("%s never started in the soak: %s" % [want, str(seen.keys())]).is_true()
	assert_int(_d.stops_done).is_equal(0)


## The Rake: red (crimson tint from tick 10, never gold), a blow on ticks 40-46 only (Run 17: wind-up 40), a punish window after, and a hero who stands in its reach is hit.
func test_the_rake_runs_on_the_contracts_ticks() -> void:
	await _load()
	F2Tunables.set_value(&"desire_ai", false)
	await _place(60.0)
	var hp0: int = _hero.hp
	_d.start_attack(&"rake")
	var hit_ticks: Array[int] = []
	var seen: Dictionary[int, bool] = {}
	for i: int in 110:
		await _wait(1)
		if _d.move_id != &"rake":
			break
		var f: int = _d.runner.frame
		if seen.has(f):
			continue
		seen[f] = true
		if _d.hitbox.active:
			hit_ticks.append(f)
		assert_str(String(_d.visual._tell)).is_not_equal("gold")
		if f >= 12 and f < 40:
			assert_str(String(_d.visual._tell)).is_equal("red")
	assert_int(hit_ticks.min() as int).is_greater_equal(40)
	assert_int(hit_ticks.max() as int).is_less_equal(46 + 12)  # Run 17: the Rake sometimes holds its cocked pose 6 or 12 ticks longer (the tell only grows)
	assert_int(_hero.hp).is_less(hp0)
	assert_array(_punish).contains_exactly([true, false])
	assert_bool(_d.runner.data.parryable).is_false()


## The Grasp (Run 17): one band of 3 claws 26 px apart under him, never within 40 px of its own body; the marks give 40 ticks; he is hit if he stays.
func test_the_grasp_bursts_under_him() -> void:
	await _load()
	F2Tunables.set_value(&"desire_ai", false)
	await _place(200.0)
	var hp0: int = _hero.hp
	var hx: float = _hero.global_position.x
	_d.start_attack(&"grasp")
	var first_pillar: int = -1
	for i: int in 120:
		await _wait(1)
		if first_pillar < 0 and not get_tree().get_nodes_in_group(DesireHazards.GROUP).is_empty():  # the danger mark counts: it is the first thing on the floor
			first_pillar = _d.runner.frame
		if _d.move_id == &"":
			break
	assert_int(first_pillar).override_failure_message("marks on tick %d" % first_pillar).is_between(10, 12)
	print("[r16a grasp] spots %s hero %.0f it %.0f bounds %s" % [str(_d.grasp_spots), hx, _d.global_position.x, str(_d.bounds)])
	assert_int(_d.grasp_spots.size()).is_equal(3)
	for x: float in _d.grasp_spots:
		assert_float(absf(x - 600.0)).is_greater_equal(52.0)
	for h: Node in get_tree().get_nodes_in_group(DesireHazards.GROUP):
		if h is DesireBurst:  # never taller than his waist, behind him (critic, Build 2)
			assert_float((h as DesireBurst).height).is_less_equal(40.0)  # Run 17: 40 px, taller than a jump in place clears
			assert_int((h as DesireBurst).z_index).is_less(0)
	var near: bool = false
	for x: float in _d.grasp_spots:
		near = near or absf(x - hx) <= 13.0
	assert_bool(near).override_failure_message("no claw under him: %s, he is at %.0f" % [str(_d.grasp_spots), hx]).is_true()
	assert_int(_hero.hp).is_less(hp0)
	assert_array(_punish).contains([true])


## The Volley: three feathers, 10 ticks apart, gold (parry one back); none before tick 40.
func test_the_volley_throws_three_feathers() -> void:
	await _load()
	F2Tunables.set_value(&"desire_ai", false)
	await _place(300.0)
	_d.start_attack(&"volley")
	var first: int = -1
	var most: int = 0
	for i: int in 110:
		await _wait(1)
		var n: int = 0
		for h: Node in get_tree().get_nodes_in_group(DesireHazards.GROUP):
			if h is DesireHazards.Feather:
				n += 1
		most = maxi(most, n)
		if first < 0 and n > 0:
			first = _d.runner.frame
		if _d.move_id == &"":
			break
	assert_int(first).is_between(46, 48)
	assert_int(_d.volley_shots).is_equal(3)
	assert_int(most).is_greater_equal(2)
	assert_bool(DesireMoves.build_move(DesireMoves.resolve(&"volley")).parryable).is_true()


## Its answers to being hit while it is not attacking: it hops back out of reach (not announced: it is not a tell), never twice running by the dice.
func test_hit_answers() -> void:
	await _load()
	F2Tunables.set_value(&"desire_ai", false)
	await _place(50.0)
	var x0: float = _d.global_position.x
	_d._run_move(DesireMoves.simple(&"evade_hop", &"evade_hop", 14), false)
	await _wait(20)
	assert_float(_d.global_position.x - x0).override_failure_message("hopped %.0f px" % (_d.global_position.x - x0)).is_greater(50.0)
	assert_bool(_moves.has(&"evade_hop")).is_false()
	assert_str(String(_d.state)).is_equal("idle")
	var b: DesireBrain = _d.brain
	var hops: int = 0
	var counters: int = 0
	var last_hop: bool = false
	for i: int in 2000:
		for k: int in 100:
			b.observe(0.0, 60.0)
		var a: StringName = b.answer_hit(60.0)
		assert_bool(a == &"hop" and last_hop).override_failure_message("two hops running").is_false()
		last_hop = a == &"hop"
		if a == &"hop":
			hops += 1
		elif a == &"counter":
			counters += 1
	assert_int(hops).is_between(300, 600)
	assert_int(counters).is_between(250, 550)
	# inside the cooldown it does not answer again
	b.answer_tick = b.tick_n
	assert_str(String(b.answer_hit(60.0))).is_equal("")


## At a stage line (66%, 33%) it screams: a move with no blow, not announced as a tell, and then the fight goes on.
func test_it_breaks_at_a_stage_line() -> void:
	await _load()
	_hero.max_hp = 99
	_hero.hp = 99
	await _place(200.0)
	_d.gap_f = 0
	_d.health.hp = int(float(_d.health.max_hp) * 0.6)
	var seen: bool = false
	for i: int in 300:
		await _wait(1)
		if _d.move_id == &"stage_break":
			seen = true
			assert_bool(_d.hitbox.active).is_false()
	assert_bool(seen).is_true()
	assert_bool(_moves.has(&"stage_break")).is_false()


## It no longer gets up facing away and flips in one tick: when the Snatch has carried it past him it turns round with lane B's `turn` clip (a
## real turn, 10 ticks, not announced as a tell) and is facing him when it is idle again. Without the clip it turns as it rises.
func test_it_turns_round_to_him() -> void:
	await _load()
	F2Tunables.set_value(&"desire_ai", false)
	_hero.max_hp = 99
	_hero.hp = 99
	await _place(200.0)
	_d.start_attack(&"lunge")
	var turned: bool = false
	var flips_outside_turn: int = 0
	var last_facing: int = _d.facing
	var was_lunge: bool = false
	for i: int in 170:
		await _wait(1)
		if _d.move_id == &"turn":
			turned = true
		if _d.move_id == &"lunge":
			was_lunge = true
			if _d.runner.frame > 12 and _d.facing != last_facing:
				flips_outside_turn += 1
		last_facing = _d.facing
		if was_lunge and _d.move_id == &"" and _d.state == &"idle" and i > 110:
			break
	await _wait(2)  # the clip ends on its mirrored drawings; the idle tick after it flips the sprite
	var side: int = 1 if _hero.global_position.x > _d.global_position.x else -1
	assert_int(_d.facing).override_failure_message("it is facing away from him").is_equal(side)
	if _d.visual.has_anim(&"turn"):
		assert_bool(turned).override_failure_message("it never played its turn").is_true()
		assert_int(flips_outside_turn).is_equal(0)
		assert_bool(_moves.has(&"turn")).is_false()

## Found by the human bot (0 hits and 0 parries in 92 Last Snatches): with him against a wall it lands short and its claws reach him only on the
## last step of its travel, which the hitbox never checked. Every place the blow reaches is checked now.
func test_a_cornered_hero_is_still_reached() -> void:
	for move: StringName in [&"lunge", &"last_gift"]:
		await _load()
		F2Tunables.set_value(&"desire_ai", false)
		_d._fx = _d.bounds.x + 230.0
		_d._snap()
		_hero.global_position = Vector2(_d.bounds.x - 30.0, FinaleRoom.FLOOR_Y)
		await _wait(2)
		var hp0: int = _hero.hp
		_d.start_attack(move)
		await _wait(110)
		assert_int(_hero.hp).override_failure_message("%s did not reach a hero at the wall (it stopped at %.0f, he is at %.0f)" % [move, _d.global_position.x, _hero.global_position.x]).is_less(hp0)


## The phase still ends on a parry: at 0 health it goes to its range and winds up the Last Snatch (the contract's `last_gift`), again and again.
func test_the_last_snatch_ends_the_phase() -> void:
	await _load()
	_hero.max_hp = 99
	_hero.hp = 99
	await _place(420.0)
	var parried: Array[bool] = []
	_d.last_gift_parried.connect(func() -> void: parried.append(true))
	_d.health.hp = 0
	_d.begin_last_gift()
	_d.gap_f = 0
	for i: int in 400:
		await _wait(1)
		if _moves.has(&"last_gift"):
			break
	assert_bool(_moves.has(&"last_gift")).is_true()
	assert_float(float(_d.tell_log.back()["dx"])).override_failure_message("the Last Snatch began at %.0f px" % float(_d.tell_log.back()["dx"])).is_between(180.0, 320.0)
	assert_int(int(_d.mv["hit_on"])).is_equal(70)
	await _wait(72)
	var hit: HitInfo = HitInfo.new()
	hit.attacker = _d
	Events.parried.emit(_hero, hit, true)
	assert_array(parried).contains_exactly([true])
	assert_bool(_d.last_gift_on).is_false()
