extends GdUnitTestSuite
## Run 20 lane B (brief R5): the weak attacks replaced by stronger patterns (DesireSweep: rings and walls with a gap; Bone Eruption).
##   - the lists: the Wisps, Candle Souls, Moths, Shedding Rain and the Spiral are out of the fight; the new ones are in, named;
##   - a ring or wall hurts on its band and never in its gap (his middle in the gap is through);
##   - every new pattern shows its danger >= 30 ticks before its first harm, keeps the phase's budget (10/12/16), and its gap is at least
##     2 hero widths where it meets him. DAMAGE x10.

const ROOM: String = "res://rooms/finale/finale.tscn"

var _room: FinaleRoom
var _hero: Hero
var _d: DesireFinale


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.set_value(CheatsPage.DAMAGE_X, 10.0)
	HeroHud.enabled = false
	GameState.reset()
	Projectile.clear_pool()
	FinaleRoom.skip_beats = true
	DesireGallery.phase = 0


func after_test() -> void:
	if is_instance_valid(_room):
		_room.get_parent().remove_child(_room)
		_room.queue_free()
	FinaleRoom.start_checkpoint = 1
	FinaleRoom.skip_beats = false
	HeroHud.enabled = true
	GameState.reset()
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _load(cp: int, form: StringName) -> void:
	FinaleRoom.start_checkpoint = cp
	_room = (load(ROOM) as PackedScene).instantiate() as FinaleRoom
	_room.name = "World"
	get_tree().root.add_child(_room)
	_hero = _room.hero
	_d = _room.desire
	await _wait(3)
	_hero.invulnerable = true
	if cp == 2:
		_hero.global_position = Vector2(1900.0, float(FinaleRoom.LEDGE_Y) - 1.0)
	for i: int in 300:
		await _wait(1)
		if _d.state == form:
			break
	if cp == 3:
		_d.fall_open_left = 0


func test_the_lists() -> void:
	for gone: StringName in [&"wisps", &"candles"]:
		assert_bool(DesireTall.ATTACKS.has(gone)).override_failure_message("%s is still in the Hall" % gone).is_false()
	for gone: StringName in [&"moths", &"rain"]:
		assert_bool(DesireCrawl.ATTACKS.has(gone)).override_failure_message("%s is still in the Cloister" % gone).is_false()
	assert_bool(DesireSky.ATTACKS.has(&"spiral")).is_false()
	for id: StringName in [&"rings", &"rays"]:
		assert_bool(DesireTall.ATTACKS.has(id) and DesireTall.NAMES.has(id) and DesireTall.UNLOCK.has(id) and DesireTall.WEIGHT.has(id)).is_true()
	for id: StringName in [&"eruption", &"walls"]:
		assert_bool(DesireCrawl.ATTACKS.has(id) and DesireCrawl.NAMES.has(id) and DesireCrawl.UNLOCK.has(id) and DesireCrawl.WEIGHT.has(id)).is_true()
	assert_bool(DesireSky.ATTACKS.has(&"converge") and DesireSky.NAMES.has(&"converge") and DesireSky.SIGNATURE.has(&"converge")).is_true()
	assert_int(DesireTall.ATTACKS.size()).is_greater_equal(8)
	assert_int(DesireCrawl.ATTACKS.size()).is_greater_equal(8)
	assert_int(DesireSky.ATTACKS.size()).is_greater_equal(8)


func test_band_hurts_and_gap_is_through() -> void:
	var owner: Node2D = Node2D.new()
	get_tree().root.add_child(owner)
	var c: Vector2 = Vector2(300.0, 200.0)
	var r: DesireSweep = DesireSweep.ring(get_tree(), owner, c, 100.0, 1.0, 0.0, 0.6, 30, 3)
	assert_object(r).is_not_null()
	var box: Vector2 = Vector2(10.0, 30.0)
	# his box on the band at angle 0 (the gap's middle): through
	assert_bool(r._ring_contact(Rect2(c + Vector2(100.0, 0.0) - box * 0.5, box)) == Vector2.INF).is_true()
	# on the band at 90 deg (outside the 0.6 rad gap): hurt
	assert_bool(r._ring_contact(Rect2(c + Vector2(0.0, 100.0) - box * 0.5, box)) == Vector2.INF).is_false()
	# well inside the ring: nothing
	assert_bool(r._ring_contact(Rect2(c + Vector2(0.0, 40.0) - box * 0.5, box)) == Vector2.INF).is_true()
	assert_float(r.gap_px_at(c + Vector2(100.0, 0.0))).is_greater_equal(2.0 * DesireSweep.HERO_W)
	var w: DesireSweep = DesireSweep.seg(get_tree(), owner, Vector2(0.0, 300.0), Vector2(400.0, 300.0), 180.0, 244.0, 30, 3)
	assert_object(w).is_not_null()
	assert_bool(w._seg_contact(Rect2(Vector2(212.0, 300.0) - box * 0.5, box)) == Vector2.INF).override_failure_message("in the wall's gap").is_true()
	assert_bool(w._seg_contact(Rect2(Vector2(100.0, 300.0) - box * 0.5, box)) == Vector2.INF).override_failure_message("on the wall").is_false()
	assert_bool(w._seg_contact(Rect2(Vector2(100.0, 250.0) - box * 0.5, box)) == Vector2.INF).override_failure_message("over the wall").is_true()
	r.pop(false)
	w.pop(false)
	owner.queue_free()


