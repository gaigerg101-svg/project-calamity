extends GdUnitTestSuite
## Run 25 lane C (the Run 24 critic: the Gallery's hook ring "reads like a chandelier chain, with nothing that says hook here"): with F2 WORLD >
## R25 HOOK MARK on, every room's hook ring is drawn in the picked take (a sea-green rim and a hook glyph in the grapple's own ramp, lane A's
## BigMoment.RAMPS["grapple"]; picked by eye on proofs/r25/c/hook_pick_4x.png); OFF = Run 24's steel ring. Still a grapple anchor; no gold.

const ROOM: String = "res://rooms/trials/trials_room.tscn"

var _room: TrialsRoom


func before_test() -> void:
	F2Tunables.clear_for_test()
	TrialsRoom.register_f2()
	TrialsRoom.hook_style_override = -1
	HeroHud.enabled = false
	GameState.reset()
	Trials.scene_handler = func(_p: String) -> void: pass
	Chain.scene_handler = func(_p: String) -> void: pass


func after_test() -> void:
	if is_instance_valid(_room):
		_room.get_parent().remove_child(_room)
		_room.queue_free()
	_room = null
	Trials.active = false
	Trials.chain = false
	Trials.room_index = -1
	Trials.scene_handler = Callable()
	Chain.scene_handler = Callable()
	HeroHud.enabled = true
	F2Tunables.end_test()


func _load_chain(id: String) -> void:
	Trials.active = true
	Trials.chain = true
	for k: int in Trials.room_count():
		if String(Trials.room(k).get("id", "")) == id:
			Trials.room_index = k
	_room = (load(ROOM) as PackedScene).instantiate() as TrialsRoom
	_room.name = "World"
	get_tree().root.add_child(_room)
	await get_tree().physics_frame


func test_the_rings_wear_the_hook_mark() -> void:
	for id: String in ["gallery", "chapel"]:
		await _load_chain(id)
		assert_int(_room.hooks.size()).is_greater(0)
		for h: Node2D in _room.hooks:
			assert_int(int(h.get(&"style"))).is_equal(TrialsRoom.HOOK_STYLE)
			assert_bool(h.is_in_group(&"grapple_ring")).is_true()
		_room.get_parent().remove_child(_room)
		_room.queue_free()
		_room = null


func test_hook_mark_off_is_run_24() -> void:
	F2Tunables.set_value(TrialsRoom.HOOK_ROW, false)
	await _load_chain("gallery")
	for h: Node2D in _room.hooks:
		assert_int(int(h.get(&"style"))).is_equal(0)


func test_the_mark_is_the_grapple_ramp_not_gold() -> void:
	await _load_chain("gallery")
	var sea: Array = _room.hooks[0].get(&"SEA") as Array
	assert_str((sea[3] as Color).to_html(false)).is_equal("aab394")
	for c: Variant in sea:
		var col: Color = c as Color
		for g: Color in [Color("ffc934"), Color("e08a14"), Color("fff08a")]:
			assert_float(absf(col.r - g.r) + absf(col.g - g.g) + absf(col.b - g.b)).is_greater(0.3)
