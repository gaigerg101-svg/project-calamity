extends GdUnitTestSuite
## Run 29 W: the two new looks behind their F2 rows (OFF until judged): F2 WORLD > R29 FOREST PROPS swaps a Forest chunk's play art for
## its recoloured twin (<name>_r29.png); F2 WORLD > R29 SAPHEART ARENA points the arena at art/arenas/forest/sapheart/. OFF = Run 28.

var _chunk: Node = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	ShowcaseRoute.register_f2()


func after_test() -> void:
	if is_instance_valid(_chunk):
		_chunk.free()
	_chunk = null
	F2Tunables.clear_for_test()


func _play_path(on: bool) -> String:
	F2Tunables.set_value(ShowcaseRoute.PROPS_ROW, on)
	_chunk = (load("res://rooms/forest/chunks/s0.tscn") as PackedScene).instantiate()
	add_child(_chunk)
	var p: String = ((_chunk.get_node("Play") as Sprite2D).texture as Texture2D).resource_path
	_chunk.free()
	_chunk = null
	return p


func test_forest_props_row_swaps_the_play_art() -> void:
	assert_bool(F2Tunables.get_b(ShowcaseRoute.PROPS_ROW, false)).override_failure_message("defaults ON (Run 30, GG decision 5)").is_true()
	F2Tunables.set_value(ShowcaseRoute.CLEAN_ROW, false)  # Run 30: the R29 twin itself (R30 FOREST CLEAN OFF)
	assert_str(_play_path(false)).is_equal("res://art/arenas/forest/s0_play.png")
	assert_str(_play_path(true)).is_equal("res://art/arenas/forest/s0_play_r29.png")


func test_sapheart_arena_row_picks_the_painted_bands() -> void:
	F2Tunables.set_value(ShowcaseRoute.ARENA_ROW, false)
	assert_str(ShowcaseRoute.arena_dir()).is_equal("")
	F2Tunables.set_value(ShowcaseRoute.ARENA_ROW, true)
	assert_str(ShowcaseRoute.arena_dir()).is_equal(ShowcaseRoute.ARENA_DIR)
	for n: String in ["arena_back", "arena_mid", "arena_play", "arena_fg"]:
		assert_bool(ResourceLoader.exists(ShowcaseRoute.ARENA_DIR + n + ".png")).override_failure_message(n).is_true()


func test_road_swaps_props_and_deck_with_the_row() -> void:
	R30BridgeSwap.register_f2()
	F2Tunables.set_value(R30BridgeSwap.ROW, false)  # Run 30: R30 BRIDGE's ON side owns the deck (tests/r30_a_bridge_test.gd); this pins R29's twin
	for on: bool in [false, true]:
		F2Tunables.set_value(ShowcaseRoute.PROPS_ROW, on)
		_chunk = (load("res://rooms/story/spaces/road.tscn") as PackedScene).instantiate()
		add_child(_chunk)
		await get_tree().process_frame
		var play: String = ((_chunk.find_child("Art_play", true, false) as Sprite2D).texture as Texture2D).resource_path
		var deck: String = ((_chunk.find_child("DeckArt", true, false) as Sprite2D).texture as Texture2D).resource_path
		assert_str(play).override_failure_message("play %s" % on).is_equal("res://art/arenas/road/play_r29.png" if on else "res://art/arenas/road/play.png")
		assert_str(deck).override_failure_message("deck %s" % on).is_equal("res://art/arenas/road/deck_r29.png" if on else "res://art/arenas/road/deck.png")
		_chunk.free()
		_chunk = null
