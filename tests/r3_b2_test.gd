extends GdUnitTestSuite
## Run 03 B2 (lane B): Desire with intent. Same hand-stepped setup as b3_desire_test: Desire and the hero have their own physics off and the
## test steps Desire tick by tick. What is tested (docs/design/BOSS_RULES.md): her attacks and effects are gold, ivory and white (no
## purple pixel in a sheet); the shield stops every blow; 3 perfect parries break it (a Brooch reflect fires the same Events.parried);
## the damage window opens, then the shield comes back; the transition fires at the phase HP (time stop, rise, wings, anchors); phase 2:
## columns and the sunburst hit the floor and not the air, the anchors are grapple rings the hook can reach, ranged hits do 50 %, a
## close melee hit staggers her; the director never picks one attack 3 times in a row and punishes camping; every attack warns >= 22 f.

const FLOOR_Y: float = MoveKit.FLOOR_Y
const SHEETS: Array[String] = [
	"world_desire_blink_in", "world_desire_blink_out", "world_desire_smite", "world_desire_smite_hit", "world_desire_feather",
	"world_desire_pillar", "world_desire_sigil_burst", "world_desire_clock_in", "world_desire_clock_out", "world_desire_sigil",
	"world_desire_shield", "world_desire_sunburst", "world_desire_column_low", "world_desire_wings_open", "world_desire_wings_flap",
	"world_desire_halo",
]

var _hero: Hero
var _desire: Desire


func before_test() -> void:
	GameState.reset()
	F2Tunables.clear_for_test()
	Projectile.clear_pool()
	# Run 14 (GG: hits always hurt her): this suite pins the OLD shield rule, so it turns the rule back on. The new default is pinned by
	# test_run14_by_default_the_shield_does_not_stop_damage below.
	F2Tunables.set_value(&"desire_shield_blocks", true)


func after_test() -> void:
	for sig: Signal in [Events.time_stop, Events.boss_defeated]:
		for c: Dictionary in sig.get_connections():
			if (c["callable"] as Callable).get_object() == Music:
				continue
			sig.disconnect(c["callable"] as Callable)
	Input.action_release(&"attack_a")
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	_desire = null
	GameState.reset()
	F2Tunables.clear_for_test()
	Engine.time_scale = 1.0


func _setup(dx: float = 300.0) -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y))
	_hero.set_physics_process(false)
	_desire = Desire.new()
	_desire.position = Vector2(dx, FLOOR_Y)
	_desire.intro_f = 0
	_desire.bounds = Vector2(-600.0, 900.0)
	_hero.get_parent().add_child(_desire)
	_desire.set_physics_process(false)
	_step(2)
	_desire.gap_f = 0
	_desire.set_state(&"idle")


func _step(n: int = 1) -> void:
	for i: int in n:
		_hero.input.sample()
		_desire._tick()
		for h: Node in get_tree().get_nodes_in_group(DesireHazards.GROUP):
			if is_instance_valid(h) and (h.is_physics_processing() or h is DesireHazards.Pillar):
				h._physics_process(0.0)


func _until(cond: Callable, limit: int = 3000) -> int:
	for i: int in limit:
		if cond.call():
			return i
		_step()
	return -1


func _blow(dmg: int = 3, melee: bool = true, ranged: bool = false) -> HitInfo:
	var info: HitInfo = HitInfo.new()
	info.attacker = _hero
	info.damage = dmg
	info.team = &"hero"
	info.contact = _desire.global_position + Vector2(-20.0, -40.0)
	if ranged:
		info.projectile = Node.new()
		info.data = null
	elif melee:
		info.data = AttackData.new()
		info.data.type = &"ferrum"
	return info


func _hit(info: HitInfo) -> bool:
	var r: bool = _desire.hurtbox.receive(info)
	if info.projectile != null and not info.projectile.is_inside_tree():
		info.projectile.free()
	return r


## What hero combat does on a perfect parry of one of her blows.
func _perfect_parry() -> void:
	var info: HitInfo = HitInfo.new()
	info.attacker = _desire
	info.parryable = true
	info.kind = &"gold"
	Events.parried.emit(_hero, info, true)


