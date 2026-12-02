extends GdUnitTestSuite
## Run 45 lane B, reserve (item 7): THE WARDEN'S EYE dies on the one system (BossDeath, F2 R45 BOSS DEATH ON): from the killing blow
##   * the Eye is in its kill state (then done) every tick: it never goes back to an idle drawing or a move;
##   * the lamp's 3 drawn poses show one after another (the overheat flare, the lens calm, the lens out) and the dither is on its sprite before it is gone;
##   * every hostile shot is cleared on the blow, the hero's hp never moves, his controls are locked until the stated tick and back after it;
##   * `fight_ended(&"killed")` comes once, when the controls come back; the Eye is then gone (invisible, done).

var _st: Dictionary = {}
var _hero: Hero = null
var _eye: WardenEye = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false
	WardenEye.reset_for_test()
	BossDeath.register_f2()
	F2Tunables.set_value(BossDeath.ROW, true)
	BossDeath.log.clear()
	_r61_pin_rows()  # Run 61 flip proof


func after_test() -> void:
	_r61_unpin_rows()  # Run 61 flip proof
	BossDeath.release_all()
	for n: Node in get_tree().get_nodes_in_group(&"enemy_shots"):
		if is_instance_valid(n):
			n.free()
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	_eye = null
	_st = {}
	Input.action_release(&"interact")
	HeroHud.enabled = true
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for _i: int in n:
		await get_tree().physics_frame


## Which drawing is on the sprite: a frame of the motion sheet (an atlas region) or a still.
func _drawing() -> String:
	var tx: Texture2D = _eye.body.texture
	if tx is AtlasTexture:
		var at: AtlasTexture = tx as AtlasTexture
		return "%s@%d,%d" % [at.atlas.resource_path.get_file(), int(at.region.position.x), int(at.region.position.y)]
	return tx.resource_path.get_file() if tx != null else "-"


func test_the_eye_dies_on_the_one_system() -> void:
	_st = EyeStage.build(get_tree(), 500.0)
	_hero = _st["hero"] as Hero
	_eye = _st["eye"] as WardenEye
	_hero.invulnerable = false
	_eye.begin_fight()
	_eye.gap_f = 100000
	await _wait(6)
	var overs: Array[int] = []
	_eye.fight_ended.connect(func(r: StringName) -> void:
		assert_str(String(r)).is_equal("killed")
		overs.append(Engine.get_physics_frames()))
	var shot: Node2D = Node2D.new()
	shot.add_to_group(&"forest_hazard")
	get_tree().root.add_child(shot)
	_eye._begin_choice()
	await _wait(10)
	var hp0: int = _hero.hp
	_eye._begin_kill()
	var cleared: bool = shot.is_queued_for_deletion()
	var shown: Array[String] = []
	var bad_state: String = ""
	var locked: int = 0
	var unlocked_after: bool = false
	var dither: bool = false
	var done_f: int = -1
	for i: int in 420:
		await get_tree().physics_frame
		var st: String = String(_eye.state)
		if st != "kill" and st != "done":
			bad_state = st
		var id: String = _drawing() + ("_dim" if _eye.body.modulate != Color.WHITE else "")
		if shown.is_empty() or shown[shown.size() - 1] != id:
			shown.append(id)
		if _hero.input.is_locked(BossDeath.LOCK):
			locked += 1
		elif locked > 0:
			unlocked_after = true
		if _eye.body.material != null:
			dither = true
		if st == "done":
			done_f = i
			break
	var c: Dictionary = BossDeath.config_of(&"warden_eye")
	assert_str(bad_state).override_failure_message("after the blow the Eye went to state '%s'" % bad_state).is_equal("")
	assert_bool(cleared).override_failure_message("a hostile node survived the blow's own tick").is_true()
	assert_int(_hero.hp).override_failure_message("the hero's hp moved after the blow").is_equal(hp0)
	assert_int(shown.size()).override_failure_message("drawings shown %s" % str(shown)).is_greater_equal(3)
	assert_bool(dither).override_failure_message("the dissolve never reached the sprite").is_true()
	var want_lock: int = int(c["control_back_f"]) + int(c["freeze_f"])
	assert_int(locked).override_failure_message("locked %d frames (stated %d + the %d-tick freeze)" % [locked, int(c["control_back_f"]), int(c["freeze_f"])]).is_between(want_lock - 8, want_lock + 8)
	assert_bool(unlocked_after).override_failure_message("the controls never came back").is_true()
	assert_int(overs.size()).override_failure_message("fight_ended came %d times" % overs.size()).is_equal(1)
	assert_int(done_f).override_failure_message("the Eye was not done in 420 ticks").is_greater(0)
	assert_bool(_eye.body.visible).override_failure_message("a dead Eye is still drawn").is_false()
	assert_bool(shown[shown.size() - 1].begins_with("eye_dark")).override_failure_message("the lens is not OUT at the end: %s" % str(shown)).is_true()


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
