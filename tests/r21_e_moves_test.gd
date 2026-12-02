extends GdUnitTestSuite
## Run 21 lane E (item 1, GG_WANTS A1): F2 BODY > R21 SMOOTHER MOVES. The moves audit (tools/r21/e_moves_audit.tscn +
## e_moves_pops.py) ranked the sword's drawing jumps worst: hit 3's lunge back to standing (12 px in one tick), the jump into the air
## swing (11 px), hit 2's recovery (8 px). A measured jump (data/anim/hero_pl/r21e_jumps.json) now starts where the old body was and
## slides home in a few ticks; never on a wind-up, smear or contact drawing; OFF = Run 20.

var _hero: Hero


func before_test() -> void:
	GameSettings.reset_store()
	F2Tunables.clear_for_test()
	Loadout.reset_to_defaults()
	Loadout.persist = false
	HeroHud.enabled = false
	Hero.body_new()
	F2Tunables.set_value(&"hero_body_new", true)


func after_test() -> void:
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	Loadout.reset_to_defaults()
	GameSettings.reset_store()
	HeroHud.enabled = true
	F2Tunables.end_test()


func _visual() -> HeroPLVisual:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	assert_bool(_hero.visual is HeroPLVisual).is_true()
	return _hero.visual as HeroPLVisual


func test_the_jump_table_names_the_worst_pops_and_no_blow_drawing() -> void:
	var t: Dictionary = HeroPLVisual.r21e_jumps()
	assert_bool(t.has("sword_hit3:7>sword_hit3:8")).is_true()  # recover_a -> recover_b: the lunge back to standing
	assert_bool(t.has("sword_hit2:7>sword_hit2:8")).is_true()
	assert_bool(t.has("idle:3>sword_hit1:0")).is_true()
	assert_bool(t.has("sword_hit2:1>sword_hit2:2")).is_false()  # smear -> contact: the blade and its arc stay where they were drawn
	var j: Array = t["sword_hit3:7>sword_hit3:8"] as Array
	assert_float(absf(float(j[0]))).is_greater_equal(9.0)


func test_hit3_recovery_starts_where_the_body_was_then_slides_home() -> void:
	var v: HeroPLVisual = _visual()
	for _i: int in 3:
		await get_tree().physics_frame
	v.show_drawing(&"sword_hit3", 7)
	var off7: float = v.sprite.offset.x
	v.show_drawing(&"sword_hit3", 8)
	var j: Array = HeroPLVisual.r21e_jumps()["sword_hit3:7>sword_hit3:8"] as Array
	# the drawing is laid where the body was: its offset moved by -jump
	assert_float(v._r21e_d.x).is_equal(-float(j[0]))
	assert_int(v.r21e_eased).is_equal(1)
	var prev: float = absf(v._r21e_d.x)
	var steps: Array[float] = []
	for _k: int in 8:
		await get_tree().physics_frame
		v.show_drawing(&"sword_hit3", 8)
		steps.append(prev - absf(v._r21e_d.x))
		prev = absf(v._r21e_d.x)
	assert_float(v._r21e_d.length()).is_equal(0.0)  # home within 8 ticks
	for st: float in steps:
		assert_float(st).is_less_equal(HeroPLVisual.R21E_STEP_MAX + 0.01)  # never a jump of its own
	assert_float(off7).is_not_equal(INF)


func test_off_is_run_20() -> void:
	F2Tunables.set_value(HeroPLVisual.R21E_ROW, false)
	var v: HeroPLVisual = _visual()
	await get_tree().physics_frame
	v.show_drawing(&"sword_hit3", 7)
	v.show_drawing(&"sword_hit3", 8)
	assert_float(v._r21e_d.length()).is_equal(0.0)
	assert_int(v.r21e_eased).is_equal(0)


func test_the_row_is_registered_on_setup() -> void:
	_visual()
	assert_dict(F2Tunables.row(HeroPLVisual.R21E_ROW)).is_not_empty()
	assert_dict(F2Tunables.row(WingPose.ALIVE_ROW)).is_not_empty()
	assert_bool(F2Tunables.get_b(HeroPLVisual.R21E_ROW, true)).is_true()
