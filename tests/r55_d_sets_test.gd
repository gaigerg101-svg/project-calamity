extends GdUnitTestSuite
## Run 55 lane D (docs/goal55/ATTACK_SETS.md; data/enemies/r55/sets.json; game/enemies/r55_attack_sets.gd): F2 WORLD > R55 ATTACK SETS.
##   * THE SLAB DRIVE (the Frozen Pilgrim's string): shove red (36), link 14, shove red (30), link 14, DRIVE gold = the shove's own 36 / 8 / 44,
##     tick for tick and blow for blow the Run 54 shove (nobody parrying: the same damage); a REAL perfect parry (F 4 ticks before the blow) of the
##     drive: no damage, staggered 100, open; the string breaks when he is out of reach;
##   * THE WASTELAND PAIR (Grenadier + Trooper): one tell at a time among the pair (the trooper waits while the grenadier holds the turn, 48 ticks
##     after its blow), its first lunge after the throw is GOLD, the next one (no throw between) red; alone the trooper keeps Run 54's red, GOLD;
##   * OFF = Run 54 exactly (every 2nd shove gold, no string, no turn); the finale never.

const FLOOR_Y: float = MoveKit.FLOOR_Y
const PILGRIM: String = "res://game/enemies/snow/frozen_pilgrim.tscn"
const TROOPER: String = "res://game/enemies/wasteland/trooper.tscn"
const GRENADIER: String = "res://game/enemies/wasteland/grenadier.tscn"

var _hero: Hero = null
var _made: Array[Node] = []


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.register_r54()
	F2Tunables.register_r55()
	HeroHud.enabled = false
	SnowEnemies.busy_until = 0
	R54Scope.force = -1
	R55Scope.force = -1
	R55AttackSets.clear()


func after_test() -> void:
	for a: StringName in InputSampler.ACTIONS:
		Input.action_release(a)
	for n: Node in _made:
		if is_instance_valid(n):
			n.free()
	_made.clear()
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	R54Scope.force = -1
	R55Scope.force = -1
	R55AttackSets.clear()
	SnowEnemies.busy_until = 0
	HeroHud.enabled = true
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for _i: int in n:
		await get_tree().physics_frame


func _place(path: String, dx: float) -> IchorEnemy:
	if _hero == null:
		_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y), "crisp")
	var e: IchorEnemy = (load(path) as PackedScene).instantiate() as IchorEnemy
	e.position = Vector2(dx, FLOOR_Y)
	_hero.get_parent().add_child(e)
	_made.append(e)
	return e


func _rows(on: bool, place: int) -> void:
	F2Tunables.set_value(F2Tunables.R54_ENEMIES, true)
	F2Tunables.set_value(F2Tunables.R55_ATTACK_SETS, on)
	R54Scope.force = place
	R55Scope.force = place


## Plays the enemy's attack from begin to idle, the hero standing hero_dx in front; F pressed press_before ticks before the step-`press_step` blow (-1 never).
## Returns {seq: ["tell:red:36", "attack:8", "recover:14", ...], hurt, parried}.
func _run(e: IchorEnemy, id: StringName, hero_dx: float, inv: bool, press_step: int = -1, press_before: int = 4) -> Dictionary:
	_hero.global_position = Vector2(e.global_position.x + hero_dx, FLOOR_Y)
	_hero.velocity = Vector2.ZERO
	_hero.facing = -1
	_hero.hp = _hero.max_hp
	_hero.invulnerable = inv
	var hp0: int = _hero.hp
	var p0: int = e.parried_count
	e.facing = 1
	e.begin_attack(id)
	var seq: Array[String] = []
	var cur: String = ""
	var n: int = 0
	var pressed: bool = false
	for f: int in 600:
		var st: String = String(e.state)
		var key: String = st
		if st == "tell":
			key = "tell:%s" % String(e.tell_kind_now())
		if key != cur:
			if cur != "":
				seq.append("%s:%d" % [cur, n])
			cur = key
			n = 0
		n += 1
		if press_step >= 0 and not pressed and e.state == &"tell" and R55AttackSets.step_now(e) == press_step and e.state_f >= maxi(int(e.atk.get("tell_f", 30)), e.min_tell()) - press_before:
			Input.action_press(&"parry")
			pressed = true
		elif pressed and Input.is_action_pressed(&"parry"):
			Input.action_release(&"parry")
		if st in ["idle", "move", "stagger"] and f > 2:
			break
		await _wait(1)
	Input.action_release(&"parry")
	return {"seq": seq, "hurt": hp0 - _hero.hp, "parried": e.parried_count - p0, "state": String(e.state)}


