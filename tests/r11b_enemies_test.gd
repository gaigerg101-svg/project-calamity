extends GdUnitTestSuite
## Run 11 lane B: the Ichor-warped enemies in the Enemy Hall (rooms/enemies/enemy_hall.tscn).
##   * every enemy: data loads, drawings load (palette, alpha 0/255 checked by tools/enemies/build_enemy.py), the aura sits outside the body,
##     it is in groups enemies + light_sources, the tell shows >= 15 ticks, it dies with an Ichor drop and Events.enemy_died;
##   * the BOT CHECK: each enemy is killed by its intended answer;
##   * the SPRAY-AND-PRAY CHECK: holding attack alone loses clearly more HP than the answer (numbers printed: "SPRAY vs ANSWER").

const HALL: String = "res://rooms/enemies/enemy_hall.tscn"
const FLOOR_Y: float = 320.0

var _hall: Node
var _hero: Hero
var _died: Array[Dictionary] = []
var _on_died: Callable


func before_test() -> void:
	F2Tunables.clear_for_test()
	# Run 36 P0 (after clear_for_test, which wipes every pinned value): this suite pins the Run 34 numbers = the OFF side of FAIR_ROW (Run 35 changed them on purpose; the ON side has its own r35 suites)
	F2Tunables.set_value(R35Combat.FAIR_ROW, false)
	HeroHud.enabled = false
	_died.clear()


func after_test() -> void:
	for a: StringName in InputSampler.ACTIONS:
		Input.action_release(a)
	if _on_died.is_valid() and Events.enemy_died.is_connected(_on_died):
		Events.enemy_died.disconnect(_on_died)
	if is_instance_valid(_hall):
		_hall.queue_free()
	_hall = null
	Projectile.clear_pool()
	Bridge.stop()
	HeroHud.enabled = true
	F2Tunables.end_test()


func _setup(hero_x: float = 300.0) -> void:
	_hall = (load(HALL) as PackedScene).instantiate()
	get_tree().root.add_child(_hall)
	_hero = _hall.get_node("Hero") as Hero
	_hero.position = Vector2(hero_x, FLOOR_Y)
	_hero.facing = 1
	_hero.combat.set_slot(&"a", &"ferrum")
	_hero.relics.set_from(["line"])  # the Leviathan Line (E): on in live play (RelicSet.apply_live_defaults), off under a test
	_on_died = func(e: Node2D, pos: Vector2, ichor: int) -> void: _died.append({"enemy": e, "pos": pos, "ichor": ichor})
	Events.enemy_died.connect(_on_died)
	await _wait(6)


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _spawn(id: StringName, x: float) -> IchorEnemy:
	return _hall.call("spawn_enemy", id, x) as IchorEnemy


func _hurt_total() -> int:
	var t: int = 0
	for d: int in _hero.combat.damage_taken_log:
		t += d
	return t


func _press(a: StringName) -> void:
	Input.action_press(a)


func _release(a: StringName) -> void:
	Input.action_release(a)


## Holds attack (J) as a masher does: pressed on even ticks, released on odd, aimed at the enemy's chest.
func _mash(e: IchorEnemy, i: int) -> void:
	_hero.input.mouse_override = e.global_position + Vector2(0.0, -24.0)
	if i % 2 == 0:
		_press(&"attack_a")
	else:
		_release(&"attack_a")


## One bot run against one enemy: `bot` is called every tick as bot.call(enemy, tick) and does the inputs. Returns
## {lost: HP the hero lost, killed: bool, ticks}. Ends when the enemy is dead or after max_f ticks.
func _bot_run(id: StringName, enemy_x: float, bot: Callable, max_f: int = 900, hero_x: float = 300.0) -> Dictionary:
	await _setup(hero_x)
	var e: IchorEnemy = _spawn(id, enemy_x)
	var t: int = 0
	while t < max_f:
		await get_tree().physics_frame
		t += 1
		if not is_instance_valid(e) or e.dead:
			var nxt: IchorEnemy = _alive()  # a swarm: the next moth
			if nxt == null:
				break
			e = nxt
		bot.call(e, t)
	for a: StringName in InputSampler.ACTIONS:
		Input.action_release(a)
	var killed: bool = _alive() == null
	if is_instance_valid(e):
		print("  bot end %s: %s yanks %s grapple throws %d latches %d" % [id, e.log_state(), e.get(&"yanks"), _hero.grapple.throws, _hero.grapple.latches])
	await _wait(20)
	var out: Dictionary = {"lost": _hurt_total(), "killed": killed, "ticks": t}
	after_test()
	before_test()
	return out