func _break_shield() -> void:
	for i: int in 3:
		_perfect_parry()
		_step(_desire._crack_cd + 1)


func _to_phase2() -> void:
	_setup()
	_break_shield()
	_desire.health.hp = int(float(_desire.health.max_hp) * 0.5)
	_hit(_blow(1))
	_until(func() -> bool: return _desire.phase == 2, 400)


# ------------------------------------------------------------------ gold, not purple
## Run 13 (GG's colour law): her halo and wings are ivory and wine. The desire_ivory and desire_wine ramps of art/palette.json are hers; any other purple is still a fault.
func _her_ramps() -> Dictionary:
	var out: Dictionary = {}
	var pal: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://art/palette.json")) as Dictionary
	for ramp: String in ["desire_ivory", "desire_wine"]:
		for h: Variant in ((pal.get("ramps", {}) as Dictionary).get(ramp, []) as Array):
			out[Color(String(h)).to_html(false)] = true
	return out


func _purple_pixels(sheet: String) -> int:
	var img: Image = Image.load_from_file("res://assets/approved/fx/%s/%s.png" % [sheet, sheet])
	var n: int = 0
	var hers: Dictionary = _her_ramps()
	for y: int in img.get_height():
		for x: int in img.get_width():
			var c: Color = img.get_pixel(x, y)
			if c.a > 0.5 and (c.b > c.r + 0.03 or c.b > c.g + 0.12) and not hers.has(c.to_html(false)):
				n += 1
	return n


func test_no_purple_pixels_in_any_of_her_effect_sheets() -> void:
	for sheet: String in SHEETS:
		assert_bool(FileAccess.file_exists("res://assets/approved/fx/%s/%s.png" % [sheet, sheet])).is_true()
		assert_int(_purple_pixels(sheet)).is_equal(0)
		var entry: Dictionary = FxSpawner.fx_entry(StringName(sheet))
		assert_str(String(entry.get("palette_ramp", ""))).is_equal("ichor")  # gold lights the room, not violet
		assert_bool(FxSpawner.has_fx(StringName(sheet))).is_true()


func test_the_time_stop_grade_and_the_sigil_are_gold_not_violet() -> void:
	var sh: String = FileAccess.get_file_as_string("res://game/shaders/time_stop.gdshader")
	assert_bool(sh.contains("vec3(0.42, 0.30, 0.54)")).is_false()
	assert_bool(sh.contains("desire_gold")).is_true()
	var hz: String = FileAccess.get_file_as_string("res://game/bosses/desire_hazards.gd")
	assert_bool(hz.contains("Color(1.6, 1.5, 1.8)")).is_false()


# ------------------------------------------------------------------ phase 1: the shield
func test_the_shield_is_up_when_the_fight_starts_and_stops_every_blow() -> void:
	_setup()
	assert_bool(_desire.shield_up).is_true()
	assert_bool(_desire.shield.visible).is_true()
	var hp0: int = _desire.health.hp
	assert_bool(_hit(_blow(5))).is_true()  # spent on the bubble
	assert_int(_desire.health.hp).is_equal(hp0)  # a clink: no damage
	assert_int(_desire.shield_blocks).is_equal(1)
	assert_bool(_desire.shield.is_flashing()).is_true()
	_hit(_blow(9, false, true))  # a shot as well
	assert_int(_desire.health.hp).is_equal(hp0)
	assert_int(_desire.shield_blocks).is_equal(2)


func test_run14_by_default_the_shield_does_not_stop_damage() -> void:
	F2Tunables.set_value(&"desire_shield_blocks", false)  # the default (data: shield.blocks_damage false)
	_setup()
	assert_bool(_desire.shield_up).is_true()
	var hp0: int = _desire.health.hp
	_hit(_blow(5))
	assert_int(_desire.health.hp).is_less(hp0)  # sword, magic and bow always hurt her
	assert_int(_desire.shield_blocks).is_equal(0)
	var hp1: int = _desire.health.hp
	_hit(_blow(9, false, true))
	assert_int(_desire.health.hp).is_less(hp1)
	assert_bool(_desire.shield_up).is_true()  # parries, not hits, still break it


