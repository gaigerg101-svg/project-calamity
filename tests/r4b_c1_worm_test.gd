extends GdUnitTestSuite
## Run 04B C-s1 (lane C): the Veinwyrm rebuilt. Hand-stepped like tests/r3_b4_test.gd (the worm and the hero have their own physics off,
## the test steps the worm tick by tick). What is tested (the brief):
##   the segments follow the head's PATH at a fixed spacing (follow the leader), 32 baked angle frames exist for every part (and are clean pixels),
##   every move telegraphs 15 frames or more (the moves use 24+), the four styles of play apply their multipliers (pogo a lit segment, dagger blink,
##   a shot into the eye while the jaw is open, riding a ring) and each is worth more than a plain hit, the rings follow their segments and park
##   under the floor, the arch lights the back, the plea comes at 15 %.

const FLOOR_Y: float = MoveKit.FLOOR_Y

var _hero: Hero
var _worm: Veinwyrm


func before_test() -> void:
	GameState.reset()
	F2Tunables.clear_for_test()


func after_test() -> void:
	for a: StringName in [&"attack_a", &"dash", &"jump", &"move_right"]:
		Input.action_release(a)
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	_worm = null
	GameState.reset()
	F2Tunables.clear_for_test()


func _setup(wx: float = 300.0, hero_x: float = 0.0, with_tiles: bool = true) -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(hero_x, FLOOR_Y))
	_hero.set_physics_process(false)
	_worm = Veinwyrm.new()
	_worm.position = Vector2(wx, FLOOR_Y)
	_worm.floor_y = FLOOR_Y
	_worm.bounds = Vector2(-200.0, 800.0)
	_worm.intro_f = 0
	_hero.get_parent().add_child(_worm)
	_worm.set_physics_process(false)
	if with_tiles:
		var rows: PackedStringArray = PackedStringArray()
		var top: int = int(FLOOR_Y) / 16
		for y: int in top + 8:
			rows.append(("#".repeat(60)) if y >= top else ".".repeat(60))
		var built: Dictionary = RoomKit.build(_hero.get_parent(), rows, _hero)
		var layer: TileMapLayer = built["solid"]
		layer.position = Vector2(-200.0, 0.0)
		_worm.solid = layer


func _step(n: int = 1) -> void:
	for i: int in n:
		_hero.input.sample()
		_worm._tick()


func _ready_worm() -> void:
	_step(2)
	_worm.gap_f = 0


func _info(dmg: int, pogo: bool = false, blink: bool = false, ranged: bool = false, at: Vector2 = Vector2.ZERO) -> HitInfo:
	var info: HitInfo = HitInfo.new()
	info.damage = dmg
	info.team = &"hero"
	info.contact = at
	info.knockback = Vector2(100.0, 0.0)
	var d: AttackData = AttackData.new()
	d.type = &"sagitta" if ranged else &"ferrum"
	d.damage = dmg
	d.pogo = pogo
	d.blink_px = 96.0 if blink else 0.0
	info.data = d
	if ranged:
		info.projectile = Node.new()
	return info


func _hp_loss(i: int, info: HitInfo) -> int:
	_worm._frame_n += 12  # a new swing (plain blows count once per swing)
	var hp0: int = _worm.health.hp
	_worm.segs[i].receive(info)
	if info.projectile != null:
		info.projectile.free()
	return hp0 - _worm.health.hp


## An arch in the air with the back lit: returns the index of a lit segment.
func _arch_with_lit_back() -> int:
	_ready_worm()
	_worm.forced_next = &"arch"
	_worm.choose_attack()
	for i: int in 260:
		_step()
		if not _worm.lit_indices().is_empty():
			return _worm.lit_indices()[0]
	return -1