func test_on_the_slab_drive_is_red_red_gold_with_14_tick_links() -> void:
	_rows(true, 1)
	var e: IchorEnemy = _place(PILGRIM, 200.0)
	await _wait(4)
	assert_bool(is_instance_valid(e) and not e.is_queued_for_deletion()).override_failure_message("the pilgrim stands").is_true()
	e.cooldown_f = 100000
	var r: Dictionary = await _run(e, &"shove", 30.0, true)
	# _run samples once before the first tick and after every tick: the first tell reads n + 1, an unhurried blow's 8 active ticks read 7 (Run 54's own shove reads the same: the OFF check in the next test)
	var want: Array[String] = ["tell:red:37", "attack:7", "recover:14", "tell:red:30", "attack:7", "recover:14", "tell:gold:36", "attack:7", "recover:44"]
	assert_array(r["seq"] as Array).override_failure_message("the slab drive: %s" % [r]).is_equal(want)
	assert_int(int(e.get_meta(R55AttackSets.STEP_META, 0))).override_failure_message("the string is over: the next shove starts a new one").is_equal(0)


func test_the_gold_drive_is_the_run_54_shove_tick_for_tick_and_costs_the_same() -> void:
	# Run 54 (R55 OFF): the 2nd shove is gold; its ticks and damage are the red one's
	_rows(false, 1)
	var e54: IchorEnemy = _place(PILGRIM, 200.0)
	await _wait(4)
	e54.cooldown_f = 100000
	var red54: Dictionary = await _run(e54, &"shove", 30.0, false)
	e54.cooldown_f = 100000
	await _wait(70)
	var seq54: Array = red54["seq"] as Array
	assert_int(seq54.size()).override_failure_message("OFF: one red shove, no string: %s" % [red54]).is_equal(3)
	assert_str(String(seq54[0])).is_equal("tell:red:37")
	assert_str(String(seq54[2])).is_equal("recover:44")
	var shipped: Dictionary = e54.attack_data(&"shove").duplicate()
	shipped.erase("tell")
	e54.free()
	_made.clear()
	await _wait(2)
	# Run 55: the drive (the string's last step), nobody parrying
	_rows(true, 1)
	var e: IchorEnemy = _place(PILGRIM, 200.0)
	await _wait(4)
	e.cooldown_f = 100000
	e.set_meta(R55AttackSets.STEP_META, 2)
	e.begin_attack(&"shove")
	var bare: Dictionary = e.atk.duplicate()
	for k: String in ["tell", "r54_gold", "r55_set", "r55_string", "r55_step"]:
		bare.erase(k)
	assert_bool(bare == shipped).override_failure_message("the drive's numbers are the shove's: %s vs %s" % [bare, shipped]).is_true()
	assert_bool(R54EnemyGold.gold_now(e)).override_failure_message("the drive is a gold beat (Run 54's reward follows it)").is_true()
	e.interrupt()
	e.set_state(&"idle")
	e.set_meta(R55AttackSets.STEP_META, 2)
	var drive: Dictionary = await _run(e, &"shove", 30.0, false)
	var want: Array = ["tell:gold:37", String(seq54[1]), "recover:44"]  # the same ticks as Run 54's shove under the same blow (its hit-stop included)
	assert_array(drive["seq"] as Array).override_failure_message("the drive alone = Run 54's shove in gold: %s vs %s" % [drive, red54]).is_equal(want)
	assert_int(int(drive["hurt"])).override_failure_message("unparried, the drive costs what Run 54's shove does: %s vs %s" % [drive, red54]).is_equal(int(red54["hurt"]))
	assert_int(int(red54["hurt"])).is_greater(0)


