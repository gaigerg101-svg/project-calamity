extends GdUnitTestSuite
## Night 02 A1: the hero's animation pass. Reads the Bridge "Visual" rows of real tape plays (anim + frame = the legs drawing, upper +
## upper_frame = the upper-body drawing) and the exported sheets. What it proves (numbers, not feel; GG judges the feel):
##   Terraria rule: not attacking = the natural upper body (the legs' twin drawing, sword stowed) and he faces where he moves
##   an attack brings the weapon out: the aim stance holds for about 0.35 s (F2 AIM HOLD), the sword is holstered, then natural
##   magic is empty-handed (aimm), no holster; the lean follows speed (jog below the run), take-off stretch, braking skid
##   the sheets: the pose table's animations, light skin, a thin hair rim for the cast glow (no dot grid), the stowed sword

const FLOOR_Y: float = MoveKit.FLOOR_Y
const RIG: String = "res://assets/approved/hero_rig/"

var _hero: Hero


func before_test() -> void:
	F2Tunables.clear_for_test()  # no saving: GG's user://f2_tunables.cfg is never touched by a test
	F2Tunables.set_value(&"r3_air_legs", false)  # Run 03 A1: this test is about the old drawings (the new air legs have their own test: r3_a1_test)
	F2Tunables.set_value(&"r3_dash_pose", false)
	HeroRigVisual.register_f2()


func after_test() -> void:
	for a: StringName in InputSampler.ACTIONS:
		Input.action_release(a)
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	Bridge.stop()
	F2Tunables.end_test()


func _play(length: int, holds: Dictionary, extra: Dictionary = {}, preset: String = "crisp", weapon: StringName = &"ferrum") -> Array[Dictionary]:
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y), preset)
	_hero.combat.set_slot(&"a", weapon)  # Night 02 A2: one weapon in hand (it used to be slot B for the magic)
	var bridge: Node = get_tree().root.get_node("Bridge")
	var t: Dictionary = {"preset": preset}
	t.merge(extra)
	bridge.call("play", MoveKit.tape(length, holds, t))
	while bridge.get("playing"):
		await get_tree().physics_frame
	var vis: Array[Dictionary] = []
	for r: Dictionary in (bridge.get("log_rows") as Array[Dictionary]):
		vis.append(r["Visual"] as Dictionary)
	return vis


func _kinds(vis: Array[Dictionary]) -> Array[String]:
	## the upper layer in runs of a kind: nat (the legs' own twin), aim (a weapon-out stance), magic, holster, slash, bolt, other
	var out: Array[String] = []
	for v: Dictionary in vis:
		var u: String = String(v["upper"])
		var k: String = "other"
		if u == String(v["anim"]) or u.begins_with(String(v["anim"]) + "~"):  # Night 02 A4: "idle~none" is the natural drawing with empty hands
			k = "nat"
		elif u.begins_with("aimm"):
			k = "magic"
		elif u.begins_with("aim"):
			k = "aim"
		elif u == "holster":
			k = "holster"
		elif u.begins_with("slash"):
			k = "slash"
		elif u.begins_with("bolt") or u.begins_with("air_bolt"):
			k = "bolt"
		if out.is_empty() or out[-1] != k:
			out.append(k)
	return out


func test_not_attacking_he_moves_naturally_and_faces_where_he_runs() -> void:
	# running right with the pointer up-left behind him: no attack, so no aim stance, no turning to the mouse, a forward run
	var vis: Array[Dictionary] = await _play(80, {"move_right": [[5, 80]]}, {"mouse": [[0, 80, -60.0, -60.0]]})
	assert_str(String(vis[60]["anim"])).is_equal("run")
	assert_str(String(vis[60]["upper"])).override_failure_message("upper %s" % vis[60]["upper"]).is_equal("run")
	assert_bool(bool(vis[60]["flip"])).is_false()
	assert_array(_kinds(vis.slice(20))).contains_exactly(["nat"])
	var steps: Array[int] = []
	for i: int in range(40, 70):
		var f: int = int(vis[i]["frame"])
		if steps.is_empty() or steps[-1] != f:
			steps.append(f)
	for k: int in range(1, steps.size()):
		assert_int(steps[k]).override_failure_message("run steps %s" % str(steps)).is_equal((steps[k - 1] + 1) % 8)
	assert_bool(bool((_hero.visual as HeroRigVisual).weapon_visible())).is_false()


