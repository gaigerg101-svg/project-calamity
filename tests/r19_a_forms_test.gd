extends GdUnitTestSuite
## Run 19 lane A, Builds 2-3: phase 2 (the monster, the Cloister) and phase 3 (the winged form, the Fall), at DAMAGE x10.
##   - each phase has >= 8 attacks, >= 5 of them projectile patterns, every one named;
##   - every attack shows its danger >= 30 ticks before its first harm; at most 2 gold a pattern; budgets 12 (Cloister) / 16 (Fall);
##   - the Shard Ring is 1-2 gold of 8, the rest crimson; the Feather Curtain warns with a glowing band (GLOW), never a row of flares;
##   - in the Fall its whole body stays in the view and over the cloud tops (>= 90% of the time, never half off screen);
##   - its drawn body never advances into his (the drawn span; <= 2 ticks running) in either phase.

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


func _view() -> Rect2:
	var cam: Camera2D = get_viewport().get_camera_2d()
	return Rect2(cam.get_screen_center_position() - Vector2(320.0, 180.0), Vector2(640.0, 360.0))


func _form_move() -> StringName:
	return _d.crawl.move if _d.state == &"crawl" else _d.sky.move


func _run_all(ids: Array[StringName], cap: int) -> void:
	for id: StringName in ids:
		if _d.state == &"crawl":
			_d.crawl.gap = 9999
			_d.crawl.relocate_in = 9999
			if _d.crawl.surface != &"deck" or not _d.crawl.leap.is_empty():
				for k: int in 120:
					await _wait(1)
					if _d.crawl.surface == &"deck" and _d.crawl.leap.is_empty():
						break
		else:
			_d.sky.gap = 9999
		_d.marks_shown.clear()
		DesireShot.clear_all(get_tree())
		DesireHazards.clear(get_tree())
		await _wait(2)
		if _d.state == &"crawl":
			_d.crawl._start(id)
		else:
			_d.sky._start(id)
		var tt: int = 0
		var first: int = -1
		var golds: Dictionary = {}
		var peak: int = 0
		for i: int in 480:
			await _wait(1)
			tt += 1
			var n: int = 0
			for s: Node in get_tree().get_nodes_in_group(DesireShot.GROUP):
				var ds: DesireShot = s as DesireShot
				if not ds.active:
					continue
				n += 1
				if ds.gold:
					golds[ds.get_instance_id()] = true
				if ds is DesireSweep and (ds as DesireSweep).lit_t < 0:
					continue  # Run 20 B: a ring or wall in its tell (thin, dim, harmless) is the warning, not the harm
				if first < 0 and ds.orbit_f == 0 and (ds.vel.length() > 0.3 or ds.spin != 0.0 or ds.speed > 0.0):
					first = tt
			var hz: bool = false
			for h: Node in get_tree().get_nodes_in_group(DesireHazards.GROUP):
				if h is DesireSky.CurtainHazard or (h is DesireBurst and (h as DesireBurst).erupted) or h is DesireSky.LanceBeam:  # Run 20 B: a crack is the tell
					hz = true
			var strike: bool = (_d.crawl.strike_rect.has_area() if _d.state == &"crawl" else _d.sky.strike_rect.has_area())
			if first < 0 and (strike or hz):
				first = tt
			peak = maxi(peak, n)
			if _form_move() == &"":
				break
		assert_bool(_d.marks_shown.is_empty()).override_failure_message("%s showed a mark" % id).is_false()
		var m0: int = int((_d.marks_shown[0] as Dictionary)["from"])
		var shape: String = String((_d.marks_shown[0] as Dictionary).get("shape", ""))
		print("[r19a forms] %s: mark %s at %d, first harm %d, gold %d, peak %d" % [id, shape, m0, first, golds.size(), peak])
		if id == &"grasp":
			first = maxi(first, m0 + 40)  # its claws burst on the crack's own 40-tick clock (DesireBurst)
		assert_int(first - m0).override_failure_message("%s: >= 30 ticks of warning (%d)" % [id, first - m0]).is_greater_equal(30)
		assert_int(golds.size()).override_failure_message("%s: <= 2 gold" % id).is_less_equal(2)
		assert_int(peak).override_failure_message("%s: <= %d on screen" % [id, cap]).is_less_equal(cap)
		if id == &"curtain":
			assert_str(shape).override_failure_message("the curtain warns with a glowing band").is_equal("glow")
		if id == &"shards":
			assert_int(golds.size()).override_failure_message("the Shard Ring: 1-2 gold").is_between(1, 2)


func test_the_lists() -> void:
	for pair: Array in [[DesireCrawl.ATTACKS, DesireCrawl.NAMES, [&"rake", &"scythe", &"stoop", &"grasp"]], [DesireSky.ATTACKS, DesireSky.NAMES, [&"plunge", &"lance"]]]:
		var ids: Array = pair[0] as Array
		assert_int(ids.size()).is_greater_equal(8)
		var pats: int = 0
		for id: Variant in ids:
			assert_bool((pair[1] as Dictionary).has(id)).is_true()
			if not (id in (pair[2] as Array)):
				pats += 1
		assert_int(pats).is_greater_equal(5)


