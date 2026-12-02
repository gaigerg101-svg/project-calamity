extends GdUnitTestSuite
## Run 54 lane Q (BUGS C1, lane M's finding): the S2 hook shrine's take called Kit.unlock(&"grapple") only. Inside BEGIN's chain Grapple.enabled()
## asks Progression.unlocked(&"grapple") -> Chain.owns(&"grapple"), which only Chain.grant records (SnowJump does it for a beat past the shrine):
## so after the real shrine E did nothing in the whole Snow. WORLD > R54 FIXES ON: the take records the chain's step too (quiet: one moment).
## The real trail room, the real shrine, the hero put on its altar.

const SCENE: String = "res://rooms/snow/trail.tscn"
const SHRINE_X: float = 7760.0  ## data/snow/trail_r38.json items: the shrine "hook"
var _room: SnowRoom = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.register_r54()
	HeroHud.enabled = false
	GameState.reset()
	SnowRoom.reset_for_test()
	Chain.leave()
	Chain.granted.clear()
	Kit.reset_for_test()
	for n: Node in get_tree().root.get_children():
		if n is SnowRoom:
			n.free()


func after_test() -> void:
	if is_instance_valid(_room):
		_room.free()
	_room = null
	for n: Node in get_tree().root.get_children():
		if n is SnowRoom:
			n.free()
	Chain.active = false
	Chain.granted.clear()
	Chain.leave()
	Kit.reset_for_test()
	Kit.force_active = -1
	SnowRoom.reset_for_test()
	JumpTo.reset_for_test()
	Story.reset_for_test()
	HeroHud.enabled = true
	F2Tunables.end_test()


## The chain running with the story kit (no hook yet), the hero walked onto the altar: true when the shrine was taken.
func _take(fix: bool) -> bool:
	F2Tunables.set_value(F2Tunables.R54_FIXES, fix)
	Chain.active = true
	Kit.force_active = 1
	Kit.reset_story()
	SnowRoom.spawn_on = false
	_room = (load(SCENE) as PackedScene).instantiate() as SnowRoom
	_room.name = "R54QShrineTest"
	get_tree().root.add_child(_room)
	await get_tree().physics_frame
	_room.hero.global_position = Vector2(SHRINE_X, -42.0)  # first: the stream frees every chunk far from its focus
	_room.stream.focus = _room.hero
	_room.stream.warm(SHRINE_X)
	await get_tree().physics_frame
	var shrine: SnowShrine = null
	for n: Node in get_tree().get_nodes_in_group(&"snow_shrine"):
		if _room.is_ancestor_of(n):
			shrine = n as SnowShrine
	if shrine == null:
		return false
	assert_bool(shrine.taken).override_failure_message("the story kit has no hook: the shrine starts untaken").is_false()
	for i: int in 90:
		_room.hero.global_position = shrine.global_position + Vector2(0.0, -2.0) if i < 2 else _room.hero.global_position
		await get_tree().physics_frame
		if shrine.taken:
			break
	return shrine.taken


func test_a_row_on_the_shrine_records_the_chains_step_and_the_hook_works() -> void:
	var taken: bool = await _take(true)
	assert_bool(taken).override_failure_message("the hero on the altar takes the hook").is_true()
	assert_bool(Kit.has(&"grapple")).is_true()
	assert_bool(Chain.owns(&"grapple")).override_failure_message("R54 FIXES ON: the take records the chain's step (Chain.grant)").is_true()
	assert_bool(Progression.unlocked(&"grapple")).override_failure_message("so Grapple.enabled() is true in the chain").is_true()
	assert_int(Chain.log.count("grant:grapple")).override_failure_message("one grant, no second moment").is_equal(1)


func test_b_row_off_is_run_53_the_kit_has_the_hook_but_the_chain_does_not() -> void:
	var taken: bool = await _take(false)
	assert_bool(taken).is_true()
	assert_bool(Kit.has(&"grapple")).is_true()
	assert_bool(Chain.owns(&"grapple")).override_failure_message("OFF = Run 53 exactly (the bug: the chain never records the step)").is_false()
	assert_bool(Progression.unlocked(&"grapple")).is_false()