## The living enemy nearest the hero (null when all are dead).
func _alive() -> IchorEnemy:
	var best: IchorEnemy = null
	for n: Node in get_tree().get_nodes_in_group(&"enemies"):
		var ie: IchorEnemy = n as IchorEnemy
		if ie != null and not ie.dead and (best == null or ie.global_position.distance_to(_hero.global_position) < best.global_position.distance_to(_hero.global_position)):
			best = ie
	return best


func _report(id: StringName, spray: Dictionary, answer: Dictionary) -> void:
	print("SPRAY vs ANSWER %s: spray lost %d HP (killed %s in %d ticks), answer lost %d HP (killed %s in %d ticks)" % [
		id, spray["lost"], spray["killed"], spray["ticks"], answer["lost"], answer["killed"], answer["ticks"]])


# ------------------------------------------------------------------ shared
func test_hound_loads_with_aura_and_groups() -> void:
	await _setup()
	var e: IchorEnemy = _spawn(&"bloat_hound", 520.0)
	await _wait(2)
	assert_object(e).is_not_null()
	assert_bool(e.art.ok).is_true()
	assert_bool(e.is_in_group(&"enemies")).is_true()
	assert_bool(e.is_in_group(&"light_sources")).is_true()
	assert_int(e.health.max_hp).is_equal(6)
	# the aura never covers a body pixel: it is drawn only where the body is transparent
	var body: Image = e.art.tex(&"idle", 0).get_image()
	var aura: Image = e.art.tex(&"idle", 0, "aura").get_image()
	var ring: int = 0
	for y: int in body.get_height():
		for x: int in body.get_width():
			if aura.get_pixel(x, y).a > 0.5:
				ring += 1
				assert_float(body.get_pixel(x, y).a).is_less(0.5)
	assert_int(ring).is_greater(20)


# ------------------------------------------------------------------ Bloat Hound
## Lock-on shows a RED tell >= 15 ticks, then it charges; a hero who stands still eats the burst.
func test_hound_tell_then_charge_bursts_on_a_still_hero() -> void:
	await _setup(300.0)
	var e: BloatHound = _spawn(&"bloat_hound", 440.0) as BloatHound
	var tell_ticks: int = 0
	var saw_gold: bool = false
	for i: int in 240:
		await get_tree().physics_frame
		if not is_instance_valid(e) or e.dead:
			break
		if e.state == &"tell" and e.tell_mark.is_up():
			tell_ticks += 1
			assert_str(String(e.tell_mark.kind)).is_equal("red")
		if e.state == &"attack" and e.tell_mark.kind == &"gold":
			saw_gold = true
	assert_int(tell_ticks).is_greater_equal(15)
	assert_bool(saw_gold).is_true()
	assert_int(_died.size()).is_equal(1)
	assert_int(_hurt_total()).is_greater(0)
	assert_int(int(_died[0]["ichor"])).is_equal(2)


## The answer (parry): the bot presses parry when the gold shine is up; the hound flies back and bursts away from him.
func test_hound_bot_parry_sends_it_back() -> void:
	await _setup(300.0)
	var e: BloatHound = _spawn(&"bloat_hound", 460.0) as BloatHound
	var pressed: bool = false
	for i: int in 300:
		await get_tree().physics_frame
		if not is_instance_valid(e) or e.dead:
			break
		if not pressed and e.state == &"attack" and e.tell_mark.kind == &"gold":
			var gap: float = absf(e.global_position.x - _hero.global_position.x)
			if gap < 44.0:
				_press(&"parry")
				pressed = true
		elif pressed:
			_release(&"parry")
	_release(&"parry")
	await _wait(30)
	assert_int(_died.size()).is_equal(1)
	assert_int(e.parried_count if is_instance_valid(e) else 1).is_greater_equal(1)
	assert_int(_hurt_total()).is_equal(0)


## SPRAY vs ANSWER for the hound: mash attack facing it vs parry its lunge. Both kill it.
func test_hound_spray_vs_answer() -> void:
	var spray: int = await _hound_run(false)
	var answer: int = await _hound_run(true)
	print("SPRAY vs ANSWER bloat_hound: spray lost %d HP, answer lost %d HP" % [spray, answer])
	assert_int(spray).is_greater(answer)


