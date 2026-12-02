extends GdUnitTestSuite
## Day 02: Morcant on pixelfx's fighter (HeroRigVisual, two layers). Reads the Bridge "Visual" rows of real tape plays
## (row i = after tick i): anim + frame are the legs drawing, upper + upper_frame the upper-body drawing.
##   the run steps one drawing every 2 ticks at Crisp speed (foot-locked) and never skips
##   the legs never freeze: attacking while running keeps the run drawings going (GG's Day 02 rule)
##   a jump shows rise, then fall, then the 2 land drawings; the dash is one full-body drawing with the legs hidden

const FLOOR_Y: float = MoveKit.FLOOR_Y

var _hero: Hero
var _was: Dictionary = {}


## Run 62 gate: this suite reads the SWORD drawings. In shard 1 of the gate an earlier suite (not named: docs/goal62/GATE_REDS.md) left a new hero
## holding the bow ("dash~bow"); a new hero here takes the sword whatever the loadout / chain / class pick a previous suite left (restored after).
func before_test() -> void:
	_was = {"autoapply": Loadout.autoapply, "weapon": Loadout.weapon, "chain": Chain.active, "picked": Story.picked}
	Loadout.autoapply = false
	Loadout.weapon = &"ferrum"
	Chain.active = false
	Story.picked = &""


func after_test() -> void:
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	if not _was.is_empty():
		Loadout.autoapply = bool(_was["autoapply"])
		Loadout.weapon = _was["weapon"] as StringName
		Chain.active = bool(_was["chain"])
		Story.picked = _was["picked"] as StringName
	_was = {}
	F2Tunables.end_test()


func _play(length: int, holds: Dictionary) -> Array:
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y), "crisp")
	assert_object(_hero.visual).is_instanceof(HeroRigVisual)
	var bridge: Node = get_tree().root.get_node("Bridge")
	bridge.call("play", MoveKit.tape(length, holds, {"preset": "crisp"}))
	while bridge.get("playing"):
		await get_tree().physics_frame
	var hero_rows: Array[Dictionary] = []
	var vis_rows: Array[Dictionary] = []
	for r: Dictionary in (bridge.get("log_rows") as Array[Dictionary]):
		hero_rows.append(r["Hero"] as Dictionary)
		vis_rows.append(r["Visual"] as Dictionary)
	return [hero_rows, vis_rows]