## Start one pattern on purpose and measure: the first mark, the first harm (a lit ring/wall, an erupted spike, a moving shot), the most
## shots alive, the smallest gap where a ring or wall meets him when it lights.
func _measure(id: StringName, form: StringName, cap: int) -> void:
	match form:
		&"tall":
			_d.tall.gap = 9999
			_d.tall.blink_in_f = 9999
		&"crawl":
			_d.crawl.gap = 9999
			_d.crawl.relocate_in = 9999
			for k: int in 120:
				if _d.crawl.surface == &"deck" and _d.crawl.leap.is_empty():
					break
				await _wait(1)
		&"sky":
			_d.sky.gap = 9999
	_d.marks_shown.clear()
	DesireShot.clear_all(get_tree())
	DesireHazards.clear(get_tree())
	await _wait(2)
	match form:
		&"tall":
			_d.tall._start(id)
		&"crawl":
			_d.crawl._start(id)
		&"sky":
			_d.sky._start(id)
	var first: int = -1
	var peak: int = 0
	var min_gap: float = INF
	var seen: Dictionary = {}
	for tt: int in range(1, 600):
		await _wait(1)
		var n: int = 0
		for s: Node in get_tree().get_nodes_in_group(DesireShot.GROUP):
			var ds: DesireShot = s as DesireShot
			if not ds.active:
				continue
			n += 1
			var sw: DesireSweep = ds as DesireSweep
			if sw != null:
				if sw.lit_t == 1 and not seen.has(sw.get_instance_id()):
					seen[sw.get_instance_id()] = true
					if sw.mode == DesireSweep.RING and sw.speed < 0.0:
						min_gap = minf(min_gap, sw.gap_w * sw.radius)  # a closing ring: he leaves through its gap while it is wide
					elif sw.mode == DesireSweep.RING or sw.g0 >= 0.0:
						min_gap = minf(min_gap, sw.gap_px_at(_hero.global_position + Vector2(0.0, -22.0)))
				if sw.lit_t >= 1 and first < 0:
					first = tt
			elif first < 0 and (ds.vel.length() > 0.3 or (ds.spin != 0.0 and ds.speed != 0.0)):
				first = tt
		for h: Node in get_tree().get_nodes_in_group(DesireHazards.GROUP):
			if h is DesireBurst and (h as DesireBurst).erupted and first < 0:
				first = tt
		peak = maxi(peak, n)
		var mv_now: StringName = _d.tall.move if form == &"tall" else (_d.crawl.move if form == &"crawl" else _d.sky.move)
		if mv_now == &"" and n == 0:
			break
	assert_bool(_d.marks_shown.is_empty()).override_failure_message("%s showed no mark" % id).is_false()
	var m0: int = int((_d.marks_shown[0] as Dictionary)["from"])
	print("[r20b patterns] %s: mark at %d, first harm %d (%d ahead), peak %d (cap %d), smallest gap %.0f px" % [id, m0, first, first - m0, peak, cap, min_gap])
	assert_int(first).override_failure_message("%s never harmed" % id).is_greater(0)
	assert_int(first - m0).override_failure_message("%s: >= 30 ticks of warning (%d)" % [id, first - m0]).is_greater_equal(30)
	assert_int(peak).override_failure_message("%s: <= %d on screen" % [id, cap]).is_less_equal(cap)
	if min_gap != INF:
		assert_float(min_gap).override_failure_message("%s: a gap of 2 hero widths (%.0f)" % [id, min_gap]).is_greater_equal(2.0 * DesireSweep.HERO_W)


func test_hall_patterns() -> void:
	await _load(1, &"tall")
	for id: StringName in [&"rings", &"rays"]:
		await _measure(id, &"tall", DesireShot.cap(1))  # R21-D2: the phase budget (10; 15 with R21 INFERNAL ON)


func test_cloister_patterns() -> void:
	await _load(2, &"crawl")
	assert_str(String(_d.state)).is_equal("crawl")
	for id: StringName in [&"eruption", &"walls"]:
		await _measure(id, &"crawl", DesireShot.cap(2))  # R21-D2


func test_fall_pattern() -> void:
	await _load(3, &"sky")
	assert_str(String(_d.state)).is_equal("sky")
	await _measure(&"converge", &"sky", DesireShot.cap(3))  # R21-D2
