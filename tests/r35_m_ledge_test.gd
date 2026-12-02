extends GdUnitTestSuite
## Run 35 M item 4 (rule M5; GG 19 Nov: yes to "the double-jump ledge in the climb out"): measures what one jump and what a second jump reach, so the ledge can
## be placed where only the second jump gets there; pins the ledge's own geometry against these numbers.

const FLOOR_Y: float = MoveKit.FLOOR_Y
const FOREST_FLOOR_Y: float = 320.0  ## the Forest chunks' walk line

var _hero: Hero


func before_test() -> void:
	Loadout.reset_to_defaults()
	Loadout.persist = false
	F2Tunables.clear_for_test()
	HeroHud.enabled = false
	Kit.reset_for_test()
	Kit.force_active = 0


func after_test() -> void:
	Input.action_release(&"jump")
	Input.action_release(&"move_right")
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	Kit.reset_for_test()
	Loadout.reset_to_defaults()
	HeroHud.enabled = true
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


## Max rise (px above the floor) of a held jump, with a second jump pressed at tick `second_at` (-1 = none), holding right when `fwd`.
func _rise(second_at: int, fwd: bool = false) -> float:
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y), "crisp")
	_hero.has_double_jump = true  # the Sapheart's gift (Kit "double_jump"): one air jump
	_hero.air_jumps_left = _hero.air_jump_max()
	await _wait(8)
	var y0: float = _hero.global_position.y
	var best: float = 0.0
	if fwd:
		Input.action_press(&"move_right")
	Input.action_press(&"jump")
	await _wait(1)
	for t: int in 160:
		if second_at >= 0 and t == second_at:
			Input.action_release(&"jump")
			await _wait(1)
			Input.action_press(&"jump")
		await _wait(1)
		best = maxf(best, y0 - _hero.global_position.y)
	Input.action_release(&"jump")
	Input.action_release(&"move_right")
	MoveKit.drop(_hero)
	_hero = null
	return best


func test_what_one_jump_and_a_second_jump_reach() -> void:
	var one: float = await _rise(-1)
	print("R35 LEDGE: one held jump rises %.1f px" % one)
	var best_two: float = 0.0
	var best_at: int = 0
	for at: int in [14, 20, 26, 32, 38, 44]:
		var two: float = await _rise(at)
		print("R35 LEDGE: second jump pressed at tick %d: %.1f px" % [at, two])
		if two > best_two:
			best_two = two
			best_at = at
	print("R35 LEDGE: single %.1f, best double %.1f (at tick %d)" % [one, best_two, best_at])
	assert_float(best_two).is_greater(one * 1.4)


## The Sapheart's gift is the air jump in BEGIN's story, on a clean profile (no Bottled Sigh relic): found by the probe, was a silent bug.
func test_the_story_key_is_the_air_jump_on_a_clean_profile() -> void:
	Kit.force_active = 1
	Kit.reset_story()
	Kit.unlock(&"weapon")
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y), "crisp")
	await _wait(4)
	assert_bool(_hero.has_double_jump).override_failure_message("the clean profile has no relic").is_false()
	assert_int(_hero.air_jump_max()).override_failure_message("before the gift: no air jump").is_equal(0)
	Kit.unlock(&"double_jump")
	assert_int(_hero.air_jump_max()).override_failure_message("after JUMP TWICE the hero has his air jump").is_equal(1)
	Kit.force_active = 0


func _j0() -> Node2D:
	return (load("res://rooms/forest/chunks/j0.tscn") as PackedScene).instantiate() as Node2D


func test_the_shelf_needs_the_second_jump_and_every_pickup_stands_on_a_ledge() -> void:
	var j0: Node2D = _j0()
	var plats: Array[Rect2] = j0.get(&"r31_platforms") as Array[Rect2]
	var shelf: Rect2 = Rect2()
	for r: Rect2 in plats:
		if r.position.x > 380.0:
			shelf = r
	assert_float(shelf.size.x).override_failure_message("the shelf is missing from r31_platforms").is_greater(40.0)
	var rise: float = FOREST_FLOOR_Y - shelf.position.y  # the floor's walk line is y 320 in the Forest chunks
	# measured above (test_what_one_jump_and_a_second_jump_reach): one held jump 80 px, a second jump 120-143 px when pressed between tick 14 and 32
	assert_float(rise).override_failure_message("the shelf is %.0f px above the floor: a single jump reaches 80" % rise).is_greater(80.0 + 16.0)
	assert_float(rise).override_failure_message("the shelf is %.0f px above the floor: the second jump reaches 120" % rise).is_less(120.0)
	var crumbs: int = 0
	for n: Node in j0.get_children():
		if n is IchorCache:
			crumbs += 1
			var at: Vector2 = (n as Node2D).position
			var on_ledge: bool = false
			for r: Rect2 in plats:
				if absf(r.position.y - at.y) < 0.5 and at.x >= r.position.x and at.x <= r.end.x:
					on_ledge = true
			assert_bool(on_ledge).override_failure_message("%s at %s floats: no ledge top under it" % [n.name, at]).is_true()
	assert_int(crumbs).override_failure_message("three breadcrumbs and the shelf burl: found %d IchorCache nodes among %d children" % [crumbs, j0.get_child_count()]).is_equal(4)
	j0.free()
