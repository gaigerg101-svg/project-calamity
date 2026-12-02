extends GdUnitTestSuite
## Run 43 lead: every enemy scene a Forest chunk names is in ForestRoom.ENEMY_SCENES (the chunk spawner skips any scene missing from the
## cache, silently: Run 42's Sap Lurker in s3 never spawned in the real Forest while every test instanced it directly).

const CHUNK_DIR: String = "res://rooms/forest/chunks/"


func test_every_enemy_a_forest_chunk_names_is_in_the_spawner_list() -> void:
	var missing: Array[String] = []
	var re: RegEx = RegEx.create_from_string("res://game/enemies/[^\"]+\\.tscn")
	var names: PackedStringArray = DirAccess.get_files_at(CHUNK_DIR)
	assert_int(names.size()).is_greater(0)
	for f: String in names:
		if not f.ends_with(".tscn"):
			continue
		var txt: String = FileAccess.get_file_as_string(CHUNK_DIR + f)
		for m: RegExMatch in re.search_all(txt):
			var p: String = m.get_string()
			if not ForestRoom.ENEMY_SCENES.has(p) and not missing.has(p):
				missing.append(p)
	assert_array(missing).override_failure_message("chunk enemies the spawner skips: %s" % [missing]).is_empty()
