extends GdUnitTestSuite
## Run 60 lane D (X5): the hall's painted bands (game/bosses/r59/r59_art_arena.gd, art/arenas/cairnspire_r59/hall.json, "on" since the lead's
## yes at 02:22). Forced off or F2 DESIRE > ARENA ART off it adds NOTHING (B's grey hall exactly, node for node); on, it adds the bands
## (far / mid / play / fg, each picture present and imported), hides B's grey plates (meta r56_grey) and adds or moves no collider. Pins
## r17c_arena_art (ArenaStack.ART_ROW) on both sides and r59_final_boss ON (the arena reads it only through B's code).

const SCENE: String = "res://rooms/boss/cairnspire_r59.tscn"
var _room: Node = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	ArenaStack.register_f2()
	R59Scope.register_f2()
	F2Tunables.set_value(R59Scope.ROW_FINAL_BOSS, true)
	F2Tunables.set_value(ArenaStack.ART_ROW, true)
	HeroHud.enabled = false
	GameState.reset()
	R59Arena.reset_for_test()
	R59Boss.reset_for_test()
	R59Arena.skip_entrance = true
	R59Arena.no_auto_reload = true
	R59ArtArena.force = -1
	WastelandRoom.entry = Vector2.INF


func after_test() -> void:
	if is_instance_valid(_room):
		_room.free()
	_room = null
	R59ArtArena.force = -1
	R59Arena.reset_for_test()
	R59Boss.reset_for_test()
	F2Tunables.clear_for_test()


func _make() -> Node:
	_room = (load(SCENE) as PackedScene).instantiate()
	add_child(_room)
	return _room


func _colliders(n: Node) -> int:
	var k: int = 1 if n is CollisionShape2D or n is CollisionPolygon2D else 0
	for c: Node in n.get_children():
		k += _colliders(c)
	return k


func test_forced_off_adds_nothing() -> void:
	var d: Dictionary = R59ArtArena.data()
	assert_bool(d.is_empty()).override_failure_message("hall.json missing").is_false()
	assert_bool(bool(d.get("on", false))).override_failure_message("hall.json is ON since the lead's yes (02:22)").is_true()
	R59ArtArena.force = 0
	var room: Node = _make()
	var before: int = room.get_child_count()
	assert_object(R59ArtArena.dress(room)).is_null()
	assert_int(room.get_child_count()).is_equal(before)


func test_data_on_paints_with_arena_art_on() -> void:
	var room: Node = _make()
	assert_object(R59ArtArena.dress(room)).is_not_null()


func test_arena_art_off_adds_nothing_even_forced() -> void:
	F2Tunables.set_value(ArenaStack.ART_ROW, false)
	R59ArtArena.force = 1
	var room: Node = _make()
	assert_object(R59ArtArena.dress(room)).is_null()
	assert_object(room.get_node_or_null(^"R60DHall")).is_null()


func test_forced_on_paints_hides_grey_and_keeps_colliders() -> void:
	R59ArtArena.force = 1
	var room: Node = _make()
	var cols: int = _colliders(room)
	var hall: R59ArtArena = R59ArtArena.dress(room)
	assert_object(hall).is_not_null()
	var pictures: int = 0
	for h: Node in hall.get_children():
		for s: Node in h.get_children():
			if s is Sprite2D and (s as Sprite2D).texture != null:
				pictures += 1
	assert_int(pictures).override_failure_message("bands placed").is_greater_equal(6)
	assert_int(_colliders(room)).is_equal(cols)
	var grey_shown: int = 0
	for n: Node in room.find_children("*", "CanvasItem", true, false):
		if n.has_meta(&"r56_grey") and (n as CanvasItem).visible:
			grey_shown += 1
	assert_int(grey_shown).override_failure_message("grey plates still drawn").is_equal(0)


func test_every_band_picture_exists() -> void:
	for bv: Variant in (R59ArtArena.data().get("bands", []) as Array):
		var path: String = String((bv as Dictionary).get("path", ""))
		assert_bool(ResourceLoader.exists(path)).override_failure_message(path).is_true()


func test_phase_two_turns_the_windows_crimson() -> void:
	R59ArtArena.force = 1
	var room: Node = _make()
	var hall: R59ArtArena = R59ArtArena.dress(room)
	assert_object(hall).is_not_null()
	var far: Sprite2D = null
	for h: Node in hall.get_children():
		var s: Sprite2D = h.get_node_or_null(^"far_0") as Sprite2D
		if s != null:
			far = s
	assert_object(far).is_not_null()
	var before: Texture2D = far.texture
	var boss: Node = room.get(&"boss") as Node
	assert_object(boss).is_not_null()
	boss.emit_signal(&"phase_changed", 2)
	assert_object(far.texture).is_not_same(before)
	assert_str(far.texture.resource_path).contains("far_p2")
