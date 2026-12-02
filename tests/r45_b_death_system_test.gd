extends GdUnitTestSuite
## Run 45 lane B: the ONE boss death (game/bosses/boss_death.gd, data/bosses/boss_death.json, data/beats/boss_kill.json).
## Law: docs/goal45/research/boss_death_and_ai.md rules 1-9. The data holds the limits; the death holds the data.
##   * every boss row: a freeze of 14-24 ticks, a slow-mo of at most 60 ticks at >= 0.25x that eases back over <= 20, >= 3 collapse poses with none held > 30 ticks,
##     the dissolve done by the time the boss is gone, a stated tick for the controls;
##   * the blow clears every hostile shot and hazard on its own tick and the hero cannot be hurt after it;
##   * the timeline: the poses on their ticks, the Ichor once, the controls back on their tick (and given back for good), `finished` on the last.

const SCENE: String = "res://rooms/snow/boss/rimefang_arena.tscn"

var _room: Node2D = null
var _boss: Rimefang = null
var _hero: Hero = null
var _bridge_was: bool = false
var _approach_was: bool = false
var _beats_was: bool = false


func before_test() -> void:
	_bridge_was = Bridge.playing
	_approach_was = R35Move.approach_seen
	_beats_was = Beats.headless_on
	Bridge.playing = false
	R35Move.approach_seen = true
	F2Tunables.clear_for_test()
	GameState.reset()
	HeroHud.card_seen = true
	HeroHud.enabled = false
	Rimefang.register_f2()
	Rimefang.result_memory = &""
	BossDeath.log.clear()


func after_test() -> void:
	BossDeath.release_all()
	Beats.reset_for_test()
	Beats.headless_on = _beats_was
	Engine.time_scale = 1.0
	Engine.physics_ticks_per_second = 60
	if is_instance_valid(_room):
		_room.free()
	_room = null
	_boss = null
	_hero = null
	ForestHazards.clear(get_tree())
	HeroHud.enabled = true
	GameState.reset()
	Rimefang.result_memory = &""
	Bridge.playing = _bridge_was
	R35Move.approach_seen = _approach_was
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for _i: int in n:
		await get_tree().physics_frame


func _load() -> void:
	_room = (load(SCENE) as PackedScene).instantiate() as Node2D
	_room.name = "BossDeathR45BTest"
	get_tree().root.add_child(_room)
	_boss = _room.get(&"boss") as Rimefang
	_hero = _room.get(&"hero") as Hero
	_boss.intro_f = 99999  # the boss never begins: this suite drives the death by hand
	_boss.gap_f = 99999
	await _wait(6)
	_hero.global_position = Vector2(330.0, 860.0)
	_hero.velocity = Vector2.ZERO


func _boss_ids() -> Array[String]:
	var ids: Array[String] = []
	for k: Variant in BossDeath.data().keys():
		var s: String = String(k)
		if not s.begins_with("_") and s != "limits" and s != "default":
			ids.append(s)
	return ids


