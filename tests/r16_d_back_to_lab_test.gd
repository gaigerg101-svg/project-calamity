extends GdUnitTestSuite
## Run 16 lane D (GG: "a Back to Lab button in the normal pause menu, because some rooms (boss rooms) have no door out"). BACK TO LAB is the fourth
## of six items of the normal pause menu (not CHEATS); it works from the lab, a boss room, each phase of the finale and the opening fall, and leaves
## nothing behind: no pause, no slow time, no beat, no showcase chain, no finale checkpoint; the lab hero has full health and mana.

const ROOMS: Array[String] = [
	"res://rooms/test/movement_lab.tscn",
	"res://rooms/boss/desire_arena.tscn",
	"res://rooms/finale/opening.tscn",
]

var _room: Node


func before_test() -> void:
	F2Tunables.clear_for_test()
	# R58F begin
	R58Scope.register_f2()
	F2Tunables.set_value(R58Scope.ROW_FLOW, false)  # Run 58 F: this suite reads Run 57's Esc menu (CHEATS, TO LAB, SAVE LOG for a player); tests/r58_f_flow_test.gd holds FEEL > R58 FLOW's ON side
	# R58F end
	HeroHud.enabled = false
	GameState.reset()
	Projectile.clear_pool()
	BackToLab.count = 0
	Showcase.stop()
	_r61_pin_rows()  # Run 61 flip proof


func after_test() -> void:
	_r61_unpin_rows()  # Run 61 flip proof
	if is_instance_valid(_room):
		if _room.get_parent() != null:
			_room.get_parent().remove_child(_room)
		_room.queue_free()
	_room = null
	get_tree().paused = false
	Engine.time_scale = 1.0
	Beats.clear()
	Showcase.stop()
	FinaleRoom.start_checkpoint = 1
	FinaleRoom.skip_beats = false
	HeroHud.enabled = true
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _load(path: String) -> void:
	var old: Node = get_tree().root.get_node_or_null("World")
	if old != null:
		get_tree().root.remove_child(old)
		old.queue_free()
	_room = (load(path) as PackedScene).instantiate()
	_room.name = "World"
	get_tree().root.add_child(_room)
	await _wait(6)


func _menu() -> PauseMenu:
	var found: Array[Node] = _room.find_children("*", "PauseMenu", true, false)
	return found[0] as PauseMenu if not found.is_empty() else null


## Opens the pause menu the way Esc does and picks BACK TO LAB, then checks what is left behind. The handler stands in for the scene change
## (BackToLab.go ends with a deferred change_scene_to_file, which would replace the test runner's own scene); it clears the same state.
func _leave(path: String) -> void:
	await _load(path)
	var pm: PauseMenu = _menu()
	assert_object(pm).override_failure_message("%s has no pause menu" % path).is_not_null()
	if pm == null:
		return
	var owner_menu: PlaytestMenu = pm.get_parent() as PlaytestMenu
	owner_menu.set_pause_open(true)
	assert_bool(get_tree().paused).is_true()
	var went: Array[String] = []
	pm.lab_handler = func() -> void:
		went.append(path)
		BackToLab.clear_state(get_tree())
	var i: int = pm.item_ids().find(&"lab")
	assert_int(i).is_equal(3)
	pm.row_index = i
	pm.activate()
	assert_array(went).override_failure_message("BACK TO LAB did nothing in %s" % path).is_equal([path])
	assert_bool(pm.is_open).override_failure_message("the menu is still open in %s" % path).is_false()
	assert_bool(get_tree().paused).override_failure_message("still paused after leaving %s" % path).is_false()
	assert_float(Engine.time_scale).is_equal(1.0)
	assert_bool(Beats.is_playing()).override_failure_message("a beat still plays after leaving %s" % path).is_false()
	assert_bool(Showcase.active).is_false()
	assert_int(FinaleRoom.start_checkpoint).is_equal(1)
	assert_str(String(GameState.door_arrival)).is_empty()


