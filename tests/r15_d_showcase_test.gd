extends GdUnitTestSuite
## Run 15 lane D: the opening opens already falling with no sister, the catch hook, the SHOWCASE rows, the chain's order, the landing room.

var _room: Node = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	Showcase.stop()


func after_test() -> void:
	if is_instance_valid(_room):
		_room.get_parent().remove_child(_room)
		_room.queue_free()
	_room = null
	Showcase.stop()
	F2Tunables.end_test()


func _load(path: String) -> Node:
	var old: Node = get_tree().root.get_node_or_null("World")
	if old != null:
		get_tree().root.remove_child(old)
		old.queue_free()
	_room = (load(path) as PackedScene).instantiate()
	_room.name = "World"
	get_tree().root.add_child(_room)
	return _room


func test_the_opening_opens_already_falling_with_no_sister() -> void:
	var room: OpeningFall = _load("res://rooms/finale/opening.tscn") as OpeningFall
	for _i: int in 12:
		await get_tree().physics_frame
	assert_str(String(room.stage)).is_equal("open")
	assert_str(String(room.hero.state)).is_equal("air")
	assert_bool(room.hero.fall_frame != null).override_failure_message("the fall frame holds him from the first tick").is_true()
	assert_object(room.get_node_or_null("TheSister")).is_null()
	assert_object(room.get_node_or_null("Cliff")).is_null()
	assert_object(room.sister).is_null()
	var y0: float = room.hero.global_position.y
	for _i: int in 90:
		await get_tree().physics_frame
	assert_str(String(room.stage)).override_failure_message("after the wake the first lesson starts").is_equal("lesson")
	assert_bool(room.hero.input.is_locked(OpeningFall.INPUT_LOCK)).is_false()
	assert_float(absf(room.hero.global_position.y - y0)).is_less(200.0)  # he stays in the box: the world scrolls, not him


func test_the_catch_hook_is_placed_for_desires_catch() -> void:
	var room: OpeningFall = _load("res://rooms/finale/opening.tscn") as OpeningFall
	await get_tree().physics_frame
	var seen: Array[Node2D] = []
	room.catch_hook_placed.connect(func(h: Node2D) -> void: seen.append(h))
	room._place_catch_hook()
	assert_int(seen.size()).is_equal(1)
	assert_str(String(room.catch_hook.name)).is_equal("DesireCatchHook")
	assert_float(room.catch_hook.global_position.y).is_less(room.hero.global_position.y)


func test_the_cheats_page_has_showcase_and_showcase_save() -> void:
	var labels: Dictionary = {}
	for r: Dictionary in CheatsPage.ROWS:
		labels[r["id"]] = r["label"]
	assert_str(String(labels.get(&"showcase_chain", ""))).is_equal("SHOWCASE")
	assert_str(String(labels.get(&"showcase", ""))).is_equal("SHOWCASE SAVE")
	assert_bool(labels.has(&"showcase_skip")).is_true()


func test_the_chain_runs_opening_landing_finale() -> void:
	# Run 18 C (GG: the fall, then the school again): the chain is the finale from the Hall's door to the ground; the opening is its own cheat
	assert_array(Showcase.STEPS).is_equal([&"finale"])
	for id: StringName in Showcase.STEPS:
		assert_bool(ResourceLoader.exists(Showcase.SCENES[id])).override_failure_message("no scene for %s" % id).is_true()
	Showcase.active = true
	Showcase.step = 0
	assert_str(String(Showcase.current())).is_equal("finale")
	Showcase.stop()
	assert_str(String(Showcase.current())).is_equal("")


func test_the_landing_room_opens_its_way_out_when_the_room_is_clear() -> void:
	var room: Node = _load("res://rooms/showcase/landing.tscn")
	await get_tree().physics_frame
	assert_bool(bool(room.get("exit_open"))).is_false()
	room.set("wave", 2)
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_bool(bool(room.get("exit_open"))).is_true()
	var hero: Hero = room.get("hero") as Hero
	assert_bool(hero.is_on_floor() or hero.velocity.y >= 0.0).is_true()


# ------------------------------------------------------------------ the Ichor Thrall (teaches parry)
func test_the_thrall_tells_with_its_body_for_26_ticks_in_gold() -> void:
	var d: Dictionary = IchorEnemy.load_data(&"ichor_thrall")
	var sw: Dictionary = (d["attacks"] as Dictionary)["swing"]
	assert_str(String(sw["tell"])).is_equal("gold")
	assert_int(int(sw["tell_f"])).is_greater_equal(24)
	assert_str(String(sw["clip_tell"])).is_equal("swing")  # the wind-up is a drawing of the body (the arm drawn back), not a mark


func test_a_parried_thrall_kneels_and_takes_triple() -> void:
	var hero: Hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y))
	_room = hero.get_parent()
	var t: IchorThrall = (load("res://game/enemies/ichor_thrall/ichor_thrall.tscn") as PackedScene).instantiate() as IchorThrall
	t.position = Vector2(36, MoveKit.FLOOR_Y)
	_room.add_child(t)
	for _i: int in 40:
		await get_tree().physics_frame
	assert_int(t.swings + (1 if t.state == &"tell" else 0)).override_failure_message("it never started a swing at 36 px").is_greater(0)
	t.on_parried(hero)
	assert_str(String(t.state)).is_equal("stagger")
	var info: HitInfo = HitInfo.new()
	info.damage = 2
	assert_int(t._modify_damage(info)).is_equal(6)
	MoveKit.drop(hero)
	_room = null