# ------------------------------------------------------------------ follow the leader
func test_the_segments_follow_the_heads_path_at_a_fixed_spacing() -> void:
	_setup(300.0, 0.0, false)
	assert_int(_worm.segment_count()).is_equal(12)
	assert_int(_worm.pts.size()).is_equal(14)
	var history: Array[Vector2] = []
	var worst_arc: float = 0.0
	var worst_off: float = 0.0
	for t: int in 400:
		var a: float = float(t) * 0.045
		_worm._set_head(Vector2(300.0 + 140.0 * cos(a), FLOOR_Y - 70.0 + 60.0 * sin(a * 1.9)))
		_worm._update_body()
		history.push_front(_worm.pts[0])
		if t < 120:
			continue
		for i: int in range(1, _worm.targets.size()):
			# the arc length along the head's own path from the head back to node i is exactly i * spacing
			var arc: float = 0.0
			var k: int = 0
			var hit_on_path: float = INF
			while k < history.size() - 1 and arc < float(i) * _worm.spacing + 0.5:
				var seg_len: float = history[k].distance_to(history[k + 1])
				if arc + seg_len >= float(i) * _worm.spacing:
					var over: float = float(i) * _worm.spacing - arc
					var on_path: Vector2 = history[k].lerp(history[k + 1], over / maxf(seg_len, 0.0001))
					hit_on_path = on_path.distance_to(_worm.targets[i])
					break
				arc += seg_len
				k += 1
			if hit_on_path < INF:
				worst_off = maxf(worst_off, hit_on_path)
			var chord: float = _worm.targets[i].distance_to(_worm.targets[i - 1])
			worst_arc = maxf(worst_arc, chord - _worm.spacing)
	assert_float(worst_off).override_failure_message("a node sat %f px off the head's path" % worst_off).is_less(1.0)
	assert_float(worst_arc).override_failure_message("a node was %f px further than the spacing from the one in front" % worst_arc).is_less(0.05)
	# the drawn body (slither + spring lag) stays close to the clean path
	for i: int in range(1, _worm.pts.size()):
		assert_float(_worm.pts[i].distance_to(_worm.targets[i])).is_less(6.0)
	# a chain, not a clump
	var total: float = 0.0
	for i: int in range(1, _worm.pts.size()):
		total += _worm.pts[i].distance_to(_worm.pts[i - 1])
	assert_float(total).is_greater(_worm.spacing * 9.0)
	# whole-pixel drawing and hit boxes
	for hb: Hurtbox in _worm.segs:
		assert_float(hb.global_position.x).is_equal(roundf(hb.global_position.x))
		assert_float(hb.global_position.y).is_equal(roundf(hb.global_position.y))


func test_the_body_bends_the_way_the_head_went() -> void:
	_setup(300.0, 0.0, false)
	# a straight run to the left, then straight up: nodes behind the corner are still on the horizontal part
	for t: int in 100:
		_worm._set_head(Vector2(300.0 - float(t) * 2.0, FLOOR_Y - 60.0))
		_worm._update_body()
	var corner: Vector2 = _worm.pts[0]
	for t: int in 40:
		_worm._set_head(Vector2(corner.x, corner.y - float(t) * 2.0))
		_worm._update_body()
	assert_float(_worm.targets[3].x).is_equal_approx(corner.x, 0.5)  # 30 px of path behind the head: still on the vertical part (80 px up)
	assert_float(_worm.targets[11].y).is_equal_approx(corner.y, 0.5)  # 110 px behind: on the horizontal run
	assert_float(_worm.targets[11].x).is_greater(corner.x + 20.0)


# ------------------------------------------------------------------ the art: 32 angles
func test_32_baked_angle_frames_exist_for_every_part() -> void:
	var meta: Dictionary = WormVisual.meta()
	assert_int(int(meta.get("angles", 0))).is_equal(32)
	var sheets: Array = [["worm_seg", 32, 6], ["worm_seg_dark", 32, 6], ["worm_seg_glow", 32, 6], ["worm_head", 64, 5], ["worm_head_dark", 64, 5], ["worm_head_glow", 64, 5], ["worm_tail", 32, 3]]
	for sh: Array in sheets:
		var tex: Texture2D = WormVisual.texture(String(sh[0]) + ".png")
		assert_object(tex).override_failure_message("no sheet " + String(sh[0])).is_not_null()
		var cell: int = int(sh[1])
		assert_int(tex.get_width()).is_equal(cell * 32)
		assert_int(tex.get_height()).is_equal(cell * int(sh[2]))
		var img: Image = tex.get_image()
		for row: int in int(sh[2]):
			for k: int in 32:
				var solid: int = 0
				var bad: int = 0
				for y: int in range(0, cell, 2):
					for x: int in range(0, cell, 2):
						var a: float = img.get_pixel(k * cell + x, row * cell + y).a
						if a > 0.0:
							solid += 1
						if a > 0.0 and a < 1.0:
							bad += 1
				assert_int(bad).override_failure_message("%s row %d angle %d has translucent pixels" % [String(sh[0]), row, k]).is_equal(0)
				if not String(sh[0]).ends_with("_glow") and not (String(sh[0]) == "worm_tail" and row == 2):
					assert_int(solid).override_failure_message("%s row %d angle %d is empty" % [String(sh[0]), row, k]).is_greater(8)
	# the eye and mouth points exist for every pose and angle
	for pose: StringName in WormVisual.POSES:
		for k: int in 32:
			assert_bool(WormVisual.head_point("eye", pose, k).length() < 40.0).is_true()