func test_back_to_lab_is_in_the_normal_pause_menu_not_in_cheats() -> void:
	assert_array(PauseMenu.ITEMS).contains([&"lab"])
	assert_str(PauseMenu.ITEM_NAMES[&"lab"]).is_equal("TO LAB")  # Run 35 U item 5: item names are <= 2 words
	assert_int(PauseMenu.ITEMS.find(&"lab")).is_less(PauseMenu.ITEMS.find(&"restart"))
	var last_end: float = PauseMenu.MAIN_PANEL.position.y + 40.0 + float((PauseMenu.ITEMS.size() - 1) * PauseMenu.BUTTON_PITCH) + float(PauseMenu.BUTTON_H)
	assert_float(last_end).override_failure_message("the sixth button runs into the description line").is_less(PauseMenu.MAIN_PANEL.end.y - 48.0)
	assert_str(BackToLab.LAB_SCENE).is_equal("res://rooms/test/movement_lab.tscn")
	assert_bool(ResourceLoader.exists(BackToLab.LAB_SCENE)).is_true()


func test_it_works_from_the_lab_a_boss_room_and_the_opening_fall() -> void:
	for path: String in ROOMS:
		if not ResourceLoader.exists(path):
			continue
		await _leave(path)


func test_it_works_from_every_phase_of_the_finale_and_the_showcase_chain() -> void:
	for n: int in [1, 2, 3]:
		FinaleRoom.start_checkpoint = n
		FinaleRoom.skip_beats = true
		Showcase.active = true
		Showcase.step = 2
		await _leave("res://rooms/finale/finale.tscn")
		await _wait(2)


func test_time_a_beat_the_chain_and_the_checkpoint_are_all_put_back() -> void:
	await _load("res://rooms/test/movement_lab.tscn")
	Engine.time_scale = 0.3
	get_tree().paused = true
	Showcase.active = true
	FinaleRoom.start_checkpoint = 3
	GameState.door_arrival = &"finale"
	BackToLab.clear_state(get_tree())
	assert_float(Engine.time_scale).is_equal(1.0)
	assert_bool(get_tree().paused).is_false()
	assert_bool(Showcase.active).is_false()
	assert_int(FinaleRoom.start_checkpoint).is_equal(1)
	assert_str(String(GameState.door_arrival)).is_empty()
	assert_bool(Beats.is_playing()).is_false()


func test_the_lab_starts_him_with_full_health_and_mana() -> void:
	await _load(BackToLab.LAB_SCENE)
	var hero: Hero = _room.get_node(^"Hero") as Hero
	assert_object(hero).is_not_null()
	assert_int(hero.hp).is_equal(hero.max_hp)
	assert_float(hero.combat.mana).is_equal_approx(hero.combat.mana_max, 0.5)


# Run 61 flip proof (the lead's helper, docs/goal61/FLIP_PROOF.md): this suite reads the OLD (OFF) side of these rows; pinned OFF for each case, restored after.
const _R61_PINNED: Array[StringName] = [&"r61_menu"]
var _r61_saved: Dictionary = {}


func _r61_pin_rows() -> void:
	for id: StringName in _R61_PINNED:
		if not _r61_saved.has(id):  # a re-pin after a clear keeps the first saved value
			_r61_saved[id] = F2Tunables.value(id)
		F2Tunables.set_value(id, false)


func _r61_unpin_rows() -> void:
	for id: StringName in _r61_saved:
		var v: Variant = _r61_saved[id]
		F2Tunables.set_value(id, v if v != null else _r61_default(id))
	_r61_saved.clear()


func _r61_default(id: StringName) -> bool:
	match id:
		&"r61_yard": return F2Tunables.R61_YARD_DEFAULT
		&"r61_menu": return F2Tunables.R61_MENU_DEFAULT
		&"r61_death": return F2Tunables.R61_DEATH_DEFAULT
		&"r61_feel": return F2Tunables.R61_FEEL_DEFAULT
		&"r61_no_choice": return F2Tunables.R61_NO_CHOICE_DEFAULT
		&"r61_route": return F2Tunables.R61_ROUTE_DEFAULT
		&"r61_snow": return F2Tunables.R61_SNOW_DEFAULT
		&"r61_sfx": return F2Tunables.R61_SFX_DEFAULT
	return false
