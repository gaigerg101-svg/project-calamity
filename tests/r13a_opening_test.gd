extends GdUnitTestSuite
## Run 13 lane A: the opening fall (rooms/finale/opening.tscn): verbs come one at a time, he cannot die, and it never blocks: with no input at all it still reaches
## the catch (each lesson is shown at most three times).

const ROOM: String = "res://rooms/finale/opening.tscn"

var _room: OpeningFall


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false
	GameState.reset()
	Projectile.clear_pool()


func after_test() -> void:
	for a: StringName in [&"move_left", &"move_right", &"jump", &"dash", &"attack_a", &"parry", &"grapple"]:
		Input.action_release(a)
	if is_instance_valid(_room):
		_room.get_parent().remove_child(_room)
		_room.queue_free()
	_room = null
	HeroHud.enabled = true
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _load() -> void:
	var old: Node = get_tree().root.get_node_or_null("World")
	if old != null:
		get_tree().root.remove_child(old)
		old.queue_free()
	_room = (load(ROOM) as PackedScene).instantiate() as OpeningFall
	_room.name = "World"
	get_tree().root.add_child(_room)
	await _wait(2)


func test_the_push_puts_him_in_a_fall_with_only_drift() -> void:
	await _load()
	for i: int in 200:
		await _wait(1)
		if _room.stage == &"lesson":
			break
	assert_str(String(_room.stage)).is_equal("lesson")
	assert_object(_room.hero.fall_frame).is_not_null()
	assert_bool(_room.frame.infinite_life).is_true()
	for v: StringName in [&"dash", &"flare", &"attack", &"parry", &"grapple"]:
		assert_bool(_room.frame.allows(v)).override_failure_message("%s should not be taught yet" % v).is_false()


func test_with_no_input_it_still_reaches_the_catch() -> void:
	await _load()
	# Run 17 C (GG: "tutorial in the sky needs to be way shorter"): 3 lessons, no grapple; with no input each is shown once (no retries), and
	# the opening still reaches the catch
	var lessons: Array = _room.data.get("lessons", []) as Array
	var hp_min: int = 99
	for i: int in 6000:
		await _wait(1)
		hp_min = mini(hp_min, _room.hero.hp)
		if _room.stage == &"over":
			break
	assert_str(String(_room.stage)).override_failure_message("stuck at lesson %d stage %s" % [_room.lesson, _room.stage]).is_equal("over")
	assert_int(_room.lessons_done.size()).is_equal(lessons.size())
	assert_int(hp_min).is_greater(0)
	print("R13A OPENING: no-input run reached the catch in %.1f s" % (float(_room.ticks) / 60.0))


## Run 17 C (GG): the sky tutorial is short: at most 3 lessons (move, attack, parry), each done on its first success, no retries.
func test_the_opening_is_short() -> void:
	await _load()
	var lessons: Array = _room.data.get("lessons", []) as Array
	assert_int(lessons.size()).is_less_equal(3)
	var ids: Array[String] = []
	for l: Variant in lessons:
		ids.append(String((l as Dictionary).get("id", "")))
		assert_int(int((l as Dictionary).get("reps", 1))).is_equal(1)
	assert_array(ids).contains_exactly(["drift", "attack", "parry"])
	assert_int(int(_room.data.get("retries", 2))).is_equal(0)