# ------------------------------------------------------------------ telegraphs
func test_every_move_telegraphs_at_least_15_frames() -> void:
	for id: StringName in WormMoves.ATTACKS:
		var a: AttackData = WormMoves.build(id)
		assert_int(a.startup_f).override_failure_message("%s telegraph is %d" % [String(id), a.startup_f]).is_greater_equal(22)
		assert_int(a.recovery_f).override_failure_message("%s has no recovery" % String(id)).is_greater_equal(24)
	# the ground moves mark every blow on the floor first
	for id: StringName in WormMoves.GROUND:
		var j: Dictionary = WormMoves.attack_json(id)
		assert_int(int(j.get("mark_f", 0))).override_failure_message("%s has no ground mark" % String(id)).is_greater_equal(15)


func test_the_root_wave_marks_each_root_before_it_comes_up() -> void:
	_setup(300.0, 100.0)
	_ready_worm()
	_worm.forced_next = &"root_wave"
	_worm.choose_attack()
	var seen: Dictionary = {}
	for i: int in 140:
		_step()
		await get_tree().physics_frame
		for n: Node in get_tree().get_nodes_in_group(WormHazards.GROUP):
			if n is WormHazards.Eruption and not seen.has(n.get_instance_id()):
				var e: WormHazards.Eruption = n as WormHazards.Eruption
				seen[n.get_instance_id()] = e.mark_f
				assert_int(e.mark_f).is_greater_equal(15)
				assert_bool(e.erupted).is_false()  # born as a mark: nothing hurts yet
	assert_int(seen.size()).is_equal(int(F2Tunables.get_f(&"worm_roots", 6.0)))


# ------------------------------------------------------------------ the arch: the window
func test_the_arch_lights_the_back_and_the_rings_ride_it() -> void:
	_setup(300.0, 100.0)
	_ready_worm()
	assert_int(_worm.rings.size()).is_equal(2)
	for r: WormParts.Ring in _worm.rings:
		assert_bool(r.parked).override_failure_message("a ring hangs in the floor").is_true()
	var li: int = _arch_with_lit_back()
	assert_int(li).override_failure_message("the arch never lit the back").is_greater(1)
	assert_bool(_worm.hidden(li)).is_false()
	assert_bool(_worm.pads[li].on).is_true()  # a pogo pad sits on it (group "pogo")
	assert_bool(_worm.pads[li].is_in_group(&"pogo")).is_true()
	# a ring that is above the floor follows its segment exactly
	var followed: bool = false
	for i: int in 160:
		_step()
		for r: WormParts.Ring in _worm.rings:
			if not r.parked:
				followed = true
				assert_vector(r.global_position).is_equal(_worm.pts[r.idx].round())
	assert_bool(followed).override_failure_message("no ring ever rode up out of the floor").is_true()
	# and parks again when the worm is under the floor
	_step(260)
	for r: WormParts.Ring in _worm.rings:
		assert_bool(r.parked).is_true()
	assert_bool(_worm.lit_indices().is_empty()).is_true()


# ------------------------------------------------------------------ the four styles
func test_the_pogo_on_a_lit_segment_is_worth_more_and_cracks_the_crystal() -> void:
	_setup(300.0, 100.0)
	var li: int = _arch_with_lit_back()
	assert_int(li).is_greater(1)
	var lit: Array[int] = _worm.lit_indices()
	var plain_i: int = 1
	for i: int in range(1, _worm.pts.size() - 1):
		if not _worm.hidden(i) and not _worm.lit[i]:
			plain_i = i
			break
	var plain: int = _hp_loss(plain_i, _info(2, false, false, false, _worm.pts[plain_i]))
	assert_int(plain).is_greater(0)
	var guard: int = _hp_loss(lit[lit.size() - 1], _info(3))  # a sword slash on a lit segment: hard
	assert_int(guard).is_equal(ceili(3.0 * 0.25))
	var pogo: int = _hp_loss(li, _info(2, true, false, false, _worm.pts[li]))
	assert_int(pogo).override_failure_message("pogo dealt %d (plain %d)" % [pogo, plain]).is_equal(8)  # 2 x 4
	assert_bool(_worm.lit[li]).is_false()  # the crystal cracked
	assert_bool(_worm.is_dark(li)).is_true()
	assert_int(_worm.crest_breaks).is_greater(0)
	assert_int(int(_worm.style_hits.get(&"pogo", 0))).is_equal(1)
	assert_int(pogo).is_greater(plain * 2)