func test_three_perfect_parries_break_the_shield_and_open_the_window() -> void:
	_setup()
	assert_int(_desire.cracks_needed()).is_equal(3)
	_perfect_parry()
	assert_int(_desire.shield_cracks).is_equal(1)
	assert_int(_desire.shield.cracks).is_equal(1)  # the drawn crack stage
	_perfect_parry()  # inside the cooldown (the same blow's echo): counted once
	assert_int(_desire.shield_cracks).is_equal(1)
	_step(_desire._crack_cd + 1)
	_perfect_parry()
	assert_int(_desire.shield_cracks).is_equal(2)
	assert_bool(_desire.shield_up).is_true()
	_step(_desire._crack_cd + 1)
	_perfect_parry()
	assert_bool(_desire.shield_up).is_false()
	assert_bool(_desire.shield.visible).is_false()
	assert_int(_desire.shield_breaks).is_equal(1)
	assert_str(String(_desire.state)).is_equal("exposed")
	assert_int(_desire.window_f).is_equal(240)  # 4 s


func test_a_late_parry_or_someone_elses_blow_does_not_crack_it() -> void:
	_setup()
	var info: HitInfo = HitInfo.new()
	info.attacker = _desire
	Events.parried.emit(_hero, info, false)  # late
	var other: HitInfo = HitInfo.new()
	other.attacker = _hero
	Events.parried.emit(_hero, other, true)  # not her blow
	assert_int(_desire.shield_cracks).is_equal(0)


func test_a_reflected_feather_that_reaches_her_cracks_the_shield_once() -> void:
	_setup()
	var f: DesireHazards.Feather = DesireHazards.Feather.new()
	f.owner_node = _desire
	# a feather whose parry already counted does not count again; one whose parry did not (a path that fires no event) does
	f.credited = true
	_desire.take_reflect(16, _desire.global_position, f)
	assert_int(_desire.shield_cracks).is_equal(0)
	f.credited = false
	_desire.take_reflect(16, _desire.global_position, f)
	assert_int(_desire.shield_cracks).is_equal(1)
	assert_int(_desire.health.hp).is_equal(_desire.health.max_hp)  # the bubble took it
	f.free()


func test_the_window_takes_damage_then_the_shield_comes_back() -> void:
	_setup()
	_break_shield()
	var hp0: int = _desire.health.hp
	assert_bool(_hit(_blow(3))).is_true()
	assert_int(_desire.health.hp).is_equal(hp0 - 3)
	_step(120)
	assert_str(String(_desire.state)).is_equal("exposed")
	_hit(_blow(3))
	assert_int(_desire.health.hp).is_equal(hp0 - 6)
	_until(func() -> bool: return _desire.shield_up, 400)
	assert_bool(_desire.shield_up).is_true()
	assert_int(_desire.shield_cracks).is_equal(0)
	var hp1: int = _desire.health.hp
	_hit(_blow(3))
	assert_int(_desire.health.hp).is_equal(hp1)  # shielded again
	_step(60)
	assert_str(String(_desire.state)).is_not_equal("exposed")


func test_the_window_length_and_the_crack_count_are_f2_rows() -> void:
	F2Tunables.set_value(&"desire_window_s", 2.0)
	F2Tunables.set_value(&"desire_shield_cracks", 2.0)
	_setup()
	_perfect_parry()
	_step(_desire._crack_cd + 1)
	_perfect_parry()
	assert_bool(_desire.shield_up).is_false()  # two cracks
	assert_int(_desire.window_f).is_equal(120)  # 2 s


func test_her_teleport_strike_and_feathers_are_gold_and_parryable_in_the_new_fight() -> void:
	_setup()
	for id: StringName in [&"tele", &"fan"]:
		var a: AttackData = DesireMoves.build(id)
		assert_bool(a.parryable).is_true()
		assert_str(String(a.get_meta(&"kind"))).is_equal("gold")
	for id: StringName in [&"pillars", &"columns", &"sunburst"]:
		assert_bool(DesireMoves.build(id).parryable).is_false()
		assert_str(String(DesireMoves.build(id).get_meta(&"kind"))).is_equal("red")


