extends GdUnitTestSuite
## Run 54 lane E, part 1 (GG live 28 Nov 17:48: "more parriable at times"; docs/goal54/ENEMY_ATTACKS.md, RULES_E E1): F2 WORLD > R54 ENEMY ATTACKS.
##   * ON: every 2nd use of the heavy attack of the Frozen Pilgrim (shove), the Glacier Tortoise (snap), the Votive Ram (charge), the Trooper (lunge)
##     and the Mule (slam) is GOLD for the whole tell and the blow (HitInfo.parryable); the 1st, 3rd ... stay red; never random;
##   * the gold use is the red one tick for tick: the same tell / active / recover ticks, damage, rect, knock (nobody parrying = Run 53);
##   * a real perfect parry (F pressed on the tell, the blow lands 1-10 ticks later) of the gold snap staggers the tortoise 100 ticks and it is OPEN:
##     the shell does not turn a front blow, every blow x3; the same press on a red snap is no parry (the blow lands);
##   * OFF (the default) = Run 53: every use red, the attack data untouched, no count kept.

const FLOOR_Y: float = MoveKit.FLOOR_Y
const KINDS: Array[Array] = [  ## [scene, attack, R54Scope place]
	["res://game/enemies/snow/frozen_pilgrim.tscn", &"shove", 1],
	["res://game/enemies/snow/glacier_tortoise.tscn", &"snap", 1],
	["res://game/enemies/snow/votive_ram.tscn", &"charge", 1],
	["res://game/enemies/wasteland/trooper.tscn", &"lunge", 2],
	["res://game/enemies/wasteland/mule.tscn", &"slam", 2],
]

var _hero: Hero = null
var _made: Array[Node] = []


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.register_r54()
	F2Tunables.register_r55()  # Run 55 lead (Build 1, 02:06): this suite proves the older behaviour (its OFF side is a whole system: kept); the R55 rows, ON by default since Build 1, are pinned OFF here; tests/r55_* are their proof
	for r55_id: StringName in [&"r55_attack_sets", &"r55_enemy_anim", &"r55_new_enemies", &"r55_world_art", &"r55_begin"]:
		F2Tunables.set_value(r55_id, false)
	HeroHud.enabled = false
	SnowEnemies.busy_until = 0
	R54Scope.force = -1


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


## The attack data without the two keys a gold beat sets.
func _bare(a: Dictionary) -> Dictionary:
	var d: Dictionary = a.duplicate()
	d.erase("tell")
	d.erase("r54_gold")
	return d


func test_on_every_second_heavy_is_gold_and_the_ticks_are_the_red_ones() -> void:
	F2Tunables.set_value(F2Tunables.R54_ENEMIES, true)
	var x: float = 200.0
	for k: Array in KINDS:
		R54Scope.force = int(k[2])
		var e: IchorEnemy = _place(String(k[0]), x)
		x += 400.0
		await _wait(3)
		assert_bool(is_instance_valid(e) and not e.is_queued_for_deletion()).override_failure_message("%s stands" % k[0]).is_true()
		var id: StringName = k[1] as StringName
		var shipped: Dictionary = e.attack_data(id)
		assert_str(String(shipped.get("tell", "red"))).override_failure_message("%s %s ships red" % [e.enemy_id, id]).is_equal("red")
		var kinds: Array[String] = []
		for use: int in 4:
			e.begin_attack(id)
			kinds.append(String(e.atk.get("tell", "red")))
			assert_str(String(e.tell_kind_now())).override_failure_message("%s use %d: the tell mark is the atk's colour" % [e.enemy_id, use + 1]).is_equal(kinds[use])
			assert_bool(_bare(e.atk) == _bare(shipped)).override_failure_message("%s use %d: ticks, damage, rect, knock unchanged" % [e.enemy_id, use + 1]).is_true()
			e.interrupt()
			e.set_state(&"idle")
		assert_array(kinds).override_failure_message("%s: red, GOLD, red, GOLD" % e.enemy_id).is_equal(["red", "gold", "red", "gold"])
		assert_int(R54EnemyGold.uses_of(e, id)).is_equal(4)