func test_a_dagger_blink_cuts_every_segment_at_double() -> void:
	_setup(300.0, 100.0)
	_ready_worm()
	_worm._set_head(Vector2(300.0, FLOOR_Y - 120.0))
	for t: int in 60:
		_worm._set_head(Vector2(300.0 + float(t), FLOOR_Y - 120.0))
		_worm._update_body()
	var above: Array[int] = []
	for i: int in range(1, _worm.pts.size() - 1):
		if not _worm.hidden(i) and not _worm.lit[i]:
			above.append(i)
	assert_int(above.size()).is_greater(3)
	var total: int = 0
	var each: int = 0
	for i: int in above:
		each = _hp_loss(i, _info(4, false, true, false, _worm.pts[i]))
		assert_int(each).is_equal(8)  # 4 x 2
		total += each
	var plain: int = _hp_loss(above[0], _info(4, false, false, false, _worm.pts[above[0]]))
	assert_int(plain).is_equal(4)
	assert_int(total).is_greater(plain * 3)  # a row of segments in one blink is many cuts
	assert_int(int(_worm.style_hits.get(&"blink", 0))).is_equal(above.size())


func test_a_shot_into_the_open_jaws_eye_is_worth_triple() -> void:
	_setup(300.0, 100.0)
	_ready_worm()
	for t: int in 60:
		_worm._set_head(Vector2(300.0, FLOOR_Y - 20.0 - float(t) * 2.0))
		_worm._update_body()
	_worm.mouth_open = false
	var eye: Vector2 = _worm.eye_pos()
	# the jaw is shut: the eye is not a weak spot (a plain head hit)
	var shut: int = _hp_loss(0, _info(3, false, false, true, eye))
	assert_int(shut).is_equal(ceili(3.0 * 1.25))
	_worm.mouth_open = true
	eye = _worm.eye_pos()
	var shot: int = _hp_loss(0, _info(3, false, false, true, eye))
	assert_int(shot).override_failure_message("an arrow in the eye dealt %d" % shot).is_equal(9)  # 3 x 3
	var slash: int = _hp_loss(0, _info(3, false, false, false, eye))
	assert_int(slash).is_equal(ceili(3.0 * 1.5))
	var miss: int = _hp_loss(0, _info(3, false, false, true, eye + Vector2(0.0, 30.0)))
	assert_int(miss).is_equal(ceili(3.0 * 1.25))  # open jaws, a shot beside the eye: only the head
	assert_int(int(_worm.style_hits.get(&"eye", 0))).is_equal(2)
	assert_str(String(_worm.head_pose())).is_equal("hurt")  # the head flinched


func test_riding_a_ring_doubles_every_hit() -> void:
	_setup(300.0, 100.0)
	_ready_worm()
	_worm._set_head(Vector2(300.0, FLOOR_Y - 90.0))
	for t: int in 60:
		_worm._set_head(Vector2(300.0 + float(t), FLOOR_Y - 90.0))
		_worm._update_body()
	var plain: int = _hp_loss(4, _info(3, false, false, false, _worm.pts[4]))
	_worm.riding = true
	var ridden: int = _hp_loss(5, _info(3, false, false, false, _worm.pts[5]))
	assert_int(ridden).is_equal(plain * 2)
	assert_int(int(_worm.style_hits.get(&"ride", 0))).is_equal(1)
	# every multiplier is an F2 row, and the best style beats the plain hit by a clear margin
	for id: StringName in [&"worm_mult_pogo", &"worm_mult_blink", &"worm_mult_eye_ranged", &"worm_mult_eye_melee", &"worm_mult_ride", &"worm_mult_plain"]:
		assert_bool(F2Tunables.has(id)).override_failure_message("no F2 row " + String(id)).is_true()
	assert_float(WormMoves.mult(&"pogo")).is_greater_equal(3.0)
	assert_float(WormMoves.mult(&"eye_ranged")).is_greater_equal(2.5)
	assert_float(WormMoves.mult(&"blink")).is_greater_equal(2.0)
	assert_float(WormMoves.mult(&"ride")).is_greater_equal(2.0)
	F2Tunables.set_value(&"worm_mult_ride", 3.0)
	_worm.riding = true
	assert_int(_hp_loss(6, _info(3, false, false, false, _worm.pts[6]))).is_equal(9)


