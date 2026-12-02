extends GdUnitTestSuite
## Run 17 lane A (the lead, hard fail): a break on Desire spawned world_desire_sunburst at its chest, a round dithered ball over both fighters.
## GG: never a ball, bubble or round shape on Desire. A break now throws the pixelfx spark burst (Desire.BREAK_FX); no sunburst sprite exists after it.

const ROOM: String = "res://rooms/finale/finale.tscn"

var _room: FinaleRoom


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.set_value(&"tall_form_r18", false)  # Run 18 A: this suite pins the pre-Run 18 phases (the R18 forms have their own suites)
	F2Tunables.set_value(&"crawl_r18", false)
	F2Tunables.set_value(&"sky_r18", false)
	HeroHud.enabled = false
	GameState.reset()
	FinaleRoom.start_checkpoint = 1
	FinaleRoom.skip_beats = true


func after_test() -> void:
	if is_instance_valid(_room):
		_room.get_parent().remove_child(_room)
		_room.queue_free()
	FinaleRoom.skip_beats = false
	HeroHud.enabled = true
	GameState.reset()
	F2Tunables.end_test()


func _sunbursts() -> int:
	var sf: Variant = FxSpawner._frames.get(&"world_desire_sunburst", null)
	var n: int = 0
	for c: Node in FxSpawner.fx_root(get_tree()).get_children():
		if c is AnimatedSprite2D and sf != null and (c as AnimatedSprite2D).sprite_frames == sf:
			n += 1
	return n


func test_a_break_spawns_no_sunburst() -> void:
	assert_str(String(Desire.BREAK_FX)).is_not_equal("world_desire_sunburst")
	assert_bool(FxSpawner.has_fx(Desire.BREAK_FX)).is_true()
	_room = (load(ROOM) as PackedScene).instantiate() as FinaleRoom
	_room.name = "World"
	get_tree().root.add_child(_room)
	for i: int in 3:
		await get_tree().physics_frame
	var d: DesireFinale = _room.desire
	d.shield_up = true
	d.break_shield()
	for i: int in 4:
		await get_tree().physics_frame
	assert_int(_sunbursts()).override_failure_message("a sunburst ball on its body").is_equal(0)