func test_a_real_perfect_parry_of_the_drive_staggers_and_opens_it() -> void:
	_rows(true, 1)
	F2Tunables.set_value(F2Tunables.R54_ENEMIES, false)  # the set's own reward hunk (R54 row OFF)
	var e: IchorEnemy = _place(PILGRIM, 200.0)
	await _wait(4)
	e.cooldown_f = 100000
	var r: Dictionary = await _run(e, &"shove", 30.0, false, 2)
	assert_int(int(r["parried"])).override_failure_message("the gold drive is parried: %s" % [r]).is_equal(1)
	assert_str(String(e.state)).is_equal("stagger")
	assert_int(e.stagger_f).override_failure_message("staggered 100 (RULES_E E1)").is_greater_equal(R54EnemyGold.STAGGER_F - 12)
	assert_bool(R54EnemyGold.is_open(e)).override_failure_message("and open").is_true()
	assert_int(int(e.get_meta(R55AttackSets.STEP_META, 0))).override_failure_message("a parry ends the string").is_equal(0)
	var hp_e: int = e.health.hp
	var info: HitInfo = HitInfo.new()
	info.attacker = _hero
	info.team = &"hero"
	info.damage = 1
	info.source_pos = _hero.global_position
	info.contact = e.global_position + Vector2(10.0, -14.0)
	e.hurtbox.receive(info)
	assert_int(hp_e - e.health.hp).override_failure_message("open: the slab does not turn a front blow, x3").is_equal(3)


func test_the_string_breaks_when_he_is_out_of_reach() -> void:
	_rows(true, 1)
	var e: IchorEnemy = _place(PILGRIM, 200.0)
	await _wait(4)
	e.cooldown_f = 100000
	_hero.global_position = Vector2(e.global_position.x + 30.0, FLOOR_Y)
	_hero.invulnerable = true
	e.facing = 1
	e.begin_attack(&"shove")
	for _i: int in 50:  # through blow 1 into its link
		await _wait(1)
	_hero.global_position = Vector2(e.global_position.x + 260.0, FLOOR_Y)
	for _i: int in 40:
		if e.state == &"idle" or e.state == &"move":
			break
		await _wait(1)
	assert_bool(e.state == &"idle" or e.state == &"move").override_failure_message("out of reach: the string stops after its link (%s, step %d)" % [e.state, R55AttackSets.step_now(e)]).is_true()
	assert_int(int(e.get_meta(R55AttackSets.STEP_META, 0))).is_equal(0)


func test_the_wasteland_pair_takes_turns_and_the_lunge_after_the_throw_is_gold() -> void:
	_rows(true, 2)
	var g: IchorEnemy = _place(GRENADIER, 0.0)
	var t: IchorEnemy = _place(TROOPER, 220.0)
	await _wait(4)
	g.cooldown_f = 100000
	t.cooldown_f = 100000
	_hero.global_position = Vector2(300.0, FLOOR_Y)
	_hero.invulnerable = true
	g.facing = 1
	g.begin_attack(&"spit")
	assert_str(String(g.state)).is_equal("tell")
	var g_blow: int = Engine.get_physics_frames() + maxi(int(g.atk.get("tell_f", 32)), g.min_tell())
	t.begin_attack(&"lunge")
	assert_str(String(t.state)).override_failure_message("one tell at a time: the trooper waits while the grenadier holds the turn").is_not_equal("tell")
	var started: int = -1
	for _i: int in 200:
		await _wait(1)
		if t.state != &"tell":
			t.begin_attack(&"lunge")
		if t.state == &"tell":
			started = Engine.get_physics_frames()
			break
	assert_int(started).override_failure_message("the trooper gets its turn").is_greater(0)
	assert_int(started - g_blow).override_failure_message("after the throw's blow + 10 active + 48").is_greater_equal(10 + 48 - 1)
	assert_str(String(t.atk.get("tell", "red"))).override_failure_message("the lunge after the throw is GOLD").is_equal("gold")
	assert_bool(R54EnemyGold.gold_now(t)).is_true()
	# its next lunge with no throw between: red
	t.interrupt()
	t.set_state(&"idle")
	g.interrupt()
	g.set_state(&"idle")
	R55AttackSets.turns = {}
	t.begin_attack(&"lunge")
	assert_str(String(t.state)).is_equal("tell")
	assert_str(String(t.atk.get("tell", "red"))).override_failure_message("a lunge that follows no throw is red").is_equal("red")


