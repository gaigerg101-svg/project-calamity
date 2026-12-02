extends GdUnitTestSuite
## Run 30 A (GG note 17): F2 WORLD > R30 BRIDGE ON points the road's DeckArt at the redrawn deck (deck_r30.png); OFF keeps Run 29's.

var _root: Node = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	R30BridgeSwap.register_f2()
	ShowcaseRoute.register_f2()


func after_test() -> void:
	if is_instance_valid(_root):
		_root.free()
	_root = null
	F2Tunables.clear_for_test()


func _deck_path(on: bool) -> String:
	F2Tunables.set_value(R30BridgeSwap.ROW, on)
	_root = (load("res://rooms/story/spaces/road.tscn") as PackedScene).instantiate()
	add_child(_root)
	for i: int in 4:
		await get_tree().process_frame
	var p: String = ((_root.find_child("DeckArt", true, false) as Sprite2D).texture as Texture2D).resource_path
	_root.free()
	_root = null
	return p


func test_the_row_swaps_the_deck() -> void:
	assert_str(await _deck_path(true)).is_equal(R30BridgeSwap.ART)
	assert_str(await _deck_path(false)).is_not_equal(R30BridgeSwap.ART)
