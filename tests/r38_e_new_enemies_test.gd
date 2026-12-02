extends GdUnitTestSuite
## Run 38 lane E, items 2-3 (rules P7, P8; docs/goal38/ENEMIES.md E6, E7):
##   * the Rime Stump (the Mawroot recoloured): F2 R38 SNOW STUMP ON stands and is a Mawroot (gold throat from tick 24 of a 36-tick tell, sheds snow as it rears); OFF frees the spawn;
##   * the Votive Ram: tell >= 30 ticks, charges to the END of its chain even when the hero is nearer, never leaves the chain (leash), hangs open after (x2), OFF frees the spawn;
##   * the art sheets exist with every clip the base class plays.

const FLOOR_Y: float = MoveKit.FLOOR_Y

var _hero: Hero = null
var _made: Array[Node] = []


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false
	SnowEnemies.busy_until = 0
	Mawroot.parry_taught = true  # no key-cap lesson in a unit test


func after_test() -> void:
	for n: Node in _made:
		if is_instance_valid(n):
			n.free()
	_made.clear()
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	HeroHud.enabled = true
	Mawroot.parry_taught = false
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for _i: int in n:
		await get_tree().physics_frame


func _place(path: String, dx: float) -> IchorEnemy:
	if _hero == null:
		_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y), "crisp")
		_hero.invulnerable = true
	var e: IchorEnemy = (load(path) as PackedScene).instantiate() as IchorEnemy
	e.position = Vector2(dx, FLOOR_Y)
	_hero.get_parent().add_child(e)
	_made.append(e)
	return e


func _blow(e: IchorEnemy, dmg: int) -> void:
	var info: HitInfo = HitInfo.new()
	info.attacker = _hero
	info.team = &"hero"
	info.damage = dmg
	info.source_pos = Vector2(-80.0, FLOOR_Y - 20.0)
	info.contact = e.global_position + Vector2(0.0, -20.0)
	e.hurtbox.receive(info)


func test_the_art_sheets_have_every_clip() -> void:
	for id: String in ["ram", "stump"]:
		var js: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/snow/%s/%s.json" % [id, id]))
		assert_bool(js is Dictionary).is_true()
		var clips: Dictionary = (js as Dictionary).get("clips", {}) as Dictionary
		var need: Array[String] = ["idle", "tell", "attack", "hurt", "death"]
		need.append_array(["walk", "yank"] if id == "ram" else ["stuck", "reroot"])
		for c: String in need:
			assert_bool(clips.has(c)).override_failure_message("%s has no clip %s" % [id, c]).is_true()
		assert_bool(ResourceLoader.exists("res://assets/enemies/snow/%s/%s.png" % [id, id])).is_true()


func test_the_stump_off_frees_the_spawn_and_on_it_is_the_parry_teacher() -> void:
	F2Tunables.set_value(RimeStump.ROW, false)  # Run 39: the row defaults ON, so OFF is pinned (after clear_for_test)
	var off: IchorEnemy = _place("res://game/enemies/snow/rime_stump.tscn", 90.0)
	await _wait(3)
	assert_bool(not is_instance_valid(off) or off.is_queued_for_deletion()).override_failure_message("OFF = the spawn stays empty").is_true()
	F2Tunables.set_value(RimeStump.ROW, true)
	var st: RimeStump = _place("res://game/enemies/snow/rime_stump.tscn", 60.0) as RimeStump
	await _wait(3)
	assert_bool(is_instance_valid(st) and not st.is_queued_for_deletion()).is_true()
	assert_bool(st is Mawroot).override_failure_message("it IS the Mawroot recoloured").is_true()
	assert_float(float(st.data.get("gold_from_f", 0))).is_equal(24.0)
	assert_float(float(((st.data["attacks"] as Dictionary)["bite"] as Dictionary)["tell_f"])).is_equal(36.0)
	st.begin_attack(&"bite")
	await _wait(8)
	assert_int(st.sheds).override_failure_message("it sheds its snow as it rears").is_equal(1)
	assert_bool(st.gold_now()).override_failure_message("the shape first: no gold at tick 8").is_false()
	await _wait(22)
	assert_bool(st.gold_now()).override_failure_message("the throat glints gold from tick 24").is_true()