func test_a_trooper_alone_keeps_run_54_red_gold() -> void:
	_rows(true, 2)
	var t: IchorEnemy = _place(TROOPER, 220.0)
	await _wait(4)
	t.cooldown_f = 100000
	var kinds: Array[String] = []
	for _u: int in 4:
		t.begin_attack(&"lunge")
		kinds.append(String(t.atk.get("tell", "red")))
		t.interrupt()
		t.set_state(&"idle")
	assert_array(kinds).override_failure_message("alone: red, GOLD, red, GOLD").is_equal(["red", "gold", "red", "gold"])


func test_off_is_run_54_and_the_finale_never() -> void:
	_rows(false, 1)
	var e: IchorEnemy = _place(PILGRIM, 200.0)
	await _wait(4)
	e.cooldown_f = 100000
	var kinds: Array[String] = []
	for _u: int in 4:
		e.begin_attack(&"shove")
		kinds.append(String(e.atk.get("tell", "red")))
		assert_bool(e.atk.has("r55_set")).override_failure_message("OFF: no set").is_false()
		assert_int(int(e.atk.get("recover_f", 0))).is_equal(int(e.attack_data(&"shove").get("recover_f", 0)))
		e.interrupt()
		e.set_state(&"idle")
	assert_array(kinds).override_failure_message("OFF: Run 54's red, GOLD, red, GOLD").is_equal(["red", "gold", "red", "gold"])
	assert_bool(e.has_meta(R55AttackSets.STEP_META)).override_failure_message("OFF: no string kept").is_false()
	# the finale: ON, no set
	_rows(true, 4)
	e.begin_attack(&"shove")
	assert_bool(e.atk.has("r55_set")).override_failure_message("the finale: never a set").is_false()
	e.interrupt()


func test_the_tortoise_double_snap_is_red_then_gold_and_the_gold_is_parried() -> void:
	_rows(true, 1)
	F2Tunables.set_value(F2Tunables.R54_ENEMIES, false)
	var t: IchorEnemy = _place("res://game/enemies/snow/glacier_tortoise.tscn", 200.0)
	await _wait(4)
	assert_bool(is_instance_valid(t) and not t.is_queued_for_deletion()).override_failure_message("the tortoise stands").is_true()
	t.cooldown_f = 100000
	var r: Dictionary = await _run(t, &"snap", 40.0, true)
	var want: Array[String] = ["tell:red:37", "attack:11", "recover:16", "tell:gold:36", "attack:11", "recover:60"]
	assert_array(r["seq"] as Array).override_failure_message("the double snap: %s" % [r]).is_equal(want)
	t.cooldown_f = 100000
	t.set_state(&"idle")
	await _wait(70)
	var p: Dictionary = await _run(t, &"snap", 40.0, false, 1)
	assert_int(int(p["parried"])).override_failure_message("the gold snap is parried for real: %s" % [p]).is_equal(1)
	assert_int(int(p["hurt"])).override_failure_message("the first (red) snap reached him, the parried gold one did not: %s" % [p]).is_less_equal(1)
	assert_bool(R54EnemyGold.is_open(t)).override_failure_message("open after the parried snap").is_true()


