extends GdUnitTestSuite
## Run 09 A s2: the ranger accessories work through the bow code (HeroCombat._quick_draw / arrow_pierce):
## Quick-Draw Cord (gear.json stat draw_speed_mult 1.25) shortens the draw, so the arrow leaves earlier than tick 7;
## Rope-Maker's Fletching (stat pierce 1) lets every arrow pass through one more enemy.
## Run 11 D (GG's answer 1): both are now bow skill nodes (QUICK DRAW, FLETCHING in data/skill_nodes.json, the same stats through
## Inventory.stat); the accessory rows stay as hidden data. The effect tests own the node instead of wearing the item.

const LAB: String = "res://rooms/combat/combat_lab.tscn"
const FLOOR_Y: float = 320.0

var _lab: Node
var _hero: Hero


func before_test() -> void:
	F2Tunables.clear_for_test()
	Inventory.reset_to_defaults()
	SkillNodes.reset_for_test()
	_r63_pin_rows()  # Run 63 flip proof


func after_test() -> void:
	_r63_unpin_rows()  # Run 63 flip proof
	for a: StringName in InputSampler.ACTIONS:
		Input.action_release(a)
	if is_instance_valid(_lab):
		_lab.queue_free()
	_lab = null
	Projectile.clear_pool()
	Inventory.reset_to_defaults()
	SkillNodes.reset_for_test()
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _setup() -> void:
	Hero.body_new()
	F2Tunables.set_value(&"hero_body_new", true)
	_lab = (load(LAB) as PackedScene).instantiate()
	get_tree().root.add_child(_lab)
	_hero = _lab.get_node("Hero") as Hero
	(_lab.get("turret") as TurretDummy).enabled = false
	_hero.position = Vector2(80.0, FLOOR_Y)
	_hero.facing = 1
	await _wait(8)
	_hero.combat.select_weapon(&"sagitta")
	await _wait(2)


## Run 11 D: owns a bow skill node (buys it with Ichor added for the test).
func _own(id: StringName) -> void:
	Inventory.add_ichor(100)
	assert_bool(SkillNodes.buy(id)).override_failure_message("could not buy skill node %s" % id).is_true()


## Tap attack; returns [tick the arrow left (1 = the press), the arrow].
func _shoot() -> Array:
	var shots0: int = _hero.combat.shots
	Input.action_press(&"attack_a")
	for t: int in range(1, 30):
		await _wait(1)
		if t == 2:
			Input.action_release(&"attack_a")
		if _hero.combat.shots > shots0:
			var p: Projectile = null
			for q: Variant in Projectile._pool:
				if is_instance_valid(q) and (q as Projectile).active and (q as Projectile).team == &"hero":
					p = q as Projectile
			for n: Node in _lab.find_children("*", "Projectile", true, false):
				if (n as Projectile).active and (n as Projectile).team == &"hero":
					p = n as Projectile
			return [t, p]
	return [-1, null]


func test_the_two_rows_exist_with_their_stats() -> void:
	assert_float(float((Inventory.item(&"quick_draw_cord").get("stats", {}) as Dictionary).get("draw_speed_mult", 0.0))).is_equal(1.25)
	assert_float(float((Inventory.item(&"ropemakers_fletching").get("stats", {}) as Dictionary).get("pierce", 0.0))).is_equal(1.0)


func test_quick_draw_cord_shoots_earlier() -> void:
	await _setup()
	var plain: Array = await _shoot()
	assert_int(int(plain[0])).is_equal(7)
	await _wait(40)
	_own(&"bow_quick_draw")  # Run 11 D: was the Quick-Draw Cord accessory
	assert_float(_hero.combat.draw_speed_mult()).is_equal(1.25)
	var fast: Array = await _shoot()
	print("r9_a_s2 quick draw: arrow on tick %d (plain %d)" % [int(fast[0]), int(plain[0])])
	assert_int(int(fast[0])).override_failure_message("with the cord the arrow left on tick %d" % int(fast[0])).is_less(int(plain[0]))
	assert_int(int(fast[0])).is_greater_equal(3)


func test_fletching_adds_one_pierce() -> void:
	await _setup()
	var plain: Array = await _shoot()
	assert_object(plain[1]).is_not_null()
	var base: int = (plain[1] as Projectile).pierce_left
	await _wait(40)
	_own(&"bow_fletching")  # Run 11 D: was Rope-Maker's Fletching
	assert_int(_hero.combat.arrow_pierce()).is_equal(1)
	var shot: Array = await _shoot()
	assert_object(shot[1]).is_not_null()
	assert_int((shot[1] as Projectile).pierce_left).is_equal(base + 1)


# Run 63 flip proof (the lead's helper, docs/goal63/FLIP_PROOF.md): this suite reads the OLD (OFF) side of these rows; pinned OFF for each case, restored after.
const _R63_PINNED: Array[StringName] = [&"r63_combat"]
var _r63_saved: Dictionary = {}


func _r63_pin_rows() -> void:
	R63Scope.register_f2()  # K's finding: the rows exist first, or a later register sets the flipped default over the pin
	for id: StringName in _R63_PINNED:
		if not _r63_saved.has(id):  # a re-pin after a clear keeps the first saved value
			_r63_saved[id] = F2Tunables.value(id)
		F2Tunables.set_value(id, false)


func _r63_unpin_rows() -> void:
	for id: StringName in _r63_saved:
		var v: Variant = _r63_saved[id]
		F2Tunables.set_value(id, v if v != null else _r63_default(id))
	_r63_saved.clear()


func _r63_default(id: StringName) -> bool:
	match id:
		&"r63_combat": return F2Tunables.R63_COMBAT_DEFAULT
		&"r63_three_weapons": return F2Tunables.R63_THREE_WEAPONS_DEFAULT
		&"r63_yard": return F2Tunables.R63_YARD_DEFAULT
		&"r63_snow": return F2Tunables.R63_SNOW_DEFAULT
		&"r63_wasteland": return F2Tunables.R63_WASTELAND_DEFAULT
		&"r63_beacons": return F2Tunables.R63_BEACONS_DEFAULT
		&"r63_light": return F2Tunables.R63_LIGHT_DEFAULT
		&"r63_boss_fs": return F2Tunables.R63_BOSS_FS_DEFAULT
		&"r63_boss_wh": return F2Tunables.R63_BOSS_WH_DEFAULT
		&"r63_last_fight": return F2Tunables.R63_LAST_FIGHT_DEFAULT
		&"r63_grades": return F2Tunables.R63_GRADES_DEFAULT
		&"r63_profile": return F2Tunables.R63_PROFILE_DEFAULT
		&"r63_smooth": return F2Tunables.R63_SMOOTH_DEFAULT
		&"r63_songs": return F2Tunables.R63_SONGS_DEFAULT
		&"r63_sfx": return F2Tunables.R63_SFX_DEFAULT
		&"r63_steps_all": return F2Tunables.R63_STEPS_ALL_DEFAULT
		&"r63_ambience": return F2Tunables.R63_AMBIENCE_DEFAULT
	return false
