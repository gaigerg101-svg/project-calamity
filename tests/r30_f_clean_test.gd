extends GdUnitTestSuite
## Run 30 F item 1 (GG note 16): F2 WORLD > R30 FOREST CLEAN (ON) points every Forest chunk at its prop-less play art
## (s<N>_play_r30.png, tools/r30/f_forest_clean.py); OFF = Run 29's recoloured props (s<N>_play_r29.png). The manifest lists no removed prop.

var _chunk: Node = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	ShowcaseRoute.register_f2()


func after_test() -> void:
	if is_instance_valid(_chunk):
		_chunk.free()
	_chunk = null
	F2Tunables.clear_for_test()


func _play_path(i: int) -> String:
	_chunk = (load("res://rooms/forest/chunks/s%d.tscn" % i) as PackedScene).instantiate()
	add_child(_chunk)
	var p: String = ((_chunk.get_node("Play") as Sprite2D).texture as Texture2D).resource_path
	_chunk.free()
	_chunk = null
	return p


func test_clean_row_defaults_on_and_swaps_every_chunk() -> void:
	F2Tunables.set_value(&"r31_climb_tree", false)  # Run 31 lead (gate): R31 CLIMB TREE (ON) swaps s3 to its r31 picture; this case pins Run 30's clean chunks
	assert_bool(F2Tunables.get_b(ShowcaseRoute.CLEAN_ROW, false)).is_true()
	for i: int in 7:
		assert_str(_play_path(i)).is_equal("res://art/arenas/forest/s%d_play_r30.png" % i)
	F2Tunables.set_value(ShowcaseRoute.CLEAN_ROW, false)
	assert_str(_play_path(0)).is_equal("res://art/arenas/forest/s0_play_r29.png")


func test_manifest_has_no_removed_prop() -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://art/arenas/forest/props.json")) as Dictionary
	var gone: Array = d.get("removed_r30", []) as Array
	assert_int(gone.size()).is_greater_equal(20)
	for it: Variant in (d.get("items", []) as Array):
		assert_bool(gone.has(String((it as Dictionary).get("id", "")))).is_false()
	for n: String in ["axe_stump", "dead_camp", "trail_sign", "sap_buckets"]:
		assert_bool(gone.has(n)).override_failure_message(n).is_true()