func test_the_bell_peals_one_one_double() -> void:
	_rows(true, 1)
	var b: IchorEnemy = _place("res://game/enemies/snow/prayer_bell.tscn", 200.0)
	await _wait(4)
	assert_bool(is_instance_valid(b) and not b.is_queued_for_deletion()).override_failure_message("the bell stands").is_true()
	b.cooldown_f = 100000
	var nexts: Array[bool] = []
	for _u: int in 6:
		b.begin_attack(&"toll")
		nexts.append(bool(b.atk.get("r55_next", false)))
		assert_str(String(b.atk.get("tell", "red"))).override_failure_message("a toll is never gold").is_equal("red")
		b.interrupt()
		b.set_state(&"idle")
	assert_array(nexts).override_failure_message("toll, toll, DOUBLE, toll, toll, DOUBLE").is_equal([false, false, true, false, false, true])
	b.set_meta(R55AttackSets.USES_META, {"toll": 2})  # the next is the 3rd: the double
	var r: Dictionary = await _run(b, &"toll", 60.0, true)
	assert_array(r["seq"] as Array).override_failure_message("the double toll: %s" % [r]).is_equal(["tell:red:37", "attack:7", "recover:14", "tell:red:36", "attack:7", "recover:30"])


func test_the_drive_closes_in_on_a_hero_the_first_push_drove_back() -> void:
	_rows(true, 1)
	var e: IchorEnemy = _place(PILGRIM, 200.0)
	await _wait(4)
	e.cooldown_f = 100000
	_hero.global_position = Vector2(e.global_position.x - 30.0, FLOOR_Y)
	_hero.invulnerable = true
	e.facing = -1
	e.begin_attack(&"shove")
	var x_mid: float = 0.0
	for _i: int in 200:
		await _wait(1)
		if R55AttackSets.step_now(e) == 1 and e.state == &"tell" and e.state_f == 2:
			x_mid = e.global_position.x
			_hero.global_position = Vector2(e.global_position.x - 95.0, FLOOR_Y)  # knocked back out of the shove's reach
		if R55AttackSets.step_now(e) == 2 and e.state == &"attack":
			break
	var gap: float = absf(e.global_position.x - _hero.global_position.x)
	assert_float(gap).override_failure_message("the drive closed in to its reach (gap %.0f px)" % gap).is_less_equal(44.0)
	var moved_mid: float = absf(e.global_position.x - x_mid)
	assert_float(moved_mid).override_failure_message("it slid forward during the drive's tell (%.0f px)" % moved_mid).is_greater(20.0)


func test_r7_a_trials_kinds_first_tell_is_30_and_later_ones_keep_their_pace() -> void:
	_rows(true, 0)
	var rows: Array = [["res://game/enemies/ichor_thrall/ichor_thrall.tscn", &"swing", 26], ["res://game/enemies/gullet_miner/gullet_miner.tscn", &"spit", 22]]
	var x: float = 200.0
	for r: Array in rows:
		var e: IchorEnemy = _place(String(r[0]), x)
		x += 300.0
		await _wait(3)
		e.cooldown_f = 100000
		e.begin_attack(r[1] as StringName)
		assert_int(int(e.atk.get("tell_f", 0))).override_failure_message("%s: the first meeting tells 30" % e.enemy_id).is_equal(30)
		e.interrupt()
		e.set_state(&"idle")
		e.begin_attack(r[1] as StringName)
		assert_int(int(e.atk.get("tell_f", 0))).override_failure_message("%s: later uses keep %d" % [e.enemy_id, int(r[2])]).is_equal(int(r[2]))
		e.interrupt()
		e.set_state(&"idle")
	_rows(false, 0)
	var off: IchorEnemy = _place(String(rows[0][0]), x)
	await _wait(3)
	off.cooldown_f = 100000
	off.begin_attack(&"swing")
	assert_int(int(off.atk.get("tell_f", 0))).override_failure_message("OFF: Run 54's 26").is_equal(26)
