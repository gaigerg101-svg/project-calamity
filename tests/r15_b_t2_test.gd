extends GdUnitTestSuite
## Run 15 lane B, T2 (through the wall): cause before effect. After the last parry she tumbles at the back wall; the wall is whole until she is at it,
## breaks on the tick she arrives (the trauma lands then too), she carries on out through the hole, and she is hidden at the end. Skipped: all at once.

const FINALE: String = "res://rooms/finale/finale.tscn"

var _room: FinaleRoom = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.set_value(&"tall_form_r18", false)  # Run 18 A: this suite pins the pre-Run 18 phases (the R18 forms have their own suites)
	F2Tunables.set_value(&"crawl_r18", false)
	F2Tunables.set_value(&"sky_r18", false)
	GameState.reset()
	Projectile.clear_pool()
	HeroHud.enabled = false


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


func _load() -> void:
	var old: Node = get_tree().root.get_node_or_null("World")
	if old != null:
		get_tree().root.remove_child(old)
		old.queue_free()
	FinaleRoom.start_checkpoint = 1
	FinaleRoom.skip_beats = true
	GameState.door_arrival = &""
	_room = (load(FINALE) as PackedScene).instantiate() as FinaleRoom
	_room.name = "World"
	get_tree().root.add_child(_room)
	await _wait(20)


## Run 21 (RETIRE_LIST R21-2): test_the_wall_breaks_when_she_hits_it pinned Run 18-19's order (transform in the Hall); the order and its
## F2 row are retired (GG 13 Nov). The outside order is tests/r20_c_transform_out_test.gd.


func test_skipped_the_wall_still_breaks_and_she_is_gone() -> void:
	await _load()  # headless: beats are refused, the marks run at once
	_room._on_last_gift_parried()
	await _wait(3)
	assert_bool(_room.dressing.breached).is_true()
	assert_bool(_room.desire.visible).is_false()
