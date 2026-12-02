extends GdUnitTestSuite
## Run 45 lane B (GG, 22 Nov: "a cinematic death animation for all these bosses ... it just stays smiling and stays up"): the kill of each boss on the one system (BossDeath, F2 R45 BOSS DEATH ON).
## One case per boss (the Rot Serpent, the Sapheart, Rimefang): from the killing blow
##   * the boss is in its kill state (then done) every tick: it never idles, attacks or pleads again;
##   * at least 3 distinct drawings show, one after another (none held past the data's 30 ticks before the dissolve), and the dither is on its sprite before it is gone;
##   * every hostile shot is cleared on the blow and the hero's hp never moves; his controls are locked until the stated tick and back after it;
##   * `fight_over(&"killed")` comes once, when the controls come back; the boss is then gone (invisible, done);
##   * the plea is drawn beaten (the serpent: the beaten face, not the grin).

const FOREST: String = "res://rooms/boss/forest_boss.tscn"
const SNOW: String = "res://rooms/snow/boss/rimefang_arena.tscn"

var _room: Node2D = null
var _bridge_was: bool = false
var _approach_was: bool = false


func before_test() -> void:
	_bridge_was = Bridge.playing
	_approach_was = R35Move.approach_seen
	Bridge.playing = false
	R35Move.approach_seen = true
	F2Tunables.clear_for_test()
	GameState.reset()
	HeroHud.card_seen = true
	HeroHud.enabled = false
	ForestLevel.said.clear()
	Sapheart.register_f2()
	RotSerpent.register_r36()
	Rimefang.register_f2()
	Rimefang.result_memory = &""
	F2Tunables.set_value(BossDeath.ROW, true)
	# R58B begin: BOSSES > R58 BOSS STANDARD pinned OFF: these cases prove Run 45's death (the dissolve, the body gone); the ON side is the R58B cases below
	R58Scope.register_f2()
	F2Tunables.set_value(R58Scope.ROW_BOSS_STD, false)
	# R58B end
	F2Tunables.set_value(RimefangR45.NEW_ROW, false)  # this suite covers the OLD body's interim collapse (the OFF side); the new body's own death is tests/r45_b_rimefang_test.gd
	F2Tunables.set_value(RotSerpent.TUBE_ROW, false)  # (the serpent's death reads the head's drawings, not the body's; pinned OFF to keep this suite on Run 44's look)
	BossDeath.log.clear()
	_r61_pin_rows()  # Run 61 flip proof


func after_test() -> void:
	_r61_unpin_rows()  # Run 61 flip proof
	BossDeath.release_all()
	if is_instance_valid(_room):
		_room.free()
	_room = null
	ForestHazards.clear(get_tree())
	HeroHud.enabled = true
	GameState.reset()
	Rimefang.result_memory = &""
	RotSerpent._d36 = {}
	Bridge.playing = _bridge_was
	R35Move.approach_seen = _approach_was
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for _i: int in n:
		await get_tree().physics_frame


func _open(scene: String) -> Node2D:
	_room = (load(scene) as PackedScene).instantiate() as Node2D
	_room.name = "BossKillR45BTest"
	get_tree().root.add_child(_room)
	var boss: Node2D = _room.get(&"boss") as Node2D
	var hero: Hero = _room.get(&"hero") as Hero
	_room.set(&"approach_f", -1)
	hero.input.set_lock(&"sapheart_approach", false)
	boss.set(&"intro_f", 99999)
	boss.set(&"gap_f", 99999)
	await _wait(6)
	return boss