func test_off_is_run_53_every_use_red_and_the_data_untouched() -> void:
	F2Tunables.set_value(F2Tunables.R54_ENEMIES, false)
	var x: float = 200.0
	for k: Array in KINDS:
		R54Scope.force = int(k[2])
		var e: IchorEnemy = _place(String(k[0]), x)
		x += 400.0
		await _wait(3)
		var id: StringName = k[1] as StringName
		for use: int in 4:
			e.begin_attack(id)
			assert_str(String(e.atk.get("tell", "red"))).override_failure_message("OFF: %s use %d is red" % [e.enemy_id, use + 1]).is_equal("red")
			assert_bool(e.atk == e.attack_data(id)).override_failure_message("OFF: the atk is the shipped data exactly").is_true()
			e.interrupt()
			e.set_state(&"idle")
		assert_bool(e.has_meta(R54EnemyGold.USES_META)).override_failure_message("OFF: no count kept").is_false()
	# the finale never: ON in place 4 is red too
	F2Tunables.set_value(F2Tunables.R54_ENEMIES, true)
	R54Scope.force = 4
	var f: IchorEnemy = _place(String(KINDS[1][0]), x)
	await _wait(3)
	for use: int in 2:
		f.begin_attack(&"snap")
		assert_str(String(f.atk.get("tell", "red"))).override_failure_message("the finale: never gold").is_equal("red")
		f.interrupt()
		f.set_state(&"idle")


## One snap of the tortoise at the hero standing in its reach (40 px in front); press_at = the tell tick F is pressed on (-1 never).
## Returns {hurt, tell_ticks, attack_ticks, parried, stagger_f, open, gold_ticks}.
func _snap(t: GlacierTortoise, press_at: int) -> Dictionary:
	_hero.global_position = Vector2(t.global_position.x + 40.0, FLOOR_Y)
	_hero.velocity = Vector2.ZERO
	_hero.facing = -1
	t.facing = 1
	var hp0: int = _hero.hp
	var p0: int = t.parried_count
	t.begin_attack(&"snap")
	var tell_n: int = 0
	var atk_n: int = 0
	var gold_n: int = 0
	for f: int in 80:
		if f == press_at:
			Input.action_press(&"parry")
		elif f == press_at + 1:
			Input.action_release(&"parry")
		if t.state == &"tell":
			tell_n += 1
			if t.tell_kind_now() == &"gold":
				gold_n += 1
		elif t.state == &"attack":
			atk_n += 1
		elif t.state != &"tell" and t.state != &"attack" and f > 2:
			break
		await _wait(1)
	Input.action_release(&"parry")
	var res: Dictionary = {"hurt": hp0 - _hero.hp, "tell_ticks": tell_n, "attack_ticks": atk_n, "parried": t.parried_count - p0,
		"stagger_f": t.stagger_f, "open": R54EnemyGold.is_open(t), "gold_ticks": gold_n, "state": t.state}
	return res


## Back to idle and the hero's hurt / guard all over before the next snap.
func _reset(t: GlacierTortoise) -> void:
	for _i: int in 240:
		if t.state == &"idle" or t.state == &"move":
			break
		await _wait(1)
	t.cooldown_f = 100000
	t.set_state(&"idle")
	await _wait(70)
	_hero.hp = _hero.max_hp


func test_a_real_perfect_parry_of_the_gold_snap_staggers_it_100_ticks_and_opens_the_shell() -> void:
	F2Tunables.set_value(F2Tunables.R54_ENEMIES, true)
	R54Scope.force = 1
	var t: GlacierTortoise = _place("res://game/enemies/snow/glacier_tortoise.tscn", 300.0) as GlacierTortoise
	await _wait(4)
	t.cooldown_f = 100000
	_hero.hp = _hero.max_hp
	var tf: int = int(t.attack_data(&"snap").get("tell_f", 36))
	# use 1, red, nobody parrying: it lands
	var red: Dictionary = await _snap(t, -1)
	await _reset(t)
	# use 2, gold, nobody parrying: the same ticks, the same damage
	var gold: Dictionary = await _snap(t, -1)
	await _reset(t)
	assert_int(int(red["hurt"])).override_failure_message("the red snap lands: %s" % red).is_greater(0)
	assert_int(int(gold["hurt"])).override_failure_message("unparried, the gold snap costs what the red one does: %s vs %s" % [gold, red]).is_equal(int(red["hurt"]))
	assert_int(int(gold["tell_ticks"])).override_failure_message("the same tell ticks").is_equal(int(red["tell_ticks"]))
	assert_int(int(gold["attack_ticks"])).override_failure_message("the same active ticks").is_equal(int(red["attack_ticks"]))
	assert_int(int(gold["gold_ticks"])).override_failure_message("gold for the whole tell (%d ticks)" % int(gold["tell_ticks"])).is_equal(int(gold["tell_ticks"]))
	assert_int(int(red["gold_ticks"])).is_equal(0)
	# use 3, red, F pressed on the tell: no parry of a red blow, it lands
	var red_f: Dictionary = await _snap(t, tf - 4)
	await _reset(t)
	assert_int(int(red_f["parried"])).override_failure_message("a red snap is never parried: %s" % red_f).is_equal(0)
	assert_int(int(red_f["hurt"])).is_greater(0)
	# use 4, gold, F pressed 4 ticks before the blow: a perfect parry
	var hp_t: int = t.health.hp
	var par: Dictionary = await _snap(t, tf - 4)
	assert_int(int(par["parried"])).override_failure_message("the gold snap is parried: %s" % par).is_equal(1)
	assert_int(int(par["hurt"])).override_failure_message("a perfect parry costs nothing").is_equal(0)
	assert_str(String(t.state)).is_equal("stagger")
	assert_int(t.stagger_f).override_failure_message("the reward: staggered 100 ticks (RULES_E E1)").is_greater_equal(R54EnemyGold.STAGGER_F - 12)
	assert_bool(R54EnemyGold.is_open(t)).override_failure_message("and OPEN").is_true()
	# a blow from the FRONT (the shell's side) lands x3
	var info: HitInfo = HitInfo.new()
	info.attacker = _hero
	info.team = &"hero"
	info.damage = 1
	info.source_pos = _hero.global_position
	info.contact = t.global_position + Vector2(10.0, -14.0)
	t.hurtbox.receive(info)
	assert_int(hp_t - t.health.hp).override_failure_message("open: the shell does not turn it, x3").is_equal(3)