func _hound_run(answer: bool) -> int:
	await _setup(300.0)
	var e: BloatHound = _spawn(&"bloat_hound", 460.0) as BloatHound
	var pressed: bool = false
	for i: int in 300:
		await get_tree().physics_frame
		if not is_instance_valid(e) or e.dead:
			break
		if answer:
			if not pressed and e.state == &"attack" and e.tell_mark.kind == &"gold" and absf(e.global_position.x - _hero.global_position.x) < 44.0:
				_press(&"parry")
				pressed = true
			elif pressed:
				_release(&"parry")
		else:
			if i % 2 == 0:
				_press(&"attack_a")
			else:
				_release(&"attack_a")
	_release(&"parry")
	_release(&"attack_a")
	await _wait(20)
	var lost: int = _hurt_total()
	after_test()
	before_test()
	return lost


# ------------------------------------------------------------------ Warded Pilgrim
## Frontal blows are blocked (no damage); a blow from behind lands.
func test_pilgrim_ward_blocks_front_not_back() -> void:
	await _setup(300.0)
	var e: WardedPilgrim = _spawn(&"warded_pilgrim", 360.0) as WardedPilgrim
	await _wait(30)
	var info: HitInfo = HitInfo.new()
	info.damage = 3
	info.attacker = _hero
	info.source_pos = e.global_position + Vector2(float(e.facing) * 30.0, -20.0)
	e.on_hit(info)
	assert_int(e.health.hp).is_equal(e.health.max_hp)
	assert_int(e.blocked_hits).is_equal(1)
	_hero.position = e.global_position + Vector2(float(-e.facing) * 30.0, 0.0)
	info.source_pos = e.global_position + Vector2(float(-e.facing) * 30.0, -20.0)
	e.on_hit(info)
	assert_int(e.health.hp).is_equal(e.health.max_hp - 3)


## The shove shows a red tell >= 15 ticks.
func test_pilgrim_shove_tell_is_red() -> void:
	await _setup(300.0)
	var e: WardedPilgrim = _spawn(&"warded_pilgrim", 380.0) as WardedPilgrim
	var tell: int = 0
	for i: int in 300:
		await get_tree().physics_frame
		if e.state == &"tell" and e.tell_mark.is_up():
			tell += 1
			assert_str(String(e.tell_mark.kind)).is_equal("red")
		if e.state == &"attack":
			break
	assert_int(tell).is_greater_equal(15)


## The answer: grapple the ward (bot aims the hook at it), it is yanked and he is stunned; then hit him. Spray: mash attack only.
func test_pilgrim_bot_grapple_and_spray() -> void:
	var answer: Dictionary = await _bot_run(&"warded_pilgrim", 470.0, _pilgrim_answer)
	var spray: Dictionary = await _bot_run(&"warded_pilgrim", 470.0, func(e: IchorEnemy, t: int) -> void: _mash(e, t))
	_report(&"warded_pilgrim", spray, answer)
	assert_bool(answer["killed"]).is_true()
	assert_bool(spray["killed"]).is_false()
	assert_int(spray["lost"]).is_greater(answer["lost"])


func _pilgrim_answer(e: IchorEnemy, t: int) -> void:
	var p: WardedPilgrim = e as WardedPilgrim
	if p.ward_up:
		_release(&"attack_a")
		if _hero.grapple.phase == Grapple.PHASE_NONE and t % 4 == 0:
			_hero.grapple.aim_point = p.hook.global_position
			_hero.input.mouse_override = p.hook.global_position
			_press(&"grapple")
		else:
			_release(&"grapple")
	else:
		_release(&"grapple")
		if _hero.state == &"grapple":
			_press(&"jump")  # let go of the rope once there
		else:
			_release(&"jump")
		_mash(e, t)


# ------------------------------------------------------------------ Gullet Miner
## The spit: a red tell >= 15 ticks, then a glob; a glob that lands leaves a puddle.
func test_miner_spits_red_and_leaves_puddles() -> void:
	await _setup(300.0)
	var e: GulletMiner = _spawn(&"gullet_miner", 480.0) as GulletMiner
	var tell: int = 0
	var puddles: int = 0
	for i: int in 260:
		await get_tree().physics_frame
		if e.state == &"tell" and e.tell_mark.is_up():
			tell += 1
			assert_str(String(e.tell_mark.kind)).is_equal("red")
		puddles = maxi(puddles, get_tree().get_nodes_in_group(&"acid_puddles").size())
		_hero.position.x = 300.0 + float((i / 40) % 2) * 40.0  # he steps aside now and then so some globs land
	assert_int(tell).is_greater_equal(15)
	assert_int(e.globs_spat).is_greater_equal(1)
	assert_int(puddles).is_greater_equal(1)


