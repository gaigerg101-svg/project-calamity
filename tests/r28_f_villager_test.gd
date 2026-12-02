extends GdUnitTestSuite
## Run 28 lane F (for lane O's town): the three villagers' drawings load as NpcArt (assets/npc/villagerN/), have idle + gesture + talk,
## stand on their feet (the anchor is the lowest opaque row), and their scenes (game/npc/villagerN.tscn) load.


func test_three_villagers_load_with_idle_gesture_and_talk() -> void:
	for n: int in [1, 2, 3]:
		var id: StringName = StringName("villager%d" % n)
		var art: EnemyArt = NpcArt.get_for(id)
		assert_object(art).override_failure_message("%s has no drawings" % id).is_not_null()
		for c: StringName in [&"idle", &"gesture", &"talk"]:
			assert_bool(art.has_clip(c)).override_failure_message("%s lacks %s" % [id, c]).is_true()
		var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/npc/%s/%s.json" % [id, id])) as Dictionary
		var img: Image = (load("res://assets/npc/%s/%s.png" % [id, id]) as Texture2D).get_image()
		var cell: Array = meta["cell"] as Array
		var ay: int = int((meta["anchor"] as Array)[1])
		var lowest: int = -1
		for y: int in int(cell[1]):
			for x: int in int(cell[0]):
				if img.get_pixel(x, y).a > 0.5:
					lowest = y
					break
		assert_int(lowest).override_failure_message("%s feet row %d vs anchor %d" % [id, lowest, ay]).is_between(ay - 1, ay)
		var ps: PackedScene = load("res://game/npc/%s.tscn" % id) as PackedScene  # (not instanced: StoryNpc builds its parts in _init)
		assert_object(ps).is_not_null()
		assert_bool(ps.can_instantiate()).is_true()
