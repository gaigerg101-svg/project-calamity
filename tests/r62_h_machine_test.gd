extends GdUnitTestSuite
## Run 62 lane H: the Iron Procession's stand rebaked on its own rig (tools/r62h/rig57h.py: rig57's POSES with the stand swapped, main's sheets
## kept for every other row, tools/r57d/pack57.py): the stand is 8 drawings x 5 ticks on the same 40-tick loop (was 4 cells, 2 distinct, each
## pose 20 ticks: the trailer's card shot); every other pose keeps its drawings' count, holds and loop exactly (no tick of the fight moves).
## Pixel identity of every other pose against main: python tools/r62h/verify57h.py (OTHER POSES IDENTICAL). Reads no row (art data only).

const OTHERS: Dictionary = {"walk": [12, 48], "brace": [6, 28], "stomp": [11, 60], "ram": [6, 24], "ram_skid": [3, 12], "ram_recover": [4, 16],
	"aim": [6, 32], "kneel": [6, 36], "kneel_rise": [4, 20], "air": [9, 48], "coil": [6, 32], "squat": [8, 42], "squat_rise": [4, 20],
	"shed": [6, 60], "plea": [6, 44], "hop": [6, 12], "wreck": [4, 30], "sweep": [10, 66]}


func _data() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(R57RigPlayer.DATA_PATH)) as Dictionary


func test_the_stand_is_eight_drawings_on_the_same_loop() -> void:
	var st: Dictionary = (_data()["poses"] as Dictionary)["stand"] as Dictionary
	assert_int(int(st["frames"])).is_equal(8)
	var total: int = 0
	for h: Variant in st["holds"] as Array:
		assert_int(int(h)).is_less_equal(12)
		total += int(h)
	assert_int(total).is_equal(40)
	assert_bool(bool(st["loop"])).is_true()
	assert_int((st["anchors"] as Array).size()).is_equal(8)
	var packed: Dictionary = (_data()["packed"] as Dictionary)["body_front"] as Dictionary
	for i: int in 8:
		assert_bool(packed.has("%d_%d" % [int(st["row"]), i])).override_failure_message("stand drawing %d not packed" % i).is_true()


func test_every_other_pose_keeps_its_ticks() -> void:
	var poses: Dictionary = _data()["poses"] as Dictionary
	for k: Variant in OTHERS.keys():
		var p: Dictionary = poses[k] as Dictionary
		var total: int = 0
		for h: Variant in p["holds"] as Array:
			total += int(h)
		assert_int(int(p["frames"])).override_failure_message("%s drawings" % k).is_equal(int((OTHERS[k] as Array)[0]))
		assert_int(total).override_failure_message("%s ticks" % k).is_equal(int((OTHERS[k] as Array)[1]))