## A REAL perfect parry of the gold beat of each Snow / Wasteland kind (the 2nd use): the hero stands in the blow's reach, F is pressed 4 ticks
## before the blow would land (the ram: 4 ticks before its charge reaches him). Returns {parried, state, open, hurt}.
func _real_parry(path: String, id: StringName, place: int, hero_dx: float) -> Dictionary:
	R54Scope.force = place
	var e: IchorEnemy = _place(path, 300.0)
	await _wait(4)
	e.cooldown_f = 100000
	e.facing = 1
	e.begin_attack(id)  # use 1: red
	e.interrupt()
	e.set_state(&"idle")
	await _wait(2)
	_hero.global_position = Vector2(e.global_position.x + hero_dx, FLOOR_Y)
	_hero.velocity = Vector2.ZERO
	_hero.facing = -1
	_hero.hp = _hero.max_hp
	_hero.invulnerable = false
	var hp0: int = _hero.hp
	e.begin_attack(id)  # use 2: gold
	var gold: bool = e.tell_kind_now() == &"gold"
	var tf: int = maxi(int(e.atk.get("tell_f", 30)), e.min_tell())
	var pressed: bool = false
	for f: int in 160:
		var press: bool = false
		if not pressed:
			if id == &"charge":
				press = e.state == &"attack" and absf(e.global_position.x - _hero.global_position.x) <= 44.0
			else:
				press = e.state == &"tell" and e.state_f >= tf - 4
		if press:
			Input.action_press(&"parry")
			pressed = true
		elif pressed and Input.is_action_pressed(&"parry"):
			Input.action_release(&"parry")
		if e.parried_count > 0 or (e.state == &"recover"):
			break
		await _wait(1)
	Input.action_release(&"parry")
	return {"gold": gold, "parried": e.parried_count, "state": String(e.state), "open": R54EnemyGold.is_open(e), "hurt": hp0 - _hero.hp, "kind": String(e.enemy_id)}


func test_a_real_perfect_parry_lands_on_every_kinds_gold_beat() -> void:
	F2Tunables.set_value(F2Tunables.R54_ENEMIES, true)
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y), "crisp")
	var rows: Array = [
		["res://game/enemies/snow/frozen_pilgrim.tscn", &"shove", 1, 30.0],
		["res://game/enemies/snow/votive_ram.tscn", &"charge", 1, 70.0],
		["res://game/enemies/wasteland/trooper.tscn", &"lunge", 2, 30.0],
		["res://game/enemies/wasteland/mule.tscn", &"slam", 2, 40.0],
	]
	var out: Array = []
	for r: Array in rows:
		var res: Dictionary = await _real_parry(String(r[0]), r[1] as StringName, int(r[2]), float(r[3]))
		out.append(res)
		for n: Node in _made:
			if is_instance_valid(n):
				n.free()
		_made.clear()
		await _wait(70)
	for res: Dictionary in out:
		assert_bool(bool(res["gold"])).override_failure_message("%s: the 2nd use is gold: %s" % [res["kind"], res]).is_true()
		assert_int(int(res["parried"])).override_failure_message("%s: a perfect parry lands on the gold beat: %s" % [res["kind"], res]).is_equal(1)
		assert_bool(bool(res["open"])).override_failure_message("%s: staggered and open: %s" % [res["kind"], res]).is_true()
		assert_int(int(res["hurt"])).override_failure_message("%s: a perfect parry costs nothing: %s" % [res["kind"], res]).is_equal(0)
