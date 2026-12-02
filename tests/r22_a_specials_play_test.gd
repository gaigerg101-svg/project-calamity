extends GdUnitTestSuite
## Run 22 lane A (item 4): the special's own hit look is on screen when the special really lands (not only in HitVariety.pick): each right-click special of Ferrum and Arcanum is played in the
## combat lab against two dummies (50 and 110 px ahead) and the hit looks picked are read (HitVariety.picks). The bow's specials (ice lance, spirit arrows) are projectile skills: checked below if the bow's RMB reaches them.

const LAB: String = "res://rooms/combat/combat_lab.tscn"
const FLOOR_Y: float = 320.0
## [weapon, the right-click special, ticks held, the move whose hit lands]: the Charged Cleave lands as its full-charge move (AUTO-FIRE AT FULL CHARGE is ON: even a tap charges by itself, so
## `ferrum_cleave_tap` and the rig body's `ferrum_charged_cleave` keep their looks in the table but are not reached in normal play)
const MOVES: Array = [["ferrum", "spin_slash", 2, "ferrum_spin_slash"], ["ferrum", "charged_cleave", 40, "ferrum_cleave_full"], ["ferrum", "reaper", 2, "ferrum_reaper"], ["arcanum", "rune_pillar", 2, "arcanum_rune_pillar"], ["arcanum", "starfall", 2, "arcanum_starfall"], ["arcanum", "void_orb", 2, "arcanum_void_orb"],
	["sagitta", "ice_lance", 2, "sagitta_ice_lance"], ["sagitta", "spirit_arrows", 2, "sagitta_spirit_arrows"]]

var _lab: Node
var _hero: Hero


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false
	HeroCombat.showcase_only = false
	HitVariety.reset_for_test()


func after_test() -> void:
	for a: StringName in InputSampler.ACTIONS:
		Input.action_release(a)
	if is_instance_valid(_lab):
		_lab.queue_free()
	_lab = null
	Projectile.clear_pool()
	for w: String in ["ferrum", "arcanum", "sagitta"]:
		Loadout._rmb[w] = ""
	HeroHud.enabled = true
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
	_lab.call("apply_tape", {"walker": false})
	_hero.position = Vector2(200.0, FLOOR_Y)
	await _wait(8)


func _play(weapon: String, special: String, hold: int) -> Array[StringName]:
	HitVariety.reset_for_test()
	var dummies: Array[StrawDummy] = []
	for dx: float in [50.0, 110.0]:
		var d: StrawDummy = StrawDummy.new()
		d.position = Vector2(_hero.global_position.x + dx, FLOOR_Y)
		d.knockable = false
		_lab.add_child(d)
		dummies.append(d)
	_hero.combat.set_slot(&"a", StringName(weapon))
	Loadout._rmb[weapon] = special
	_hero.combat.gain_mana(100.0)
	_hero.input.mouse_override = _hero.global_position + InputSampler.CHEST + Vector2(110.0, -10.0)
	await _wait(4)
	Input.action_press(&"attack_b")
	for t: int in hold + 80:
		await _wait(1)
		if t == hold:
			Input.action_release(&"attack_b")
	Input.action_release(&"attack_b")
	var got: Array[StringName] = HitVariety.picks.duplicate()
	for d2: StrawDummy in dummies:
		d2.queue_free()
	await _wait(20)
	return got


func test_each_special_shows_its_own_hit_look_when_it_lands() -> void:
	await _setup()
	var lines: Array[String] = []
	for m: Array in MOVES:
		var id: StringName = StringName(String(m[3]))
		var want: StringName = HitVariety.SPECIALS[id] as StringName
		var got: Array[StringName] = await _play(String(m[0]), String(m[1]), int(m[2]))
		lines.append("%-22s want %-34s got %s" % [id, want, str(got.slice(0, 4))])
		assert_bool(got.has(want)).override_failure_message("%s landed but its look %s was never picked: %s" % [id, want, str(got)]).is_true()
	print("R22A specials in play:\n  " + "\n  ".join(lines))