func test_every_boss_row_obeys_the_law() -> void:
	var lim: Dictionary = BossDeath.limits()
	var ids: Array[String] = _boss_ids()
	assert_array(ids).contains(["rot_serpent", "sapheart", "rimefang", "warden_eye", "mini"])
	for id: String in ids:
		var c: Dictionary = BossDeath.config_of(StringName(id))
		var freeze: int = int(c["freeze_f"])
		assert_bool(freeze >= int(lim["freeze_min_f"]) and freeze <= int(lim["freeze_max_f"])).override_failure_message("%s freeze %d outside 14-24" % [id, freeze]).is_true()
		var slow_total: int = 0
		var ease_total: int = 0
		var steps: Array = c["slow_steps"] as Array
		for i: int in steps.size():
			var st: Array = steps[i] as Array
			assert_float(float(st[0])).override_failure_message("%s slow scale %s under the floor" % [id, str(st[0])]).is_greater_equal(float(lim["slow_min_scale"]))
			slow_total += int(st[1])
			if i > 0:
				ease_total += int(st[1])
		assert_int(slow_total).override_failure_message("%s slow-mo %d ticks" % [id, slow_total]).is_less_equal(int(lim["slow_max_f"]))
		assert_int(ease_total).override_failure_message("%s eases back over %d ticks" % [id, ease_total]).is_less_equal(int(lim["slow_ease_max_f"]))
		var poses: Array = c["pose_at_f"] as Array
		assert_int(poses.size()).override_failure_message("%s has %d collapse poses" % [id, poses.size()]).is_greater_equal(int(lim["min_poses"]))
		for i: int in poses.size() - 1:
			assert_int(int(poses[i + 1]) - int(poses[i])).override_failure_message("%s holds pose %d for %d ticks" % [id, i, int(poses[i + 1]) - int(poses[i])]).is_less_equal(int(lim["pose_hold_max_f"]))
		assert_int(int(c["dissolve_at_f"]) - int(poses[poses.size() - 1])).override_failure_message("%s holds its last pose before the dissolve" % id).is_less_equal(int(lim["pose_hold_max_f"]))
		assert_int(int(c["dissolve_at_f"]) + int(c["dissolve_f"])).override_failure_message("%s: the dissolve is not done when it is gone" % id).is_less_equal(int(c["gone_at_f"]))
		assert_int(int(c["control_back_f"])).override_failure_message("%s control tick" % id).is_between(1, int(c["gone_at_f"]))
		assert_int(int(c["shake_px"])).is_less_equal(int(lim["shake_px_max"]))
		assert_int(int(c["flash_f"])).is_less_equal(int(lim["flash_max_f"]))


func test_the_slow_motion_beat_is_the_datas_and_obeys_the_beat_rules() -> void:
	var def: Dictionary = BeatBook.read("res://data/beats/boss_kill.json")
	assert_str("\n".join(BeatBook.problems("boss_kill", def))).is_equal("")
	var slows: Array = []
	for v: Variant in (def["steps"] as Array):
		var s: Dictionary = v as Dictionary
		if String(s.get("op", "")) == "slow":
			slows.append([float(s["scale"]), int(s["f"])])
	var want: Array = BossDeath.config_of(&"rot_serpent")["slow_steps"] as Array
	assert_int(slows.size()).is_equal(want.size())
	for i: int in slows.size():
		assert_float(float((slows[i] as Array)[0])).is_equal(float((want[i] as Array)[0]))
		assert_int(int((slows[i] as Array)[1])).is_equal(int((want[i] as Array)[1]))


func test_the_blow_clears_every_hostile_thing_freezes_both_and_protects_the_hero() -> void:
	await _load()
	# a sap shot, a stray hazard node and an enemy projectile, all live on the blow
	var shot: WarnedShot = WarnedShot.spawn(_room, Vector2(400.0, 800.0), Vector2(2.0, 0.0), 0.0, 20, 1, _boss, 860.0, Rect2(0, 0, 960, 900))
	var stray: Node2D = Node2D.new()
	stray.add_to_group(&"forest_hazard")
	_room.add_child(stray)
	var bolt: Node2D = Node2D.new()  # stands for any enemy projectile: the group, no `team` of the hero
	bolt.add_to_group(&"projectiles")
	_room.add_child(bolt)
	var mine: Node2D = Node2D.new()  # a HERO shot is never cleared
	mine.set_script(load("res://tests/r45_b_hero_shot_stub.gd") as Script)
	mine.add_to_group(&"projectiles")
	_room.add_child(mine)
	await _wait(2)
	var hp0: int = _hero.hp
	var d: BossDeath = BossDeath.begin(_boss, &"rimefang", _hero)
	assert_int(d.cleared).override_failure_message("cleared %d (wanted the shot, the stray node and the bolt)" % d.cleared).is_greater_equal(3)
	assert_bool(shot.is_queued_for_deletion()).is_true()
	assert_bool(stray.is_queued_for_deletion()).is_true()
	assert_bool(bolt.is_queued_for_deletion()).is_true()
	assert_bool(mine.is_queued_for_deletion()).override_failure_message("a hero shot was cleared").is_false()
	await _wait(2)
	var freeze: int = int(BossDeath.config_of(&"rimefang")["freeze_f"])
	assert_bool(_boss.hitstop_f >= freeze - 3).override_failure_message("the boss froze %d (wanted ~%d)" % [_boss.hitstop_f, freeze]).is_true()
	assert_bool(_hero.hitstop_f >= freeze - 3).override_failure_message("the hero froze %d" % _hero.hitstop_f).is_true()
	assert_bool(_hero.invulnerable).is_true()
	assert_bool(_hero.input.is_locked(BossDeath.LOCK)).is_true()
	_hero.take_hit(1, _hero.global_position + Vector2(20.0, 0.0))
	assert_int(_hero.hp).override_failure_message("the hero was hurt after the blow").is_equal(hp0)
	d.release()
	assert_bool(_hero.input.is_locked(BossDeath.LOCK)).is_false()