## The blow, then watch it to the end. `drawing` returns an id of the drawing on show; `begin` puts the boss into its plea and kills it.
func _watch(boss: Node2D, drawing: Callable, begin: Callable) -> Dictionary:
	var hero: Hero = _room.get(&"hero") as Hero
	var overs: Array[int] = []
	boss.connect(&"fight_over", func(r: StringName) -> void:
		assert_str(String(r)).is_equal("killed")
		overs.append(Engine.get_physics_frames()))
	var shot: Node2D = Node2D.new()
	shot.add_to_group(&"forest_hazard")
	_room.add_child(shot)
	var hp0: int = hero.hp
	var shown: Array[String] = []
	var bad_state: String = ""
	var locked: int = 0
	var unlocked_after: bool = false
	var dither_seen: bool = false
	var t_blow: int = Engine.get_physics_frames()
	begin.call()
	var cleared_ok: bool = shot.is_queued_for_deletion()
	var d: BossDeath = BossDeath.active()[0] if not BossDeath.active().is_empty() else null
	var lock_end: int = -1
	var done_f: int = -1
	for i: int in 420:
		await get_tree().physics_frame
		var st: String = String(boss.get(&"state"))
		if st != "kill" and st != "done":
			bad_state = st
		var id: String = String(drawing.call())
		if shown.is_empty() or shown[shown.size() - 1] != id:
			shown.append(id)
		if hero.input.is_locked(BossDeath.LOCK):
			locked += 1
			lock_end = i
		elif locked > 0:
			unlocked_after = true
		var bd: Variant = boss.get(&"body")
		if boss.material != null or (bd is CanvasItem and (bd as CanvasItem).material != null):
			dither_seen = true
		if st == "done":
			done_f = i
			break
	return {"shown": shown, "bad_state": bad_state, "locked": locked, "unlocked_after": unlocked_after, "dither": dither_seen, "overs": overs, "hp_moved": hero.hp != hp0,
		"cleared": cleared_ok, "death": d, "done_f": done_f, "visible": boss.visible, "blow": t_blow, "lock_end": lock_end}


func _check(r: Dictionary, boss_id: StringName) -> void:
	var c: Dictionary = BossDeath.config_of(boss_id)
	assert_str(String(r["bad_state"])).override_failure_message("after the blow the boss went to state '%s'" % String(r["bad_state"])).is_equal("")
	assert_bool(bool(r["cleared"])).override_failure_message("a hostile node survived the blow's own tick").is_true()
	assert_bool(bool(r["hp_moved"])).override_failure_message("the hero's hp moved after the blow").is_false()
	assert_int((r["shown"] as Array).size()).override_failure_message("drawings shown %s" % str(r["shown"])).is_greater_equal(3)
	assert_bool(bool(r["dither"])).override_failure_message("the dissolve never reached the sprite").is_true()
	var want_lock: int = int(c["control_back_f"]) + int(c["freeze_f"])  # the boss's own ticks do not count while it is frozen
	assert_int(int(r["locked"])).override_failure_message("locked %d frames (stated: %d + the %d-tick freeze)" % [int(r["locked"]), int(c["control_back_f"]), int(c["freeze_f"])]).is_between(want_lock - 8, want_lock + 8)
	assert_bool(bool(r["unlocked_after"])).override_failure_message("the controls never came back").is_true()
	assert_int((r["overs"] as Array).size()).override_failure_message("fight_over came %d times" % (r["overs"] as Array).size()).is_equal(1)
	assert_int(int(r["done_f"])).override_failure_message("the boss was not done in 420 ticks").is_greater(0)
	assert_bool(bool(r["visible"])).override_failure_message("a dead boss is still drawn").is_false()
	var spent: Array[String] = []
	for e: Dictionary in BossDeath.log:
		spent.append(String(e["ev"]))
	assert_array(spent).contains(["blow", "slow", "pose0", "pose1", "pose2", "ichor", "control", "gone"])


func test_the_rot_serpent_dies_on_the_one_system() -> void:
	F2Tunables.set_value(RotSerpent.R36_ROW, true)
	RotSerpent._d36 = {}
	var b: RotSerpent = await _open(FOREST) as RotSerpent
	assert_object(b).is_not_null()
	b._begin_plea()
	await _wait(80)
	assert_str(str(b.face_row())).override_failure_message("the plea shows the grin (face %s), not the beaten face" % str(b.face_row())).is_equal(str(Vector2i(1, 0)))
	var r: Dictionary = await _watch(b, func() -> String: return str(b.face_row()), func() -> void: b._begin_kill())
	_check(r, &"rot_serpent")
	for id: String in r["shown"] as Array:
		assert_bool(id == str(Vector2i(0, 0)) or id == str(Vector2i(0, 1))).override_failure_message("the idle face (%s) showed after the blow: %s" % [id, str(r["shown"])]).is_false()


