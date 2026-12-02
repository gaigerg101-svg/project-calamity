extends GdUnitTestSuite
## Run 09 B session 4 (GG: "you should be able to attack in air while flying; movement still feels clunky when attacking and moving,
## especially while jumping or trying to fly"). GG's lock: no attack stops or slows him. Each case plays the same inputs twice, with and
## without one attack press, and compares vx / vy tick by tick: any difference the attack makes is the bug. Flying, the wings must keep
## lifting him through the attack. Numbers printed for the report (R9B6 lines).


var _hero: Hero
var _showcase_before: bool = true


func before_test() -> void:
	GameSettings.reset_store()
	F2Tunables.clear_for_test()
	Loadout.reset_to_defaults()
	Loadout.persist = false
	Inventory.reset_to_defaults()
	HeroHud.enabled = false
	_showcase_before = HeroCombat.showcase_only
	HeroCombat.showcase_only = false
	Hero.body_new()
	F2Tunables.set_value(&"hero_body_new", true)


func after_test() -> void:
	for a: StringName in InputSampler.ACTIONS:
		Input.action_release(a)
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	Loadout.reset_to_defaults()
	Inventory.reset_to_defaults()
	Loadout.persist = false
	GameSettings.reset_store()
	HeroCombat.showcase_only = _showcase_before
	HeroHud.enabled = true
	F2Tunables.end_test()


## One run: hold right from tick 2, jump at tick 5 (held until `jump_to`), attack_a pressed on `atk_at` for 2 ticks (-1 = none).
## Returns per tick [vx, vy, state, flying].
func _run(weapon: StringName, wings: bool, jump_to: int, atk_at: int, ticks: int = 70) -> Array:
	if wings:
		Loadout.test_mode = true
		Inventory.buy(&"seraph_wings")
		Inventory.equip(&"seraph_wings")
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	await get_tree().physics_frame
	_hero.combat.set_slot(&"a", weapon)
	await get_tree().physics_frame
	var out: Array = []
	for t: int in ticks:
		if t == 2:
			Input.action_press(&"move_right")
		if t == 5:
			Input.action_press(&"jump")
		if t == jump_to:
			Input.action_release(&"jump")
		if t == atk_at:
			Input.action_press(&"attack_a")
		if t == atk_at + 2:
			Input.action_release(&"attack_a")
		await get_tree().physics_frame
		out.append([_hero.velocity.x, _hero.velocity.y, String(_hero.state), _hero.flying or _hero.is_gliding()])
	for a: StringName in InputSampler.ACTIONS:
		Input.action_release(a)
	MoveKit.drop(_hero)
	_hero = null
	Inventory.reset_to_defaults()
	Loadout.reset_to_defaults()
	await get_tree().physics_frame
	return out


## [ticks that differ, the worst |dvx|, the worst |dvy|, the attack ticks]
func _diff(base: Array, atk: Array) -> Array:
	var n: int = 0
	var wx: float = 0.0
	var wy: float = 0.0
	var at: int = 0
	for i: int in mini(base.size(), atk.size()):
		var b: Array = base[i] as Array
		var a: Array = atk[i] as Array
		if String(a[2]) == "attack":
			at += 1
		var dx: float = absf(float(a[0]) - float(b[0]))
		var dy: float = absf(float(a[1]) - float(b[1]))
		if dx > 0.5 or dy > 0.5:
			if n < 4:
				print("R9B6   tick %d: base vx %.1f vy %.1f %s | attack vx %.1f vy %.1f %s" % [i, float(b[0]), float(b[1]), b[2], float(a[0]), float(a[1]), a[2]])
			n += 1
			wx = maxf(wx, dx)
			wy = maxf(wy, dy)
	return [n, wx, wy, at]


func _case(label: String, weapon: StringName, wings: bool, jump_to: int, atk_at: int) -> Array:
	var base: Array = await _run(weapon, wings, jump_to, -1)
	var atk: Array = await _run(weapon, wings, jump_to, atk_at)
	var d: Array = _diff(base, atk)
	var vys: Array[int] = []
	for i: int in range(maxi(0, atk_at - 2), mini(atk.size(), atk_at + 16)):
		vys.append(roundi(float((atk[i] as Array)[1])))
	print("R9B6 %-24s attack ticks %2d, ticks that differ %2d, worst dvx %.1f, worst dvy %.1f; vy from the press: %s" % [label, int(d[3]), int(d[0]), float(d[1]), float(d[2]), str(vys)])
	return d


func test_an_air_attack_never_changes_his_speed() -> void:
	var cases: Array = [["jump + sword air hit", &"ferrum", false, 17, 14], ["jump + magic bolt", &"arcanum", false, 17, 14], ["jump + bow shot", &"sagitta", false, 17, 14]]
	var bad: Array[String] = []
	for c: Variant in cases:
		var a: Array = c as Array
		var d: Array = await _case(String(a[0]), a[1] as StringName, bool(a[2]), int(a[3]), int(a[4]))
		if int(d[3]) == 0:
			bad.append("%s: no attack ran" % a[0])
		elif int(d[0]) > 0:
			bad.append("%s: %d ticks differ (dvx %.1f, dvy %.1f)" % [a[0], int(d[0]), float(d[1]), float(d[2])])
	assert_array(bad).override_failure_message(str(bad)).is_empty()


func test_attacking_while_flying_keeps_the_wings_lifting_him() -> void:
	var bad: Array[String] = []
	for w: StringName in [&"ferrum", &"arcanum", &"sagitta"]:
		var label: String = "fly + %s" % w
		var base: Array = await _run(w, true, 200, -1, 90)
		var atk: Array = await _run(w, true, 200, 45, 90)
		var d: Array = _diff(base, atk)
		var fly_b: int = 0
		var fly_a: int = 0
		for i: int in atk.size():
			fly_b += 1 if bool((base[i] as Array)[3]) else 0
			fly_a += 1 if bool((atk[i] as Array)[3]) else 0
		var vys: Array[int] = []
		for i: int in range(43, 62):
			vys.append(roundi(float((atk[i] as Array)[1])))
		print("R9B6 %-24s attack ticks %2d, ticks that differ %2d, worst dvx %.1f, worst dvy %.1f; wing ticks %d vs %d without; vy from the press: %s" % [
			label, int(d[3]), int(d[0]), float(d[1]), float(d[2]), fly_a, fly_b, str(vys)])
		if int(d[3]) == 0:
			bad.append("%s: no attack ran" % label)
		elif int(d[0]) > 0 or fly_a != fly_b:
			bad.append("%s: %d ticks differ, wing ticks %d vs %d" % [label, int(d[0]), fly_a, fly_b])
	assert_array(bad).override_failure_message(str(bad)).is_empty()
