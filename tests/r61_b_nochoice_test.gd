extends GdUnitTestSuite
## Run 61 lane B, N22 (GG 1 Dec: "remove kill and spare its too much at this point"; SNOW BOSS > R61 NO CHOICE): with the row ON no route boss
## enters its plea at all: the plea state is never set, the music's "drop" cue (the choice track's trigger) is never emitted, and it goes
## straight to its own death (state "kill"); with the row OFF the plea is Run 60's. One case per route boss: the Rot Serpent, Rimefang (the den),
## the Iron Procession, the final boss at Cairnspire.
## Seen red: before the check moved to the top of _begin_plea the Rot Serpent emitted "drop" first (S's clip: ost_12_choice started at 21.2 s).
## Pins: R61 NO CHOICE on both sides; the rooms freed in after_test.

var _room: Node = null
var _cues: Array[StringName] = []


func before_test() -> void:
	F2Tunables.clear_for_test()
	R61Scope.register_f2()
	R59Scope.register_f2()
	F2Tunables.set_value(R59Scope.ROW_FINAL_BOSS, true)
	HeroHud.enabled = false
	GameState.reset()
	R59Arena.reset_for_test()
	R59Boss.reset_for_test()
	R59Route.reset_for_test()
	R59Boss.force_standin = true
	R59Arena.skip_entrance = true
	R59Arena.no_auto_reload = true
	WastelandRoom.entry = Vector2.INF
	_cues.clear()
	GameState.music_cue.connect(_on_cue)


func after_test() -> void:
	if GameState.music_cue.is_connected(_on_cue):
		GameState.music_cue.disconnect(_on_cue)
	if is_instance_valid(_room):
		_room.free()
	_room = null
	BossDeath.release_all()
	R59Arena.reset_for_test()
	R59Boss.reset_for_test()
	R59Route.reset_for_test()
	WastelandRoom.entry = Vector2.INF
	F2Tunables.end_test()


func _on_cue(c: StringName) -> void:
	_cues.append(c)


func _plea_of(scene: String, no_choice: bool) -> Node:
	F2Tunables.set_value(R61Scope.ROW_NO_CHOICE, no_choice)
	_room = (load(scene) as PackedScene).instantiate()
	get_tree().root.add_child(_room)
	await get_tree().physics_frame
	var b: Node = _room.get(&"boss") as Node
	assert_object(b).is_not_null()
	_cues.clear()
	b.call(&"_begin_plea")
	return b


func _check(scene: String) -> void:
	var b_on: Node = await _plea_of(scene, true)
	assert_str(String(b_on.get(&"state"))).is_not_equal("plea")
	assert_str(String(b_on.get(&"state"))).is_equal("kill")
	assert_bool(_cues.has(&"drop")).is_false()
	_room.free()
	_room = null
	BossDeath.release_all()
	var b_off: Node = await _plea_of(scene, false)
	assert_str(String(b_off.get(&"state"))).is_equal("plea")


func test_rot_serpent() -> void:
	await _check("res://rooms/boss/forest_boss.tscn")


func test_rimefang_den() -> void:
	await _check("res://rooms/snow/boss49/arena49.tscn")


func test_iron_procession() -> void:
	await _check("res://rooms/boss/wasteland_r57.tscn")


func test_final_boss() -> void:
	R59Arena.hero_spawn = Vector2(1100.0, 296.0)
	await _check("res://rooms/boss/cairnspire_r59.tscn")
