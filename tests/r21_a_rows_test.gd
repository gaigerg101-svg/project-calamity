extends GdUnitTestSuite
## Run 21 lane A (P3): R20 PARRY INTO ATTACK, NO GAP under the walkthrough's Fall rhythm (attack tapped every 2 ticks, parry every 36 = one
## parry's length). Run 20's code re-chained parry into parry forever with the row ON (0 blows in 1200 ticks: the Build 1 walk's Fall stall);
## the queued attack now goes first. tools/r21/a_parry_rhythm.tscn prints the same numbers for all four settings.


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false
	Hero.body_new()
	F2Tunables.set_value(&"hero_body_new", true)


func after_test() -> void:
	Input.action_release(&"attack_a")
	Input.action_release(&"parry")
	HeroHud.enabled = true
	F2Tunables.end_test()


func _swings() -> int:
	var room: Node2D = Node2D.new()
	add_child(room)
	MoveKit.box(room, Rect2(-3000, 300, 9000, 400))
	var h: Hero = (load("res://game/actors/hero.tscn") as PackedScene).instantiate() as Hero
	h.position = Vector2(0, 300)
	room.add_child(h)
	for i: int in 40:
		await get_tree().physics_frame
	h.combat.set_slot(&"a", &"ferrum")
	var hits: int = 0
	var was: bool = false
	for t: int in 600:
		if t % 2 == 0:
			Input.action_press(&"attack_a")
		else:
			Input.action_release(&"attack_a")
		if t % 36 == 0:
			Input.action_press(&"parry")
		else:
			Input.action_release(&"parry")
		await get_tree().physics_frame
		var on: bool = h.combat.hitbox.active
		if on and not was:
			hits += 1
		was = on
	Input.action_release(&"attack_a")
	Input.action_release(&"parry")
	room.queue_free()
	await get_tree().physics_frame
	return hits


func test_no_gap_never_locks_the_blows_out() -> void:
	var on: int = await _swings()  # no gap is always on since Run 22 (RETIRE_LIST R22-A1)
	print("R21A rows: swings in 600 ticks, no gap %d" % on)
	assert_int(on).is_greater(0)
