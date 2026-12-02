extends GdUnitTestSuite
## Run 05 lane C, C3 (session 2): the statuses of the upgrade paths do something (game/combat/status_effects.gd). Sword Blood = bleeding, Ember = burning,
## Magic Storm = shocked: applied from Events.hit_landed by the hero's current attack, a sprite loop on the body and damage over time through its
## Health. The damage never kills (stops 1 above the Health floor), bosses and bodies without Health are safe, STATUS ON HITS OFF applies nothing.

const LAB: String = "res://rooms/combat/combat_lab.tscn"
const FLOOR_Y: float = 320.0

var _lab: Node
var _hero: Hero
var _dummy: StrawDummy


class FakeBoss extends Node2D:
	var health: Health = Health.new()

	func _ready() -> void:
		health.max_hp = 100
		health.hp = 100
		health.floor_hp = 30
		add_child(health)


func before_test() -> void:
	F2Tunables.clear_for_test()
	UpgradePaths.register_f2()
	StatusEffects.register_f2()
	StatusEffects.connect_events()
	UpgradePaths.clear_picks()
	WeaponTiers.clear_forced()
	StatusEffects.log.clear()
	StatusEffects.reset_magic_finisher()
	Finisher.log.clear()
	HeroHud.enabled = false
	HeroCombat.showcase_only = false


func after_test() -> void:
	UpgradePaths.clear_picks()
	WeaponTiers.clear_forced()
	FxSpawner.reload()
	if is_instance_valid(_lab):
		_lab.queue_free()
	_lab = null
	HeroCombat.showcase_only = false
	HeroHud.enabled = true
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _setup() -> void:
	_lab = (load(LAB) as PackedScene).instantiate()
	get_tree().root.add_child(_lab)
	_hero = _lab.get_node("Hero") as Hero
	(_lab.get("turret") as TurretDummy).enabled = false
	_lab.call("apply_tape", {"walker": false})
	_hero.position = Vector2(80.0, FLOOR_Y)
	_hero.facing = 1
	_dummy = _lab.get_node("StrawA") as StrawDummy
	_dummy.global_position = Vector2(150.0, FLOOR_Y)
	(_lab.get_node("StrawB") as StrawDummy).global_position = Vector2(2100.0, FLOOR_Y)
	await _wait(6)


func _attack(id: String) -> void:
	_hero.combat.runner.data = load("res://data/attacks/%s.tres" % id) as AttackData


func _hit(victim: Node) -> void:
	Events.hit_landed.emit(_hero, victim, victim.global_position, 1)


func _clear_marks(victim: Node) -> void:
	for c: Node in victim.get_children():
		if c is StatusEffects.Mark:
			victim.remove_child(c)
			c.free()


func test_defs_have_art_and_it_loads() -> void:
	for k: StringName in StatusEffects.DEFS:
		var fx: StringName = StringName(String(StatusEffects.DEFS[k]["fx"]))
		assert_bool(FxSpawner.has_fx(fx)).is_true()
		var entry: Dictionary = FxSpawner.fx_entry(fx)
		assert_bool(bool(entry.get("loop", false))).is_true()
		assert_object(load(String(entry["sprite_frames"]))).is_not_null()
		assert_int(int(entry["frames"])).is_greater_equal(8)


func test_hit_index_from_the_attack() -> void:
	var cases: Dictionary = {"ferrum_slash_1": 1, "ferrum_slash_2": 2, "ferrum_slash_3": 3, "ferrum_slash_1_pl": 1, "umbra_flurry_3": 3, "arcanum_bolt_l": 1, "ferrum_air_slash": 1}
	for id: String in cases:
		var d: AttackData = load("res://data/attacks/%s.tres" % id) as AttackData
		if d.finisher_fx != &"":
			assert_int(StatusEffects.hit_index(d)).is_equal(3)
		else:
			assert_int(StatusEffects.hit_index(d)).is_equal(int(cases[id]))
	assert_int(StatusEffects.hit_index(null)).is_equal(1)
	var fin: AttackData = AttackData.new()
	fin.id = &"anything"
	fin.finisher_fx = &"fin_thorns"
	assert_int(StatusEffects.hit_index(fin)).is_equal(3)


func test_dot_never_kills_never_takes_the_last_point() -> void:
	var h: Health = auto_free(Health.new()) as Health
	h.max_hp = 10
	h.hp = 3
	assert_int(StatusEffects.dot(h, 5)).is_equal(2)
	assert_int(h.hp).is_equal(1)
	assert_int(StatusEffects.dot(h, 1)).is_equal(0)
	assert_bool(h.is_dead()).is_false()
	h.hp = 42
	h.floor_hp = 40  # a boss with a plea rule: the floor holds
	assert_int(StatusEffects.dot(h, 5)).is_equal(2)
	assert_int(h.hp).is_equal(40)
	assert_int(StatusEffects.dot(h, 1)).is_equal(0)
	h.hp = 20
	h.floor_hp = 0
	h.invulnerable = true
	assert_int(StatusEffects.dot(h, 3)).is_equal(0)
	assert_int(StatusEffects.dot(null, 3)).is_equal(0)