func test_in_phase_2_a_plain_body_hit_counts_less_but_the_styles_do_not() -> void:
	_setup(300.0, 100.0)
	_ready_worm()
	_worm.phase = 2
	for t: int in 60:
		_worm._set_head(Vector2(300.0 + float(t), FLOOR_Y - 120.0))
		_worm._update_body()
	var plain: int = _hp_loss(4, _info(5, false, false, false, _worm.pts[4]))
	assert_int(plain).is_equal(ceili(5.0 * 0.6))
	var blink: int = _hp_loss(5, _info(5, false, true, false, _worm.pts[5]))
	assert_int(blink).is_equal(10)  # 5 x 2, not reduced


# ------------------------------------------------------------------ phases and the plea
func test_the_plea_comes_at_15_percent() -> void:
	_setup(300.0, 100.0)
	_ready_worm()
	assert_float(F2Tunables.get_f(&"worm_plea_pct", 15.0)).is_equal(15.0)
	assert_int(_worm.plea_hp).is_equal(ceili(float(_worm.health.max_hp) * 0.15))
	_worm.health.hp = _worm.plea_hp + 2
	_worm._set_head(Vector2(300.0, FLOOR_Y - 100.0))
	_worm._update_body()
	_hp_loss(0, _info(5, false, false, false, _worm.pts[0]))
	assert_str(String(_worm.state)).is_equal("plea_in")
	for i: int in 200:
		_step()
		if _worm.state == &"plea":
			break
	assert_str(String(_worm.state)).is_equal("plea")
	var hp: int = _worm.health.hp
	_hp_loss(0, _info(9, false, false, false, _worm.pts[0]))
	assert_int(_worm.health.hp).is_equal(hp)  # nothing hurts it in the plea
	# hold attack near it = the kill (Run 03 logic kept)
	_hero.global_position = Vector2(_worm.pts[0].x - 60.0, FLOOR_Y)
	Input.action_press(&"attack_a")
	for i: int in 60:
		_step()
		if _worm.state == &"kill":
			break
	assert_str(String(_worm.state)).is_equal("kill")
	_step(40)
	assert_str(String(GameState.worm_result)).is_equal("killed")


func test_phase_2_starts_at_its_share_with_a_roar() -> void:
	_setup(300.0, 100.0)
	_ready_worm()
	var share: int = _worm.phase2_hp
	_worm.health.hp = share + 2
	_worm._set_head(Vector2(300.0, FLOOR_Y - 100.0))
	_worm._update_body()
	_hp_loss(0, _info(1, false, false, false, _worm.pts[0]))
	assert_bool(_worm.pending_phase2).is_true()
	_worm.gap_f = 0
	var roared: bool = false
	for i: int in 400:
		_step()
		if _worm.head_pose() == &"roar":
			roared = true
		if _worm.phase == 2 and _worm.state == &"idle":
			break
	assert_bool(roared).is_true()
	assert_int(_worm.phase).is_equal(2)


func test_one_swing_counts_once_on_packed_plain_segments_but_a_blink_cuts_them_all() -> void:
	_setup(300.0, 100.0)
	_ready_worm()
	for t: int in 60:
		_worm._set_head(Vector2(300.0 + float(t), FLOOR_Y - 120.0))
		_worm._update_body()
	var above: Array[int] = []
	for i: int in range(1, _worm.pts.size() - 1):
		if not _worm.hidden(i) and not _worm.lit[i]:
			above.append(i)
	assert_int(above.size()).is_greater(3)
	_worm._frame_n += 30
	var hp0: int = _worm.health.hp
	for i: int in above:  # one swing meets every one of them in the same tick
		_worm.segs[i].receive(_info(4, false, false, false, _worm.pts[i]))
	assert_int(hp0 - _worm.health.hp).override_failure_message("a swing hit %d segments for %d" % [above.size(), hp0 - _worm.health.hp]).is_equal(4)