## Runs of the same legs drawing: [{anim, frame, start, len}].
func _runs(vis: Array[Dictionary]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i: int in vis.size():
		var a: String = String(vis[i]["anim"])
		var f: int = int(vis[i]["frame"])
		if not out.is_empty() and out[-1]["anim"] == a and int(out[-1]["frame"]) == f:
			out[-1]["len"] = int(out[-1]["len"]) + 1
		else:
			out.append({"anim": a, "frame": f, "start": i, "len": 1})
	return out


func test_crisp_run_steps_one_drawing_every_two_ticks() -> void:
	Hero.sprint_on()
	F2Tunables.set_value(&"r12a_sprint", false)  # Run 12 A4: pins the plain run behind the SPRINT OFF row
	var res: Array = await _play(120, {"move_right": [[5, 120]]})
	var hero_rows: Array[Dictionary] = res[0]
	var vis: Array[Dictionary] = res[1]
	assert_float(absf(float(hero_rows[100]["vx"]))).is_equal_approx(240.0, 1.0)
	var steady: Array[Dictionary] = []
	for r: Dictionary in _runs(vis):
		if String(r["anim"]) == "run" and int(r["start"]) > 20:
			steady.append(r)
	assert_int(steady.size()).is_greater(16)
	var prev: int = -1
	for r: Dictionary in steady.slice(0, steady.size() - 1):
		assert_int(int(r["len"])).override_failure_message("run drawing %d up %d ticks at tick %d" % [r["frame"], r["len"], r["start"]]).is_equal(2)
		if prev >= 0:
			assert_int(int(r["frame"])).override_failure_message("run skipped %d -> %d" % [prev, r["frame"]]).is_equal((prev + 1) % 8)
		prev = int(r["frame"])


func test_legs_keep_running_while_attacking() -> void:
	var res: Array = await _play(120, {"move_right": [[5, 120]], "attack_a": [[40, 90]]})
	var hero_rows: Array[Dictionary] = res[0]
	var vis: Array[Dictionary] = res[1]
	var attack_ticks: int = 0
	var frames: Dictionary = {}
	for i: int in range(30, vis.size()):
		if String(hero_rows[i]["state"]) != "attack":
			continue
		attack_ticks += 1
		assert_str(String(vis[i]["anim"])).override_failure_message("tick %d: legs show %s while attacking on the run" % [i, vis[i]["anim"]]).is_equal("run")
		frames[int(vis[i]["frame"])] = true
	assert_int(attack_ticks).override_failure_message("the attack never started").is_greater(10)
	assert_int(frames.size()).override_failure_message("the legs froze: only drawings %s during the attack" % str(frames.keys())).is_greater(3)


func test_jump_shows_rise_then_fall_then_land() -> void:
	F2Tunables.set_value(&"r3_air_legs", false)  # Run 03 A1: this test is about the old drawings (the new air legs have their own test: r3_a1_test)
	var res: Array = await _play(90, {"jump": [[10, 24]]})
	var hero_rows: Array[Dictionary] = res[0]
	var vis: Array[Dictionary] = res[1]
	var order: Array[String] = []
	for i: int in range(8, vis.size()):
		var a: String = String(vis[i]["anim"])
		if order.is_empty() or order[-1] != a:
			order.append(a)
		if a == "rise":
			assert_float(float(hero_rows[i]["vy"])).is_less(0.0)
	assert_array(order).override_failure_message("drawing order %s" % str(order)).contains_exactly(["idle", "rise", "apex", "fall", "land", "idle"])


func test_dash_is_one_full_body_drawing() -> void:
	F2Tunables.set_value(&"r3_air_legs", false)  # Run 03 A1: this test is about the old drawings (the new air legs have their own test: r3_a1_test)
	F2Tunables.set_value(&"r3_dash_pose", false)
	var res: Array = await _play(60, {"dash": [[10, 12]]})
	var hero_rows: Array[Dictionary] = res[0]
	var vis: Array[Dictionary] = res[1]
	var dash_ticks: int = 0
	for i: int in vis.size():
		if String(hero_rows[i]["state"]) == "dash":
			dash_ticks += 1
			assert_str(String(vis[i]["upper"])).is_equal("dash")
	assert_int(dash_ticks).is_greater(4)
	assert_bool((_hero.visual as HeroRigVisual).legs != null).is_true()


# ---------------------------------------------------------------- Build 3: the sword aims at the pointer (Terraria)
func _play_tape(length: int, holds: Dictionary, extra: Dictionary) -> Array:
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y), "crisp")
	var bridge: Node = get_tree().root.get_node("Bridge")
	var t: Dictionary = {"preset": "crisp"}
	t.merge(extra)
	bridge.call("play", MoveKit.tape(length, holds, t))
	var seen: Array[Dictionary] = []  # per tick: the combat aim and the move's first hit rect while a swing runs
	while bridge.get("playing"):
		await get_tree().physics_frame
		var d: AttackData = _hero.combat.runner.data if _hero.combat.runner.running else null
		seen.append({"aim": _hero.combat.aim_index, "facing": _hero.facing, "rect": d.hit_rects[0] if d != null and not d.hit_rects.is_empty() else Rect2()})
	var vis: Array[Dictionary] = []
	for r: Dictionary in (bridge.get("log_rows") as Array[Dictionary]):
		vis.append(r["Visual"] as Dictionary)
	return [vis, seen]




func test_ground_aim_stops_at_54_degrees_down_and_the_air_aims_all_the_way() -> void:
	var res: Array = await _play_tape(50, {"attack_a": [[10, 12]]}, {"mouse": [[0, 50, 2.0, 80.0]]})  # almost straight down
	var seen: Array[Dictionary] = res[1]
	var aims: Dictionary = {}
	for s: Dictionary in seen:
		if int(s["aim"]) >= 0:
			aims[int(s["aim"])] = true
	assert_array(aims.keys()).override_failure_message("ground aims %s" % str(aims.keys())).contains_exactly([3])
	MoveKit.drop(_hero)
	# in the air the same pointer gives the aim index 0 (straight down) and the aimed combo, not the old air slash
	res = await _play_tape(60, {"jump": [[5, 20]], "attack_a": [[18, 20]]}, {"mouse": [[0, 60, 2.0, 80.0]]})
	var vis: Array[Dictionary] = res[0]
	seen = res[1]
	var air_aims: Dictionary = {}
	for s: Dictionary in seen:
		if int(s["aim"]) >= 0:
			air_aims[int(s["aim"])] = true
	assert_array(air_aims.keys()).override_failure_message("air aims %s" % str(air_aims.keys())).contains_exactly([0])
	var drew: bool = false
	for v: Dictionary in vis:
		drew = drew or String(v["upper"]) == "slash_1@00"
	assert_bool(drew).override_failure_message("the air attack did not draw slash_1@00").is_true()