func test_an_attack_brings_the_weapon_out_holds_the_aim_then_holsters_and_goes_natural() -> void:
	var vis: Array[Dictionary] = await _play(150, {"attack_a": [[20, 22]]}, {"mouse": [[0, 150, -60.0, -60.0]]})
	var kinds: Array[String] = _kinds(vis)
	assert_array(kinds).override_failure_message("upper kinds %s" % str(kinds)).contains_exactly(["nat", "slash", "aim", "holster", "nat"])
	# the aim hold lasts the F2 AIM HOLD (0.35 s = 21 ticks), counted on the aim stance drawings
	var aim_ticks: int = 0
	var holster_ticks: int = 0
	for v: Dictionary in vis:
		var u: String = String(v["upper"])
		if u.begins_with("aim@") or u.begins_with("aima@"):
			aim_ticks += 1
			assert_str(u).is_equal("aim@11")  # still on the mouse (45 degrees up and behind)
			assert_bool(bool(v["flip"])).is_true()  # facing the mouse while aiming
		elif u == "holster":
			holster_ticks += 1
	assert_int(aim_ticks).override_failure_message("aim hold %d ticks" % aim_ticks).is_between(16, 26)
	assert_int(holster_ticks).is_equal(HeroRigVisual.HOLSTER_TICKS)


func test_the_aim_hold_follows_the_f2_row_and_weapon_away_off_keeps_the_old_always_aiming_stance() -> void:
	F2Tunables.set_value(&"a1_aim_hold_s", 0.0)
	var vis: Array[Dictionary] = await _play(100, {"attack_a": [[20, 22]]}, {"mouse": [[0, 100, 60.0, -30.0]]})
	var aim_ticks: int = 0
	for v: Dictionary in vis:
		if String(v["upper"]).begins_with("aim"):
			aim_ticks += 1
	assert_int(aim_ticks).override_failure_message("hold 0: %d aim ticks" % aim_ticks).is_less_equal(2)
	MoveKit.drop(_hero)
	F2Tunables.set_value(&"a1_weapon_away", false)
	vis = await _play(60, {}, {"mouse": [[0, 60, 60.0, -30.0]]})
	assert_bool(String(vis[40]["upper"]).begins_with("aim@")).override_failure_message(String(vis[40]["upper"])).is_true()


func test_magic_is_empty_handed_and_has_no_holster() -> void:
	var vis: Array[Dictionary] = await _play(110, {"attack_a": [[20, 22]]}, {"mouse": [[0, 110, 60.0, -60.0]]}, "crisp", &"arcanum")
	var kinds: Array[String] = _kinds(vis)
	assert_array(kinds).override_failure_message("upper kinds %s" % str(kinds)).contains_exactly(["nat", "bolt", "magic", "nat"])
	var magic: int = 0
	for v: Dictionary in vis:
		if String(v["upper"]).begins_with("aimm@"):
			magic += 1
	assert_int(magic).is_between(14, 28)


func test_the_lean_follows_speed_jog_while_building_speed_then_the_leaned_run_with_the_same_feet() -> void:
	var vis: Array[Dictionary] = await _play(90, {"move_right": [[5, 90]]}, {}, "classic")
	var seen: Array[String] = []
	var prev_frame: int = -1
	for i: int in vis.size():
		var a: String = String(vis[i]["anim"])
		if seen.is_empty() or seen[-1] != a:
			seen.append(a)
		if a in ["run", "run_jog"]:
			var f: int = int(vis[i]["frame"])
			if prev_frame >= 0 and int(vis[i - 1]["frame"]) != f:
				assert_int(f).override_failure_message("step %d -> %d at tick %d (%s)" % [prev_frame, f, i, str(seen)]).is_equal((prev_frame + 1) % 8)
			prev_frame = f
	assert_bool(seen.has("run_jog")).override_failure_message("never jogged: %s" % str(seen)).is_true()
	assert_str(seen[-1]).is_equal("run")


