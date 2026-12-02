extends GdUnitTestSuite
## Night 02 B5 (lane B): the decent-player bot (tests/bot/fight_bot.gd) and what it found.
##  - smoke runs: the bot walks into the REAL arenas, hits the boss and lives (8 seconds each: the numbers are
##    in the fight-length files, not here);
##  - the fight-length numbers (proofs/n2/b5/fight_length_*.json, written by tools/fight_bot/run_fights.py): every run ends, nobody
##    died, the median is inside the brief's 45 s .. 120 s and no run is over 120 s; the files must be for the CURRENT boss hit points;
##  - the three fixes the bot made necessary: a fan hurts once, a sigil goes off once, a shockwave passes through a hero its stomp hit.

const BAND: Vector2 = Vector2(45.0, 120.0)
const FILES: Dictionary[String, String] = {
	# Run 28 B: the Golem's two files left with the Golem (GG 16 Nov: "remove that awful looking golem boss completely")
	"desire": "res://proofs/r3/b2/fight_length_desire.json",  # Run 03 B2: the new two-phase fight (the Night 02 numbers were for one phase at 380 HP)
}

var _hero: Hero


func before_test() -> void:
	GameState.reset()
	F2Tunables.clear_for_test()
	Projectile.clear_pool()
	HeroHud.card_seen = true


func after_test() -> void:
	Engine.time_scale = 1.0
	HeroHud.card_seen = false
	Input.action_release(&"attack_a")
	Input.action_release(&"parry")
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	GameState.reset()
	F2Tunables.clear_for_test()


# ------------------------------------------------------------------ smoke runs
func _smoke(arena_path: String, kind: StringName, ticks: int) -> Dictionary:
	var arena: Node = (load(arena_path) as PackedScene).instantiate()
	add_child(arena)
	var boss: Node2D = arena.get(String(kind)) as Node2D
	var bot: FightBot = FightBot.new()
	add_child(bot)
	bot.setup(arena.get("hero") as Hero, boss, kind, 3)
	var n: int = 0
	while n < ticks and not bot.finished():
		await get_tree().physics_frame
		n += 1
	var out: Dictionary = {
		"boss_hits": int(boss.get("hits_taken")),
		"hero_hp": (arena.get("hero") as Hero).hp,
		"hits": bot.hits_taken,
		"deaths": bot.deaths,
		"started": bot.fight_start >= 0,
		"x_gap": absf((arena.get("hero") as Hero).global_position.x - boss.global_position.x),
	}
	bot.release_all()
	bot.queue_free()
	arena.queue_free()
	Bridge.call("stop")
	return out


func test_the_bot_walks_into_desires_arena_and_cuts_her() -> void:
	# Run 03 B2: she fights behind her shield, so 8 seconds in the bot has walked in and waits for her gold blows (it does not hit the
	# bubble); the cuts are in the next test (the fight-length file: shield breaks, the air phase, hooks, staggers)
	var r: Dictionary = await _smoke("res://rooms/boss/desire_arena.tscn", &"desire", 480)
	assert_bool(bool(r["started"])).is_true()
	assert_int(int(r["deaths"])).is_equal(0)
	assert_float(float(r["x_gap"])).is_less(260.0)


# ------------------------------------------------------------------ the fight-length numbers
func test_the_fight_length_numbers_are_in_the_band_for_the_current_hit_points() -> void:
	var hp: Dictionary = {
		"desire": int(JSON.parse_string(FileAccess.get_file_as_string("res://data/bosses/desire.json"))["hp"]),
	}
	for label: String in FILES.keys():
		assert_bool(FileAccess.file_exists(FILES[label])).is_true()
		var doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FILES[label]))
		var runs: Array = doc["runs"]
		assert_int(runs.size()).is_greater_equal(5)
		var times: Array[float] = []
		for run_v: Variant in runs:
			var run: Dictionary = run_v
			assert_str(String(run.get("error", ""))).is_equal("")
			assert_bool(bool(run["timed_out"])).is_false()  # every fight ends
			assert_bool(bool(run["died"])).is_false()  # the decent player lives
			assert_int(int(run["boss_hp_max"])).is_equal(int(hp["desire"]))  # re-run after a retune
			var t: float = float(run["to_end_s"])
			times.append(t)
			assert_float(t).is_less(BAND.y)
			assert_float(t).is_greater(30.0)  # a perfect-parry run may be quick, never a minute short
		times.sort()
		var median: float = times[times.size() / 2]
		assert_float(median).is_between(BAND.x, BAND.y)


