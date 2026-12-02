extends GdUnitTestSuite
## Run 50 lane R: the hit flinch (rimefang_r46.gd R50 hunks: r50_flinch_mark in _on_hit, r50_flinch_draw in idle_look). With F2 SNOW BOSS > R50 FRAMES ON a
## hit that lands while he stands between moves plays the rimefang_r50 `flinch` clip over the idle (its _red twin on the first 4 ticks: the flash, no
## modulate); never while a move runs, never in a window; OFF draws exactly as before.

var boss: RimefangR46 = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.set_value(F2Tunables.R52_RIMEFANG, false)  # Run 52 lead: this suite reads the Run 50/51 clips the R52 folder shadows (R52 RIMEFANG default ON); tests/r52_r_* read the R52 side
	F2Tunables.set_value(&"r49_den", false)
	RimefangR46.seen.clear()
	RimefangClips.clear_cache()


func after_test() -> void:
	if boss != null and is_instance_valid(boss):
		boss.free()
	boss = null
	RimefangR46.seen.clear()
	RimefangClips.clear_cache()
	F2Tunables.end_test()


func _boss(frames_on: bool) -> RimefangR46:
	RimefangR46.register_r46()
	F2Tunables.set_value(RimefangR46.NEW_FIGHT_ROW, true)
	F2Tunables.set_value(F2Tunables.R50_FRAMES, frames_on)
	RimefangClips.clear_cache()
	boss = RimefangR46.make_for(null) as RimefangR46
	add_child(boss)
	boss.hurtbox.enabled = true
	boss.started = true
	boss._brain_start()
	boss.cur = {}
	boss.window_open = false
	return boss


func _hit(b: RimefangR46, dmg: int) -> void:
	var info: HitInfo = HitInfo.new()
	info.damage = dmg
	info.team = &"hero"
	b._on_hit(info)


func test_a_hit_while_standing_plays_the_flinch_with_the_red_flash() -> void:
	var b: RimefangR46 = _boss(true)
	_hit(b, 1)
	assert_int(b.r50_flinch_t).is_equal(b.tick)
	b.idle_look()
	assert_str(String(b.a_cur.get("id", ""))).is_equal("flinch")
	var red: Texture2D = b.look.a_clip("flinch_red").get("texture", null) as Texture2D
	assert_bool(b.body.texture == red).override_failure_message("the first ticks of the flinch are the _red twin (the hit flash)").is_true()
	b.tick += 6
	b.idle_look()
	assert_bool(b.body.texture == (b.a_cur.get("texture", null) as Texture2D)).is_true()
	b.tick += 20
	b.idle_look()
	assert_str(String(b.a_cur.get("id", ""))).override_failure_message("after 14 ticks the idle comes back").is_not_equal("flinch")


func test_never_during_a_move_or_a_window_and_off_is_unchanged() -> void:
	var b: RimefangR46 = _boss(true)
	b.begin_move(&"claw_string")
	_hit(b, 1)
	assert_int(b.r50_flinch_t).override_failure_message("a hit during a move must not flinch").is_less(0)
	b.cur = {}
	b.window_open = true
	_hit(b, 1)
	assert_int(b.r50_flinch_t).override_failure_message("a hit in a window must not flinch").is_less(0)
	b.free()
	boss = null
	var b2: RimefangR46 = _boss(false)
	_hit(b2, 1)
	assert_int(b2.r50_flinch_t).override_failure_message("R50 FRAMES OFF: no flinch").is_less(0)
	b2.idle_look()
	assert_str(String(b2.a_cur.get("id", ""))).is_not_equal("flinch")


func test_the_turn_around_gathers_flips_on_its_drawing_and_ungathers() -> void:
	# the hero crosses over while it stands: the turn clip plays from idle_look, the old facing until the flip drawing (events.tell_end), the new after
	var b: RimefangR46 = _boss(true)
	b.facing_f = 1
	b.hero = null
	var tc: Dictionary = b.look.a_clip("turn")
	assert_bool(tc.is_empty()).override_failure_message("the rimefang_r50 turn clip").is_false()
	var flip: int = int((tc["events"] as Dictionary)[&"tell_end"]) if (tc["events"] as Dictionary).has(&"tell_end") else int((tc["events"] as Dictionary)["tell_end"])
	b.r50_turn_t = b.tick
	b.r50_turn_to = -1
	assert_bool(b.r50_turn_draw()).is_true()
	assert_str(String(b.a_cur.get("id", ""))).is_equal("turn")
	assert_int(b.facing_f).override_failure_message("still the old facing before the flip drawing").is_equal(1)
	var flip_t: int = 0
	var holds: PackedInt32Array = tc["holds"] as PackedInt32Array
	for i: int in flip:
		flip_t += holds[i]
	b.tick += flip_t
	assert_bool(b.r50_turn_draw()).is_true()
	assert_int(b.facing_f).override_failure_message("the new facing from the flip drawing on").is_equal(-1)
	b.tick += int(tc["total"])
	b.facing_f = -1
	assert_bool(b.r50_turn_draw()).override_failure_message("no hero, no turn once it is over").is_false()


func test_a_run_that_stops_into_idle_brakes_on_the_skid() -> void:
	var b: RimefangR46 = _boss(true)
	b.hero = null
	var gal: Dictionary = b.look.a_clip("gallop")
	b._put_a(gal, 3, "", "stalk")  # it was galloping
	b.idle_look()
	assert_str(String(b.a_cur.get("id", ""))).override_failure_message("a run that ends in idle_look brakes first").is_equal("skid")
	b.tick += int(b.look.a_clip("skid")["total"])
	b.idle_look()
	assert_str(String(b.a_cur.get("id", ""))).is_not_equal("skid")


func test_a_bare_flight_lands_on_the_squash() -> void:
	# a bound with no move clip after it ended on the forepaws' strike (flight's next-to-last drawing) and went straight to idle: the squash shows first
	var b: RimefangR46 = _boss(true)
	b.hero = null
	var fl: Dictionary = b.look.a_clip("flight")
	var n: int = int(fl["frames"])
	b._put_a(fl, n - 2, "", "stalk")
	b.idle_look()
	assert_str(String(b.a_cur.get("id", ""))).is_equal("flight")
	assert_int(b._cur_frame).override_failure_message("the squash, not the strike, ends the landing").is_equal(n - 1)
	b.tick += 10
	b.idle_look()
	assert_str(String(b.a_cur.get("id", ""))).is_not_equal("flight")