func test_the_timeline_poses_ichor_controls_and_the_end_come_on_their_ticks() -> void:
	await _load()
	var c: Dictionary = BossDeath.config_of(&"rot_serpent")
	var d: BossDeath = BossDeath.begin(_boss, &"rot_serpent", _hero)
	var posed: Array[int] = []
	var ichor: Array[int] = []
	var ctrl: Array[int] = []
	var fin: Array[int] = []
	var dis: Array[float] = []
	d.pose_changed.connect(func(_i: int) -> void: posed.append(d.t))
	d.ichor_released.connect(func(_at: Vector2, _n: int) -> void: ichor.append(d.t))
	d.control_returned.connect(func() -> void: ctrl.append(d.t))
	d.finished.connect(func() -> void: fin.append(d.t))
	for _i: int in int(c["gone_at_f"]) + 20:
		d.tick()
		dis.append(d.dissolve())
	assert_array(posed).override_failure_message("pose ticks %s" % str(posed)).is_equal([0, 28, 58])  # the first pose is set on the first tick, before t counts
	assert_int(ichor.size()).is_equal(1)
	assert_int(ichor[0]).is_equal(int(c["ichor_at_f"]))
	assert_int(ctrl.size()).is_equal(1)
	assert_int(ctrl[0]).is_equal(int(c["control_back_f"]))
	assert_int(fin.size()).is_equal(1)
	assert_int(fin[0]).is_equal(int(c["gone_at_f"]))
	assert_bool(_hero.input.is_locked(BossDeath.LOCK)).is_false()
	assert_bool(d.dissolve() >= 1.0).is_true()
	for i: int in range(1, dis.size()):
		assert_bool(dis[i] >= dis[i - 1]).override_failure_message("the dissolve went back at tick %d" % i).is_true()
	assert_float(dis[int(c["dissolve_at_f"]) - 2]).is_equal(0.0)
	var logged: Array[String] = []
	for e: Dictionary in BossDeath.log:
		logged.append(String(e["ev"]))
	assert_array(logged).contains(["blow", "slow", "pose0", "pose1", "pose2", "ichor", "control", "gone"])


func test_the_slow_motion_runs_eases_back_and_is_never_a_stop() -> void:
	await _load()
	Beats.headless_on = true
	Beats.reset_for_test()
	var d: BossDeath = BossDeath.begin(_boss, &"rot_serpent", _hero)
	d.tick()  # the first tick plays the beat
	var lowest: float = 1.0
	var ticks: int = 0
	var back_at: int = -1
	while ticks < 200:
		await get_tree().physics_frame
		ticks += 1
		lowest = minf(lowest, Engine.time_scale)
		if Engine.time_scale == 1.0 and ticks > 5 and back_at < 0:
			back_at = ticks
			break
	assert_float(lowest).override_failure_message("the slow-mo never ran (lowest %.2f)" % lowest).is_less(0.5)
	assert_float(lowest).override_failure_message("time ran at %.2f" % lowest).is_greater_equal(0.25)
	assert_int(back_at).override_failure_message("time never came back").is_greater(0)
	assert_int(back_at).override_failure_message("slow-mo lasted %d ticks" % back_at).is_less_equal(60 + 4)
	assert_float(Engine.time_scale).is_equal(1.0)