func test_take_off_shows_the_stretch_drawing_first() -> void:
	var vis: Array[Dictionary] = await _play(60, {"jump": [[10, 20]]})
	var first_rise: int = -1
	for i: int in vis.size():
		if String(vis[i]["anim"]) == "rise":
			first_rise = i
			break
	assert_int(first_rise).is_greater(0)
	for k: int in 3:
		assert_int(int(vis[first_rise + k]["frame"])).override_failure_message("rise tick %d shows drawing %d" % [k, vis[first_rise + k]["frame"]]).is_equal(0)
	assert_str(String(vis[first_rise]["upper"])).is_equal("rise")


func test_a_run_that_stops_brakes_with_the_skid_drawing_then_stands() -> void:
	var vis: Array[Dictionary] = await _play(90, {"move_right": [[5, 50]]})
	var seen: Array[String] = []
	for v: Dictionary in vis:
		var a: String = String(v["anim"])
		if seen.is_empty() or seen[-1] != a:
			seen.append(a)
	assert_bool(seen.has("skid")).override_failure_message("no skid while braking: %s" % str(seen)).is_true()
	assert_str(seen[-1]).is_equal("idle")


# ------------------------------------------------------------------ the sheets
func _json(path: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(path)) as Dictionary


func _cell_image(meta: Dictionary, prefix: String, frame: String) -> Image:
	var idx: int = (meta["frame_names"] as Array).find(frame)
	assert_int(idx).override_failure_message("no drawing %s" % frame).is_greater_equal(0)
	var per_page: int = int(meta["per_page"])
	var page: int = idx / per_page
	var local: int = idx % per_page
	var cols: int = int(meta["atlas_cols"])
	var cell: Array = meta["cell"]
	var file: String = "%s.png" % prefix if page == 0 else "%s_%d.png" % [prefix, page]
	var img: Image = Image.load_from_file(ProjectSettings.globalize_path(RIG + file))
	return img.get_region(Rect2i((local % cols) * int(cell[0]), (local / cols) * int(cell[1]), int(cell[0]), int(cell[1])))


func test_the_pose_table_animations_are_in_both_sheets_with_the_tick_tables() -> void:
	var table: Dictionary = _json("res://data/anim/hero_locomotion.json")
	var up: Dictionary = _json(RIG + "upper.json")
	var legs: Dictionary = _json(RIG + "legs.json")
	for name_: String in (table["anims"] as Dictionary).keys():
		var spec: Dictionary = (table["anims"] as Dictionary)[name_]
		var holds: Array = spec["hold"]
		var ticks: int = 0
		for h: Variant in holds:
			ticks += int(h)
		var a: Dictionary = (up["animations"] as Dictionary)[name_]
		assert_int(int(a["count"])).override_failure_message("upper %s drawings" % name_).is_equal(holds.size())
		assert_int((a["tick_to_frame"] as Array).size()).override_failure_message("upper %s ticks" % name_).is_equal(ticks)
		if not bool(spec.get("upper_only", false)):
			assert_bool((legs["animations"] as Dictionary).has(name_)).override_failure_message("legs missing %s" % name_).is_true()
			assert_int(int(((legs["animations"] as Dictionary)[name_] as Dictionary)["count"])).is_equal(holds.size())
	assert_int((up["animations"] as Dictionary).keys().filter(func(k: String) -> bool: return k.begins_with("aimm@")).size()).is_equal(16)
	assert_bool((up["animations"] as Dictionary).has("aimma@15")).is_true()
	# the run keeps its 8 foot-locked drawings, and the jog the same 8
	assert_int(int(((up["animations"] as Dictionary)["run"] as Dictionary)["count"])).is_equal(8)
	assert_int(int(((up["animations"] as Dictionary)["run_jog"] as Dictionary)["count"])).is_equal(8)