## The answer: grapple its lamp (or walk in) and hit it. Spray: stand and mash.
func test_miner_bot_close_in_and_spray() -> void:
	var answer: Dictionary = await _bot_run(&"gullet_miner", 500.0, _miner_answer)
	var spray: Dictionary = await _bot_run(&"gullet_miner", 500.0, func(e: IchorEnemy, t: int) -> void: _mash(e, t))
	_report(&"gullet_miner", spray, answer)
	assert_bool(answer["killed"]).is_true()
	assert_int(spray["lost"]).is_greater(answer["lost"])


func _miner_answer(e: IchorEnemy, t: int) -> void:
	var m: GulletMiner = e as GulletMiner
	var d: float = absf(m.global_position.x - _hero.global_position.x)
	if d > 70.0:
		_release(&"attack_a")
		if _hero.grapple.phase == Grapple.PHASE_NONE and _hero.state != &"grapple" and t % 6 == 0:
			_hero.grapple.aim_point = m.hook.global_position
			_hero.input.mouse_override = m.hook.global_position
			_press(&"grapple")
		else:
			_release(&"grapple")
		_release(&"move_left")
		_release(&"move_right")
		_press(&"move_right" if m.global_position.x > _hero.global_position.x else &"move_left")
	else:
		_release(&"grapple")
		_release(&"move_left")
		_release(&"move_right")
		if _hero.state == &"grapple":
			_press(&"jump")
		else:
			_release(&"jump")
		_mash(e, t)


# ------------------------------------------------------------------ Gilt Duelist
## Three gold thrusts in a string, each tell >= 15 ticks.
func test_duelist_string_is_three_gold_thrusts() -> void:
	await _setup(300.0)
	var e: GiltDuelist = _spawn(&"gilt_duelist", 400.0) as GiltDuelist
	var seen: Dictionary = {}
	for i: int in 300:
		await get_tree().physics_frame
		if e.state == &"tell" and e.tell_mark.is_up():
			seen[e.atk_id] = int(seen.get(e.atk_id, 0)) + 1
			assert_str(String(e.tell_mark.kind)).is_equal("gold")
		if seen.has(&"thrust3") and e.state == &"recover":
			break
	for k: StringName in [&"thrust1", &"thrust2", &"thrust3"]:
		assert_int(int(seen.get(k, 0))).is_greater_equal(15)


## Guarded blows: a frontal blow does 25 % (or is blocked), three of them bring the red riposte.
func test_duelist_guard_then_red_riposte() -> void:
	await _setup(300.0)
	var e: GiltDuelist = _spawn(&"gilt_duelist", 340.0) as GiltDuelist
	e.cooldown_f = 400
	await _wait(30)
	for i: int in 3:
		var info: HitInfo = HitInfo.new()
		info.damage = 4
		info.attacker = _hero
		info.source_pos = _hero.global_position
		e.on_hit(info)
	assert_int(e.health.hp).is_equal(e.health.max_hp - 3)
	var red: bool = false
	for i: int in 60:
		await get_tree().physics_frame
		if e.atk_id == &"riposte" and e.tell_mark.kind == &"red":
			red = true
			break
	assert_bool(red).is_true()


## The answer: parry each gold thrust (the bot presses F six ticks before the blade lands), then hit it while it reels.
func test_duelist_bot_parry_and_spray() -> void:
	var answer: Dictionary = await _bot_run(&"gilt_duelist", 420.0, _duelist_answer)
	var spray: Dictionary = await _bot_run(&"gilt_duelist", 420.0, func(e: IchorEnemy, t: int) -> void: _mash(e, t))
	_report(&"gilt_duelist", spray, answer)
	assert_bool(answer["killed"]).is_true()
	assert_int(spray["lost"]).is_greater(answer["lost"])