func test_the_old_fight_has_no_shield_and_a_red_teleport() -> void:
	F2Tunables.set_value(&"desire_new_fight", false)
	_setup()
	assert_bool(_desire.shield_up).is_false()
	assert_bool(DesireMoves.build(&"tele").parryable).is_false()
	var hp0: int = _desire.health.hp
	_hit(_blow(4))
	assert_int(_desire.health.hp).is_equal(hp0 - 4)


# ------------------------------------------------------------------ the transition
func test_at_the_phase_hp_she_stops_time_and_rises_on_wings_and_the_anchors_appear() -> void:
	_setup()
	var stops: Array[bool] = []
	Events.time_stop.connect(func(a: bool) -> void: stops.append(a))
	_break_shield()
	_desire.health.hp = int(float(_desire.health.max_hp) * 0.5) + 2
	_hit(_blow(3))  # the hit that takes her to 50 %: the transition begins
	assert_str(String(_desire.state)).is_equal("transition")
	assert_bool(_desire.hurtbox.enabled).is_false()
	assert_int(_desire.phase).is_equal(1)
	_step(40)
	assert_bool(_desire.time_is_stopped).is_true()  # the stop is held
	assert_array(stops).is_equal([true])
	assert_float(_desire.global_position.y).is_less(FLOOR_Y)  # rising
	_step(60)
	assert_bool(_desire.air.wings_on).is_true()
	assert_bool(_desire.air.wings.visible).is_equal(not DesireVisual.is_r15())  # Run 15 C: the new body's own rag-wings replace the gold wings
	assert_bool(_desire.air.halo.visible).is_equal(not DesireVisual.is_r15())  # the halo completes for a moment (Run 15: never a whole ring on the new body)
	assert_int(_desire.anchors.size()).is_greater_equal(1)
	_until(func() -> bool: return _desire.phase == 2, 400)
	assert_int(_desire.phase).is_equal(2)
	assert_bool(_desire.time_is_stopped).is_false()
	assert_array(stops).is_equal([true, false])
	assert_bool(_desire.hurtbox.enabled).is_true()
	assert_float(_desire.global_position.y).is_equal_approx(FLOOR_Y - 124.0, 1.5)
	assert_int(_desire.transitions).is_equal(1)
	assert_int(_desire.anchors.size()).is_between(3, 4)
	assert_float(Engine.time_scale).is_equal(1.0)  # never the engine clock


func test_the_phase_hp_share_is_an_f2_row() -> void:
	F2Tunables.set_value(&"desire_phase2_pct", 80.0)
	_setup()
	_break_shield()
	_desire.health.hp = int(float(_desire.health.max_hp) * 0.8) + 1
	_hit(_blow(2))
	assert_str(String(_desire.state)).is_equal("transition")


func test_enter_phase_2_now_is_a_shortcut_for_tapes_and_f2() -> void:
	F2Tunables.set_value(&"desire_start_p2", true)
	_setup()
	assert_int(_desire.phase).is_equal(2)
	assert_bool(_desire.shield_up).is_false()
	assert_int(_desire.anchors.size()).is_between(3, 4)


# ------------------------------------------------------------------ phase 2
func test_the_anchors_are_grapple_rings_the_hook_can_reach_from_the_floor() -> void:
	_to_phase2()
	var rings: Array[Node] = get_tree().get_nodes_in_group(&"grapple_ring")
	assert_int(rings.size()).is_between(3, 4)
	var range_px: float = float(_hero.tuning.grapple_range_px)
	var mid: float = (_desire.bounds.x + _desire.bounds.y) * 0.5
	for a: DesireAnchor in _desire.anchors:
		assert_object(a.ring).is_not_null()
		assert_bool(a.ring.is_in_group(&"grapple_ring")).is_true()
		assert_float(a.global_position.y).is_less(FLOOR_Y - 60.0)  # in the air, not on the floor
		# a hero standing below the middle of the room can throw at it (the range is 15 tiles)
		assert_float(Vector2(a.global_position.x - mid, a.global_position.y - FLOOR_Y).length()).is_less(range_px)
	# and each can be reached from another one: the chain of anchors is a path through the air
	var xs: Array[float] = []
	for a: DesireAnchor in _desire.anchors:
		xs.append(a.global_position.x)
	xs.sort()
	for i: int in xs.size() - 1:
		assert_float(xs[i + 1] - xs[i]).is_less(range_px)


