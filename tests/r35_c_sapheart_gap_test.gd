extends GdUnitTestSuite
## Run 35 lane C item 5 (rule C6): the Sapheart's tells and gaps.
##   * every damaging move's tell is at least `tell_min_s` (0.4 s) in every stage, a big one at least `tell_big_min_s` (0.6 s), a first-met one at least 30 ticks (Run 28's own rule);
##   * every move leaves at least `gap_min_f` ticks of punish_f;
##   * the table (tell, gap, damage per attack) is printed for docs/goal35/ITER_C.md.

const SCENE: String = "res://rooms/boss/forest_boss.tscn"
## Moves that cover most of the arena or cannot be stepped out of in the last ticks: the big ones.
const BIG: Array[String] = ["slam", "rain", "dash", "triple_dash", "cage", "canopy_drop", "wither", "sweep", "swing", "root_row", "ring", "lance"]

var _room: Node2D = null
var _boss: Sapheart = null
var _hero: Hero = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	GameState.reset()
	HeroHud.card_seen = true
	HeroHud.enabled = false
	ForestLevel.said.clear()
	Sapheart.register_f2()
	F2Tunables.set_value(RotSerpent.R36_ROW, false)  # Run 36: the boss room runs the serpent when R36 FOREST BOSS is ON; this suite tests the Sapheart (its OFF side)
	Sapheart._raw = {}
	_r61_pin_rows()  # Run 61 flip proof


func after_test() -> void:
	_r61_unpin_rows()  # Run 61 flip proof
	if is_instance_valid(_room):
		_room.free()
	_room = null
	_boss = null
	_hero = null
	ForestHazards.clear(get_tree())
	HeroHud.enabled = true
	GameState.reset()
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _load() -> void:
	_room = (load(SCENE) as PackedScene).instantiate() as Node2D
	_room.name = "SapR35CTest"
	get_tree().root.add_child(_room)
	_boss = _room.get(&"boss") as Sapheart
	_hero = _room.get(&"hero") as Hero
	_room.set(&"approach_f", -1)
	_boss.intro_f = 1
	_boss.opening_left.clear()
	await _wait(4)
	_hero.input.enabled = true
	_boss.gap_f = 9999


## Every move of every stage with its numbers: [id, stage, tell_f, punish_f, damage].
func _table() -> Array[Array]:
	var d: Dictionary = Sapheart.data()
	var rows: Array[Array] = []
	var seen: Dictionary = {}
	for st: int in [1, 2, 3]:
		for v: Variant in (d.get("p%d_moves" % st, []) as Array):
			var id: String = String(v)
			if seen.has(id):
				continue
			seen[id] = true
			var j: Dictionary = Sapheart.move(StringName(id))
			rows.append([id, st, int(j.get("tell_f", 0)), int(j.get("punish_f", 0)), int(j.get("damage", 0))])
	return rows


func test_every_tell_and_gap_meets_the_numbers_and_the_table() -> void:
	var lo: int = R35Combat.tell_min_ticks()
	var big: int = R35Combat.tell_big_min_ticks()
	var gap: int = int(R35Combat.num("gap_min_f", 30.0))
	assert_int(lo).is_equal(24)
	assert_int(big).is_equal(36)
	var lines: Array[String] = []
	for r: Array in _table():
		var id: String = String(r[0])
		var damaging: bool = int(r[4]) > 0
		var need: int = big if id in BIG else lo
		lines.append("%-12s stage %d  tell %3d (%.2f s)  gap(punish) %3d (%.2f s)  damage %d  %s" % [id, int(r[1]), int(r[2]), float(r[2]) / 60.0, int(r[3]), float(r[3]) / 60.0, int(r[4]), "big" if id in BIG else ""])
		if damaging:
			assert_int(int(r[2])).override_failure_message("%s: tell %d ticks, want >= %d" % [id, int(r[2]), need]).is_greater_equal(need)
			assert_int(int(r[3])).override_failure_message("%s: gap %d ticks, want >= %d" % [id, int(r[3]), gap]).is_greater_equal(gap)
	print("R35C SAPHEART TABLE\n" + "\n".join(lines))


## The tick the boss first returns to idle after a forced rain: how many spores are still in the air, and the longest the cast pose was held after the move's own end.
func _rain_end() -> Dictionary:
	await _load()
	_boss.forced_queue = [&"rain"]
	_boss.gap_f = 0
	_boss.last_hit_tick = -9999
	_boss.set_state(&"idle")
	var end_f: int = _boss._move_end_f(&"rain")
	var started: bool = false
	var held: int = 0
	var out: Dictionary = {"drops_at_idle": -1, "held": 0, "pose_held": true}
	for i: int in 700:
		await _wait(1)
		if _boss.state == &"attack" and _boss.attack_id == &"rain":
			started = true
			if _boss.state_f > end_f:
				held += 1
				if _boss.pose != &"tell":
					out["pose_held"] = false
		elif started and _boss.state == &"idle":
			out["drops_at_idle"] = ForestHazards.count(get_tree(), "spore") + _boss.rain_pending.size()
			break
	out["held"] = held
	return out


func test_with_fair_fights_on_the_rain_holds_its_pose_until_the_last_drop_lands() -> void:
	var r: Dictionary = await _rain_end()
	print("R35C SAPHEART rain ON: the cast pose held %d ticks past the move's own end; drops in the air when it went idle: %d" % [int(r["held"]), int(r["drops_at_idle"])])
	assert_int(int(r["held"])).override_failure_message("the rain did not hold its pose (held %d)" % int(r["held"])).is_greater(20)
	assert_bool(bool(r["pose_held"])).override_failure_message("the crimson cast pose dropped while the drops fell").is_true()
	assert_int(int(r["drops_at_idle"])).override_failure_message("the boss went idle with %d drops still in the air" % int(r["drops_at_idle"])).is_equal(0)