func test_blood_bleeds_the_dummy_on_hit_3_at_tier_4() -> void:
	await _setup()
	WeaponTiers.forced[&"ferrum"] = 4
	UpgradePaths.pick(&"ferrum", &"a")
	_attack("ferrum_slash_1")
	_hit(_dummy)
	assert_array(StatusEffects.active_on(_dummy)).is_empty()  # tier 4: only the third hit
	_attack("ferrum_slash_3")
	_hit(_dummy)
	assert_array(StatusEffects.active_on(_dummy)).is_equal([&"bleeding"])
	var mark: StatusEffects.Mark = _dummy.get_node("Status_bleeding") as StatusEffects.Mark
	assert_object(mark.sprite).is_not_null()
	assert_bool(mark.sprite.is_playing()).is_true()
	assert_float(mark.sprite.scale.x).is_equal(1.0)
	assert_float(mark.sprite.rotation).is_equal(0.0)
	var hp0: int = _dummy.health.hp
	await _wait(60)
	assert_int(_dummy.health.hp).is_less(hp0)  # 60 ticks = two or three bleed ticks
	assert_int(mark.ticks).is_greater_equal(2)
	assert_int(StatusEffects.log.size()).is_equal(1)
	assert_str(String(StatusEffects.log[0]["kind"])).is_equal("bleeding")
	assert_int(int(StatusEffects.log[0]["hit"])).is_equal(3)


func test_status_hits_grow_with_the_tier() -> void:
	await _setup()
	UpgradePaths.pick(&"ferrum", &"a")
	var want: Dictionary = {4: 1, 5: 2, 6: 3}  # tier -> how many of the three hits apply a status
	for t: int in [4, 5, 6]:
		WeaponTiers.forced[&"ferrum"] = t
		var n: int = 0
		for hit: int in [1, 2, 3]:
			_clear_marks(_dummy)
			_attack("ferrum_slash_%d" % hit)
			_hit(_dummy)
			if StatusEffects.active_on(_dummy).has(&"bleeding"):
				n += 1
		assert_int(n).is_equal(int(want[t]))


func test_ember_burns_and_storm_shocks() -> void:
	await _setup()
	WeaponTiers.forced[&"ferrum"] = 4
	UpgradePaths.pick(&"ferrum", &"b")
	_attack("ferrum_slash_3")
	_hit(_dummy)
	assert_array(StatusEffects.active_on(_dummy)).is_equal([&"burning"])
	WeaponTiers.forced[&"arcanum"] = 4
	UpgradePaths.pick(&"arcanum", &"a")
	_attack("arcanum_bolt_r")
	_hit(_dummy)
	assert_bool(StatusEffects.active_on(_dummy).has(&"shocked")).is_true()
	UpgradePaths.pick(&"arcanum", &"b")  # Starfall has no status
	_clear_marks(_dummy)
	_hit(_dummy)
	assert_bool(StatusEffects.active_on(_dummy).has(&"shocked")).is_false()


func test_tiers_below_4_and_paths_off_and_status_off_apply_nothing() -> void:
	await _setup()
	UpgradePaths.pick(&"ferrum", &"a")
	_attack("ferrum_slash_3")
	for t: int in [1, 2, 3]:
		WeaponTiers.forced[&"ferrum"] = t
		_hit(_dummy)
		assert_array(StatusEffects.active_on(_dummy)).is_empty()
	WeaponTiers.forced[&"ferrum"] = 6
	# Run 22 lead (R22-L6): PATHS > UPGRADE PATHS / STATUS ON HITS retired (always on): no OFF checks
	_hit(_dummy)
	assert_array(StatusEffects.active_on(_dummy)).is_equal([&"bleeding"])


func test_a_second_hit_restarts_it_and_does_not_stack() -> void:
	await _setup()
	WeaponTiers.forced[&"ferrum"] = 4
	UpgradePaths.pick(&"ferrum", &"a")
	_attack("ferrum_slash_3")
	_hit(_dummy)
	var m1: StatusEffects.Mark = _dummy.get_node("Status_bleeding") as StatusEffects.Mark
	var left0: int = m1.left_f
	await _wait(40)
	assert_int(m1.left_f).is_less(left0)
	_hit(_dummy)
	var marks: int = 0
	for c: Node in _dummy.get_children():
		if c is StatusEffects.Mark:
			marks += 1
	assert_int(marks).is_equal(1)
	assert_int(m1.left_f).is_equal(left0)  # refreshed to the full time
	assert_int(StatusEffects.log.size()).is_equal(2)


