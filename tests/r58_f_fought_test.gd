extends GdUnitTestSuite
## Run 58 F (Build 1's BEGIN walk failed on a false "boss not fought: forest:s5 (330 of 330)"): the walk's fought-check files each look
## under the boss's own ROOM (its scene path), never the walk's context. The exact sequence of Build 1: one look while the context still
## read forest:s5 but the boss room was already the scene (330 of 330), then the fight in that room down to 1 of 330: no fail. A boss that
## really was never fought still fails. Seen red: filed by context, the first look made its own "forest:s5" place and failed.

const WALK: String = "res://tools/bots/walkthrough.gd"
const ROOM: String = "res://rooms/boss/forest_boss.tscn"


func _walk() -> GDScript:
	return load(WALK) as GDScript


func test_a_look_in_the_gap_before_the_context_changes_files_under_the_room_and_does_not_fail() -> void:
	var w: GDScript = _walk()
	var fights: Dictionary = {}
	w.call(&"r58f_file", fights, ROOM, 330, 330)  # Build 1's look at 398.6-401.0 s: ctx still forest:s5, the scene already the boss room
	for hp: int in [330, 280, 200, 120, 40, 1]:
		w.call(&"r58f_file", fights, ROOM, hp, 330)
	assert_int(fights.size()).is_equal(1)
	assert_int(int((fights[ROOM] as Dictionary)["min"])).is_equal(1)
	assert_array(w.call(&"r58f_verdicts", fights) as Array).is_empty()


func test_a_boss_never_fought_still_fails() -> void:
	var w: GDScript = _walk()
	var fights: Dictionary = {}
	for i: int in 5:
		w.call(&"r58f_file", fights, ROOM, 330, 330)
	var v: Array = w.call(&"r58f_verdicts", fights) as Array
	assert_int(v.size()).is_equal(1)
	assert_str(String(v[0])).contains("boss not fought")


func test_the_same_sequence_filed_by_the_walks_context_fails_as_build_1_did() -> void:
	var w: GDScript = _walk()
	var fights: Dictionary = {}
	w.call(&"r58f_file", fights, "forest:s5", 330, 330)  # the old key: the walk's context at that look
	for hp: int in [330, 200, 1]:
		w.call(&"r58f_file", fights, "forest:boss", hp, 330)
	var v: Array = w.call(&"r58f_verdicts", fights) as Array
	assert_int(v.size()).is_equal(1)
	assert_str(String(v[0])).contains("forest:s5")
