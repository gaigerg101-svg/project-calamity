extends GdUnitTestSuite
## Run 63 lane Z (Z1, STORY > R63 LAST FIGHT; docs/goal63/Z1_PAPER.md, the critic's blockers + the lead's calls in ITER_Z.md): the fight behind
## the Headmaster's side door is the base game's last fight.
## Row OFF: the corridor's far edge ends the chapter exactly as before (R59Route.end -> "ending"); the finale starts him whole.
## Row ON: the far edge takes the door too; the door keeps his HP (never more than at the Headmaster's death, a floor of 3); each phase's entry
## HP rides in the chain's checkpoint and a retry / CONTINUE starts there; the finale forces its kit; the phases do not heal; the choice, the
## white hair, Seren's beat and the lines are off; SKIP ROOM goes phase to phase. Both sides pinned from the first commit (Run 56 lesson 5).
## Seen red before the code: R59Route.end took the far edge to "ending" with the row ON (no "hall"), and R63ZLast did not exist.

const SCENE: String = "res://rooms/boss/cairnspire_r59.tscn"
const FINALE: String = "res://rooms/finale/finale.tscn"
const PIN: Dictionary = {"only_way": true, "heal_between": false, "hp_floor": 3, "choice": "killed", "lines": false, "min_level": 7}
var _room: Node = null
var _went: Array[String] = []
var _chain_path0: String = ""


func before_test() -> void:
	F2Tunables.clear_for_test()
	R59Scope.register_f2()
	R63Scope.register_f2()
	F2Tunables.set_value(R59Scope.ROW_FINAL_BOSS, true)
	HeroHud.enabled = false
	GameState.reset()
	R59Arena.reset_for_test()
	R59Boss.reset_for_test()
	R59Route.reset_for_test()
	R59Paths.reset_for_test()
	R63ZLast.reset_for_test()
	R63ZLast._cfg = PIN.duplicate(true)  # the mechanics at a floor of 3 (the shipped data's numbers are read in test_the_shipped_data)
	_went.clear()
	R59Route.scene_handler = func(p: String) -> void: _went.append(p)
	_chain_path0 = Chain.chain_path
	Chain.chain_path = "user://tests/r63z_chain.cfg"  # never the real chain.cfg (Run 23 lesson 3)
	Chain.clear_checkpoint()
	Chain.active = true
	Showcase.begin_run = true
	WastelandRoom.entry = Vector2.INF
	Kit.force_active = 1
	Kit.reset_story()
	for k: StringName in [&"weapon", &"parry", &"dash", &"double_jump", &"grapple"]:
		Kit.unlock(k)


func after_test() -> void:
	if is_instance_valid(_room):
		_room.free()
	_room = null
	for a: StringName in [&"interact", &"move_right"]:
		Input.action_release(a)
	BossDeath.release_all()
	R59Arena.reset_for_test()
	R59Boss.reset_for_test()
	R59Route.reset_for_test()
	R59Paths.reset_for_test()
	R63ZLast.reset_for_test()
	Chain.clear_checkpoint()
	Chain.active = false
	Chain.granted.clear()
	Chain.chain_path = _chain_path0
	Showcase.begin_run = false
	FinaleRoom.start_checkpoint = 1
	FinaleRoom.skip_beats = false
	Kit.force_active = -1
	Kit.reset_story()
	WastelandRoom.entry = Vector2.INF
	F2Tunables.end_test()


class _Him extends Node:
	var hp: int = 0
	var max_hp: int = 0


func _row(on: bool) -> void:
	F2Tunables.set_value(R63Scope.ROW_LAST_FIGHT, on)