func test_the_bot_breaks_the_shield_and_plays_the_air_phase_with_the_hook() -> void:
	var doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FILES["desire"]))
	for run_v: Variant in (doc["runs"] as Array):
		var run: Dictionary = run_v
		assert_int(int(run["shield_breaks"])).is_greater_equal(1)  # perfect parries cracked it
		assert_int(int(run["parries_perfect"])).is_greater_equal(3)
		assert_int(int(run["transitions"])).is_equal(1)  # the phase change happened
		assert_float(float(run["phase2_at_s"])).is_greater(10.0)
		assert_int(int(run["hooks"])).is_greater_equal(1)  # it threw the hook at an anchor
		assert_int(int(run["staggers"])).is_greater_equal(1)  # a close melee hit dropped her
		assert_float(float(run["to_end_s"])).is_less(120.0)


# ------------------------------------------------------------------ the fixes
func _hits_on_hero() -> Array[HitInfo]:
	var seen: Array[HitInfo] = []
	_hero.combat.hurtbox.on_hit = func(info: HitInfo) -> bool:
		seen.append(info)
		return true
	return seen


func test_a_point_blank_fan_hurts_the_hero_once() -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y))
	_hero.set_physics_process(false)
	var d: Desire = Desire.new()
	d.position = Vector2(60, MoveKit.FLOOR_Y)
	_hero.get_parent().add_child(d)
	d.set_physics_process(false)
	var seen: Array[HitInfo] = _hits_on_hero()
	d.fan_landed = false
	for i: int in 5:
		DesireHazards.Feather.spawn(get_tree(), _hero.global_position + Vector2(10.0, -20.0), -1, float(i - 2) * 6.0, 0.0, 60, 1, d)
	for step: int in 4:
		for h: Node in get_tree().get_nodes_in_group(DesireHazards.GROUP):
			h._physics_process(0.0)
	assert_int(seen.size()).is_equal(1)  # one feather hurt him, the other four passed through
	assert_bool(d.fan_landed).is_true()


func test_a_sigil_goes_off_once_and_goes_away() -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y))
	_hero.set_physics_process(false)
	var d: Desire = Desire.new()
	d.position = Vector2(400, MoveKit.FLOOR_Y)
	_hero.get_parent().add_child(d)
	d.set_physics_process(false)
	var s: DesireHazards.Sigil = DesireHazards.Sigil.spawn(get_tree(), Vector2(200, MoveKit.FLOOR_Y), d, 1, 54, 17.0)
	s.arm()
	var bursts: int = 0
	var seen_burst: Dictionary[int, bool] = {}
	for step: int in 260:
		if step % 10 == 9:
			await get_tree().process_frame  # a queue_free()d column is gone at the end of the frame
		for h: Node in get_tree().get_nodes_in_group(DesireHazards.GROUP):
			if is_instance_valid(h) and not h.is_queued_for_deletion():
				h._physics_process(0.0)
				var p: DesireHazards.Pillar = h as DesireHazards.Pillar
				if p != null and p.ids == &"world_desire_sigil_burst" and not seen_burst.has(p.get_instance_id()):
					seen_burst[p.get_instance_id()] = true
					bursts += 1
	assert_int(bursts).is_equal(1)  # it used to go off again every 34 frames, for ever
	assert_bool(is_instance_valid(s) and not s.is_queued_for_deletion()).is_false()  # and the sigil is gone


# ------------------------------------------------------------------ telegraphs (18 frames or more before contact)
func test_every_blow_has_at_least_18_frames_of_warning() -> void:
	for id: StringName in DesireMoves.ATTACKS:
		assert_int(DesireMoves.build(id).startup_f).is_greater_equal(18)
	assert_int(BossRunner.tell_frames()).is_greater_equal(18)  # the red / gold flash is at least that long too (F2 BOSS FEEL)
	# Desire's blink strike: from the moment she is seen again (blink out + gone) to the blow
	var blink: Dictionary = DesireMoves.attack_json(&"tele").get("blink", {})
	var seen_at: int = int(blink.get("out_f", 14)) + int(blink.get("gone_f", 10))
	assert_int(DesireMoves.build(&"tele").startup_f - seen_at).is_greater_equal(18)
	# the pillars' rings and the sigil clock close in for longer than that
	assert_int(int(DesireMoves.attack_json(&"pillars").get("pillars", {}).get("tell_f", 0))).is_greater_equal(18)
	assert_int(int(DesireMoves.stop_json().get("sigil_tell_f", 0))).is_greater_equal(18)


func test_the_after_stop_wait_is_an_f2_row_and_lasts_past_the_sigils() -> void:
	DesireMoves.register_f2()
	var ids: Array[String] = []
	for r: Variant in F2Tunables.rows("DESIRE"):
		ids.append(String((r as Dictionary)["id"]))
	assert_bool(ids.has("desire_stop_wait")).is_true()
	var wait: int = roundi(F2Tunables.get_f(&"desire_sigil_tell", 54.0) + F2Tunables.get_f(&"desire_stop_wait", 30.0))
	assert_int(wait).is_greater(54 + 14)  # the sigil tell plus the column's 14 frames