func test_the_ram_off_frees_the_spawn() -> void:
	F2Tunables.set_value(VotiveRam.ROW, false)  # Run 39: the row defaults ON, so OFF is pinned (after clear_for_test)
	var r: IchorEnemy = _place("res://game/enemies/snow/votive_ram.tscn", 120.0)
	await _wait(3)
	assert_bool(not is_instance_valid(r) or r.is_queued_for_deletion()).is_true()


func test_the_ram_charges_to_the_end_of_its_chain_and_hangs_open() -> void:
	F2Tunables.set_value(VotiveRam.ROW, true)
	var r: VotiveRam = _place("res://game/enemies/snow/votive_ram.tscn", 120.0) as VotiveRam
	await _wait(3)
	assert_bool(is_instance_valid(r) and not r.is_queued_for_deletion()).is_true()
	var tell_f: int = int(((r.data["attacks"] as Dictionary)["charge"] as Dictionary)["tell_f"])
	assert_int(tell_f).override_failure_message("a first-met tell is never under 30 ticks").is_greater_equal(30)
	var stake: float = r.stake_x
	var far: float = 0.0
	var first_move: int = -1
	var open_seen: bool = false
	var taut_x: float = 0.0
	for i: int in 260:
		await _wait(1)
		if not is_instance_valid(r):
			break
		far = maxf(far, absf(r.global_position.x - stake))
		if r.state == &"attack" and first_move < 0:
			first_move = i
		if r.open_now() and not open_seen:
			open_seen = true
			taut_x = r.global_position.x
	assert_int(r.charges).override_failure_message("the hero stands inside the chain's reach: it charges").is_greater_equal(1)
	assert_bool(first_move >= tell_f - 4).override_failure_message("the charge starts after the 40-tick tell (tick %d)" % first_move).is_true()
	assert_float(far).override_failure_message("it never leaves the chain: furthest %.1f from the stake, leash %.0f" % [far, r.leash()]).is_less_equal(r.leash() + 0.6)
	assert_bool(open_seen).override_failure_message("yanked up short, it hangs open").is_true()
	assert_float(absf(taut_x - stake)).override_failure_message("the charge ran to the chain's END (%.1f), though the hero stood nearer" % absf(taut_x - stake)).is_greater_equal(r.leash() - 8.0)
	assert_int(r.yanks).is_greater_equal(1)


func test_a_blow_on_the_hanging_ram_does_double() -> void:
	F2Tunables.set_value(VotiveRam.ROW, true)
	var r: VotiveRam = _place("res://game/enemies/snow/votive_ram.tscn", 120.0) as VotiveRam
	await _wait(3)
	await _wait(40)  # its spawn ticks are over
	var hp0: int = r.health.hp
	_blow(r, 1)
	var normal: int = hp0 - r.health.hp
	await _wait(40)  # past the blow's hit-stop and i-frames
	r.set_state(&"recover")
	var hp1: int = r.health.hp
	_blow(r, 1)
	var open: int = hp1 - r.health.hp
	assert_int(open).override_failure_message("closed %d, hanging %d" % [normal, open]).is_equal(normal * 2)


func test_both_rows_default_on_since_run_39() -> void:
	# Run 39 E: played in their rooms (S1 stump, S2 / S3 / S5 ram) at person pace, the rows are ON; GG's saved F2 follows an untouched default (F2Tunables _disk_defaults)
	assert_bool(RimeStump.enabled()).override_failure_message("R38 SNOW STUMP defaults ON").is_true()
	assert_bool(VotiveRam.enabled()).override_failure_message("R38 SNOW RAM defaults ON").is_true()
	RimeStump.register_f2()
	VotiveRam.register_f2()
	assert_bool(F2Tunables.get_b(RimeStump.ROW, false)).is_true()
	assert_bool(F2Tunables.get_b(VotiveRam.ROW, false)).is_true()