func test_it_ends_by_itself_and_never_kills_the_dummy() -> void:
	await _setup()
	WeaponTiers.forced[&"ferrum"] = 4
	UpgradePaths.pick(&"ferrum", &"a")
	_dummy.health.refill_after_f = 0
	_dummy.health.floor_hp = 0  # the lab dummy normally has floor 1: remove it so only the status rule protects the last point
	_dummy.health.hp = 2
	_attack("ferrum_slash_3")
	_hit(_dummy)
	var mark: StatusEffects.Mark = _dummy.get_node("Status_bleeding") as StatusEffects.Mark
	await _wait(190)
	assert_int(_dummy.health.hp).is_equal(1)  # took one, never the last
	assert_bool(_dummy.health.is_dead()).is_false()
	assert_bool(is_instance_valid(mark)).is_false()  # 150 frames, then it freed itself


func test_the_loop_follows_the_body() -> void:
	await _setup()
	WeaponTiers.forced[&"ferrum"] = 4
	UpgradePaths.pick(&"ferrum", &"a")
	_attack("ferrum_slash_3")
	_hit(_dummy)
	var mark: StatusEffects.Mark = _dummy.get_node("Status_bleeding") as StatusEffects.Mark
	await _wait(2)
	var p0: Vector2 = mark.global_position
	_dummy.global_position += Vector2(40.0, 0.0)
	await _wait(2)
	assert_float(mark.global_position.x - p0.x).is_equal_approx(40.0, 0.5)
	assert_float(mark.global_position.y).is_equal_approx(_dummy.global_position.y, 1.0)  # feet of the 46 px body


func test_bosses_and_bodies_without_health_are_safe() -> void:
	await _setup()
	WeaponTiers.forced[&"ferrum"] = 6
	UpgradePaths.pick(&"ferrum", &"a")
	_attack("ferrum_slash_3")
	var plain: Node2D = auto_free(Node2D.new()) as Node2D
	_lab.add_child(plain)
	_hit(plain)
	assert_array(StatusEffects.active_on(plain)).is_empty()
	_hit(_hero)  # the hero hitting himself: nothing
	assert_array(StatusEffects.active_on(_hero)).is_empty()
	Events.hit_landed.emit(plain, _dummy, Vector2.ZERO, 1)  # a non-hero attacker: nothing
	assert_array(StatusEffects.active_on(_dummy)).is_empty()
	var boss: FakeBoss = FakeBoss.new()
	_lab.add_child(boss)
	boss.health.hp = 32
	_hit(boss)
	assert_array(StatusEffects.active_on(boss)).is_equal([&"bleeding"])
	await _wait(200)
	assert_int(boss.health.hp).is_equal(30)  # stopped on the floor
	assert_bool(boss.health.is_dead()).is_false()
	boss.queue_free()


func _bolts(n: int) -> void:
	_attack("arcanum_bolt_r")
	for i: int in n:
		_hit(_dummy)


func test_magic_path_finisher_on_the_third_hit() -> void:
	await _setup()
	WeaponTiers.forced[&"arcanum"] = 4
	UpgradePaths.pick(&"arcanum", &"a")
	_bolts(2)
	assert_int(Finisher.log.size()).is_equal(0)  # two hits: not yet
	_bolts(1)
	assert_int(Finisher.log.size()).is_equal(1)
	assert_str(String(Finisher.log[0]["id"])).is_equal("path_storm")
	assert_int(int(Finisher.log[0]["facing"])).is_equal(1)
	var at: Vector2 = Finisher.log[0]["pos"] as Vector2
	assert_float(at.x).is_equal_approx(_dummy.global_position.x - 44.0, 1.0)  # the art is centred 44 px ahead of its origin, on the body
	_bolts(3)
	assert_int(Finisher.log.size()).is_equal(1)  # the gap: the next one waits 75 frames
	await _wait(80)
	_bolts(3)
	assert_int(Finisher.log.size()).is_equal(2)


func test_magic_path_finisher_by_tier_path_and_switches() -> void:
	await _setup()
	UpgradePaths.pick(&"arcanum", &"b")
	WeaponTiers.forced[&"arcanum"] = 3
	_bolts(4)
	assert_int(Finisher.log.size()).is_equal(0)  # tier 3: no path
	WeaponTiers.forced[&"arcanum"] = 8
	_bolts(3)
	assert_int(Finisher.log.size()).is_equal(2)  # tier 8: the Starfall finisher and the Ichor smite
	assert_str(String(Finisher.log[0]["id"])).is_equal("path_starfall_t8")
	assert_str(String(Finisher.log[1]["id"])).is_equal("path_ichor_sigil")  # Run 12 D: pick 49 B replaced path_smite
	await _wait(80)
	# Run 22 lead (R22-L6): MAGIC PATH FINISHER / UPGRADE PATHS retired (always on): no OFF checks
	_attack("ferrum_slash_1")  # a sword hit never raises the magic finisher
	_hit(_dummy)
	_hit(_dummy)
	_hit(_dummy)
	assert_int(Finisher.log.size()).is_equal(2)
