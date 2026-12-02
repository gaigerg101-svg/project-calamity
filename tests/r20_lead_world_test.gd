extends GdUnitTestSuite
## Run 20 lead (lane D): the weak backdrops replaced. The Bottom's far layer is the PixelLab coast + ribs (not the code-drawn sine ranges),
## its sky has no black gap under it, the Lip wears the walkway's arcade (F2 WORLD > LIP ARCADE).

func before_test() -> void:
	F2Tunables.clear_for_test()


func after_test() -> void:
	F2Tunables.end_test()


func test_the_bottom_far_layers_are_the_new_shore() -> void:
	var prov: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://art/kit/provenance.json")) as Dictionary
	for v: String in ["dawn", "storm", "sun"]:
		var p: String = "art/arenas/bottom/%s/10_far.png" % v
		assert_bool(prov.has(p)).is_true()
		assert_str(String((prov[p] as Dictionary)["script"])).is_equal("tools/r20/bottom_far.py")
		var far: Image = (load("res://" + p) as Texture2D).get_image()
		assert_object(far.get_size()).is_equal(Vector2i(1184, 760))
		# the coast's lake reaches the frame's floor: no clear row under the shore
		assert_float(far.get_pixel(600, 759).a).is_equal(1.0)
		var sky: Image = (load("res://art/arenas/bottom/%s/00_sky.png" % v) as Texture2D).get_image()
		assert_int(sky.get_height()).is_equal(390)  # the last row carried 90 rows down: no black band between the peaks


func test_the_lip_arcade_switch() -> void:
	var s: ChamberDressing.StoneShell = ChamberDressing.StoneShell.new()
	add_child(s)
	assert_bool(s.lip_arcade).is_true()
	assert_int(ChamberDressing.StoneShell.LIP_LANTERNS.size()).is_equal(2)
	s.queue_free()
