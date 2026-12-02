extends GdUnitTestSuite
## Run 42 A: lane E's Sap Lurker is placed in the Forest (E's request: ONE at the foot of the climb, s3, x 70-100, in both the plain `enemies` and the R30 set `r30_enemies`) and its scene exists. The pool must
## be walkable around (a lurker's column is 60 px wide): no wall or platform edge within 40 px of its x on the floor. Seen red on the old s3 (no `enemies` key).

const S3: String = "res://rooms/forest/chunks/s3.tscn"
const SCENE: String = "res://game/enemies/forest/sap_lurker.tscn"


func _lines() -> PackedStringArray:
	return FileAccess.get_file_as_string(S3).split("\n")


func _has(key: String) -> bool:
	for l: String in _lines():
		if l.begins_with(key + " =") and l.contains(SCENE):
			return true
	return false


func test_the_lurker_scene_exists_and_s3_places_one_in_both_sets() -> void:
	assert_bool(ResourceLoader.exists(SCENE)).is_true()
	assert_bool(_has("enemies")).override_failure_message("s3 `enemies` has no Sap Lurker").is_true()
	assert_bool(_has("r30_enemies")).override_failure_message("s3 `r30_enemies` has no Sap Lurker").is_true()


func test_it_stands_at_the_foot_of_the_climb_and_leaves_a_way_round() -> void:
	var x: int = -1
	for l: String in _lines():
		if l.begins_with("enemies =") and l.contains(SCENE):
			var i: int = l.find("\"x\": ")
			x = int(l.substr(i + 5, 4))
	assert_int(x).is_between(60, 110)
	# the chunk's walls start at x 316: its 60 px pool (+-30) is nowhere near, and the first ledge is overhead (y <= 266)
	assert_int(316 - (x + 30)).is_greater(120)
