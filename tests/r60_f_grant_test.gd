extends GdUnitTestSuite
## Run 60 F (U8, UI > R60 FRAME): the Cairnspire card lists what Kit.unlock_rest() gives: one "<key cap>  <word>" line per move he does not
## own yet (UI words only), read just before the grant; nothing outside the story. Pins r60_frame ON and OFF.


func before_test() -> void:
	F2Tunables.clear_for_test()
	R60Scope.register_f2()
	Kit.reset_for_test()
	Kit.force_active = 1
	_r62_pin_rows()  # Run 62 flip proof


func after_test() -> void:
	_r62_unpin_rows()  # Run 62 flip proof
	Kit._owned.clear()
	Kit.reset_for_test()
	F2Tunables.end_test()


func test_the_moves_he_does_not_own_are_listed() -> void:
	F2Tunables.set_value(R60Scope.ROW_FRAME, true)
	for k: StringName in [&"weapon", &"mana", &"glow", &"parry", &"dash", &"run_trail", &"double_jump", &"tab", &"level"]:
		Kit._owned[k] = true
	var lines: Array[String] = R60Frame.missing_moves()
	var words: String = " | ".join(lines)
	assert_bool(words.contains("GRAPPLE")).is_true()
	assert_bool(words.contains("GLIDE")).is_true()
	assert_bool(words.contains("SECOND DASH")).is_true()
	assert_bool(words.contains("PARRY")).is_false()  # owned: not given again
	assert_bool(words.contains("JUMP TWICE")).is_false()
	for l: String in lines:
		assert_int(l.find("  ")).is_greater(0)  # "<key cap>  <word>"


func test_nothing_outside_the_story() -> void:
	F2Tunables.set_value(R60Scope.ROW_FRAME, true)
	Kit.force_active = 0
	assert_array(R60Frame.missing_moves()).is_empty()


# ------------------------------------------------------------------ U12 (the leftovers)
func test_route_rooms_bar_damage_digits() -> void:
	for p: String in ["res://rooms/forest/forest.tscn", "res://rooms/snow/ridge.tscn", "res://rooms/wasteland/place44.tscn", "res://rooms/boss/wasteland_r57.tscn"]:
		assert_bool(R60Frame.route_room(p)).override_failure_message(p).is_true()
	assert_bool(R60Frame.route_room("res://rooms/test/movement_lab.tscn")).is_false()  # the labs keep their numbers


func test_an_empty_line_waits_nothing_with_the_row_on() -> void:
	var who: Node2D = Node2D.new()
	add_child(who)
	F2Tunables.set_value(R60Scope.ROW_FRAME, true)
	assert_float(ForestLevel.say("r60f_no_such_line", who)).is_equal(0.0)
	F2Tunables.set_value(R60Scope.ROW_FRAME, false)
	assert_float(ForestLevel.say("r60f_no_such_line", who)).is_equal(4.0)  # Run 59 exactly
	who.free()


# Run 62 flip proof (the lead's helper, docs/goal62/FLIP_PROOF.md): this suite reads the OLD (OFF) side of these rows; pinned OFF for each case, restored after.
const _R62_PINNED: Array[StringName] = [&"r62_no_dialogue"]
var _r62_saved: Dictionary = {}


func _r62_pin_rows() -> void:
	for id: StringName in _R62_PINNED:
		if not _r62_saved.has(id):  # a re-pin after a clear keeps the first saved value
			_r62_saved[id] = F2Tunables.value(id)
		F2Tunables.set_value(id, false)


func _r62_unpin_rows() -> void:
	for id: StringName in _r62_saved:
		var v: Variant = _r62_saved[id]
		F2Tunables.set_value(id, v if v != null else _r62_default(id))
	_r62_saved.clear()


func _r62_default(id: StringName) -> bool:
	match id:
		&"r62_no_dialogue": return F2Tunables.R62_NO_DIALOGUE_DEFAULT
		&"r62_titles": return F2Tunables.R62_TITLES_DEFAULT
		&"r62_map": return F2Tunables.R62_MAP_DEFAULT
		&"r62_concise": return F2Tunables.R62_CONCISE_DEFAULT
		&"r62_boss_ends": return F2Tunables.R62_BOSS_ENDS_DEFAULT
		&"r62_dash_key": return F2Tunables.R62_DASH_KEY_DEFAULT
		&"r62_sling": return F2Tunables.R62_SLING_DEFAULT
	return false
