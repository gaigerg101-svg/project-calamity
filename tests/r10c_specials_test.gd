extends GdUnitTestSuite
## Run 10 C2: the six right-click specials play their own picked looks (fx picks 23-28, pixelfx fitted to the move:
## tools/pixelfx/src/fx/calamity/sp-*.js), every one drawn BEHIND the hero (z -1: never over his body), on the PixelLab body and on the rig
## body; F2 SPECIALS > SPECIALS NEW FX OFF brings the Run 06 looks back.

const LAB: String = "res://rooms/combat/combat_lab.tscn"
const FLOOR_Y: float = 320.0
const MOVES: Array = [["ferrum", "spin_slash", 2, "sp_spin_ring"], ["ferrum", "charged_cleave", 40, "sp_cleave_wave"], ["ferrum", "reaper", 2, "sp_reap_c"],
	["arcanum", "rune_pillar", 2, "sp_pillar_column"], ["arcanum", "starfall", 2, "sp_starfall"], ["arcanum", "void_orb", 2, "sp_void_eclipse"]]

var _lab: Node
var _hero: Hero


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false
	HeroCombat.showcase_only = false


func after_test() -> void:
	for a: StringName in InputSampler.ACTIONS:
		Input.action_release(a)
	if is_instance_valid(_lab):
		_lab.queue_free()
	_lab = null
	Projectile.clear_pool()
	for w: String in ["ferrum", "arcanum"]:
		Loadout._rmb[w] = ""
	HeroHud.enabled = true
	F2Tunables.end_test()


func _setup(pl: bool) -> void:
	if pl:
		Hero.body_new()
		F2Tunables.set_value(&"hero_body_new", true)
	_lab = (load(LAB) as PackedScene).instantiate()
	get_tree().root.add_child(_lab)
	_hero = _lab.get_node("Hero") as Hero
	(_lab.get("turret") as TurretDummy).enabled = false
	_lab.call("apply_tape", {"walker": false})
	_hero.position = Vector2(200.0, FLOOR_Y)
	await _wait(8)


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


## Plays one special; returns {name of every effect sprite seen: its z}.
func _play(m: Array) -> Dictionary:
	_hero.combat.set_slot(&"a", StringName(m[0]))
	Loadout._rmb[String(m[0])] = String(m[1])
	_hero.combat.gain_mana(100.0)
	_hero.input.mouse_override = _hero.global_position + InputSampler.CHEST + Vector2(110.0, -10.0)
	await _wait(4)
	var seen: Dictionary = {}
	Input.action_press(&"attack_b")
	for t: int in int(m[2]) + 40:
		await _wait(1)
		if t == int(m[2]):
			Input.action_release(&"attack_b")
		for n: Node in FxSpawner.fx_root(get_tree()).get_children():
			if n is AnimatedSprite2D:
				seen[String(n.name).get_slice("@", 0)] = (n as CanvasItem).z_index
	Input.action_release(&"attack_b")
	await _wait(20)
	return seen


func test_each_special_plays_its_own_look_behind_him() -> void:
	await _setup(true)
	for m: Array in MOVES:
		var seen: Dictionary = await _play(m)
		var look: String = String(m[3])
		var found: bool = false
		for k: Variant in seen.keys():
			if String(k).begins_with(look):
				found = true
				assert_int(int(seen[k])).override_failure_message("%s z %d" % [look, int(seen[k])]).is_less(0)
		print("r10c specials %s: %s" % [m[1], str(seen)])
		assert_bool(found).override_failure_message("%s: no %s in %s" % [m[1], look, str(seen.keys())]).is_true()


func test_the_rig_body_gets_the_looks_too_and_off_gives_the_old_ones() -> void:
	await _setup(false)
	var seen: Dictionary = await _play(MOVES[0])
	assert_bool(seen.keys().any(func(k: Variant) -> bool: return String(k).begins_with("sp_spin_ring"))).is_true()
	F2Tunables.set_value(&"r10_special_fx", false)
	seen = await _play(MOVES[0])
	assert_bool(seen.keys().any(func(k: Variant) -> bool: return String(k).begins_with("sp_"))).is_false()
	assert_bool(seen.keys().any(func(k: Variant) -> bool: return String(k).begins_with("alt_spin_slash"))).is_true()