func test_ranged_hits_do_half_in_phase_2_and_melee_full_and_staggers() -> void:
	_to_phase2()
	_hero.global_position = _desire.global_position + Vector2(-50.0, 0.0)
	var hp0: int = _desire.health.hp
	_hit(_blow(8, false, true))  # a bolt
	assert_int(hp0 - _desire.health.hp).is_equal(4)  # F2 RANGED DAMAGE 50 %
	assert_str(String(_desire.state)).is_not_equal("stagger")
	var hp1: int = _desire.health.hp
	_hit(_blow(8))  # a sword blow from up close
	assert_int(hp1 - _desire.health.hp).is_equal(8)
	assert_str(String(_desire.state)).is_equal("stagger")
	assert_int(_desire.staggers).is_equal(1)
	_step(20)
	assert_float(_desire.global_position.y).is_equal_approx(FLOOR_Y, 1.0)  # she is on the floor
	var hp2: int = _desire.health.hp
	_hit(_blow(4))
	assert_int(hp2 - _desire.health.hp).is_equal(6)  # a staggered Desire takes 1.5 x
	_until(func() -> bool: return _desire.state == &"idle", 400)
	assert_float(_desire.global_position.y).is_less(FLOOR_Y - 100.0)  # back in the air


func test_the_ranged_share_is_an_f2_row() -> void:
	F2Tunables.set_value(&"desire_ranged_pct", 100.0)
	_to_phase2()
	var hp0: int = _desire.health.hp
	_hit(_blow(8, false, true))
	assert_int(hp0 - _desire.health.hp).is_equal(8)


func test_a_melee_hit_from_far_away_does_not_stagger() -> void:
	_to_phase2()
	_hero.global_position = _desire.global_position + Vector2(-400.0, 0.0)
	_hit(_blow(3))
	assert_str(String(_desire.state)).is_not_equal("stagger")


func test_the_columns_stand_on_the_floor_and_miss_a_hero_in_the_air() -> void:
	_to_phase2()
	_desire.forced_next = &"columns"
	_hero.global_position = Vector2(_desire.global_position.x - 150.0, FLOOR_Y)
	var seen: Array[HitInfo] = []
	_hero.combat.hurtbox.on_hit = func(info: HitInfo) -> bool:
		seen.append(info)
		return true
	_desire.choose_attack()
	_step(_desire.runner.data.startup_f + 1)
	var cols: Array[DesireHazards.Pillar] = []
	for n: Node in get_tree().get_nodes_in_group(DesireHazards.GROUP):
		var p: DesireHazards.Pillar = n as DesireHazards.Pillar
		if p != null and p.owner_node == _desire and not p.is_queued_for_deletion():
			cols.append(p)
	assert_int(cols.size()).is_greater_equal(4)
	assert_float(cols[0].height).is_equal(88.0)
	assert_float(cols[0].global_position.y).is_equal(FLOOR_Y)  # on the FLOOR, not under her
	_until(func() -> bool: return seen.size() >= 1, 200)
	assert_int(seen.size()).is_greater_equal(1)  # standing on the ground is unsafe
	assert_str(String(seen[0].kind)).is_equal("red")
	# the hero a jump above them is not touched
	seen.clear()
	_until(func() -> bool: return _desire.state == &"idle", 400)
	_desire.forced_next = &"columns"
	_hero.global_position = Vector2(_desire.global_position.x - 150.0, FLOOR_Y - 110.0)
	_desire.choose_attack()
	_step(_desire.runner.data.startup_f + 60)
	assert_int(seen.size()).is_equal(0)


