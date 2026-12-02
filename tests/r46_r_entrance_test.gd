extends GdUnitTestSuite
## Run 46 lane R: the entrance (Entrance46 + data/beats/rimefang_entrance.json) played headless through Beats:
##   * the first view runs its marks in order and takes control away; the braziers go out in the dark and are lit again at the end;
##   * any button held 30 ticks skips it (a key already held when it began never counts until it is let go);
##   * a second visit plays the short re-entry (<= 60 ticks);
##   * entrance_done fires once at its end and the fight's intro hold is lowered.

const SCENE: String = "res://rooms/snow/boss46/arena46.tscn"

var _room: Arena46 = null
var _bridge_was: bool = false
var _headless_was: bool = false


func before_test() -> void:
	_bridge_was = Bridge.playing
	_headless_was = Beats.headless_on
	Bridge.playing = false
	F2Tunables.clear_for_test()
	R59Scope.register_f2()  # R59F: Run 59 F pins STORY > R59 TALK KEY OFF (this suite presses Space / attack through lines and cards as in Run 58)
	F2Tunables.set_value(R59Scope.ROW_TALK_KEY, false)
	F2Tunables.set_value(&"r49_den", false)  # Run 49: this suite tests the R46 shaft and its fight (the R49 DEN row is the den's: tests/r49_f_*)
	# R58 begin
	R58Scope.register_f2()
	F2Tunables.set_value(&"r58_boss_std", false)  # R58: ON by default since Build 1; this suite proves Run 46's entrance (its dusk, dark and braziers): pinned OFF; the lit entrance of the standard is seen in the den walk with the row ON (BUGS: no ON-side test yet)
	R62Scope.register_f2()  # R62B: Run 62's STORY > R62 NO DIALOGUE (ON since the flip) plays Rimefang's short first entrance (r62_steps: tests/r62_b_entrance_test.gd): this suite proves Run 46's full one: pinned OFF
	F2Tunables.set_value(R62Scope.ROW_NO_DIALOGUE, false)
	# R58 end
	GameState.reset()
	HeroHud.card_seen = true
	HeroHud.enabled = false
	Arena46.fresh_visit()
	Beats.reset_for_test()
	Beats.persist = false
	Beats.headless_on = true
	_r62_pin_rows()  # Run 62 flip proof


func after_test() -> void:
	_r62_unpin_rows()  # Run 62 flip proof
	Input.action_release(&"attack_a")
	if is_instance_valid(_room):
		_room.free()
	_room = null
	Beats.clear()
	Beats.reset_for_test()
	Beats.headless_on = _headless_was
	Beats.persist = true
	HeroHud.enabled = true
	GameState.reset()
	Arena46.fresh_visit()
	Bridge.playing = _bridge_was
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for _i: int in n:
		await get_tree().physics_frame


func _open() -> Arena46:
	_room = (load(SCENE) as PackedScene).instantiate() as Arena46
	_room.name = "Arena46EntranceTest"
	get_tree().root.add_child(_room)
	_room.hero.invulnerable = true
	await _wait(2)
	return _room


func test_first_view_plays_its_beats_and_lights_the_braziers_again() -> void:
	var a: Arena46 = await _open()
	assert_bool(a.entrance_on).is_true()
	assert_bool(a.entrance.playing).is_true()
	assert_bool(a.braziers[0].lit).is_false()  # out in the dark
	var done_n: Array[int] = [0]
	a.entrance_done.connect(func() -> void: done_n[0] += 1)
	await _wait(860)  # into the eyes beat (840): 14 s of the 27.5
	assert_array(_marks(a)).is_equal(["dark", "place", "heavy", "crack", "eyes"] as Array[String])
	assert_bool(a.entrance_on).is_true()
	assert_int(done_n[0]).is_equal(0)
	Beats.skip()  # the rest lands at once (rule 5): every mark, the last one restores
	await _wait(2)
	assert_array(_marks(a)).is_equal(["dark", "place", "heavy", "crack", "eyes", "reveal", "roar", "name", "fight"] as Array[String])
	assert_int(done_n[0]).is_equal(1)
	assert_bool(a.entrance_on).is_false()
	for b: Brazier46 in a.braziers:
		assert_bool(b.lit).is_true()


func _marks(a: Arena46) -> Array[String]:
	var out: Array[String] = []
	for m: String in a.entrance.log:
		if m in ["dark", "place", "heavy", "crack", "eyes", "reveal", "roar", "name", "fight"]:
			out.append(m)
	return out


func test_any_button_held_30_ticks_skips_it() -> void:
	var a: Arena46 = await _open()
	await _wait(200)
	Input.action_press(&"attack_a")
	await _wait(26)
	assert_bool(a.entrance_on).is_true()  # not before 30
	await _wait(6)
	Input.action_release(&"attack_a")
	assert_bool(a.entrance_on).is_false()
	assert_bool(a.entrance.log.has("skip_hold")).is_true()


func test_a_second_visit_is_the_short_re_entry() -> void:
	var a: Arena46 = await _open()
	Beats.skip()
	await _wait(2)
	a.free()
	_room = null
	await _wait(200)  # past Beats' gap
	var b: Arena46 = await _open()
	var t0: int = 0
	while b.entrance_on and t0 < 200:
		await get_tree().physics_frame
		t0 += 1
	assert_int(t0).is_less_equal(62)
	assert_bool(b.entrance.log.has("short")).is_true()


# Run 62 flip proof (the lead's helper, docs/goal62/FLIP_PROOF.md): this suite reads the OLD (OFF) side of these rows; pinned OFF for each case, restored after.
const _R62_PINNED: Array[StringName] = [&"r62_no_dialogue"]
var _r62_saved: Dictionary = {}


func _r62_pin_rows() -> void:
	for id: StringName in _R62_PINNED:
		if not _r62_saved.has(id):  # a re-pin after a clear keeps the first saved value
			_r62_saved[id] = F2Tunables.value(id)
		F2Tunables.set_value(id, false)


func _r62_unpin_rows() -> void:
	for id: StringName in _r62_saved:
		var v: Variant = _r62_saved[id]
		F2Tunables.set_value(id, v if v != null else _r62_default(id))
	_r62_saved.clear()


func _r62_default(id: StringName) -> bool:
	match id:
		&"r62_no_dialogue": return F2Tunables.R62_NO_DIALOGUE_DEFAULT
		&"r62_titles": return F2Tunables.R62_TITLES_DEFAULT
		&"r62_map": return F2Tunables.R62_MAP_DEFAULT
		&"r62_concise": return F2Tunables.R62_CONCISE_DEFAULT
		&"r62_boss_ends": return F2Tunables.R62_BOSS_ENDS_DEFAULT
		&"r62_dash_key": return F2Tunables.R62_DASH_KEY_DEFAULT
		&"r62_sling": return F2Tunables.R62_SLING_DEFAULT
	return false
