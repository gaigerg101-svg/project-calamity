extends GdUnitTestSuite
## Run 14 lane A: the finale's spaces. The fall has 35-40% fewer pieces and scrolls 20% slower on a fixed whole-pixel pattern; the Chamber's wall cracks follow
## her shield breaks; on the Ledge she stays near him and in the frame, and a gap never costs a hit; the painted layers exist and never go past whole pixels.

const FINALE: String = "res://rooms/finale/finale.tscn"

var _room: FinaleRoom = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.set_value(&"tall_form_r18", false)  # Run 18 A: this suite pins the pre-Run 18 phases (the R18 forms have their own suites)
	F2Tunables.set_value(&"crawl_r18", false)
	F2Tunables.set_value(&"sky_r18", false)
	GameState.reset()
	Projectile.clear_pool()
	HeroHud.enabled = false


func after_test() -> void:
	if is_instance_valid(_room):
		_room.get_parent().remove_child(_room)
		_room.queue_free()
	_room = null
	FinaleRoom.start_checkpoint = 1
	FinaleRoom.skip_beats = false
	HeroHud.enabled = true
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _load(checkpoint: int) -> void:
	var old: Node = get_tree().root.get_node_or_null("World")
	if old != null:
		get_tree().root.remove_child(old)
		old.queue_free()
	FinaleRoom.start_checkpoint = checkpoint
	FinaleRoom.skip_beats = true
	GameState.door_arrival = &""
	_room = (load(FINALE) as PackedScene).instantiate() as FinaleRoom
	_room.name = "World"
	get_tree().root.add_child(_room)
	await _wait(2)


## Pieces spawned over `px` of scroll from a data file, at ratio 1 (the densest band).
func _pieces(path: String, gap_scale: float, px: int) -> int:
	var f: FallDebrisField = FallDebrisField.new()
	f.load_file(path, 31)
	var bands: Array = f.data["bands"] as Array
	var gap: Array = (bands[0] as Dictionary)["gap_px"] as Array
	var mean: float = (float(gap[0]) + float(gap[1])) * 0.5 * gap_scale
	f.free()
	return int(float(px) / mean)


func test_fall_has_35_to_40_percent_fewer_pieces() -> void:
	# Run 13's gaps were 30-52, 44-76 and 90-130 px of scroll; every band's gap is now 1.6 times that
	var v: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/fall/finale.json")) as Dictionary
	var old: Array = [[30, 52], [44, 76], [90, 130]]
	var bands: Array = v["bands"] as Array
	for i: int in 3:
		var g: Array = (bands[i] as Dictionary)["gap_px"] as Array
		var cut: float = 1.0 - (float(old[i][0]) + float(old[i][1])) / (float(g[0]) + float(g[1]))
		assert_float(cut).is_greater_equal(0.35)  # Run 17 (GG, 12 Nov: "way too many platforms"): at least 35% fewer than Run 13, now about 60-70%
	assert_int(_pieces("res://data/fall/finale.json", 1.0, 6000)).is_greater(40)  # still a foothold every ~66 px of scroll


func test_fall_scrolls_20_percent_slower_in_whole_pixels_on_a_fixed_pattern() -> void:
	var f: FallDebrisField = auto_free(FallDebrisField.new()) as FallDebrisField
	f.load_file("res://data/fall/finale.json", 31)
	f.ratio = 1.0
	assert_int(f.rate_x10()).is_equal(16)  # 1.6 px a tick: Run 13's 2, less 20%
	var steps: Array[int] = []
	var total: int = 0
	for t: int in 600:
		var s: int = FallDebrisField.step_px(t, 16)
		steps.append(s)
		total += s
		assert_bool(s == 1 or s == 2).is_true()  # whole pixels, never a jump of 0 or 3
	assert_int(total).is_equal(960)  # exactly 1.6 a tick over 10 s: no drift
	for t: int in 595:
		assert_int(steps[t]).is_equal(steps[t + 5])  # the same five steps for ever
	assert_array(steps.slice(0, 5)).is_equal([1, 2, 1, 2, 2])


func test_fall_layers_all_step_with_the_debris() -> void:
	await _load(3)
	await _wait(40)
	var b: FinaleBackdrop = _room.backdrop
	assert_str(String(b._mode)).is_equal("fall")  # Run 15: the requested mode; it reads off while F2 PAINTED SCENERY is off (GG: no backgrounds) ...
	assert_bool(_room.sky.bands_on).is_equal(not FinaleBackdrop.painted())  # ... and the plain sky bands show instead
	var before: int = _room.field.scrolled
	await _wait(50)
	var d: int = _room.field.scrolled - before
	assert_int(d).is_between(66, 67)  # Run 16 C (GG: "still a little too fast"): 50 ticks at 4/3 px a tick (was 80: 50 ticks at 1.6); tests/r16_c_fall_test.gd has the pattern
	assert_int(b.scrolled).is_between(_room.field.scrolled - 2, _room.field.scrolled)  # the backdrop reads the field's own counter
	assert_int(_room.field.reachable_count()).is_greater(0)  # fewer pieces, but one is still in the box


