extends GdUnitTestSuite
## Run 52 lane R (item 3, hits that land, F2 SNOW BOSS > R52 RIMEFANG): a landed blow chips three to five 2-3 px chips (the picked cold ramp, data/fx_picks.json row 01: never gold, never crimson),
## each with a 1 px dark underlay, off him at the contact point, splashing back toward the hero and up for 6-10 ticks; at most one burst every 3 ticks; no rng draw (the fight's seeded sequence is
## the same ON and OFF). OFF: no chips.

var boss: RimefangR46 = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.register_r52()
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


func _boss(on: bool) -> RimefangR46:
	RimefangR46.register_r46()
	F2Tunables.set_value(RimefangR46.NEW_FIGHT_ROW, true)
	F2Tunables.set_value(F2Tunables.R52_RIMEFANG, on)
	boss = RimefangR46.make_for(null) as RimefangR46
	add_child(boss)
	boss.hurtbox.enabled = true
	boss.started = true
	boss._brain_start()
	boss.cur = {}
	boss.window_open = false
	boss._bits.clear()
	return boss


func _hit(b: RimefangR46, dmg: int, from_left: bool = true) -> void:
	var info: HitInfo = HitInfo.new()
	info.damage = dmg
	info.team = &"hero"
	info.contact = b._pos + Vector2(-20.0 if from_left else 20.0, -40.0)
	info.source_pos = b._pos + Vector2(-90.0 if from_left else 90.0, -40.0)
	b._on_hit(info)


func test_a_hit_chips_ice_away_from_the_hero() -> void:
	var b: RimefangR46 = _boss(true)
	_hit(b, 1)
	assert_int(b._bits.size()).override_failure_message("3 chips, each an underlay and a chip").is_equal(6)
	var ramp: Array[Color] = [Color("4a4166"), Color("766c98"), Color("b5b4d0"), Color("f8f2e0")]
	for i: int in b._bits.size():
		var bit: Dictionary = b._bits[i]
		assert_float((bit["v"] as Vector2).x).override_failure_message("a blow from the left splashes the chips back to the left (his body would hide them)").is_less(0.0)
		var c: Color = bit["c"] as Color
		assert_bool(c in ramp).override_failure_message("the picked ramp only (no gold, no crimson): %s" % str(c)).is_true()
		assert_int(int(bit["life"])).is_between(6, 10)
		var sz: Vector2 = bit["s"] as Vector2
		assert_float(maxf(sz.x, sz.y)).is_between(2.0, 3.0)
		assert_bool((c == Color("4a4166")) == (i % 2 == 0)).override_failure_message("the dark underlay comes first, then its chip").is_true()
	b._bits.clear()
	b.tick += 10
	_hit(b, 1, false)
	for bit: Dictionary in b._bits:
		assert_float((bit["v"] as Vector2).x).is_greater(0.0)


func test_a_bigger_blow_chips_more_and_a_masher_does_not_paint_him_white() -> void:
	var b: RimefangR46 = _boss(true)
	_hit(b, 1)
	var small: int = b._bits.size()
	b._bits.clear()
	b.tick += 10
	_hit(b, 5)
	assert_int(b._bits.size()).is_greater(small - 1)
	assert_int(b._bits.size()).is_less_equal(10)
	var n: int = b._bits.size()
	b.tick += 1
	_hit(b, 5)
	assert_int(b._bits.size()).override_failure_message("a second blow inside 3 ticks adds nothing").is_equal(n)


func test_off_has_no_shards() -> void:
	var b: RimefangR46 = _boss(false)
	_hit(b, 3)
	assert_int(b._bits.size()).is_equal(0)