# ---------------------------------------------------------------- Day 02 A + B: the stance follows the mouse; air and landings
func test_the_upper_body_points_at_the_mouse_all_the_time_and_he_faces_its_side() -> void:
	# Night 02 A1: this is the OLD always-aiming behaviour, kept behind F2 "WEAPON AWAY" = OFF. The default (the Terraria rule: natural
	# upper body unless he attacks) is tested in a1_hero_anim_test.gd, which replaced this test's old default.
	F2Tunables.clear_for_test()
	HeroRigVisual.register_f2()
	F2Tunables.set_value(&"a1_weapon_away", false)
	# running right with the pointer up-left (45 deg up, behind him): stance aim 11, he faces left, the run plays backwards
	var res: Array = await _play_tape(80, {"move_right": [[5, 80]]}, {"mouse": [[0, 80, -60.0, -60.0]]})
	var vis: Array[Dictionary] = res[0]
	var seen: Array[Dictionary] = res[1]
	assert_bool(String(vis[60]["upper"]) in ["aimra@11", "aimrb@11"]).override_failure_message(String(vis[60]["upper"])).is_true()  # the running stance, still on the aim
	assert_str(String(vis[60]["anim"])).is_equal("run")
	assert_bool(bool(vis[60]["flip"])).is_true()
	assert_int(int(seen[60]["facing"])).is_equal(1)  # gameplay facing is still the run's
	var steps: Array[int] = []
	for i: int in range(40, 70):
		var f: int = int(vis[i]["frame"])
		if steps.is_empty() or steps[-1] != f:
			steps.append(f)
	for k: int in range(1, steps.size()):
		assert_int(steps[k]).override_failure_message("backpedal steps %s" % str(steps)).is_equal(posmod(steps[k - 1] - 1, 8))


func test_a_long_fall_lands_hard_and_a_move_cancels_the_landing() -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y - 260.0), "crisp")
	var bridge: Node = get_tree().root.get_node("Bridge")
	bridge.call("play", MoveKit.tape(90, {}, {"preset": "crisp"}))
	while bridge.get("playing"):
		await get_tree().physics_frame
	var anims: Array[String] = []
	for r: Dictionary in (bridge.get("log_rows") as Array[Dictionary]):
		var a: String = String((r["Visual"] as Dictionary)["anim"])
		if anims.is_empty() or anims[-1] != a:
			anims.append(a)
	assert_bool(anims.has("fall") or anims.has("a_fall")).override_failure_message("drawings %s" % str(anims)).is_true()  # Run 03 A1: the new air legs call it a_fall
	assert_bool(anims.has("hard_land")).override_failure_message("drawings %s" % str(anims)).is_true()
	assert_bool(anims.has("land")).is_false()
	MoveKit.drop(_hero)
	# the same fall with right held from the start: on landing the run takes over after at most one landing tick
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y - 260.0), "crisp")
	bridge.call("play", MoveKit.tape(90, {"move_right": [[0, 90]]}, {"preset": "crisp"}))
	while bridge.get("playing"):
		await get_tree().physics_frame
	var land_ticks: int = 0
	for r: Dictionary in (bridge.get("log_rows") as Array[Dictionary]):
		if String((r["Visual"] as Dictionary)["anim"]) in ["land", "hard_land"]:
			land_ticks += 1
	assert_int(land_ticks).override_failure_message("landing held %d ticks with right held" % land_ticks).is_less_equal(1)


# ---------------------------------------------------------------- Day 02 D: magic with the hands up, bolts at the mouse
func test_a_cast_reaches_for_the_mouse_and_the_bolt_flies_at_it() -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y), "crisp")
	var bridge: Node = get_tree().root.get_node("Bridge")
	_hero.combat.set_slot(&"a", &"arcanum")  # Night 02 A2: one weapon in hand (the cast used to be attack B)
	bridge.call("play", MoveKit.tape(50, {"attack_a": [[10, 12]]}, {"preset": "crisp", "mouse": [[0, 50, 60.0, -60.0]]}))
	var angles: Dictionary = {}
	var shots_before: int = _hero.combat.shots
	while bridge.get("playing"):
		await get_tree().physics_frame
		if _hero.combat.runner.running and _hero.combat.runner.data.projectile_id != &"":
			angles[snappedf(_hero.combat.runner.data.projectile_angle_deg, 0.1)] = true
	var uppers: Dictionary = {}
	for r: Dictionary in (bridge.get("log_rows") as Array[Dictionary]):
		var u: String = String((r["Visual"] as Dictionary)["upper"])
		if u.begins_with("bolt_"):
			uppers[u] = true
	assert_bool(uppers.has("bolt_r@11") or uppers.has("bolt_l@11")).override_failure_message("cast drawings %s" % str(uppers.keys())).is_true()
	assert_array(angles.keys()).override_failure_message("bolt angles %s" % str(angles.keys())).contains_exactly([-45.0])  # exactly at the pointer (45 deg up), not the drawing's 42
	assert_int(_hero.combat.shots).is_greater(shots_before)