func _duelist_answer(e: IchorEnemy, t: int) -> void:
	var dl: GiltDuelist = e as GiltDuelist
	if dl.state == &"stagger":
		_release(&"parry")
		_mash(e, t)
		return
	_release(&"attack_a")
	if dl.state == &"tell" and dl.tell_mark.kind == &"gold":
		var left: int = maxi(int(dl.atk.get("tell_f", 15)), 15) - dl.state_f
		if left == 6:
			_hero.input.mouse_override = dl.global_position + Vector2(0.0, -24.0)
			_press(&"parry")
			return
	_release(&"parry")


# ------------------------------------------------------------------ Mote Swarm
## Six moths; each dart shows a red tell >= 12 ticks (the swarm's minimum) before it flies.
func test_swarm_darts_with_red_tells() -> void:
	await _setup(400.0)
	_spawn(&"mote_swarm", 460.0)
	await _wait(2)
	var moths: Array[MoteMoth] = []
	for n: Node in get_tree().get_nodes_in_group(&"enemies"):
		if n is MoteMoth:
			moths.append(n as MoteMoth)
	assert_int(moths.size()).is_equal(6)
	var tell: Dictionary = {}
	var darted: int = 0
	for i: int in 300:
		await get_tree().physics_frame
		for m: MoteMoth in moths:
			if is_instance_valid(m) and m.state == &"tell":
				tell[m] = int(tell.get(m, 0)) + 1
				assert_str(String(m.tell_mark.kind)).is_equal("red")
	for m: MoteMoth in moths:
		darted += m.darts
		if m.darts > 0:
			assert_int(int(tell.get(m, 0))).is_greater_equal(12)
	assert_int(darted).is_greater(0)


## The answer: sweep, turning to the nearest moth as you swing. Spray: swing one way only.
func test_swarm_bot_sweep_and_spray() -> void:
	var answer: Dictionary = await _bot_run(&"mote_swarm", 460.0, _swarm_answer, 900, 400.0)
	var spray: Dictionary = await _bot_run(&"mote_swarm", 460.0, func(e: IchorEnemy, t: int) -> void:
		_hero.input.mouse_override = _hero.global_position + Vector2(200.0, -24.0)
		if t % 2 == 0:
			_press(&"attack_a")
		else:
			_release(&"attack_a"), 900, 400.0)
	_report(&"mote_swarm", spray, answer)
	assert_bool(answer["killed"]).is_true()
	assert_int(spray["lost"]).is_greater(answer["lost"])


func _swarm_answer(e: IchorEnemy, t: int) -> void:
	# step toward the nearest moth when it is out of reach, swing at it when it is in reach
	var dx: float = e.global_position.x - _hero.global_position.x
	_release(&"move_left")
	_release(&"move_right")
	if absf(dx) > 36.0:
		_press(&"move_right" if dx > 0.0 else &"move_left")
	if e.global_position.y < _hero.global_position.y - 52.0 and _hero.is_on_floor() and t % 30 == 0:
		_press(&"jump")
	else:
		_release(&"jump")
	_mash(e, t)


# ------------------------------------------------------------------ Lens Warden
## The aim: a red tell >= 15 ticks (the aim line), then the beam; the mantlet blocks frontal blows while it crouches.
func test_warden_aims_red_and_mantlet_blocks() -> void:
	await _setup(300.0)
	var e: LensWarden = _spawn(&"lens_warden", 500.0) as LensWarden
	var tell: int = 0
	for i: int in 200:
		await get_tree().physics_frame
		if e.state == &"tell":
			tell += 1
			assert_str(String(e.tell_mark.kind)).is_equal("red")
		if e.beams > 0:
			break
	assert_int(tell).is_greater_equal(15)
	assert_int(e.beams).is_equal(1)
	assert_int(e.beam_hits).is_equal(1)  # he stood in the line
	for i: int in 80:
		await get_tree().physics_frame
		if e.state == &"idle":
			break
	var info: HitInfo = HitInfo.new()
	info.damage = 3
	info.attacker = _hero
	info.source_pos = _hero.global_position
	e.on_hit(info)
	assert_int(e.health.hp).is_equal(e.health.max_hp)


func test_warden_bot_flank_and_spray() -> void:
	var answer: Dictionary = await _bot_run(&"lens_warden", 470.0, _warden_answer)
	var spray: Dictionary = await _bot_run(&"lens_warden", 470.0, func(e: IchorEnemy, t: int) -> void:
		_release(&"move_left")
		_release(&"move_right")
		if absf(e.global_position.x - _hero.global_position.x) > 40.0:
			_press(&"move_right")
		_mash(e, t))
	_report(&"lens_warden", spray, answer)
	assert_bool(answer["killed"]).is_true()
	assert_int(spray["lost"]).is_greater(answer["lost"])