func _ticks(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _arena_after_the_fight(hp_at_death: int) -> R59Arena:
	R59Arena.skip_entrance = true
	R59Arena.hero_spawn = Vector2(1800.0, 296.0)
	R59Arena.no_auto_reload = true
	var a: R59Arena = (load(SCENE) as PackedScene).instantiate() as R59Arena
	_room = a
	get_tree().root.add_child(a)
	await _ticks(2)
	a.hero.max_hp = 7
	a.hero.hp = hp_at_death
	a.boss.fight_ended.emit(&"killed")
	await _ticks(R59Arena.SEAL_SINK_F + 3)
	return a


func test_off_the_far_edge_ends_the_chapter_as_before() -> void:
	_row(false)
	var a: R59Arena = await _arena_after_the_fight(5)
	a.hero.global_position = Vector2(2550.0, 296.0)
	await _ticks(3)
	assert_array(_went).contains(["ending"])
	assert_array(_went).not_contains(["hall"])
	assert_int(R63ZLast.door_hp).is_equal(-1)
	assert_bool(Chain.load_checkpoint().has("r63z_end_hp")).is_false()


func test_on_the_far_edge_takes_the_door_with_his_hp() -> void:
	_row(true)
	var a: R59Arena = await _arena_after_the_fight(5)
	assert_int(R63ZLast.end_hp).is_equal(5)
	assert_int(int(Chain.load_checkpoint().get("r63z_end_hp", -1))).is_equal(5)
	a.hero.global_position = Vector2(2550.0, 296.0)
	await _ticks(3)
	assert_array(_went).contains(["hall"])
	assert_array(_went).not_contains(["ending"])
	assert_int(R63ZLast.door_hp).is_equal(5)
	assert_int(R63ZLast.phase).is_equal(1)
	assert_array(R63ZLast.log).contains(["far_edge_door"])


func test_on_the_door_keeps_a_floor_of_three() -> void:
	_row(true)
	var a: R59Arena = await _arena_after_the_fight(1)
	a.hero.global_position = Vector2(a.door_rect.get_center().x, 296.0)
	await _ticks(2)
	Input.action_press(&"interact")
	await _ticks(3)
	Input.action_release(&"interact")
	await _ticks(2)
	assert_array(_went).contains(["hall"])
	assert_int(R63ZLast.door_hp).is_equal(3)


## The critic's B2: a quit in the corridor and CONTINUE build a hero at max HP: the door still gives only what he had at the death.
func test_on_a_continue_in_the_corridor_does_not_heal_him() -> void:
	_row(true)
	R63ZLast.end_hp = 4
	var h: _Him = _Him.new()  # a CONTINUE's new hero: whole
	h.max_hp = 7
	h.hp = 7
	R63ZLast.at_door(h)
	h.free()
	assert_int(R63ZLast.door_hp).is_equal(4)
	assert_int(R63ZLast.phase_hp).is_equal(4)


func test_the_rules_follow_the_row() -> void:
	_row(false)
	R63ZLast.door_hp = 4
	assert_bool(R63ZLast.in_finale()).is_false()
	assert_bool(R63ZLast.heals_between()).is_true()
	assert_str(String(R63ZLast.auto_choice())).is_equal("")
	assert_bool(R63ZLast.lines_off()).is_false()
	assert_bool(R63ZLast.no_white_hair()).is_false()
	assert_bool(R63ZLast.no_seren()).is_false()
	assert_bool(R63ZLast.far_edge_is_door()).is_false()
	assert_int(R63ZLast.enter_phase(2, 5, 7)).is_equal(-1)
	_row(true)
	assert_bool(R63ZLast.in_finale()).is_true()
	assert_bool(R63ZLast.heals_between()).is_false()
	assert_str(String(R63ZLast.auto_choice())).is_equal("killed")
	assert_bool(R63ZLast.lines_off()).is_true()
	assert_bool(R63ZLast.no_white_hair()).is_true()
	assert_bool(R63ZLast.no_seren()).is_true()
	assert_int(R63ZLast.hp_for(7)).is_equal(4)
	assert_int(R63ZLast.revive_hp(7)).is_equal(3)
	Chain.active = false  # JUMP TO / THE HALL outside a chain: today's finale whatever the row says
	assert_bool(R63ZLast.in_finale()).is_false()
	assert_bool(R63ZLast.heals_between()).is_true()


## The critic's B1 + B3: each phase starts at the HP he enters it with (floored); a retry of that phase never gives the door's HP back; the
## phase and its HP ride in the checkpoint, and CONTINUE starts the saved phase.
func test_on_a_phase_keeps_its_entry_hp_in_the_checkpoint() -> void:
	_row(true)
	R63ZLast.door_hp = 7
	R63ZLast.phase_hp = 7
	assert_int(R63ZLast.enter_phase(2, 1, 7)).is_equal(3)
	assert_int(R63ZLast.hp_for(7)).is_equal(3)
	var cp: Dictionary = Chain.load_checkpoint()
	assert_str(String(cp.get("step", ""))).is_equal("finale")
	assert_int(int(cp.get("r63z_phase", 0))).is_equal(2)
	assert_int(int(cp.get("r63z_phase_hp", 0))).is_equal(3)
	assert_int(int(cp.get("r63z_door_hp", 0))).is_equal(7)
	R63ZLast.reset()
	assert_int(R63ZLast.from_checkpoint(cp)).is_equal(2)
	assert_int(R63ZLast.hp_for(7)).is_equal(3)
	_row(false)
	R63ZLast.door_hp = 4
	Chain.save_checkpoint(R63ZLast.checkpoint_extra({"step": "finale"}))
	assert_bool(Chain.load_checkpoint().has("r63z_phase")).is_false()


func test_on_the_finale_starts_him_at_the_phase_hp_and_forces_its_kit() -> void:
	_row(true)
	R63ZLast.door_hp = 4
	R63ZLast.phase_hp = 4
	F2Tunables.set_value(&"desire_ai", false)  # it never attacks: the HP read at tick 60 is the keeper's, not a hit's
	FinaleRoom.start_checkpoint = 1
	FinaleRoom.skip_beats = true
	var f: FinaleRoom = (load(FINALE) as PackedScene).instantiate() as FinaleRoom
	_room = f
	get_tree().root.add_child(f)
	await _ticks(60)
	assert_int(f.hero.hp).is_equal(mini(4, f.hero.max_hp))
	assert_array(R63ZLast.log).contains(["hp:%d" % mini(4, f.hero.max_hp), "kit"])
	for w: StringName in R63ZLast.WEAPONS:
		assert_bool(Chain.owns(w)).override_failure_message("the finale must force %s" % w).is_true()


## The lead (02:30): a phase's entry HP never exceeds the HP he left the last phase with (a heal is never carried in); only the floor lifts it.
func test_on_a_phase_entry_never_exceeds_the_last_exit() -> void:
	_row(true)
	R63ZLast.door_hp = 5
	R63ZLast.phase_hp = 5
	R63ZLast.hp_cap = 4  # he left the Hall with 4
	assert_int(R63ZLast.enter_phase(2, 7, 7)).is_equal(4)  # a refill to 7 (a cheat, a late level gain) is not carried in
	R63ZLast.hp_cap = 1
	assert_int(R63ZLast.enter_phase(3, 1, 7)).is_equal(3)  # the floor is the one lift


## The keeper holds him: in the last fight his HP only goes down (a heal from any source is taken back the next tick).
func test_on_the_finale_takes_back_any_heal() -> void:
	_row(true)
	R63ZLast.door_hp = 4
	R63ZLast.phase_hp = 4
	F2Tunables.set_value(&"desire_ai", false)
	FinaleRoom.start_checkpoint = 1
	FinaleRoom.skip_beats = true
	var f: FinaleRoom = (load(FINALE) as PackedScene).instantiate() as FinaleRoom
	_room = f
	get_tree().root.add_child(f)
	await _ticks(8)
	f.hero.max_hp = 7
	f.hero.hp = 2  # a hit
	await _ticks(2)
	f.hero.hp = 7  # a heal (the gear loop, a streak, a refill)
	await _ticks(2)
	assert_int(f.hero.hp).is_equal(2)
	assert_int(R63ZLast.hp_cap).is_equal(2)


func test_off_the_finale_starts_him_whole() -> void:
	_row(false)
	R63ZLast.door_hp = 4
	FinaleRoom.start_checkpoint = 1
	FinaleRoom.skip_beats = true
	var f: FinaleRoom = (load(FINALE) as PackedScene).instantiate() as FinaleRoom
	_room = f
	get_tree().root.add_child(f)
	await _ticks(6)
	assert_int(f.hero.hp).is_equal(f.hero.max_hp)
	assert_object(f.get_node_or_null(^"R63ZKeeper")).is_null()
	assert_array(R63ZLast.log).not_contains(["kit"])


## The shipped data (paths.json "last_fight", read on 24 fights: ITER_Z): the floor 5, Desire's HP per form, the infernal numbers.
func test_the_shipped_data() -> void:
	R63ZLast._cfg = {}
	_row(true)
	R63ZLast.door_hp = 5
	assert_int(R63ZLast.hp_floor()).is_equal(5)
	assert_int(R63ZLast.scale_hp(300, &"tall")).is_equal(81)
	assert_int(R63ZLast.scale_hp(290, &"crawl")).is_equal(58)
	assert_int(R63ZLast.scale_hp(260, &"sky")).is_equal(78)
	assert_float(float(R63ZLast.infernal().get("gap_x", 0.0))).is_equal(0.85)
	_row(false)
	assert_int(R63ZLast.scale_hp(300, &"tall")).is_equal(300)
	assert_bool(R63ZLast.infernal().is_empty()).is_true()


## CONTINUE / MAIN MENU in the last fight (the critic's B3): the saved form at its entry HP, never the Hall at full health.
func test_on_continue_returns_to_the_saved_form_at_its_hp() -> void:
	_row(true)
	R63ZLast.door_hp = 5
	R63ZLast.phase = 2
	R63ZLast.phase_hp = 4
	Chain.save_checkpoint(R63ZLast.checkpoint_extra({"step": "finale"}))
	R63ZLast.reset()
	FinaleRoom.start_checkpoint = 1
	var went: Array[String] = []
	Chain.scene_handler = func(p: String) -> void: went.append(p)
	assert_bool(Chain.continue_run(get_tree())).is_true()
	Chain.scene_handler = Callable()
	assert_int(FinaleRoom.start_checkpoint).is_equal(2)
	assert_bool(FinaleRoom.skip_beats).is_true()
	assert_int(R63ZLast.door_hp).is_equal(5)
	assert_int(R63ZLast.hp_for(7)).is_equal(4)
	assert_array(went).contains([Showcase.SCENES[&"finale"]])


## SKIP ROOM in the last fight (the lead, 00:40): offered in a fight stage with the row ON, never in a cutscene; never with the row OFF.
func test_skip_room_is_offered_in_the_fight_only() -> void:
	_row(true)
	R63ZLast.door_hp = 5
	R63ZLast.phase_hp = 5
	F2Tunables.set_value(&"desire_ai", false)
	FinaleRoom.start_checkpoint = 1
	FinaleRoom.skip_beats = true
	var f: FinaleRoom = (load(FINALE) as PackedScene).instantiate() as FinaleRoom
	_room = f
	get_tree().root.add_child(f)
	await _ticks(4)
	assert_str(String(f.stage)).is_equal("chamber")
	assert_bool(R63ZLast.skip_ok(f)).is_true()
	f.stage = &"t1"
	assert_bool(R63ZLast.skip_ok(f)).is_false()
	f.stage = &"chamber"
	_row(false)
	assert_bool(R63ZLast.skip_ok(f)).is_false()
