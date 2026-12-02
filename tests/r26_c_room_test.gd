extends GdUnitTestSuite
## Run 26 lane C: the room side of R26 ROOM POLISH that is code, not pictures: the hook rings move (data "hooks_r26") so their chains cross no
## chandelier or banner at the GG frames' camera stops (the Gallery's first ring hung its chain through a chandelier at the left stop, its
## second at the right stop; the Chapel's first through a banner); OFF = the Run 25 rings ("hooks").

const ROOM: String = "res://rooms/trials/trials_room.tscn"

var _room: TrialsRoom


func before_test() -> void:
	_drop_leftovers()
	F2Tunables.clear_for_test()
	TrialsRoom.register_f2()
	HeroHud.enabled = false
	GameState.reset()
	Trials.scene_handler = func(_p: String) -> void: pass
	Chain.scene_handler = func(_p: String) -> void: pass


func _drop_leftovers() -> void:
	for n: Node in get_tree().root.get_children():
		if n is TrialsRoom or String(n.name).begins_with("World"):
			get_tree().root.remove_child(n)
			n.free()


func after_test() -> void:
	if is_instance_valid(_room):
		_room.get_parent().remove_child(_room)
		_room.free()
	_room = null
	Trials.active = false
	Trials.chain = false
	Trials.room_index = -1
	Trials.scene_handler = Callable()
	Chain.scene_handler = Callable()
	HeroHud.enabled = true
	F2Tunables.end_test()


func _load(id: String) -> void:
	Trials.active = true
	Trials.chain = true
	for k: int in Trials.room_count():
		if String(Trials.room(k).get("id", "")) == id:
			Trials.room_index = k
	_room = (load(ROOM) as PackedScene).instantiate() as TrialsRoom
	_room.name = "World"
	get_tree().root.add_child(_room)
	await get_tree().physics_frame


func _xs() -> Array[int]:
	var out: Array[int] = []
	for h: Node2D in _room.hooks:
		out.append(roundi(h.position.x))
	return out


func _data_xs(id: String, key: String) -> Array[int]:
	var out: Array[int] = []
	for k: int in Trials.room_count():
		var rd: Dictionary = Trials.room(k)
		if String(rd.get("id", "")) == id:
			for hv: Variant in (rd.get(key, []) as Array):
				out.append(int((hv as Array)[0]))
	return out


func test_polish_off_keeps_the_run_25_rings() -> void:
	F2Tunables.set_value(TrialsRoom.POLISH_ROW, false)
	await _load("gallery")
	assert_array(_xs()).is_equal(_data_xs("gallery", "hooks"))


func test_polish_on_moves_the_rings_clear() -> void:
	await _load("gallery")  # the default (ON)
	var want: Array[int] = _data_xs("gallery", "hooks_r26")
	assert_int(want.size()).is_equal(2)
	assert_array(_xs()).is_equal(want)
	assert_array(_xs()).is_not_equal(_data_xs("gallery", "hooks"))


func test_yard_sky_is_on_by_default_and_swaps_only_the_far_plate() -> void:
	assert_bool(TrialsRoom.SKY_DEFAULT).is_true()  # R58: ON by default since Run 58
	F2Tunables.set_value(TrialsRoom.SKY_ROW, false)  # R58: the OFF side pinned (was the default)
	assert_bool(FileAccess.file_exists("res://art/arenas/trials/yard/far_r26sky.png")).is_true()
	await _load("yard")
	var off_tex: Texture2D = _far_texture()
	_room.get_parent().remove_child(_room)
	_room.free()
	F2Tunables.set_value(TrialsRoom.SKY_ROW, true)
	await _load("yard")
	var on_tex: Texture2D = _far_texture()
	assert_object(off_tex).is_not_null()
	assert_object(on_tex).is_not_null()
	assert_str(on_tex.resource_path).ends_with("far_r26sky.png")
	assert_str(off_tex.resource_path).ends_with("far.png")


func _far_texture() -> Texture2D:
	var bd: Node = _room.get_node_or_null(^"Backdrop_far")
	if bd == null:
		return null
	for prop: String in ["texture", "tex"]:
		var t: Variant = bd.get(prop)
		if t is Texture2D:
			return t as Texture2D
	for c: Node in bd.get_children():
		if c is Sprite2D:
			return (c as Sprite2D).texture
	return null