## Get behind it: walk up, jump the mantlet, hit its open side.
func _warden_answer(e: IchorEnemy, t: int) -> void:
	var dx: float = e.global_position.x - _hero.global_position.x
	_release(&"move_left")
	_release(&"move_right")
	if dx > -14.0:
		_press(&"move_right")
		if dx < 60.0 and _hero.is_on_floor() and t % 4 == 0:
			_press(&"jump")
		else:
			_release(&"jump")
		_release(&"attack_a")
	else:
		_release(&"jump")
		_mash(e, t)


# ------------------------------------------------------------------ Ox-Carrier
## The front is armour (a "tink", nothing or 10 %); the back takes x2; the slam has a red tell >= 15 ticks.
func test_ox_front_armour_back_weak_red_slam() -> void:
	await _setup(300.0)
	var e: OxCarrier = _spawn(&"ox_carrier", 380.0) as OxCarrier
	await _wait(30)
	var info: HitInfo = HitInfo.new()
	info.damage = 4
	info.attacker = _hero
	info.source_pos = _hero.global_position
	e.on_hit(info)
	assert_int(e.health.hp).is_equal(e.health.max_hp)
	_hero.position = e.global_position + Vector2(float(-e.facing) * 60.0, 0.0)
	e.on_hit(info)
	assert_int(e.health.hp).is_equal(e.health.max_hp - 8)
	_hero.position = e.global_position + Vector2(float(e.facing) * 50.0, 0.0)
	var tell: int = 0
	for i: int in 300:
		await get_tree().physics_frame
		if e.state == &"tell":
			tell += 1
			assert_str(String(e.tell_mark.kind)).is_equal("red")
		if e.slams > 0:
			break
	assert_int(tell).is_greater_equal(15)


func test_ox_bot_dash_behind_and_spray() -> void:
	var answer: Dictionary = await _bot_run(&"ox_carrier", 460.0, _ox_answer, 1500)
	var spray: Dictionary = await _bot_run(&"ox_carrier", 460.0, func(e: IchorEnemy, t: int) -> void: _mash(e, t), 1500)
	_report(&"ox_carrier", spray, answer)
	assert_bool(answer["killed"]).is_true()
	assert_int(spray["lost"]).is_greater(answer["lost"])


## Dash through it while it rears (or just walk round when it is far), then hit its back until it turns.
func _ox_answer(e: IchorEnemy, t: int) -> void:
	var dx: float = e.global_position.x - _hero.global_position.x
	var behind: bool = signf(-dx) != float(e.facing)  # he is on the side it is NOT facing
	_release(&"move_left")
	_release(&"move_right")
	_release(&"dash")
	if behind and absf(dx) < 50.0:
		_mash(e, t)
		return
	_release(&"attack_a")
	if absf(dx) > 70.0 or behind:
		_press(&"move_right" if dx > 0.0 else &"move_left")
		return
	if e.state == &"tell" or e.state == &"idle" or e.state == &"move":
		_press(&"move_right" if dx > 0.0 else &"move_left")
		if t % 3 == 0:
			_press(&"dash")


# ------------------------------------------------------------------ statuses (picks 19-22) and the drop
## Burn and bleed tick through the enemy's Health (StatusEffects marks); slow halves its speed; stun staggers it (cancels a tell);
## the Ox-Carrier's slam is not cancelled by a stun. A kill pays its Ichor (EnemyIchor) and emits Events.enemy_died.
func test_statuses_work_on_enemies() -> void:
	await _setup(300.0)
	var e: GiltDuelist = _spawn(&"gilt_duelist", 600.0) as GiltDuelist
	await _wait(30)
	var hp0: int = e.health.hp
	assert_object(StatusEffects.apply(e, &"burning", &"ferrum", 1)).is_not_null()
	assert_object(StatusEffects.apply(e, &"bleeding", &"ferrum", 1)).is_not_null()
	await _wait(60)
	assert_int(e.health.hp).is_less(hp0)
	assert_bool(&"burning" in e.statuses_now()).is_true()
	e.apply_status(&"slow", 120)
	assert_float(e.speed()).is_equal_approx(e.speed_px_s * 0.5, 0.01)
	assert_bool(&"slow" in e.statuses_now()).is_true()
	e.begin_attack(&"thrust1")
	e.apply_status(&"stun", 40)
	assert_str(String(e.state)).is_equal("stagger")
	assert_bool(e.tell_mark.is_up()).is_false()
	var ox: OxCarrier = _spawn(&"ox_carrier", 900.0) as OxCarrier
	await _wait(30)
	ox.begin_attack(&"slam")
	ox.apply_status(&"stun", 40)
	assert_str(String(ox.state)).is_equal("tell")