func test_the_skin_reads_light_not_brown() -> void:
	var up: Dictionary = _json(RIG + "upper.json")
	var img: Image = _cell_image(up, "upper", "idle_0")
	var counts: Dictionary = {"f8f2e0": 0, "efb893": 0, "c07a62": 0, "7a3f48": 0}
	for y: int in img.get_height():
		for x: int in img.get_width():
			var c: Color = img.get_pixel(x, y)
			if c.a > 0.5 and counts.has(c.to_html(false)):
				counts[c.to_html(false)] = int(counts[c.to_html(false)]) + 1
	var light: int = int(counts["f8f2e0"]) + int(counts["efb893"])
	var dark: int = int(counts["c07a62"]) + int(counts["7a3f48"])
	assert_int(light).override_failure_message("skin pixels %s" % str(counts)).is_greater(dark)
	assert_int(int(counts["efb893"])).is_greater(int(counts["c07a62"]))


func test_the_cast_glow_is_a_thin_gold_rim_not_a_dot_grid() -> void:
	var up: Dictionary = _json(RIG + "upper.json")
	var img: Image = _cell_image(up, "upper_glow", "bolt_r@11_1")  # the glow sheet has the same drawing order
	var px: Array[Vector2i] = []
	for y: int in img.get_height():
		for x: int in img.get_width():
			var c: Color = img.get_pixel(x, y)
			if c.a > 0.5:
				assert_str(c.to_html(false)).is_equal("ffc934")  # ichor gold only
				px.append(Vector2i(x, y))
	assert_int(px.size()).override_failure_message("no hair rim pixels").is_greater(11)
	var linked: int = 0
	for p: Vector2i in px:
		var has: bool = false
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1)]:
			has = has or px.has(p + d)
		linked += 1 if has else 0
	# a rim is lines of touching pixels; the old dots were 1 pixel in 4 with no neighbour at all
	assert_float(float(linked) / float(px.size())).override_failure_message("%d of %d rim pixels touch another" % [linked, px.size()]).is_greater(0.9)


func test_the_sword_is_stowed_on_his_back_in_the_natural_drawings_and_every_pixel_is_in_the_palette() -> void:
	var up: Dictionary = _json(RIG + "upper.json")
	var pal: Array[String] = []
	var parsed: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://art/palette.json")) as Dictionary
	for e: Dictionary in (parsed["master"] as Array):
		pal.append(String(e["hex"]).trim_prefix("#").to_lower())
	for frame: String in ["idle_0", "run_3", "fall_1", "dash_0", "holster_1", "rise_0"]:
		var img: Image = _cell_image(up, "upper", frame)
		for y: int in img.get_height():
			for x: int in img.get_width():
				var c: Color = img.get_pixel(x, y)
				if c.a > 0.0:
					assert_float(c.a).is_equal(1.0)
					assert_bool(pal.has(c.to_html(false))).override_failure_message("%s: off palette %s" % [frame, c.to_html(false)]).is_true()
	# the stowed scabbard: dark pixels of the scabbard's night/dusk colours sit behind the back (left of the torso) in idle_0
	var idle: Image = _cell_image(up, "upper", "idle_0")
	var gold: int = 0
	for y: int in idle.get_height():
		for x: int in idle.get_width():
			if idle.get_pixel(x, y).to_html(false) == "ffc934" or idle.get_pixel(x, y).to_html(false) == "e08a14":
				gold += 1
	assert_int(gold).override_failure_message("no gold in the idle upper body (trim + the cross-guard)").is_greater(6)
	# main's note (23:30): the stowed sword must be READABLE: a leather scabbard (palette leather tan / brown) down his back and a white pommel
	# over the shoulder, so the natural drawing has far more leather and a white pommel pixel that the sword-out aim stance (no stowed sword) lacks
	var aim: Image = _cell_image(up, "upper", "aim@07_0")
	var leather_nat: int = _count(idle, ["9c6a42", "6b4230"])
	var leather_aim: int = _count(aim, ["9c6a42", "6b4230"])
	assert_int(leather_nat - leather_aim).override_failure_message("scabbard leather: natural %d vs aim stance %d" % [leather_nat, leather_aim]).is_greater(25)
	assert_int(_count(idle, ["f8f2e0"])).override_failure_message("no white pommel pixels").is_greater(1)


func _count(img: Image, hexes: Array[String]) -> int:
	var n: int = 0
	for y: int in img.get_height():
		for x: int in img.get_width():
			var c: Color = img.get_pixel(x, y)
			if c.a > 0.5 and hexes.has(c.to_html(false)):
				n += 1
	return n