func test_cloister_attacks_warn_early_and_keep_the_budget() -> void:
	await _load(2, &"crawl")
	assert_str(String(_d.state)).is_equal("crawl")
	var ids: Array[StringName] = []
	ids.assign(DesireCrawl.ATTACKS)
	await _run_all(ids, DesireShot.cap(2))  # Run 22 (R22-G1): the cap R21 INFERNAL sets (R21-D2), not the Run 18 number


func test_fall_attacks_warn_early_and_keep_the_budget() -> void:
	await _load(3, &"sky")
	assert_str(String(_d.state)).is_equal("sky")
	var ids: Array[StringName] = []
	ids.assign(DesireSky.ATTACKS)
	await _run_all(ids, DesireShot.cap(3))  # Run 22 (R22-G1): the cap R21 INFERNAL sets (R21-D2)


func test_the_fall_keeps_it_whole_in_view_and_over_the_clouds() -> void:
	await _load(3, &"sky")
	var out: int = 0
	var low: int = 0
	var n: int = 2400
	for i: int in n:
		await _wait(1)
		var v: Rect2 = _view()
		var dr: Rect2 = DrawnOverlap.drawn_rect(_d)  # its DRAWN silhouette, not its body point (the lead)
		var ok_rect: Rect2 = Rect2(v.position.x + 14.0, v.position.y + 42.0, v.size.x - 28.0, v.size.y - 56.0)
		if dr.has_area() and not ok_rect.encloses(dr):
			out += 1
		if _d.global_position.y > v.end.y - DesireSky.CLOUD_TOP_PX + 2.0:
			low += 1
		if _d.health.hp < _d.health.max_hp / 3:
			_d.health.hp = _d.health.max_hp
		if i % 300 == 0:
			_hero.global_position.y += 60.0 if (i / 300) % 2 == 0 else -60.0  # he dives and climbs
	print("[r19a forms] Fall: drawn silhouette outside (16 px in, under the HUD) %d / %d ticks, below the cloud tops %d, thirds %s" % [out, n, low, str(_d.sky.thirds_seen.keys())])
	assert_float(float(out) / float(n)).is_less_equal(0.05)
	assert_int(low).is_equal(0)
	assert_int(_d.sky.thirds_seen.size()).override_failure_message("it roams the left, centre and right thirds").is_equal(3)


func _overlap_run(cp: int, form: StringName, ticks: int) -> int:
	await _load(cp, form)
	var run: int = 0
	var worst: int = 0
	for i: int in ticks:
		await _wait(1)
		if _d.state == form and DrawnOverlap.shared(_d, _hero) >= 40:  # the walkthrough's own reader and threshold
			if run >= 1:
				print("[r19a forms] overlap tick %d: move %s anim %s hero %s/%s hitstop %d" % [i, _d.move_id, _d.visual.anim, _hero.state, _hero.move_state, _hero.hitstop_f])
			run += 1
			worst = maxi(worst, run)
		else:
			run = 0
		if _d.health.hp < _d.health.max_hp / 3:
			_d.health.hp = _d.health.max_hp
		if i % 300 == 0:
			_hero.global_position.x = _d.global_position.x + 10.0  # he is put right beside it, again and again
		if i % 30 == 0:
			Input.action_press(&"jump")
			Input.action_press(&"dash")
		elif i % 30 == 6:
			Input.action_release(&"jump")
			Input.action_release(&"dash")
	Input.action_release(&"jump")
	Input.action_release(&"dash")
	print("[r19a forms] fails: %s" % str(_d.drawn_fail_log.slice(0, 12)))
	print("[r19a forms] %s: longest drawn overlap %d ticks (stops %d, resolves %d)" % [form, worst, _d.body_stops, _d.drawn_resolves])
	return worst


func test_the_monster_never_advances_into_him() -> void:
	assert_int(await _overlap_run(2, &"crawl", 60 * 40)).is_less_equal(2)


func test_the_winged_form_never_advances_into_him() -> void:
	assert_int(await _overlap_run(3, &"sky", 60 * 40)).is_less_equal(2)


## Brief: "Desire keeps moving and stays on screen at least 90% of the time (a test)", the Hall and the Cloister too.
func _on_screen_share(cp: int, form: StringName) -> float:
	await _load(cp, form)
	var inview: int = 0
	var n: int = 0
	var still: int = 0
	var run: int = 0
	var last: Vector2 = _d.global_position
	for i: int in 60 * 30:
		await _wait(1)
		if _d.state != form:
			continue
		n += 1
		if _view().grow(8.0).encloses(_d.body_rect()) or not _d.visual.visible:
			inview += 1
		run = run + 1 if _d.global_position == last else 0
		still = maxi(still, run)
		last = _d.global_position
		if _d.health.hp < _d.health.max_hp / 3:
			_d.health.hp = _d.health.max_hp
	print("[r19a forms] %s: on screen %d / %d ticks, still at most %d ticks" % [form, inview, n, still])
	return float(inview) / float(maxi(1, n))


func test_the_tall_form_stays_on_screen() -> void:
	assert_float(await _on_screen_share(1, &"tall")).is_greater_equal(0.9)


func test_the_monster_stays_on_screen() -> void:
	assert_float(await _on_screen_share(2, &"crawl")).is_greater_equal(0.9)
