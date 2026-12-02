extends GdUnitTestSuite
## Run 59 lane H (N18; N17 through lane F's API): the grey box's end. At 1 HP he kneels (the plea); a blow then KILLS him through BossDeath
## (fight_ended killed); holding INTERACT near him for 60 ticks SPARES him (fight_ended spared); either way R59Route keeps the result for the
## corridor's doors. R59 FINAL BOSS pinned ON (the arena does not read it).
## Seen red: with _check_lines not calling _begin_plea, test_one_hp_kneels fails (state idle).

const SCENE: String = "res://rooms/boss/cairnspire_r59.tscn"
var _room: R59Arena = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	R59Scope.register_f2()
	F2Tunables.set_value(R59Scope.ROW_FINAL_BOSS, true)
	HeroHud.enabled = false
	GameState.reset()
	R59Arena.reset_for_test()
	R59Boss.reset_for_test()
	R59Route.reset_for_test()
	R59Route.scene_handler = func(_p: String) -> void: pass
	WastelandRoom.entry = Vector2.INF
	R59Arena.skip_entrance = true
	R59Arena.no_auto_reload = true
	_r61_pin_rows()  # Run 61 flip proof


func after_test() -> void:
	_r61_unpin_rows()  # Run 61 flip proof
	Input.action_release(&"interact")
	if is_instance_valid(_room):
		_room.free()
	_room = null
	BossDeath.release_all()
	R59Arena.reset_for_test()
	R59Boss.reset_for_test()
	R59Route.reset_for_test()
	WastelandRoom.entry = Vector2.INF
	F2Tunables.end_test()


func _make() -> R59Boss:
	R59Arena.hero_spawn = Vector2(1460.0, 296.0)
	_room = (load(SCENE) as PackedScene).instantiate() as R59Arena
	get_tree().root.add_child(_room)
	return _room.boss


func _down(b: R59Boss) -> void:
	b.gap_f = 1000000
	b.health.take(b.health.max_hp)
	b._check_lines()


func test_one_hp_kneels() -> void:
	var b: R59Boss = _make()
	await get_tree().physics_frame
	await get_tree().physics_frame
	_down(b)
	assert_int(b.health.hp).is_equal(1)
	assert_str(String(b.state)).is_equal("plea")
	assert_int(b.phase).is_equal(2)


func test_a_blow_at_the_plea_kills() -> void:
	var b: R59Boss = _make()
	await get_tree().physics_frame
	await get_tree().physics_frame
	_down(b)
	for i: int in int(R59Boss.data().get("plea_grace_f", 30)) + 1:  # Run 60 B: the plea's first 30 ticks take no blow (a combo in flight is not a choice)
		await get_tree().physics_frame
	var info: HitInfo = HitInfo.new()
	info.damage = 3
	info.team = &"hero"
	assert_bool(b._on_hit(info)).is_true()
	assert_str(String(b.state)).is_equal("kill")
	for i: int in 400:
		await get_tree().physics_frame
		if b.state == &"done":
			break
	assert_str(String(_room.result)).is_equal("killed")
	assert_str(String(R59Route.result)).is_equal("killed")
	assert_bool(R59Route.final_done).is_true()


func test_holding_interact_spares() -> void:
	var b: R59Boss = _make()
	await get_tree().physics_frame
	await get_tree().physics_frame
	_down(b)
	_room.hero.global_position = b.global_position + Vector2(-40.0, 0.0)
	Input.action_press(&"interact")
	for i: int in 70 + int(R59Boss.data().get("spare_f", 120)) + 4:
		await get_tree().physics_frame
		if b.state == &"done":
			break
	Input.action_release(&"interact")
	assert_str(String(_room.result)).is_equal("spared")
	assert_str(String(R59Route.result)).is_equal("spared")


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
	return false
