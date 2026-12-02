extends GdUnitTestSuite
## Run 07 lane A, A2 (the rest of the sword): hit 2 standing + running, hit 3 (heavy) standing, the air up slash, the pogo / slam (blade straight down), the aimed down-forward air hit, the parry, the dash slash.
##  - the clip data: one sword socket per drawing, sheet angles only, every version has exactly the drawings and holds of the clip it stands for, the drawings are hard alpha, on one baseline,
##  - what plays: the running version of hit 2 (full body, sword on every tick, its own arc, the speed ease, the foot slide with the stride separated from the slide), the air up version,
##    the pogo's straight-down blade at the blow, the dash slash and the parry (sword on screen),
##  - the hit tick table of the moves this session touched (read from the running game).

const FLOOR_Y: float = MoveKit.FLOOR_Y
const ACTIONS: Array[StringName] = [&"jump", &"move_right", &"move_left", &"move_up", &"move_down", &"attack_a", &"attack_b", &"dash", &"parry"]
## clip -> the clip it stands for (same drawings, same holds), "" for a base clip
const A2_CLIPS: Dictionary = {
	"sword_hit2": "", "sword_hit2_run": "sword_hit2", "sword_hit2_upfwd": "sword_hit2", "sword_hit3": "", "sword_hit3_run": "sword_hit3", "sword_air_upfwd": "sword_air", "sword_up_air": "sword_up", "sword_down": "", "sword_down_down": "sword_down",
	"sword_air_downfwd": "sword_air", "parry_ferrum": "", "dash_slash": "",
}
## clips on the ground (the lowest opaque row of every drawing is the anchor row) / in the air (the drawings float above it by up to 6 px)
const GROUND_CLIPS: Array[String] = ["sword_hit2", "sword_hit2_run", "sword_hit2_upfwd", "sword_hit3", "sword_hit3_run", "parry_ferrum", "dash_slash"]

var _hero: Hero


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false


func after_test() -> void:
	for a: StringName in ACTIONS:
		Input.action_release(a)
	if is_instance_valid(_hero):
		_hero.input.mouse_override = null
		MoveKit.drop(_hero)
	_hero = null
	HeroHud.enabled = true
	F2Tunables.end_test()


func _new_body(y_off: float = 30.0) -> void:
	Hero.body_new()
	F2Tunables.set_value(&"hero_body_new", true)
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y - y_off), "crisp")
	_hero.combat.set_slot(&"a", &"ferrum")


func _pl() -> HeroPLVisual:
	return _hero.visual as HeroPLVisual


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _id() -> String:
	return String(_hero.combat.runner.data.id) if _hero.combat.runner.running and _hero.combat.runner.data != null else ""


func _ints(v: Variant) -> Array:
	var out: Array = []
	for x: Variant in v:
		out.append(int(x))
	return out