func test_wall_cracks_follow_shield_breaks_and_never_heal() -> void:
	await _load(1)
	assert_int(_room.dressing.cracks).is_equal(0)
	_room.desire.shield_breaks = 2
	await _wait(3)
	assert_int(_room.dressing.cracks).is_equal(2)
	_room.desire.shield_breaks = 4
	await _wait(3)
	assert_int(_room.dressing.cracks).is_equal(4)
	_room.desire.shield_breaks = 1
	await _wait(3)
	assert_int(_room.dressing.cracks).is_equal(4)
	_room._break_wall()
	assert_bool(_room.dressing.breached).is_true()
	assert_int(_room.dressing.cracks).is_equal(ChamberDressing.CRACKS.size())


func test_shaft_can_be_moved_by_a_beat() -> void:
	await _load(1)
	_room.set_shaft_x(440.0)
	assert_float(_room.dressing.global_position.x + _room.dressing.shaft_floor_x()).is_equal(440.0)
	_room.set_shaft_x(NAN)
	await _wait(4)
	assert_bool(is_nan(_room.dressing.shaft_x)).is_true()
	_room.cloud_bank(1.0)
	assert_bool(_room.cover.visible).is_true()
	_room.cloud_bank(0.0)
	assert_bool(_room.cover.visible).is_false()


func test_ledge_she_stays_near_and_in_frame() -> void:
	await _load(2)
	_room.hero.invulnerable = true
	_room.hero.global_position = Vector2(1420.0, float(FinaleRoom.LEDGE_Y))  # Run 16 E: checkpoint 2 is the Lip now, outside its bounds; the measure is of the fight on the deck
	await _wait(600)
	assert_str(String(_room.backdrop._mode)).is_equal("ledge")  # Run 15: the requested mode (reads off while the painted scenery is off)
	assert_bool(_room.sky.ground_mode).is_true()
	assert_int(_room.ledge_ticks).is_greater(400)
	# she may leave 140 px for an attack's travel, never for long, and she is never out of the frame
	# Run 16 A: the Cloister's own moves start from further out by the contract (the Scythe from 150-240 px, the Stoop hangs 120 px to his side,
	# the Rain from up to 360): measured 0.36 of the ticks beyond 140 px with a hero who stands still. Under half, and still never out of the frame.
	assert_float(float(_room.ledge_far_ticks) / float(_room.ledge_ticks)).is_less(0.5)
	assert_float(float(_room.ledge_unseen_ticks) / float(_room.ledge_ticks)).is_less(0.02)


func test_ledge_gap_never_costs_a_hit() -> void:
	await _load(2)
	await _wait(10)
	var hp: int = _room.hero.hp
	assert_bool(F2Tunables.get_b(FinaleRoom.PIT_ROW, false)).is_false()
	_room.hero.extra_iframes = false
	_room._hp_before = hp
	_room.hero.hp = hp - 1  # what the hazard rule takes for a fall into the pit ...
	_room._on_hero_hazard(_room.hero.global_position, 1)
	assert_int(_room.hero.hp).is_equal(hp)  # ... is given back: footing only


func test_painted_layers_exist_at_native_size() -> void:
	for id: String in ["chamber_wall", "chamber_props", "chamber_floor", "chamber_frame", "chamber_frame_broken", "ledge_sky", "ledge_sky_lit", "ledge_towers_far",
			"ledge_towers_mid", "ledge_towers_near", "ledge_cloud_far", "ledge_cloud_near", "ledge_break_0", "ledge_break_2", "ledge_section", "ledge_balustrade",
			"fall_sky", "fall_cloud_far", "fall_cloud_mid", "fall_cloud_wisp", "fall_cliff_near", "fall_cliff_far", "fall_academy_0", "fall_academy_3", "fall_ground", "fall_dawn", "fall_land"]:
		var t: Texture2D = FinaleBackdrop.load_png(id, true)
		assert_object(t).is_not_null()
	# 16 px of art past every screen edge (a shake never shows a void)
	for id: String in ["chamber_frame", "ledge_sky", "fall_sky"]:
		assert_vector(FinaleBackdrop.load_png(id, true).get_size()).is_equal(Vector2(672, 392))
