extends GdUnitTestSuite
## Run 29 lane F: ONE kill/spare input for every boss (data/bosses/choice.json through BossChoice). The Sapheart inherits it: at its plea
## a blow (ATTACK) kills it, HOLDING INTERACT near it for the shared hold spares it; out of range the hold never counts; no item is asked for;
## a change to the shared rule reaches the boss (it sets no hold of its own).

const FLOOR_Y: float = MoveKit.FLOOR_Y

var _hero: Hero
var _boss: Sapheart


func before_test() -> void:
	GameState.reset()
	F2Tunables.clear_for_test()
	# Run 36 P0 (after clear_for_test, which wipes every pinned value): this suite pins the Run 34 numbers = the OFF side of MOMENT_ROW (Run 35 changed them on purpose; the ON side has its own r35 suites)
	F2Tunables.set_value(R35Combat.MOMENT_ROW, false)
	BossChoice._cfg = {}
	HeroHud.card_seen = true
	_r61_pin_rows()  # Run 61 flip proof


func after_test() -> void:
	_r61_unpin_rows()  # Run 61 flip proof
	Input.action_release(&"interact")
	BossChoice._cfg = {}
	if is_instance_valid(_boss):
		_boss.free()
	if is_instance_valid(_hero):
		ForestHazards.clear(get_tree())
		MoveKit.drop(_hero)
	_hero = null
	_boss = null
	GameState.reset()
	F2Tunables.clear_for_test()


func _plea(hero_x: float) -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(hero_x, FLOOR_Y))
	_boss = Sapheart.new()
	_boss.name = "Sapheart"
	_boss.floor_y = FLOOR_Y
	_boss.bounds = Vector2(32.0, 608.0)
	_boss.rest = Vector2(462.0, FLOOR_Y - 172.0)
	_hero.get_parent().add_child(_boss)
	_boss._pos = _boss.rest
	_boss.intro_f = 1
	_boss.opening_left.clear()
	_boss.gap_f = 9999
	for i: int in 4:
		await get_tree().physics_frame
	_boss.health.hp = 1
	_boss._begin_plea()
	for i: int in 60:  # it drifts to where it falls
		await get_tree().physics_frame


func test_the_rule_is_data_attack_kills_hold_interact_spares() -> void:
	var c: Dictionary = BossChoice.cfg()
	assert_str(String(c["kill_action"])).is_equal("attack_a")
	assert_str(String(c["spare_action"])).is_equal("interact")
	assert_bool(c.has("spare_item")).is_false()
	assert_bool(Sapheart.data().has("spare_hold_f")).override_failure_message("the Sapheart inherits the shared hold").is_false()


func test_a_blow_at_the_plea_kills_it() -> void:
	await _plea(300.0)
	var info: HitInfo = HitInfo.new()
	info.attacker = _hero
	info.team = &"hero"
	info.damage = 1
	_boss._on_hit(info)
	assert_str(String(_boss.result)).is_equal("killed")


func test_holding_interact_near_it_spares_it_with_the_shared_hold() -> void:
	BossChoice.cfg()["spare_hold_f"] = 20
	await _plea(300.0)
	_hero.global_position.x = _boss.global_position.x - 40.0
	Input.action_press(&"interact")
	for i: int in 26:
		await get_tree().physics_frame
	Input.action_release(&"interact")
	assert_str(String(_boss.result)).is_equal("spared")
	assert_str(String(GameState.sapheart_result)).is_equal("spared")


func test_holding_far_away_never_spares() -> void:
	await _plea(300.0)
	_hero.global_position.x = _boss.global_position.x + (-250.0 if _boss.global_position.x > 330.0 else 250.0)
	Input.action_press(&"interact")
	for i: int in 80:
		await get_tree().physics_frame
	Input.action_release(&"interact")
	assert_str(String(_boss.result)).is_equal("")


## Run 36 P0: the pinned rows back ON once the suite ends (after_test is also called mid-test by some cases, so it never unpins).
func after() -> void:
	F2Tunables.set_value(R35Combat.MOMENT_ROW, true)


# Run 61 flip proof (the lead's helper, docs/goal61/FLIP_PROOF.md): this suite reads the OLD (OFF) side of these rows; pinned OFF for each case, restored after.
const _R61_PINNED: Array[StringName] = [&"r61_no_choice"]
var _r61_saved: Dictionary = {}


func _r61_pin_rows() -> void:
	for id: StringName in _R61_PINNED:
		if not _r61_saved.has(id):  # a re-pin after a clear keeps the first saved value
			_r61_saved[id] = F2Tunables.value(id)
		F2Tunables.set_value(id, false)


func _r61_unpin_rows() -> void:
	for id: StringName in _r61_saved:
		var v: Variant = _r61_saved[id]
		F2Tunables.set_value(id, v if v != null else _r61_default(id))
	_r61_saved.clear()


func _r61_default(id: StringName) -> bool:
	match id:
		&"r61_yard": return F2Tunables.R61_YARD_DEFAULT
		&"r61_menu": return F2Tunables.R61_MENU_DEFAULT
		&"r61_death": return F2Tunables.R61_DEATH_DEFAULT
		&"r61_feel": return F2Tunables.R61_FEEL_DEFAULT
		&"r61_no_choice": return F2Tunables.R61_NO_CHOICE_DEFAULT
		&"r61_route": return F2Tunables.R61_ROUTE_DEFAULT
		&"r61_snow": return F2Tunables.R61_SNOW_DEFAULT
		&"r61_sfx": return F2Tunables.R61_SFX_DEFAULT
		&"r61_songs": return F2Tunables.R61_SONGS_DEFAULT
	return false
