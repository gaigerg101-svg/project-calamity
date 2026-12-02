extends GdUnitTestSuite
## Run 28 lane F: the spar as the tutorial (game/npc/seren_spar.gd r28, data/story/spar.json "r28").
##   * r28 Seren: the thrust's tell is red (dodge), never gold or parryable; she does not guard (every lesson blow lands); damage 1;
##   * the lessons in order MOVE, JUMP, COMBO, AIR ATTACK, each done on its first success (SerenSpar.lesson_done);
##   * without r28 (street.gd = ROUTE OFF) she is Run 27's Seren (the gold thrust).

const FLOOR_Y: float = MoveKit.FLOOR_Y
const SEREN: String = "res://game/npc/seren_spar.tscn"

var _hero: Hero
var _spar: Room
var _seren: SerenSpar


class Room:
	extends Node
	var seren: SerenSpar = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false


func after_test() -> void:
	if is_instance_valid(_spar):
		_spar.free()
	if is_instance_valid(_seren):
		_seren.free()
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	_spar = null
	_seren = null
	HeroHud.enabled = true
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _setup(r28: bool) -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y), "crisp")
	_hero.invulnerable = true
	_seren = (load(SEREN) as PackedScene).instantiate() as SerenSpar
	_seren.r28 = r28
	_seren.position = Vector2(60, FLOOR_Y)
	_hero.get_parent().add_child(_seren)
	_spar = Room.new()
	_spar.seren = _seren
	get_tree().root.add_child(_spar)
	await _wait(3)


func _blow(id: String) -> HitInfo:
	var d: AttackData = load("res://data/attacks/%s.tres" % id) as AttackData
	var i: HitInfo = HitInfo.from_attack(d, _hero, 1, _hero.global_position, 0, &"hero")
	i.damage = d.damage
	return i


func test_r28_seren_has_no_gold_and_no_guard_and_off_is_run_27() -> void:
	await _setup(true)
	var t: Dictionary = (_seren.data.get("attacks", {}) as Dictionary).get("thrust1", {}) as Dictionary
	assert_str(String(t.get("tell", ""))).is_equal("red")
	assert_int(_seren._modify_damage(_blow("unarmed_punch_1"))).is_equal(2)  # no guard: the blow lands whole
	_seren.free()
	_seren = (load(SEREN) as PackedScene).instantiate() as SerenSpar
	_seren.position = Vector2(60, FLOOR_Y)
	_hero.get_parent().add_child(_seren)
	_spar.seren = _seren
	await _wait(2)
	var t27: Dictionary = (_seren.data.get("attacks", {}) as Dictionary).get("thrust1", {}) as Dictionary
	assert_str(String(t27.get("tell", ""))).is_equal("gold")  # Run 27's street spar is untouched


func test_the_four_lessons_each_done_on_their_first_success() -> void:
	await _setup(true)
	assert_array(SerenSpar.lessons()).is_equal(["move", "jump", "combo", "air_attack"])
	assert_bool(SerenSpar.lesson_done("move", _hero, _spar)).is_false()
	_hero.global_position.x -= 41.0
	assert_bool(SerenSpar.lesson_done("move", _hero, _spar)).is_true()
	assert_bool(SerenSpar.lesson_done("jump", _hero, _spar)).is_false()
	Input.action_press(&"jump")
	var jumped: bool = false
	for i: int in 12:
		await _wait(1)
		if SerenSpar.lesson_done("jump", _hero, _spar):
			jumped = true
			break
	Input.action_release(&"jump")
	assert_bool(jumped).is_true()
	await _wait(60)
	assert_bool(SerenSpar.lesson_done("combo", _hero, _spar)).is_false()
	_seren._modify_damage(_blow("unarmed_punch_1"))
	_seren._modify_damage(_blow("unarmed_punch_2"))
	assert_bool(SerenSpar.lesson_done("combo", _hero, _spar)).is_false()
	_seren._modify_damage(_blow("unarmed_kick"))
	assert_bool(SerenSpar.lesson_done("combo", _hero, _spar)).is_true()
	assert_bool(SerenSpar.lesson_done("air_attack", _hero, _spar)).is_false()
	_seren._modify_damage(_blow("unarmed_air_kick"))
	assert_bool(SerenSpar.lesson_done("air_attack", _hero, _spar)).is_true()
