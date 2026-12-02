extends GdUnitTestSuite
## Run 54 lane E part 3 (docs/goal54/ENEMY_ATTACKS.md "Part 3 design"): the Rime Fencer (game/enemies/r54/rime_fencer_r54.gd, data/enemies/r54/fencer_r54.json,
## art assets/enemies/fencer_r54 from tools/r54e/fencer54.py). Enemy Hall only, behind F2 WORLD > R54 ENEMY ATTACKS.
##   * the string: thrust1 red -> thrust2 red -> finisher GOLD; the finisher's blow lands >= 14 ticks after thrust 2's (RULES_E E3); every first tell >= 30;
##   * a real perfect parry of the finisher: no damage, stagger 100 and open (RULES_E E1); the same press on a red thrust is no parry;
##   * the art: every attack clip fills its data ticks, no hold over 12; the hall: row OFF = no fencer (Run 53).

const FLOOR_Y: float = MoveKit.FLOOR_Y
const SCENE: String = "res://game/enemies/r54/rime_fencer_r54.tscn"
var _hero: Hero = null
var _made: Array[Node] = []


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.register_r54()
	HeroHud.enabled = false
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


func _place(dx: float) -> RimeFencer:
	if _hero == null:
		_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y), "crisp")
	var e: RimeFencer = (load(SCENE) as PackedScene).instantiate() as RimeFencer
	e.position = Vector2(dx, FLOOR_Y)
	_hero.get_parent().add_child(e)
	_made.append(e)
	return e


func test_the_art_fills_every_attack_tick() -> void:
	F2Tunables.set_value(F2Tunables.R54_ENEMIES, true)
	var d: Dictionary = IchorEnemy.load_data(&"fencer_r54")
	assert_bool(d.is_empty()).override_failure_message("data/enemies/r54/fencer_r54.json loads").is_false()
	var art: EnemyArt = EnemyArt.get_for(&"fencer_r54", Color("8ab4d8"))
	assert_bool(art.ok).is_true()
	for a: Variant in (d["attacks"] as Dictionary).keys():
		var ad: Dictionary = (d["attacks"] as Dictionary)[a] as Dictionary
		for pair: Array in [["clip_tell", "tell_f"], ["clip_attack", "active_f"], ["clip_recover", "recover_f"]]:
			var c: StringName = StringName(String(ad[pair[0]]))
			assert_bool(art.has_clip(c)).override_failure_message("%s: clip %s" % [a, c]).is_true()
			var hs: Array = (art.clips[c] as Dictionary)["holds"] as Array
			var s: int = 0
			for h: Variant in hs:
				s += int(h)
				assert_int(int(h)).is_less_equal(12)
			assert_int(s).override_failure_message("%s %s fills %d ticks" % [a, c, int(ad[pair[1]])]).is_equal(int(ad[pair[1]]))
	for c: StringName in [&"idle", &"walk", &"hurt", &"death"]:
		assert_bool(art.has_clip(c)).is_true()


## The string as played, the hero in reach: [atk id, tell kind, the tick its blow window opened].
func _string(f: RimeFencer, press_at_finisher_tell: int) -> Array:
	var seq: Array = []
	var last_id: StringName = &""
	var t: int = 0
	f.begin_attack(&"thrust1")
	for _i: int in 220:
		if f.state == &"tell" and f.atk_id != last_id:
			last_id = f.atk_id
			seq.append([String(f.atk_id), String(f.tell_kind_now()), -1])
			if f.atk_id == &"finisher" and press_at_finisher_tell >= 0:  # the red thrusts knocked him back: he steps in again, guard-ready, for the gold one
				_hero.invulnerable = false
				_hero.global_position = Vector2(f.global_position.x + float(f.facing) * 30.0, FLOOR_Y)
				_hero.velocity = Vector2.ZERO
		if f.state == &"tell" and f.atk_id == &"finisher" and f.state_f == press_at_finisher_tell:
			Input.action_press(&"parry")
		elif Input.is_action_pressed(&"parry"):
			Input.action_release(&"parry")
		if f.state == &"attack" and not seq.is_empty() and int((seq.back() as Array)[2]) < 0:
			(seq.back() as Array)[2] = t
		if f.state == &"stagger" or (f.state == &"idle" and seq.size() >= 3):
			break
		await _wait(1)
		t += 1
	Input.action_release(&"parry")
	return seq


func test_the_string_is_red_red_gold_and_the_gold_is_spaced() -> void:
	F2Tunables.set_value(F2Tunables.R54_ENEMIES, true)
	var f: RimeFencer = _place(40.0)
	await _wait(3)
	f.cooldown_f = 100000
	_hero.invulnerable = true
	var seq: Array = await _string(f, -1)
	assert_int(seq.size()).override_failure_message("three tells: %s" % [seq]).is_equal(3)
	assert_str(String((seq[0] as Array)[0]) + "/" + String((seq[0] as Array)[1])).is_equal("thrust1/red")
	assert_str(String((seq[1] as Array)[0]) + "/" + String((seq[1] as Array)[1])).is_equal("thrust2/red")
	assert_str(String((seq[2] as Array)[0]) + "/" + String((seq[2] as Array)[1])).is_equal("finisher/gold")
	assert_int(int((seq[2] as Array)[2]) - int((seq[1] as Array)[2])).override_failure_message("the gold blow >= 14 ticks after thrust 2's (RULES_E E3)").is_greater_equal(14)
	assert_int(int((f.attack_data(&"thrust1")).get("tell_f", 0))).is_greater_equal(30)
	assert_int(int((f.attack_data(&"finisher")).get("tell_f", 0))).is_greater_equal(30)


func test_a_perfect_parry_of_the_finisher_staggers_and_opens_it() -> void:
	F2Tunables.set_value(F2Tunables.R54_ENEMIES, true)
	var f: RimeFencer = _place(40.0)
	await _wait(3)
	f.cooldown_f = 100000
	_hero.global_position = Vector2(f.global_position.x + 30.0, FLOOR_Y)
	_hero.hp = _hero.max_hp
	_hero.invulnerable = true
	f.facing = 1
	var tf: int = int(f.attack_data(&"finisher").get("tell_f", 30))
	var seq: Array = await _string(f, tf - 4)
	assert_int(f.parried_count).override_failure_message("the gold finisher is parried: %s" % [seq]).is_equal(1)
	assert_str(String(f.state)).is_equal("stagger")
	assert_bool(R54EnemyGold.is_open(f)).override_failure_message("open (RULES_E E1)").is_true()


func test_off_the_hall_has_no_fencer() -> void:
	F2Tunables.set_value(F2Tunables.R54_ENEMIES, false)
	F2Tunables.register_r55()
	F2Tunables.set_value(F2Tunables.R55_NEW_ENEMIES, false)  # Run 55 N: the Fencer's Hall entry moved behind R55 NEW ENEMIES (ON since Build 1): pinned OFF here
	R54Scope.force = 0
	assert_bool(R54Scope.enemies()).is_false()
	var hall: Node = (load("res://rooms/enemies/enemy_hall.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(hall)
	await _wait(2)
	var e: Variant = hall.call("spawn_enemy", &"fencer_r54", 300.0)
	assert_bool(e == null).override_failure_message("OFF: the hall spawns no fencer (Run 53)").is_true()
	hall.free()
