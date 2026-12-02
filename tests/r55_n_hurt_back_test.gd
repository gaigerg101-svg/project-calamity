extends GdUnitTestSuite
## Run 55 lane N: a blow from BEHIND plays each lane N kind's hurt_back (its drawn lurch forward: N15 / N16 / N17), a blow from the front its
## hurt (IchorEnemy's generic Run 52 hook plays a sheet's hurt_back when the last blow came from behind).

const KINDS: Dictionary = {"res://game/enemies/r54/rime_fencer_r54.tscn": "fencer_r54", "res://game/enemies/r55/rime_cantor_r55.tscn": "cantor_r55",
	"res://game/enemies/r55/wire_sapper_r55.tscn": "sapper_r55"}
const FLOOR_Y: float = MoveKit.FLOOR_Y
var _hero: Hero = null
var _made: Array[Node] = []


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.register_r55()
	HeroHud.enabled = false


func after_test() -> void:
	for n: Node in _made:
		if is_instance_valid(n):
			n.free()
	_made.clear()
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	HeroHud.enabled = true
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for _i: int in n:
		await get_tree().physics_frame


func _hit_from(e: IchorEnemy, dx: float) -> void:
	var info: HitInfo = HitInfo.new()
	info.attacker = null
	info.damage = 1
	info.team = &"hero"
	info.kind = &"red"
	info.source_pos = e.global_position + Vector2(dx, 0.0)
	info.contact = e.global_position + Vector2(0.0, -20.0)
	e.on_hit(info)


func test_a_blow_from_behind_plays_hurt_back_from_the_front_hurt() -> void:
	F2Tunables.set_value(F2Tunables.R55_NEW_ENEMIES, true)
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y), "crisp")
	_hero.invulnerable = true
	for path: String in KINDS.keys():
		var e: IchorEnemy = (load(path) as PackedScene).instantiate() as IchorEnemy
		e.position = Vector2(400.0, FLOOR_Y)
		_hero.get_parent().add_child(e)
		_made.append(e)
		for _i: int in 150:  # past its spawn
			if e.state != &"spawn":
				break
			await _wait(1)
		await _wait(2)
		assert_bool(e.art != null and e.art.has_clip(&"hurt_back")).override_failure_message("%s: its sheet has hurt_back" % KINDS[path]).is_true()
		e.cooldown_f = 100000
		e.facing = 1
		e.health.hp = 99
		_hit_from(e, -40.0)  # from behind (it faces +x)
		await _wait(2)
		assert_str(String(e.clip)).override_failure_message("%s: a blow from behind (state %s clip %s behind %s flinch %d)" % [KINDS[path], e.state, e.clip, e._r52_hit_behind, e.flinch_f]).is_equal("hurt_back")
		await _wait(40)
		e.facing = 1
		_hit_from(e, 40.0)  # from the front
		await _wait(2)
		assert_str(String(e.clip)).override_failure_message("%s: a blow from the front" % KINDS[path]).is_equal("hurt")
		e.free()
		_made.clear()
