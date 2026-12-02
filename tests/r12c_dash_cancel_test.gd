extends GdUnitTestSuite
## Run 12 (lane A's chaining probe; GG: "the freedom to really do whatever you want"): a dash cancels a normal attack at any tick. Measures the
## ticks from the press to the dash, one tick into a sword swing, ON and OFF; the hitbox is off after it. The dash slash's echo cut lands a
## second hit on the body it passed.

const LAB: String = "res://rooms/combat/combat_lab.tscn"
const FLOOR_Y: float = 320.0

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
	_hero.facing = 1
	_hero.combat.set_slot(&"a", &"ferrum")
	_hero.combat.set_option(&"infinite_mana", true)
	await _wait(8)


## Ticks from the dash press (1 tick into a swing) to state dash; -1 = never within 40.
func _dead_ticks() -> int:
	Input.action_press(&"attack_a")
	await _wait(2)
	Input.action_release(&"attack_a")
	assert_bool(_hero.combat.runner.running).override_failure_message("the swing did not start").is_true()
	Input.action_press(&"dash")
	var out: int = -1
	for i: int in 40:
		await _wait(1)
		if _hero.state == &"dash":
			out = i
			break
	Input.action_release(&"dash")
	return out


func test_a_dash_cancels_a_swing_at_once_and_off_keeps_the_window() -> void:
	await _setup()
	var on: int = await _dead_ticks()
	assert_bool(_hero.combat.runner.running).is_false()
	assert_bool(_hero.combat.hitbox.active if &"active" in _hero.combat.hitbox else false).is_false()
	_lab.queue_free()
	await _wait(2)
	F2Tunables.set_value(&"r12c_dash_any", false)
	await _setup()
	var off: int = await _dead_ticks()
	print("r12c dash cancel: press 2 ticks into a swing -> dash after %d ticks (OFF, the move's window: %d)" % [on, off])
	assert_int(on).is_between(0, 1)
	assert_int(off).is_greater(on)


func test_the_dash_slash_echo_cuts_again() -> void:
	await _setup()
	var s: StrawDummy = _lab.get_node("StrawA") as StrawDummy
	s.global_position = Vector2(_hero.global_position.x + 40.0, FLOOR_Y)
	await _wait(2)
	var d: AttackData = _hero.combat.attacks[&"ferrum_dash_slash"]
	var hb: Hurtbox = null
	for n: Node in get_tree().get_nodes_in_group(Hurtbox.GROUP):
		if (n as Hurtbox).actor == s:
			hb = n as Hurtbox
	assert_object(hb).is_not_null()
	var info: HitInfo = HitInfo.from_attack(d, _hero, 1, s.global_position, 0, &"hero")
	info.damage = 3
	var before: int = s.hit_count
	_hero.combat._on_hit_landed(info, hb, s.global_position)
	await _wait(HeroCombat.DASH_ECHO_F + 12)
	print("r12c dash echo: %d echo hit(s), dummy hits %d -> %d" % [_hero.combat.dash_echoes, before, s.hit_count])
	assert_int(_hero.combat.dash_echoes).is_equal(1)
	assert_int(s.hit_count).is_equal(before + 1)