func test_the_sapheart_dies_on_the_one_system() -> void:
	F2Tunables.set_value(RotSerpent.R36_ROW, false)  # the old Forest boss
	var b: Sapheart = await _open(FOREST) as Sapheart
	assert_object(b).is_not_null()
	assert_bool(b is RotSerpent).is_false()
	b._begin_plea()
	await _wait(60)
	var r: Dictionary = await _watch(b, func() -> String: return String(b.pose) + ("_dim" if b.body.modulate != Color.WHITE else ""), func() -> void: b._begin_kill())
	_check(r, &"sapheart")


func test_rimefang_dies_on_the_one_system() -> void:
	var b: Rimefang = await _open(SNOW) as Rimefang
	assert_object(b).is_not_null()
	b._begin_plea()
	await _wait(60)
	# INTERIM (item 4's new body brings its own drawn collapse): the lying still, told apart by the death's pose index until then
	var r: Dictionary = await _watch(b, func() -> String: return b.pose + str(b._death.pose_index() if b._death != null else -1), func() -> void: b._begin_kill())
	_check(r, &"rimefang")
	for id: String in r["shown"] as Array:
		assert_bool(id.begins_with("stalk") or id == "howl").override_failure_message("a standing drawing (%s) showed after the blow: %s" % [id, str(r["shown"])]).is_false()


# R58B begin
## Run 58 lane B: the ON side (BOSSES > R58 BOSS STANDARD ON): the same one death system (the blow, the freeze, the drawn poses, the controls back, one
## fight_over, done), but NO dissolve and the body STAYS drawn: the Serpent's husk, Rimefang's last collapse drawing, cold (no gold-edged dither).
func _check_r58b(r: Dictionary) -> void:
	assert_str(String(r["bad_state"])).override_failure_message("after the blow the boss went to state '%s'" % String(r["bad_state"])).is_equal("")
	assert_bool(bool(r["hp_moved"])).override_failure_message("the hero's hp moved after the blow").is_false()
	assert_int((r["shown"] as Array).size()).override_failure_message("drawings shown %s" % str(r["shown"])).is_greater_equal(3)
	assert_bool(bool(r["dither"])).override_failure_message("the dissolve reached the sprite with the standard ON").is_false()
	assert_bool(bool(r["unlocked_after"])).override_failure_message("the controls never came back").is_true()
	assert_int((r["overs"] as Array).size()).override_failure_message("fight_over came %d times" % (r["overs"] as Array).size()).is_equal(1)
	assert_int(int(r["done_f"])).override_failure_message("the boss was not done in 420 ticks").is_greater(0)
	assert_bool(bool(r["visible"])).override_failure_message("the husk is gone").is_true()


func test_the_rot_serpent_leaves_a_husk_with_the_standard() -> void:
	F2Tunables.set_value(R58Scope.ROW_BOSS_STD, true)
	F2Tunables.set_value(RotSerpent.R36_ROW, true)
	RotSerpent._d36 = {}
	var b: RotSerpent = await _open(FOREST) as RotSerpent
	assert_object(b).is_not_null()
	b._begin_plea()
	await _wait(80)
	var r: Dictionary = await _watch(b, func() -> String: return str(b.face_row()), func() -> void: b._begin_kill())
	_check_r58b(r)


func test_rimefang_leaves_its_last_drawing_with_the_standard() -> void:
	F2Tunables.set_value(R58Scope.ROW_BOSS_STD, true)
	var b: Rimefang = await _open(SNOW) as Rimefang
	assert_object(b).is_not_null()
	b._begin_plea()
	await _wait(60)
	var r: Dictionary = await _watch(b, func() -> String: return b.pose + str(b._death.pose_index() if b._death != null else -1), func() -> void: b._begin_kill())
	_check_r58b(r)
# R58B end


# Run 61 flip proof (the lead's helper, docs/goal61/FLIP_PROOF.md): this suite reads the OLD (OFF) side of these rows; pinned OFF for each case, restored after.
const _R61_PINNED: Array[StringName] = [&"r61_no_choice"]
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
		&"r61_songs": return F2Tunables.R61_SONGS_DEFAULT
	return false