func test_the_sunburst_sweeps_the_floor_towards_the_hero_and_a_jump_clears_it() -> void:
	_to_phase2()
	_desire.forced_next = &"sunburst"
	_hero.global_position = Vector2(_desire.global_position.x - 130.0, FLOOR_Y)
	var seen: Array[HitInfo] = []
	_hero.combat.hurtbox.on_hit = func(info: HitInfo) -> bool:
		seen.append(info)
		return true
	_desire.choose_attack()
	_step(_desire.runner.data.startup_f + 1)
	var pulses: Array[DesireHazards.SunPulse] = []
	for n: Node in get_tree().get_nodes_in_group(DesireHazards.GROUP):
		var sp: DesireHazards.SunPulse = n as DesireHazards.SunPulse
		if sp != null and sp.owner_node == _desire and not sp.is_queued_for_deletion():
			pulses.append(sp)
	assert_int(pulses.size()).is_greater_equal(4)
	for sp: DesireHazards.SunPulse in pulses:
		assert_float(sp.global_position.y).is_equal(FLOOR_Y)
		assert_float(sp.global_position.x).is_less(_desire.global_position.x)  # towards the hero
	_until(func() -> bool: return seen.size() >= 1, 300)
	assert_int(seen.size()).is_greater_equal(1)
	assert_str(String(seen[0].kind)).is_equal("red")


func test_phase_2_picks_only_air_attacks_and_never_the_teleport_or_pillars() -> void:
	_to_phase2()
	var allowed: Array[StringName] = [&"fan", &"columns", &"sunburst"]
	for i: int in 60:
		var id: StringName = _desire.director.pick(2, 150.0, 0.0, 9999, true)
		assert_bool(allowed.has(id)).is_true()


# ------------------------------------------------------------------ the director
func test_the_director_never_picks_one_attack_three_times_in_a_row() -> void:
	_setup()
	for phase: int in [1, 2]:
		var d: BossDirector = BossDirector.new()
		d.rng.seed = 11 * phase
		d.register_f2("DESIRE", &"desire", DesireMoves.director_table())
		var seq: Array[StringName] = []
		for i: int in 600:
			var dist: float = [60.0, 150.0, 300.0][i % 3]
			var dy: float = [-90.0, 0.0, 90.0][(i / 3) % 3]
			seq.append(d.pick(phase, dist, dy, (i * 7) % 300, i % 2 == 0))
		for i: int in seq.size() - 2:
			assert_bool(seq[i] == seq[i + 1] and seq[i + 1] == seq[i + 2]).is_false()
		assert_bool(seq.has(&"")).is_false()
	# even a table with ONE entry for a phase takes any other entry rather than a third repeat
	var d2: BossDirector = BossDirector.new()
	var ph1: Array[int] = [1]
	d2.table = [BossDirector.entry(&"a", 1.0, 0.0, 9999.0, ph1), BossDirector.entry(&"b", 1.0, 0.0, 9999.0, ph1)]
	for i: int in 20:
		d2.history = [&"a", &"a"]
		assert_bool(d2.would_repeat_thrice(&"a")).is_true()
		assert_str(String(d2.pick(1, 100.0, 0.0, 999, true))).is_equal("b")


func test_the_attack_just_used_is_less_likely_and_camping_raises_the_area_attacks() -> void:
	_setup()
	var d: BossDirector = BossDirector.new()
	d.register_f2("DESIRE", &"desire", DesireMoves.director_table())
	var e: Dictionary = DesireMoves.director_table()[3]  # columns
	assert_str(String(e["id"])).is_equal("columns")
	var w0: float = d.weight_of(e, 2, 150.0, 0.0, 999, true)
	d.history = [&"columns"]
	var w_rep: float = d.weight_of(e, 2, 150.0, 0.0, 999, true)
	assert_float(w_rep).is_less(w0)
	d.history = []
	for i: int in 200:
		d.observe(100.0)  # the hero stands still
	assert_bool(d.is_camping()).is_true()
	assert_float(d.weight_of(e, 2, 150.0, 0.0, 999, true)).is_greater(w0)  # the area attack is more likely
	d.observe(400.0)  # he moves: camping is over
	assert_bool(d.is_camping()).is_false()
	assert_float(d.weight_of(e, 2, 150.0, 0.0, 999, true)).is_equal_approx(w0, 0.001)


