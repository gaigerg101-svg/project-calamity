extends GdUnitTestSuite
## Run 20 lane C, R10 (GG live 13 Nov: "the transformation from phase one to phase two should happen AFTER the window breaks and the
## character walks into the next arena"):
##   * the parry starts it (the window bursts in the Hall), the tall form only reels there (no p1_transform in the Hall);
##   * it goes out through the wall, he walks out onto the Lip, THEN it transforms on the Cloister's deck (east of the wall);
##   * the beat ends in the Cloister (stage walk) with the monster;

const FINALE: String = "res://rooms/finale/finale.tscn"

var _room: FinaleRoom = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	GameState.reset()
	HeroHud.enabled = false
	CinemaShot.seen.clear()


func after_test() -> void:
	Beats.headless_on = false
	Beats.clear()
	if is_instance_valid(_room):
		_room.get_parent().remove_child(_room)
		_room.queue_free()
	_room = null
	FinaleRoom.start_checkpoint = 1
	FinaleRoom.skip_beats = false
	HeroHud.enabled = true
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _run() -> Dictionary:
	Beats.headless_on = true
	Beats.reset_for_test()  # a beat's cooldown would refuse the second suite case's t1
	FinaleRoom.start_checkpoint = 1
	FinaleRoom.skip_beats = true
	_room = (load(FINALE) as PackedScene).instantiate() as FinaleRoom
	_room.name = "World"
	get_tree().root.add_child(_room)
	await _wait(30)
	FinaleRoom.skip_beats = false
	Beats.set(&"_seen", {} as Dictionary[StringName, bool])
	_room.call(&"_on_last_gift_parried")
	var out: Dictionary = {"clip_x": -1.0, "hero_x_at_clip": -1.0, "breached_at_clip": false, "end_stage": "", "end_anim": ""}
	var n: int = 0
	while n < 1400 and String(_room.stage) == "t1":
		await _wait(1)
		n += 1
		var d: DesireFinale = _room.desire
		if d.visual.anim == FinaleTransform.CLIP and float(out["clip_x"]) < 0.0:
			out["clip_x"] = d.global_position.x
			out["hero_x_at_clip"] = _room.hero.global_position.x
			out["breached_at_clip"] = _room.dressing.breached
	out["end_stage"] = String(_room.stage)
	out["end_anim"] = String(_room.desire.visual.anim)
	out["ticks"] = n
	return out


func test_it_transforms_on_the_deck_after_he_walks_out() -> void:
	var r: Dictionary = await _run()
	var wall: float = FinaleRoom.BREACH.position.x
	assert_float(float(r["clip_x"])).override_failure_message("it transformed at x %.0f (the wall is at %.0f): %s" % [float(r["clip_x"]), wall, str(r)]).is_greater(wall + 100.0)
	assert_bool(bool(r["breached_at_clip"])).is_true()
	assert_float(float(r["hero_x_at_clip"])).override_failure_message("he had not walked out: %s" % str(r)).is_greater(wall)
	assert_str(String(r["end_stage"])).is_equal("walk")
	assert_bool(String(r["end_anim"]).begins_with("m_") or String(r["end_anim"]) == "p1_transform").override_failure_message(str(r)).is_true()


## Run 21 (RETIRE_LIST R21-2): test_with_the_switch_off_it_transforms_in_the_hall retired with the row.
