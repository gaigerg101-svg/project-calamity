extends GdUnitTestSuite
## Run 53 lead (step 0 item 7): the six R53 rows exist OFF and start with register_r48(); R53Scope keeps the Snow rows in the Snow / Wasteland and
## the BEGIN rows on the BEGIN route (REDTEAM 1); the one overlay loader calls each lane's hook only when its row acts there; HitFeedback asks
## R53Feel only inside the scope (a hit outside it freezes exactly as Run 52).

const ROWS: Array[StringName] = [&"r53_flow", &"r53_flow_begin", &"r53_look", &"r53_look_begin", &"r53_audio", &"r53_world_anim"]


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.register_r53()
	for id: StringName in ROWS:
		F2Tunables.set_value(id, false)
	R53Scope.force = -1
	R53Overlay.log.clear()


func after_test() -> void:
	R53Scope.force = -1
	R53Overlay.log.clear()
	F2Tunables.end_test()


func test_rows_registered_at_their_defaults() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.register_r48()
	var defaults: Dictionary = {&"r53_flow": F2Tunables.R53_FLOW_DEFAULT, &"r53_flow_begin": F2Tunables.R53_FLOW_BEGIN_DEFAULT, &"r53_look": F2Tunables.R53_LOOK_DEFAULT,
		&"r53_look_begin": F2Tunables.R53_LOOK_BEGIN_DEFAULT, &"r53_audio": F2Tunables.R53_AUDIO_DEFAULT, &"r53_world_anim": F2Tunables.R53_WORLD_ANIM_DEFAULT}
	for id: StringName in ROWS:
		assert_bool(F2Tunables.r53_row(id)).override_failure_message(String(id)).is_equal(bool(defaults[id]))  # each row at its shipped default (the lead flips defaults after the look)
	assert_bool(F2Tunables.R53_FLOW_BEGIN_DEFAULT).is_true()  # R58: ON by default since Run 58 (was: the showcase rule: the BEGIN rows stay OFF)
	assert_bool(F2Tunables.R53_LOOK_BEGIN_DEFAULT).is_false()


func test_scope_keeps_each_row_in_its_place() -> void:
	for id: StringName in ROWS:
		F2Tunables.set_value(id, true)
	R53Scope.force = 0  # the Hall, the Fall, the Trials, a test room
	assert_bool(R53Scope.flow() or R53Scope.look() or R53Scope.audio() or R53Scope.world_anim()).is_false()
	R53Scope.force = 1
	assert_bool(R53Scope.flow() and R53Scope.look() and R53Scope.audio() and R53Scope.world_anim()).is_true()
	R53Scope.force = 2
	assert_bool(R53Scope.flow() and R53Scope.look() and R53Scope.world_anim()).is_true()
	assert_bool(R53Scope.audio()).is_false()  # no BEGIN audio row
	F2Tunables.set_value(&"r53_flow_begin", false)
	F2Tunables.set_value(&"r53_look_begin", false)
	assert_bool(R53Scope.flow() or R53Scope.look() or R53Scope.world_anim()).is_false()  # the Snow rows never act on the BEGIN route
	R53Scope.force = 1
	F2Tunables.set_value(&"r53_flow", false)
	assert_bool(R53Scope.flow()).is_false()


func test_scope_reads_the_tree() -> void:
	R53Scope.force = -1
	assert_int(R53Scope.where()).is_equal(0)
	var n: Node2D = Node2D.new()
	n.add_to_group(&"snow_room")
	get_tree().root.add_child(n)
	assert_int(R53Scope.where()).is_equal(1)
	n.free()
	assert_int(R53Scope.where()).is_equal(0)


func test_overlay_calls_only_rows_that_act() -> void:
	var room: Node2D = Node2D.new()
	R53Scope.force = 1
	R53Overlay.apply(room, "snow", "trail")
	assert_array(R53Overlay.log).is_empty()  # every row OFF: nothing read, nothing called
	F2Tunables.set_value(&"r53_look", true)
	R53Overlay.apply(room, "snow", "trail")
	assert_array(R53Overlay.log).is_equal(["look:snow/trail"])
	R53Overlay.log.clear()
	R53Scope.force = 0
	F2Tunables.set_value(&"r53_flow", true)
	F2Tunables.set_value(&"r53_audio", true)
	R53Overlay.apply(room, "hall", "chamber")
	assert_array(R53Overlay.log).is_empty()
	room.free()


func test_missing_overlay_is_empty() -> void:
	assert_dict(R53Overlay.read("flow_r53", "snow", "no_such_room")).is_empty()