func test_a_just_hit_hero_is_given_room_and_a_weight_of_zero_turns_an_attack_off() -> void:
	_setup()
	var d: BossDirector = BossDirector.new()
	d.register_f2("DESIRE", &"desire", DesireMoves.director_table())
	var pil: Dictionary = DesireMoves.director_table()[2]
	assert_float(d.weight_of(pil, 1, 150.0, 0.0, 10, true)).is_less(d.weight_of(pil, 1, 150.0, 0.0, 999, true))
	F2Tunables.set_value(BossDirector.weight_row(&"desire", &"pillars"), 0.0)
	assert_float(d.weight_of(pil, 1, 150.0, 0.0, 999, true)).is_equal(0.0)
	for i: int in 40:
		assert_bool(d.pick(1, 150.0, 0.0, 999, true) == &"pillars").is_false()


func test_her_ai_uses_the_director_and_never_repeats_three_times() -> void:
	_setup(300.0)
	_hero.global_position = Vector2(0.0, FLOOR_Y)
	var seq: Array[StringName] = []
	for i: int in 14:
		_desire.gap_f = 0
		_desire.set_state(&"idle")
		_desire.choose_attack()
		seq.append(_desire.attack_id)
		_step(_desire.runner.data.total_f() + 2)
		if _desire.shield_up == false:
			break
	for i: int in seq.size() - 2:
		assert_bool(seq[i] == seq[i + 1] and seq[i + 1] == seq[i + 2]).is_false()
	assert_int(seq.size()).is_greater_equal(6)


# ------------------------------------------------------------------ the rules
func test_every_attack_telegraphs_at_least_22_frames_and_has_a_punish_window() -> void:
	for id: StringName in DesireMoves.ATTACKS:
		var a: AttackData = DesireMoves.build(id)
		assert_int(a.startup_f).is_greater_equal(22)
		assert_int(a.recovery_f).is_greater_equal(24)  # the punish window after the blow
		var kind: String = String(a.get_meta(&"kind"))
		assert_bool(["gold", "red", "white"].has(kind)).is_true()
		assert_bool(a.parryable == (kind != "red")).is_true()  # the colour is the rule
	assert_int(BossRunner.tell_frames()).is_greater_equal(22)  # the glow before a blow


func test_the_desire_tab_has_the_new_rows_and_the_rare_ones_are_advanced() -> void:
	_setup()
	for id: StringName in [&"desire_new_fight", &"desire_shield_cracks", &"desire_window_s", &"desire_phase2_pct", &"desire_ranged_pct", &"desire_stagger_f"]:
		assert_bool(F2Tunables.has(id)).is_true()
		assert_bool(F2Tunables.is_advanced(id)).is_false()
	for id: StringName in [BossDirector.weight_row(&"desire", &"tele"), BossDirector.weight_row(&"desire", &"columns"), &"desire_hover_px", &"desire_start_p2"]:
		assert_bool(F2Tunables.has(id)).is_true()
		assert_bool(F2Tunables.is_advanced(id)).is_true()
	assert_str(F2Tunables.section_of("DESIRE")).is_equal("BOSSES")


func test_she_withdraws_at_zero_health_in_either_phase_and_the_anchors_go() -> void:
	_to_phase2()
	assert_int(_desire.anchors.size()).is_greater_equal(3)
	_desire.health.hp = 1
	_hero.global_position = _desire.global_position + Vector2(-400.0, 0.0)
	_hit(_blow(9))
	assert_str(String(_desire.state)).is_equal("withdraw")
	assert_int(_desire.anchors.size()).is_equal(0)
	assert_bool(_desire.air.wings.visible).is_false()
	_step(45)
	assert_str(String(_desire.state)).is_equal("done")


func test_the_arena_starts_a_phase_2_fight_from_the_tape_key() -> void:
	var scene: Node = (load("res://rooms/boss/desire_arena.tscn") as PackedScene).instantiate()
	add_child(scene)
	var d: Desire = scene.get("desire") as Desire
	scene.call(&"apply_tape", {"desire_phase2": true, "desire_intro": 0})
	for i: int in 6:
		d._tick()
	assert_int(d.phase).is_equal(2)
	assert_int(d.anchors.size()).is_between(3, 4)
	var rings: int = get_tree().get_nodes_in_group(&"grapple_ring").size()
	assert_int(rings).is_greater_equal(3)
	scene.queue_free()