func test_kill_pays_ichor() -> void:
	await _setup(300.0)
	var before: int = Inventory.ichor()
	var e: IchorEnemy = _spawn(&"gullet_miner", 340.0)
	await _wait(30)
	e.health.hp = 1
	var info: HitInfo = HitInfo.new()
	info.damage = 5
	info.attacker = _hero
	info.source_pos = _hero.global_position
	e.on_hit(info)
	await _wait(40)
	assert_int(_died.size()).is_equal(1)
	assert_int(int(_died[0]["ichor"])).is_equal(3)
	assert_int(Inventory.ichor() - before).is_equal(3)


# ------------------------------------------------------------------ Hollow Acolyte
## It wards its nearest ally: every blow on the ward is blocked; killing the acolyte drops the ward at once.
func test_acolyte_wards_and_its_death_drops_the_ward() -> void:
	await _setup(300.0)
	var m: IchorEnemy = _spawn(&"gullet_miner", 420.0)
	var a: HollowAcolyte = _spawn(&"hollow_acolyte", 520.0) as HollowAcolyte
	for i: int in 80:
		await get_tree().physics_frame
		if a.wards_cast > 0:
			break
	assert_int(a.wards_cast).is_greater(0)
	assert_int(m.shield_f).is_greater(0)
	var info: HitInfo = HitInfo.new()
	info.damage = 3
	info.attacker = _hero
	info.source_pos = _hero.global_position
	m.on_hit(info)
	assert_int(m.health.hp).is_equal(m.health.max_hp)
	a.health.hp = 1
	a.on_hit(info)
	await _wait(2)
	assert_int(m.shield_f).is_equal(0)
	m.on_hit(info)
	assert_int(m.health.hp).is_equal(m.health.max_hp - 3)


## The answer: run past the warded miner, kill the acolyte first, then the miner. Spray: mash the nearest (the warded miner).
func test_acolyte_bot_priority_and_spray() -> void:
	var answer: Dictionary = await _bot_run(&"gullet_miner", 430.0, _acolyte_answer, 1200)
	var spray: Dictionary = await _bot_run(&"gullet_miner", 430.0, _acolyte_spray, 1200)
	_report(&"hollow_acolyte (+ a gullet miner)", spray, answer)
	assert_bool(answer["killed"]).is_true()
	assert_int(spray["lost"]).is_greater(answer["lost"])


var _aco_spawned: bool = false


func _acolyte_first() -> IchorEnemy:
	for n: Node in get_tree().get_nodes_in_group(&"enemies"):
		if n is HollowAcolyte and not (n as IchorEnemy).dead:
			return n as IchorEnemy
	return null


func _ensure_acolyte(t: int) -> void:
	if t == 1:
		_hall.call("spawn_enemy", &"hollow_acolyte", 560.0)


func _acolyte_answer(e: IchorEnemy, t: int) -> void:
	_ensure_acolyte(t)
	var target: IchorEnemy = _acolyte_first()
	if target == null:
		target = e
	var dx: float = target.global_position.x - _hero.global_position.x
	_release(&"move_left")
	_release(&"move_right")
	_release(&"dash")
	if absf(dx) > 30.0:
		_release(&"attack_a")
		_press(&"move_right" if dx > 0.0 else &"move_left")
		if t % 20 == 0:
			_press(&"dash")  # through the miner
		if _hero.is_on_floor() and t % 24 == 0:
			_press(&"jump")
		else:
			_release(&"jump")
	else:
		_release(&"jump")
		_mash(target, t)


## Spray: stand where he is and hold attack at the nearest (the warded miner keeps spitting at him).
func _acolyte_spray(e: IchorEnemy, t: int) -> void:
	_ensure_acolyte(t)
	_mash(e, t)


## Run 36 P0: the pinned rows back ON once the suite ends (after_test is also called mid-test by some cases, so it never unpins).
func after() -> void:
	F2Tunables.set_value(R35Combat.FAIR_ROW, true)