func _clip(name: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/anim/hero_pl/%s.json" % name)) as Dictionary


func _arcs_now() -> Array[String]:
	var out: Array[String] = []
	for n: Node in get_tree().root.get_node("World/Effects").get_children():
		if String(n.name).begins_with("arc_r7_"):
			out.append(String(n.name))
	return out


func test_session_2_clip_data_sockets_versions_holds_and_form() -> void:
	var report: Array[String] = []
	for clip: String in A2_CLIPS.keys():
		var info: Dictionary = _clip(clip)
		var holds: Array = info["holds"] as Array
		var keys: Array = info["sword"] as Array
		var base: String = String(A2_CLIPS[clip])
		assert_int(keys.size()).override_failure_message("%s: %d sword sockets for %d drawings" % [clip, keys.size(), holds.size()]).is_equal(holds.size())
		for i: int in keys.size():
			var ang: float = float((keys[i] as Dictionary)["angle"])
			assert_float(fposmod(ang, 11.25)).override_failure_message("%s drawing %d angle %f is not a sheet angle" % [clip, i, ang]).is_less(0.001)
			assert_int(int((keys[i] as Dictionary)["frame"])).is_equal(i)
		if base != "":
			var binfo: Dictionary = _clip(base)
			assert_array(_ints(holds)).override_failure_message("%s holds %s are not those of %s %s" % [clip, str(holds), base, str(binfo["holds"])]).is_equal(_ints(binfo["holds"]))
		# the strip: hard alpha, one baseline row per clip (a drawing floats by `float` px in the air), the body 36 to 58 px tall
		var cw: int = int((info["cell"] as Array)[0])
		var ch: int = int((info["cell"] as Array)[1])
		var anchor_y: int = int((info["anchor"] as Array)[1])
		var img: Image = Image.load_from_file(ProjectSettings.globalize_path("res://assets/approved/hero_pl/%s.png" % clip))
		assert_int(img.get_width()).is_equal(cw * holds.size())
		assert_int(img.get_height()).is_equal(ch)
		var lows: Array[int] = []
		var heights: Array[int] = []
		for i: int in holds.size():
			var top: int = ch
			var low: int = -1
			var soft: int = 0
			for y: int in ch:
				for x: int in cw:
					var a: float = img.get_pixel(i * cw + x, y).a
					if a > 0.0 and a < 1.0:
						soft += 1
					if a > 0.5:
						top = mini(top, y)
						low = maxi(low, y)
			assert_int(soft).override_failure_message("%s drawing %d has %d translucent pixels" % [clip, i, soft]).is_equal(0)
			lows.append(low)
			heights.append(low - top + 1)
			assert_int(low - top + 1).override_failure_message("%s drawing %d is %d px tall" % [clip, i, low - top + 1]).is_between(34, 62)
		if GROUND_CLIPS.has(clip):
			for i: int in lows.size():
				assert_int(lows[i]).override_failure_message("%s drawing %d: lowest row %d, the anchor row is %d" % [clip, i, lows[i], anchor_y]).is_equal(anchor_y)
		report.append("%s %d drawings %d ticks, heights %s, lowest rows %s" % [clip, holds.size(), int(info["ticks"]), str(heights), str(lows)])
	print("R7 A2 clip data: " + " | ".join(report))


func test_attack_data_of_the_session_moves_match_the_fast_rules() -> void:
	var d: AttackData = load("res://data/attacks/ferrum_dash_slash.tres") as AttackData
	assert_int(d.startup_f).is_equal(4)   # the blow lands on tick 5, as hit 1
	assert_int(d.cancel_from_f).is_equal(d.startup_f + 3)
	assert_int(d.dash_cancel_from_f).is_equal(d.startup_f + 3)
	assert_bool(d.cancel_all).is_true()
	var sum: int = 0
	for h: int in d.body_holds:
		sum += h
	assert_int(sum).is_equal(d.total_f())
	# the pogo keeps its tick 4 contact and the clip's holds
	var p: AttackData = load("res://data/attacks/ferrum_pogo_pl.tres") as AttackData
	assert_int(p.startup_f).is_equal(3)
	var psum: int = 0
	for h: int in p.body_holds:
		psum += h
	assert_int(psum).is_equal(p.total_f())
	assert_array(_ints(p.body_holds)).is_equal(_ints(_clip("sword_down")["holds"]))
	assert_array(_ints(p.body_holds)).is_equal(_ints(_clip("sword_down_down")["holds"]))
	# hit 2 / hit 3 / up slash: the drawings' holds ARE the move's holds
	for id: String in ["ferrum_slash_2_pl", "ferrum_slash_3_pl", "ferrum_up_slash_pl"]:
		var a: AttackData = load("res://data/attacks/%s.tres" % id) as AttackData
		assert_array(_ints(a.body_holds)).override_failure_message("%s body_holds do not match its clip" % id).is_equal(_ints(_clip(String(a.body_clip))["holds"]))


## Hit 2 while running: the string is held, so hit 2 starts on hit 1's cancel frame while he still runs; it plays `sword_hit2_run` (full body, sword on every tick, its own arc), his speed is eased on the
## active frames, and the planted boot is measured with the stride separated from the slide: only between two ticks whose lowest boot is the SAME boot (it moved less than 7 px in the world) counts as slide.
func test_running_hit_2_plays_its_version_with_the_ease_arc_and_foot_slide_numbers() -> void:
	await _running_hit(&"ferrum_slash_2_pl", "sword_hit2_run", "arc_r7_sword_hit2_run", 5, false, true)


func test_running_hit_2_foot_slide_with_the_foot_lock_off_for_comparison() -> void:
	await _running_hit(&"ferrum_slash_2_pl", "sword_hit2_run", "arc_r7_sword_hit2_run", 5, false, false)


## The same numbers for the running hit 1 (A1), measured the same way (stride separated from slide), so the report has one method for both running clips.
func test_running_hit_1_foot_slide_numbers_with_the_stride_separated() -> void:
	await _running_hit(&"ferrum_slash_1_pl", "sword_hit1_run", "arc_r7_sword_hit1_run", 6, true, true)


func _running_hit(move: StringName, clip: String, arc: String, want_contact: int, tap: bool, lock: bool) -> void:
	F2Tunables.set_value(&"r7a_attack_lock", lock)
	_new_body()
	await _wait(30)
	Input.action_press(&"move_right")
	await _wait(40)
	var v0: float = _hero.velocity.x
	assert_float(v0).is_greater(200.0)
	Input.action_press(&"attack_a")
	if tap:
		await _wait(1)
		Input.action_release(&"attack_a")
	var info: Dictionary = _clip(clip)
	var cw: float = float((info["cell"] as Array)[0])
	var prev: float = NAN
	var same_boot: Array[float] = []
	var trace: Array[String] = []
	var stride_switches: int = 0
	var ticks: int = 0
	var sword_ticks: int = 0
	var active_speeds: Array[float] = []
	var ver: String = ""
	var arc_seen: bool = false
	var contact_tick: int = -1
	for t: int in 40:
		await _wait(1)
		var rn: MoveRunner = _hero.combat.runner
		if not (rn.running and rn.data.id == move):
			continue
		var st: Dictionary = _pl().debug_state()
		if st.has("ver"):
			ver = String(st["ver"])
		ticks += 1
		assert_bool(_pl().legs.visible).override_failure_message("legs layer on under %s" % clip).is_false()
		assert_str(String(_pl().sprite.animation)).is_equal(clip)
		if not _pl().sword_pose().is_empty():
			sword_ticks += 1
		if rn.in_active():
			active_speeds.append(absf(_hero.velocity.x))
			if contact_tick < 0:
				contact_tick = rn.frame + 1
		if _arcs_now().has(arc):
			arc_seen = true
		var spr: AnimatedSprite2D = _pl().sprite
		var bx: float = _planted_boot_x(spr)
		var lx: float = (cw - 1.0 - bx) if spr.flip_h else bx
		var wx: float = spr.global_position.x + spr.offset.x - cw * 0.5 + lx
		trace.append("%d:f%d lag%.0f d%.1f" % [ticks, spr.frame, _pl()._att_lag, (wx - prev) if not is_nan(prev) else 0.0])
		if not is_nan(prev):
			var dx: float = absf(wx - prev)
			if dx < 7.0:
				same_boot.append(dx)
			else:
				stride_switches += 1
		prev = wx
	Input.action_release(&"attack_a")
	Input.action_release(&"move_right")
	assert_str(ver).is_equal(clip)
	assert_int(ticks).is_greater_equal(6)
	assert_int(sword_ticks).override_failure_message("the sword was on screen %d of %d ticks" % [sword_ticks, ticks]).is_equal(ticks)
	assert_bool(arc_seen).override_failure_message("the running version's own arc (%s) never played" % arc).is_true()
	assert_int(contact_tick).is_equal(want_contact)
	var min_active: float = 9999.0
	for sp: float in active_speeds:
		min_active = minf(min_active, sp)
	assert_float(min_active).override_failure_message("run speed on the active frames %.0f of %.0f: GG 9 Nov, momentum must not stop with melee" % [min_active, v0]).is_greater_equal(v0 * 0.97)
	var worst: float = 0.0
	var mean: float = 0.0
	for s: float in same_boot:
		worst = maxf(worst, s)
		mean += s
	mean /= maxf(float(same_boot.size()), 1.0)
	print("R7 A2 running %s: version %s, blow on tick %d, speed %.0f -> %.0f px/s on the active frames, planted boot over %d ticks: SAME BOOT worst %.2f mean %.2f px per tick over %d tick pairs, %d tick pairs switch boot (stride, not counted) (foot lock %s)" % [String(move), ver, contact_tick, v0, min_active, ticks, worst, mean, same_boot.size(), stride_switches, str(lock)])
	print("R7 A2 trace %s (tick:drawing lag world-boot-step): %s" % [clip, ", ".join(trace)])


## The planted boot: the centre of the run of opaque pixels that holds the lowest row of the drawing on screen (runs are split by gaps of 3 columns or more).
func _planted_boot_x(spr: AnimatedSprite2D) -> float:
	var img: Image = spr.sprite_frames.get_frame_texture(spr.animation, spr.frame).get_image()
	var low: int = -1
	for y: int in range(img.get_height() - 1, -1, -1):
		for x: int in img.get_width():
			if img.get_pixel(x, y).a > 0.5:
				low = y
				break
		if low >= 0:
			break
	var cols: Array[int] = []
	for x: int in img.get_width():
		for y: int in range(low - 1, low + 1):
			if img.get_pixel(x, y).a > 0.5:
				cols.append(x)
				break
	# the run that holds the lowest row's first opaque column
	var lowest_x: int = -1
	for x: int in img.get_width():
		if img.get_pixel(x, low).a > 0.5:
			lowest_x = x
			break
	var lo: int = lowest_x
	var hi: int = lowest_x
	var changed: bool = true
	while changed:
		changed = false
		for c: int in cols:
			if c >= lo - 3 and c < lo:
				lo = c
				changed = true
			if c > hi and c <= hi + 3:
				hi = c
				changed = true
	return (float(lo) + float(hi)) * 0.5


## GG 9 Nov (top priority): "momentum should not stop with melee while you are attacking on the ground". Hit 3 (the heavy hit) used to plant him; now he keeps full run speed through it,
## its running version plays (`sword_hit3_run`, drawn for full speed) with its own big arc, and the blow lands on tick 10. F2 BODY > ATTACK KEEPS MOMENTUM OFF gives the plant back.
func test_hit_3_keeps_full_run_speed_and_plays_its_running_version() -> void:
	await _hit_3_run(true)


func test_hit_3_plants_him_with_attack_keeps_momentum_off() -> void:
	await _hit_3_run(false)


func _hit_3_run(keep: bool) -> void:
	F2Tunables.set_value(&"r7a_keep_momentum", keep)
	F2Tunables.set_value(R35Combat.STILL_ROW, keep)  # Run 35 C: the old ease / plant is the OFF side of R35 MELEE STILL (= v3-r34-final)
	_new_body()
	await _wait(30)
	Input.action_press(&"move_right")
	await _wait(40)
	var v0: float = _hero.velocity.x
	Input.action_press(&"attack_a")
	var min_v: float = 99999.0
	var ver: String = ""
	var arc_seen: bool = false
	var contact: int = -1
	var ticks: int = 0
	for t: int in 90:
		await _wait(1)
		var rn: MoveRunner = _hero.combat.runner
		if not (rn.running and rn.data.id == &"ferrum_slash_3_pl"):
			continue
		ticks += 1
		var st: Dictionary = _pl().debug_state()
		if st.has("ver"):
			ver = String(st["ver"])
		min_v = minf(min_v, absf(_hero.velocity.x))
		if rn.in_active() and contact < 0:
			contact = rn.frame + 1
		if _arcs_now().has("arc_r7_sword_hit3_run"):
			arc_seen = true
		if ticks >= 14:
			break
	Input.action_release(&"attack_a")
	Input.action_release(&"move_right")
	assert_int(contact).is_equal(10)
	if keep:
		assert_float(min_v).override_failure_message("hit 3 slowed him to %.0f of %.0f px/s" % [min_v, v0]).is_greater_equal(v0 * 0.97)
		assert_str(ver).is_equal("sword_hit3_run")
		assert_bool(arc_seen).is_true()
	else:
		assert_float(min_v).override_failure_message("with ATTACK KEEPS MOMENTUM off hit 3 plants him: speed %.0f of %.0f" % [min_v, v0]).is_less(v0 * 0.5)
	print("R7 A2 hit 3 running, keeps momentum %s: version %s, blow on tick %d, slowest speed %.0f of %.0f px/s" % [str(keep), ver, contact, min_v, v0])


func test_air_up_slash_plays_the_air_version_with_its_own_arc_and_tick_5() -> void:
	_new_body(300.0)
	await _wait(8)
	assert_bool(_hero.is_on_floor()).is_false()
	Input.action_press(&"move_up")
	Input.action_press(&"attack_a")
	var ver: String = ""
	var shown: String = ""
	var arc_seen: bool = false
	var contact: int = -1
	var sword_ticks: int = 0
	var ticks: int = 0
	for t: int in 24:
		await _wait(1)
		var rn: MoveRunner = _hero.combat.runner
		if not (rn.running and rn.data.id == &"ferrum_up_slash_pl"):
			continue
		ticks += 1
		var st: Dictionary = _pl().debug_state()
		if st.has("ver"):
			ver = String(st["ver"])
		shown = String(_pl().sprite.animation)
		assert_bool(_pl().legs.visible).is_false()
		if not _pl().sword_pose().is_empty():
			sword_ticks += 1
		if rn.in_active() and contact < 0:
			contact = rn.frame + 1
		if _arcs_now().has("arc_r7_sword_up_air"):
			arc_seen = true
	Input.action_release(&"attack_a")
	Input.action_release(&"move_up")
	assert_str(ver).is_equal("sword_up_air")
	assert_str(shown).is_equal("sword_up_air")
	assert_bool(arc_seen).override_failure_message("arc_r7_sword_up_air never played").is_true()
	assert_int(contact).is_equal(5)
	assert_int(sword_ticks).is_equal(ticks)
	print("R7 A2 air up slash: version %s, blow on tick %d, %d ticks, sword on every tick" % [ver, contact, ticks])


func test_the_pogo_shows_the_blade_straight_down_at_the_blow() -> void:
	_new_body(300.0)
	await _wait(8)
	assert_bool(_hero.is_on_floor()).is_false()
	Input.action_press(&"move_down")
	Input.action_press(&"attack_a")
	var contact: int = -1
	var angle_at_blow: float = -1.0
	var seen_anim: String = ""
	var sword_ticks: int = 0
	var ticks: int = 0
	for t: int in 20:
		await _wait(1)
		var rn: MoveRunner = _hero.combat.runner
		if not (rn.running and rn.data.id == &"ferrum_pogo_pl"):
			continue
		ticks += 1
		seen_anim = String(_pl().sprite.animation)
		assert_bool(_pl().legs.visible).is_false()
		var pose: Dictionary = _pl().sword_pose()
		if not pose.is_empty():
			sword_ticks += 1
		if rn.in_active() and contact < 0:
			contact = rn.frame + 1
			angle_at_blow = float(pose.get("angle", -1.0))
	Input.action_release(&"attack_a")
	Input.action_release(&"move_down")
	assert_str(seen_anim).is_equal("sword_down_down")
	assert_int(contact).is_equal(4)
	assert_float(angle_at_blow).override_failure_message("the blade is at %.1f degrees on the blow, want 90 (straight down)" % angle_at_blow).is_equal(90.0)
	assert_int(sword_ticks).is_equal(ticks)
	print("R7 A2 pogo: blow on tick %d, blade %.0f degrees, %d ticks, sword on every tick" % [contact, angle_at_blow, ticks])


func test_the_aimed_down_forward_air_hit_shows_its_own_drawings_and_arc() -> void:
	_new_body(300.0)
	await _wait(8)
	var chest: Vector2 = _hero.global_position + Vector2(0.0, -28.0)
	_hero.input.mouse_override = chest + Vector2(cos(deg_to_rad(-45.0)) * float(_hero.facing), -sin(deg_to_rad(-45.0))) * 120.0
	Input.action_press(&"attack_a")
	var ticks: int = 0
	var arc_seen: bool = false
	var contact: int = -1
	var sword_ticks: int = 0
	for t: int in 18:
		await _wait(1)
		var rn: MoveRunner = _hero.combat.runner
		if not (rn.running and rn.data.id == &"ferrum_air_slash_pl"):
			continue
		if String(_pl().sprite.animation) != "sword_air_downfwd":
			break   # the held press started the next hit (not aimed any more): the first one is over
		ticks += 1
		if not _pl().sword_pose().is_empty():
			sword_ticks += 1
		if _arcs_now().has("arc_r7_sword_air_downfwd"):
			arc_seen = true
		if rn.in_active() and contact < 0:
			contact = rn.frame + 1
	Input.action_release(&"attack_a")
	assert_int(ticks).override_failure_message("the aimed down-forward drawings played %d ticks" % ticks).is_greater_equal(12)
	assert_bool(arc_seen).is_true()
	assert_int(contact).is_equal(6)
	assert_int(sword_ticks).is_equal(ticks)
	print("R7 A2 aimed air down-forward: sword_air_downfwd %d ticks, blow on tick %d, its own arc, sword on every tick" % [ticks, contact])


func test_the_dash_slash_lands_on_tick_5_and_cancels_from_contact_plus_3() -> void:
	_new_body()
	await _wait(30)
	Input.action_press(&"dash")
	await _wait(2)
	Input.action_release(&"dash")
	Input.action_press(&"attack_a")
	await _wait(1)
	Input.action_release(&"attack_a")
	var contact: int = -1
	var active: int = 0
	var seen: String = ""
	var sword_ticks: int = 0
	var ticks: int = 0
	for t: int in 30:
		var rn: MoveRunner = _hero.combat.runner
		if rn.running and rn.data.id == &"ferrum_dash_slash":
			ticks += 1
			seen = String(_pl().sprite.animation)
			if not _pl().sword_pose().is_empty():
				sword_ticks += 1
			if rn.in_active():
				if contact < 0:
					contact = rn.frame + 1
				active += 1
		await _wait(1)
	assert_str(seen).override_failure_message("the dash slash never played (last move %s)" % _id()).is_equal("dash_slash")
	assert_int(contact).is_equal(5)
	assert_int(active).is_equal(4)
	assert_int(sword_ticks).is_equal(ticks)
	print("R7 A2 dash slash: blow on tick %d, active %d ticks, cancel from tick %d, %d ticks played, sword on every tick" % [contact, active, (load("res://data/attacks/ferrum_dash_slash.tres") as AttackData).cancel_from_f + 1, ticks])


## Run 07 A (session 3): the arc of every sword hit is drawn BEHIND his body, so the thick arc never covers his chest (GG 9 Nov note "the arc covers part of his chest on hit 2").
## Absolute draw order = the z_index sum up the tree (z_as_relative); the arc sprite must be lower than the body sprite on every tick of the swing, standing and running.
func test_the_hit_2_arc_is_drawn_behind_his_body_standing_and_running() -> void:
	for running: bool in [false, true]:
		_new_body()
		await _wait(30)
		if running:
			Input.action_press(&"move_right")
			await _wait(40)
		Input.action_press(&"attack_a")  # held: hit 1, hit 2 and hit 3 all swing
		var checked: int = 0
		var worst_arc: int = -999
		for t: int in 50:
			await _wait(1)
			for n: Node in get_tree().root.get_node("World/Effects").get_children():
				if String(n.name).begins_with("arc_r7_") and n is CanvasItem:
					checked += 1
					worst_arc = maxi(worst_arc, _abs_z(n as CanvasItem))
		Input.action_release(&"attack_a")
		Input.action_release(&"move_right")
		assert_int(checked).override_failure_message("no arc sprite seen (running %s)" % str(running)).is_greater(0)
		assert_int(worst_arc).override_failure_message("an arc sprite at z %d is not behind the body (z %d), running %s" % [worst_arc, _abs_z(_pl().sprite), str(running)]).is_less(_abs_z(_pl().sprite))
		print("R7 A3 arc z: running %s, %d arc sprite-ticks seen, highest arc z %d, body z %d" % [str(running), checked, worst_arc, _abs_z(_pl().sprite)])
		MoveKit.drop(_hero)
		_hero = null


func _abs_z(ci: CanvasItem) -> int:
	var z: int = 0
	var n: Node = ci
	while n != null:
		if n is CanvasItem:
			var c: CanvasItem = n as CanvasItem
			z += c.z_index
			if not c.z_as_relative:
				break
		n = n.get_parent()
	return z


func test_the_parry_draws_the_sword_on_its_new_drawings() -> void:
	_new_body()
	await _wait(30)
	Input.action_press(&"parry")
	var seen: String = ""
	var drawings: Dictionary = {}
	var sword_ticks: int = 0
	var ticks: int = 0
	for t: int in 14:
		await _wait(1)
		var rn: MoveRunner = _hero.combat.runner
		if not (rn.running and (rn.data.id == &"ferrum_parry" or rn.data.id == &"ferrum_parry_catch")):
			continue
		ticks += 1
		seen = String(_pl().sprite.animation)
		drawings[_pl().sprite.frame] = true
		assert_bool(_pl().legs.visible).is_false()
		if not _pl().sword_pose().is_empty():
			sword_ticks += 1
	Input.action_release(&"parry")
	assert_str(seen).is_equal("parry_ferrum_r11")  # Run 11 A6: the new guard drawings
	assert_int(sword_ticks).is_equal(ticks)
	assert_int(drawings.size()).is_greater_equal(3)