func test_off_side_the_boss_goes_idle_while_the_rain_is_still_falling() -> void:
	F2Tunables.set_value(R35Combat.FAIR_ROW, false)
	var r: Dictionary = await _rain_end()
	print("R35C SAPHEART rain OFF: held %d ticks; drops in the air when it went idle: %d" % [int(r["held"]), int(r["drops_at_idle"])])
	assert_int(int(r["held"])).is_equal(0)
	assert_int(int(r["drops_at_idle"])).override_failure_message("OFF = Run 34: the boss goes idle with the drops still falling").is_greater(0)


## Item 8 (rule C7): the boss's last blow and its phase change land like the sword's kill (freeze 10, shake 2 px x 6), then one beat of stillness before the choice.
func _plea_moment(on: bool) -> Dictionary:
	F2Tunables.set_value(R35Combat.MOMENT_ROW, on)
	R35Combat.moment_log.clear()
	await _load()
	_hero.hitstop_f = 0
	_boss.hitstop_f = 0
	_boss.health.hp = 1
	var hurt: HitInfo = HitInfo.new()
	hurt.damage = 1
	hurt.attacker = _hero
	hurt.team = &"hero"
	_boss._on_hit(hurt)  # the blow that brings it to its last hp: the plea begins
	var out: Dictionary = {"state": String(_boss.state), "boss_f": _boss.hitstop_f, "hero_f": _hero.hitstop_f, "log": R35Combat.moment_log.duplicate(), "moved": 0.0}
	var x0: Vector2 = _boss.global_position
	var frozen: int = _boss.hitstop_f
	var still_ticks: int = 0
	for i: int in frozen + 60:
		await _wait(1)
		if _boss.global_position.distance_to(x0) < 0.5:
			still_ticks += 1
	out["still_ticks"] = still_ticks
	return out


func test_with_boss_moments_on_the_last_blow_freezes_shakes_bursts_and_holds_still() -> void:
	var r: Dictionary = await _plea_moment(true)
	var log: Array = r["log"] as Array
	assert_str(String(r["state"])).is_equal("plea")
	assert_int(log.size()).override_failure_message("no boss moment logged").is_equal(1)
	var m: Dictionary = log[0] as Dictionary
	print("R35C BOSS MOMENT ON: freeze %d (boss %d, hero %d), shake %d px, burst %s, still %d ticks (it stayed put %d ticks after the freeze)" % [int(m["freeze"]), int(r["boss_f"]), int(r["hero_f"]), int(m["shake_px"]), str(m["burst"]), int(m["still"]), int(r["still_ticks"])])
	assert_int(int(m["freeze"])).is_greater_equal(12)
	assert_int(int(r["boss_f"])).is_greater_equal(12)
	assert_int(int(r["hero_f"])).is_greater_equal(12)
	assert_int(int(m["shake_px"])).is_equal(2)
	assert_bool(bool(m["burst"])).override_failure_message("no pixelfx burst").is_true()
	assert_int(int(r["still_ticks"])).override_failure_message("it moved during the beat of stillness (%d ticks still)" % int(r["still_ticks"])).is_greater_equal(int(R35Combat.num("moment_still_f", 30.0)) + 10)


func test_off_side_the_last_blow_has_no_moment() -> void:
	var r: Dictionary = await _plea_moment(false)
	print("R35C BOSS MOMENT OFF: boss freeze %d, hero freeze %d, moments logged %d" % [int(r["boss_f"]), int(r["hero_f"]), (r["log"] as Array).size()])
	assert_int((r["log"] as Array).size()).is_equal(0)
	assert_int(int(r["hero_f"])).is_equal(0)


# Run 61 flip proof (the lead's helper, docs/goal61/FLIP_PROOF.md): this suite reads the OLD (OFF) side of these rows; pinned OFF for each case, restored after.
const _R61_PINNED: Array[StringName] = [&"r61_no_choice"]
var _r61_saved: Dictionary = {}


func _r61_pin_rows() -> void:
	for id: StringName in _R61_PINNED:
		if not _r61_saved.has(id):  # a re-pin after a clear keeps the first saved value
			_r61_saved[id] = F2Tunables.value(id)
		F2Tunables.set_value(id, false)


func _r61_unpin_rows() -> void:
	for id: StringName in _r61_saved:
		var v: Variant = _r61_saved[id]
		F2Tunables.set_value(id, v if v != null else _r61_default(id))
	_r61_saved.clear()


func _r61_default(id: StringName) -> bool:
	match id:
		&"r61_yard": return F2Tunables.R61_YARD_DEFAULT
		&"r61_menu": return F2Tunables.R61_MENU_DEFAULT
		&"r61_death": return F2Tunables.R61_DEATH_DEFAULT
		&"r61_feel": return F2Tunables.R61_FEEL_DEFAULT
		&"r61_no_choice": return F2Tunables.R61_NO_CHOICE_DEFAULT
		&"r61_route": return F2Tunables.R61_ROUTE_DEFAULT
		&"r61_snow": return F2Tunables.R61_SNOW_DEFAULT
		&"r61_sfx": return F2Tunables.R61_SFX_DEFAULT
		&"r61_songs": return F2Tunables.R61_SONGS_DEFAULT
	return false
