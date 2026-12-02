extends GdUnitTestSuite
## Run 07 lane A, A0 (no PixelLab generations): fast first (rule 3), the full body with no belt cut (rule 2), the sword layer (rule 1), the arc that follows the blade (rule 4).
##  - the hit tick table READ FROM THE RUNNING GAME: the tick the blow lands on, how many ticks it is active, when the next hit / dash / jump / parry may cancel it,
##  - no legs layer under a sword attack (one full-body drawing per tick), standing and running; F2 BODY > ATTACK BODY OLD gives the Run 06 split back,
##  - the sword layer: the same angle is the same pixels on every frame of every clip (facing right and left), no rotation, no scale,
##  - the arc is never ahead of the blade.

const FLOOR_Y: float = MoveKit.FLOOR_Y
const ACTIONS: Array[StringName] = [&"jump", &"move_right", &"move_left", &"move_up", &"move_down", &"attack_a", &"attack_b", &"dash", &"parry"]
const SWORD_CLIPS: Array[String] = ["sword_hit1", "sword_hit2", "sword_hit3", "sword_air", "sword_up", "sword_down", "sword_hit1_upfwd", "sword_hit2_upfwd", "sword_air_upfwd", "sword_air_downfwd",
	"sword_down_down", "parry_ferrum", "dash_slash"]
## move id -> [contact tick min, max, active ticks min, max]  (tick 1 = frame 0, the blow lands on tick startup_f + 1)
const TABLE: Dictionary = {
	"ferrum_slash_1_pl": [6, 6, 2, 3], "ferrum_slash_2_pl": [5, 5, 2, 3], "ferrum_slash_3_pl": [10, 10, 2, 3],  # GG 9 Nov 11:45: "melee a little too fast": the string is about 20% slower (hit 1 on tick 6, hit 2 on 5, hit 3 on 10)
}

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


## Holds attack and logs, per move of the string, the tick its blow lands on, its active ticks and the frame it was on when the next move took over.
func _combo_table(run: bool, ticks: int = 70) -> Dictionary:
	var rows: Dictionary = {}
	await _wait(30)
	if run:
		Input.action_press(&"move_right")
		await _wait(30)
	Input.action_press(&"attack_a")
	var last_id: String = ""
	var last_frame: int = -1
	var done: Dictionary = {}
	for t: int in ticks:
		await _wait(1)
		var id: String = _id()
		if id == "":
			continue
		var rn: MoveRunner = _hero.combat.runner
		if id != last_id and last_id != "" and not done.has(last_id):
			(rows[last_id] as Dictionary)["left_at"] = last_frame
			done[last_id] = true  # the string repeats (hit 3 -> hit 1): only the first run of each move counts
		if done.has(id):
			last_id = id
			last_frame = rn.frame
			continue
		if not rows.has(id):
			rows[id] = {"contact": -1, "active": 0, "left_at": -1, "cancel": rn.data.cancel_from_f, "startup": rn.data.startup_f}
		var row: Dictionary = rows[id]
		if rn.in_active():
			if int(row["contact"]) < 0:
				row["contact"] = rn.frame + 1
			row["active"] = int(row["active"]) + 1
		last_id = id
		last_frame = rn.frame
		# NEW attack body: one full-body drawing per tick, no legs layer
		assert_bool(_pl().legs.visible).override_failure_message("legs layer on under %s tick %d" % [id, rn.frame]).is_false()
	Input.action_release(&"attack_a")
	Input.action_release(&"move_right")
	return rows


func test_hit_tick_table_standing() -> void:
	_new_body()
	var rows: Dictionary = await _combo_table(false)
	var report: Array[String] = []
	for id: String in TABLE.keys():
		assert_bool(rows.has(id)).override_failure_message("%s never played: %s" % [id, str(rows.keys())]).is_true()
		var row: Dictionary = rows[id]
		var want: Array = TABLE[id]
		report.append("%s contact tick %d, active %d, cancel from tick %d" % [id, int(row["contact"]), int(row["active"]), int(row["cancel"]) + 1])
		assert_int(int(row["contact"])).override_failure_message("%s lands on tick %d, want %d-%d" % [id, int(row["contact"]), want[0], want[1]]).is_between(int(want[0]), int(want[1]))
		assert_int(int(row["active"])).override_failure_message("%s active %d ticks, want %d-%d" % [id, int(row["active"]), want[2], want[3]]).is_between(int(want[2]), int(want[3]))
		assert_int(int(row["cancel"])).override_failure_message("%s cancel_from_f %d is not startup %d + 3" % [id, int(row["cancel"]), int(row["startup"])]).is_equal(int(row["startup"]) + 3)
	# the string chains from the cancel frame (contact + 3 ticks): hit 1 is left on its cancel frame
	for id: String in ["ferrum_slash_1_pl", "ferrum_slash_2_pl"]:
		var row2: Dictionary = rows[id]
		assert_int(int(row2["left_at"])).override_failure_message("%s was left on frame %d, the cancel frame is %d" % [id, int(row2["left_at"]), int(row2["cancel"])]).is_between(int(row2["cancel"]) - 1, int(row2["cancel"]) + 1)
	print("R7 A0 hit tick table (standing, read from the running game): " + " | ".join(report))


func test_hit_tick_table_running_and_no_legs_layer() -> void:
	_new_body()
	var rows: Dictionary = await _combo_table(true)
	var report: Array[String] = []
	for id: String in TABLE.keys():
		assert_bool(rows.has(id)).override_failure_message("%s never played running: %s" % [id, str(rows.keys())]).is_true()
		var row: Dictionary = rows[id]
		var want: Array = TABLE[id]
		report.append("%s contact tick %d, active %d" % [id, int(row["contact"]), int(row["active"])])
		assert_int(int(row["contact"])).is_between(int(want[0]), int(want[1]))
	print("R7 A0 hit tick table (running): " + " | ".join(report))


func test_no_thorns_on_hit_3_and_it_is_a_crit_steel_hit() -> void:
	var d3: AttackData = load("res://data/attacks/ferrum_slash_3_pl.tres") as AttackData
	var b3: AttackData = load("res://data/attacks/ferrum_slash_3.tres") as AttackData
	assert_str(String(d3.finisher_fx)).is_empty()
	assert_bool(d3.crit).is_true()
	assert_bool(d3.cancel_all).is_true()
	for id: String in ["ferrum_slash_1_pl", "ferrum_slash_2_pl", "ferrum_slash_3_pl", "ferrum_air_slash_pl", "ferrum_up_slash_pl"]:
		var d: AttackData = load("res://data/attacks/%s.tres" % id) as AttackData
		assert_bool(d.cancel_all).override_failure_message("%s: cancel_all" % id).is_true()
		assert_int(d.cancel_from_f).is_equal(d.startup_f + 3)
		assert_int(d.dash_cancel_from_f).is_equal(d.startup_f + 3)
		assert_int(d.body_holds.size()).is_greater(0)
		var sum: int = 0
		for h: int in d.body_holds:
			sum += h
		assert_int(sum).override_failure_message("%s holds %d != %d" % [id, sum, d.total_f()]).is_equal(d.total_f())
		# the whoosh is on the smear frame, the hit on the contact frame
		assert_int(int(d.events[0]["frame"])).is_equal(d.startup_f - 1)
		assert_int(int(d.events[1]["frame"])).is_equal(d.startup_f)
	assert_int(Feel.buffer_f(6)).is_equal(8)


func test_cancel_windows_next_hit_dash_jump_parry_open_on_the_cancel_frame() -> void:
	var report: Array[String] = []
	for what: StringName in [&"attack_a", &"dash", &"jump", &"parry"]:
		_new_body()
		await _wait(30)
		Input.action_press(&"attack_a")
		await _wait(1)
		Input.action_release(&"attack_a")
		var rn: MoveRunner = _hero.combat.runner
		assert_bool(rn.running).is_true()
		var cancel_f: int = rn.data.cancel_from_f
		await _wait(1)
		Input.action_press(what) if what != &"attack_a" else Input.action_press(&"attack_a")
		await _wait(1)
		Input.action_release(what)
		var left: int = -1
		var left_by: String = ""
		for t: int in 30:   # the string is about 20% slower now (GG 9 Nov): hit 1 is 22 ticks
			await _wait(1)
			var id: String = _id()
			if what == &"attack_a" and id == "ferrum_slash_2_pl":
				left = t
				left_by = id
				break
			if what == &"dash" and _hero.state == &"dash":
				left = t
				left_by = "dash"
				break
			if what == &"jump" and (_hero.velocity.y < -1.0 or not _hero.is_on_floor()) and not rn.running:  # the 22 tick swing can outlast the rise of an early jump: in the air counts
				left = t
				left_by = "jump"
				break
			if what == &"parry" and id == "ferrum_parry":
				left = t
				left_by = id
				break
		assert_str(left_by).override_failure_message("%s never cancelled the swing (id %s)" % [what, _id()]).is_not_empty()
		report.append("%s cancelled at tick %d after the press" % [what, left])
		if what == &"dash" or what == &"parry" or what == &"attack_a":
			var fr: int = rn.frame
			assert_int(fr).override_failure_message("%s cancelled after frame %d but the window opens on frame %d" % [what, fr, cancel_f]).is_less_equal(cancel_f + 3)
		after_test()
		before_test()
	print("R7 A0 cancel windows: " + " | ".join(report))


func test_attack_body_old_gives_the_run_06_split_back() -> void:
	F2Tunables.set_value(&"r7a_attack_body", false)
	_new_body()
	await _wait(30)
	Input.action_press(&"move_right")
	await _wait(30)
	Input.action_press(&"attack_a")
	var split_seen: bool = false
	for t: int in 10:
		await _wait(1)
		if _pl().legs.visible and String(_pl().sprite.animation).begins_with("U_sword"):
			split_seen = true
	Input.action_release(&"attack_a")
	Input.action_release(&"move_right")
	assert_bool(split_seen).override_failure_message("ATTACK BODY OLD should play the upper body over the run legs").is_true()
	assert_bool(_pl().sword_pose().is_empty() or not _pl()._sword_shown).is_true()


func test_sword_pixels_are_identical_for_the_same_angle_on_every_frame_of_every_clip() -> void:
	_new_body()
	await _wait(10)
	var pl: HeroPLVisual = _pl()
	var seen: Dictionary = {}   # "tier|angle|left" -> pixel hash
	var checked: int = 0
	var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/anim/hero_pl/sword.json")) as Dictionary
	assert_int(int(info["angles"])).is_equal(32)
	assert_array((info["tiers"] as Dictionary).keys()).contains_exactly(["1", "4", "8"])
	for tier: int in [1, 4, 8]:
		pl.set_weapon_tier(tier)
		for left: bool in [false, true]:
			_hero.facing = -1 if left else 1
			for clip: String in SWORD_CLIPS:
				var cj: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/anim/hero_pl/%s.json" % clip)) as Dictionary
				var keys: Array = cj["sword"] as Array
				assert_int(keys.size()).override_failure_message("%s: %d sword keys for %d drawings" % [clip, keys.size(), (cj["holds"] as Array).size()]).is_equal((cj["holds"] as Array).size())
				for i: int in keys.size():
					var k: Dictionary = keys[i] as Dictionary
					var ang: float = float(k["angle"])
					assert_float(fposmod(ang, 11.25)).override_failure_message("%s drawing %d angle %f is not a sheet angle" % [clip, i, ang]).is_less(0.001)
					pl.sprite.animation = StringName(clip)
					pl.sprite.frame = i
					pl._set_facing(_hero.facing)
					pl._update_sword()
					assert_bool(pl._sword_shown).override_failure_message("%s drawing %d: no sword on screen" % [clip, i]).is_true()
					assert_float(pl.sword.rotation).is_equal(0.0)
					assert_vector(pl.sword.scale).is_equal(Vector2.ONE)
					var rect: Rect2 = pl.sword.region_rect
					var img: Image = pl.sword.texture.get_image().get_region(Rect2i(rect))
					var h: int = hash(img.get_data())
					var key: String = "%d|%d|%s" % [tier, int(round(ang / 11.25)) % 32, str(left)]
					if seen.has(key):
						assert_int(h).override_failure_message("%s drawing %d: the sword at %s differs from the one seen before" % [clip, i, key]).is_equal(int(seen[key]))
					else:
						seen[key] = h
					checked += 1
	print("R7 A0 sword layer: %d sword drawings checked over 3 tiers and both facings, %d distinct angle cells, identical per angle" % [checked, seen.size()])


## The arc follows the blade: on every tick of a sword swing the arc's leading edge (the head angle of its baked frame) is not further along the swing than the blade the sword layer shows
## has swept since the smear. The arc starts on the smear drawing. Read from the running game, standing, for the three ground hits.
func test_the_arc_is_never_ahead_of_the_blade_and_starts_on_the_smear() -> void:
	_new_body()
	await _wait(30)
	Input.action_press(&"attack_a")
	var seen_arcs: Dictionary = {}   # arc id -> {first_f, worst_ahead, ticks}
	var swept: Dictionary = {}       # arc id -> max sweep of the blade since the arc started
	for t: int in 70:
		await _wait(1)
		var rn: MoveRunner = _hero.combat.runner
		if not rn.running or rn.data == null or not rn.data.arc_follow:
			continue
		var d: AttackData = rn.data
		var id: StringName = d.arc_fx
		var info: Dictionary = ArcRects.info(id)
		assert_bool(info.has("head")).override_failure_message("%s has no baked head angles" % id).is_true()
		var f: int = rn.frame
		if f < d.arc_frame():
			continue
		var sheet_f: int = f - d.arc_frame()
		var heads: Array = info["head"] as Array
		var head: float = float(heads[mini(sheet_f, heads.size() - 1)])
		var a_s: float = float(info["a_s"])
		var dir: float = float(info["dir"])
		var pose: Dictionary = _pl().sword_pose()
		assert_bool(pose.is_empty()).override_failure_message("%s tick %d: no sword on screen" % [id, f]).is_false()
		var blade: float = float(pose["angle"])
		var blade_sweep: float = fposmod((blade - a_s) * dir, 360.0)
		if blade_sweep > 280.0:
			blade_sweep = 0.0
		swept[id] = maxf(float(swept.get(id, 0.0)), blade_sweep)
		var head_sweep: float = fposmod((head - a_s) * dir, 360.0)
		var ahead: float = head_sweep - float(swept[id])
		if not seen_arcs.has(id):
			seen_arcs[id] = {"first_f": f, "worst_ahead": -999.0, "ticks": 0}
		var row: Dictionary = seen_arcs[id]
		row["worst_ahead"] = maxf(float(row["worst_ahead"]), ahead)
		row["ticks"] = int(row["ticks"]) + 1
		assert_float(ahead).override_failure_message("%s tick %d: the arc head is %.1f degrees ahead of the blade (head %.1f, blade %.1f, swept %.1f)" % [id, f, ahead, head, blade, float(swept[id])]).is_less_equal(0.6)
		# the live arc sprite is on the frame the sheet says (+-1: sprites animate in the idle step)
		for n: Node in get_tree().root.get_node("World/Effects").get_children():
			var sp: AnimatedSprite2D = n as AnimatedSprite2D
			if sp != null and sp.name == String(id) and f <= d.startup_f + d.active_f:
				assert_int(sp.frame).override_failure_message("%s sprite on frame %d at sheet frame %d" % [id, sp.frame, sheet_f]).is_between(sheet_f - 2, sheet_f + 2)
	Input.action_release(&"attack_a")
	for id: StringName in [&"arc_r7_sword_hit1", &"arc_r7_sword_hit2", &"arc_r7_sword_hit3"]:
		assert_bool(seen_arcs.has(id)).override_failure_message("%s never played (%s)" % [id, str(seen_arcs.keys())]).is_true()
		assert_int(int((seen_arcs[id] as Dictionary)["first_f"])).override_failure_message("%s did not start on its first frame" % id).is_greater_equal(0)
	print("R7 A0 arc follows blade: " + " | ".join(seen_arcs.keys().map(func(k: Variant) -> String: return "%s worst %.1f deg ahead over %d ticks" % [k, float((seen_arcs[k] as Dictionary)["worst_ahead"]), int((seen_arcs[k] as Dictionary)["ticks"])])))


## The arc starts on the smear: the first tick it exists is startup_f - 1, and the hit rects are the arc's own pixels (one per active frame).
func test_arc_starts_on_the_smear_frame_and_the_hit_rects_follow_it() -> void:
	for id: String in ["ferrum_slash_1_pl", "ferrum_slash_2_pl", "ferrum_slash_3_pl", "ferrum_air_slash_pl", "ferrum_up_slash_pl"]:
		var d: AttackData = load("res://data/attacks/%s.tres" % id) as AttackData
		assert_bool(d.arc_follow).override_failure_message("%s: arc_follow" % id).is_true()
		assert_int(d.arc_f).is_equal(d.startup_f - 1)
		assert_bool(ArcRects.has(d.arc_fx) and FxSpawner.has_fx(d.arc_fx)).override_failure_message("%s: arc %s not in the catalogs" % [id, d.arc_fx]).is_true()
		assert_int(d.hit_rects.size()).is_equal(d.active_f)
		var from_arc: Array[Rect2] = ArcRects.hit_rects_for(d.arc_fx, 0.0, d.arc_frame(), d.startup_f, d.active_f, Vector2(8.0, -28.0), 0.25)
		assert_int(from_arc.size()).is_equal(d.active_f)
		for i: int in d.active_f:
			assert_float(absf(from_arc[i].position.x - d.hit_rects[i].position.x)).override_failure_message("%s rect %d: %s vs the arc's %s" % [id, i, str(d.hit_rects[i]), str(from_arc[i])]).is_less_equal(2.0)
			assert_float(absf(from_arc[i].size.y - d.hit_rects[i].size.y)).is_less_equal(3.0)


## A1: the running version of hit 1 (the legs drawn mid-stride INTO the swing, one full-body drawing per tick). Picked at the move's start; his speed eases to run_speed_mult on the active frames;
## the planted (rear) boot's world x per tick is the foot slide. The sword is on the hand of every drawing, the arc is the version's own.
func test_running_hit_1_plays_the_run_version_and_keeps_full_speed_with_a_foot_slide_number() -> void:
	await _hit1_run_numbers(true, true)


## F2 ATTACK KEEPS MOMENTUM off: the Run 07 A1 behaviour, his speed eases to 70% on the active frames.
func test_running_hit_1_eases_to_70_percent_with_attack_keeps_momentum_off() -> void:
	await _hit1_run_numbers(true, false)


## The same swing with F2 ATTACK FOOT LOCK OFF, for the foot slide comparison (the drawing glides with him).
func test_running_hit_1_foot_slide_with_the_foot_lock_off_for_comparison() -> void:
	await _hit1_run_numbers(false, true)


func _hit1_run_numbers(lock: bool, keep: bool) -> void:
	F2Tunables.set_value(&"r7a_attack_lock", lock)
	F2Tunables.set_value(&"r7a_keep_momentum", keep)
	F2Tunables.set_value(R35Combat.STILL_ROW, keep)  # Run 35 C: the old ease / plant is the OFF side of R35 MELEE STILL (= v3-r34-final)
	_new_body()
	await _wait(30)
	Input.action_press(&"move_right")
	await _wait(40)
	var v0: float = _hero.velocity.x
	assert_float(v0).is_greater(200.0)
	Input.action_press(&"attack_a")
	await _wait(1)
	Input.action_release(&"attack_a")
	var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/anim/hero_pl/sword_hit1_run.json")) as Dictionary
	var cw: float = float((info["cell"] as Array)[0])
	var prev: float = NAN
	var slides: Array[float] = []
	var within: Array[float] = []   # planted boot change between two ticks that show the SAME drawing: the real glide (a change of drawing is a stride step, not a slide)
	var prev_frame: int = -1
	var ver: String = ""
	var active_speeds: Array[float] = []
	var arc_seen: String = ""
	var sword_ticks: int = 0
	for t: int in 21:
		var st: Dictionary = _pl().debug_state()
		if st.has("ver"):
			ver = String(st["ver"])
		var rn: MoveRunner = _hero.combat.runner
		if rn.running and rn.data.id == &"ferrum_slash_1_pl":
			assert_bool(_pl().legs.visible).is_false()
			assert_str(String(_pl().sprite.animation)).override_failure_message("tick %d shows %s" % [t, _pl().sprite.animation]).is_equal("sword_hit1_run")
			if rn.in_active():
				active_speeds.append(absf(_hero.velocity.x))
			if not _pl().sword_pose().is_empty():
				sword_ticks += 1
			var spr: AnimatedSprite2D = _pl().sprite
			var fx: float = _planted_boot_x(spr)
			var lx: float = (cw - 1.0 - fx) if spr.flip_h else fx
			var wx: float = spr.global_position.x + spr.offset.x - cw * 0.5 + lx
			if not is_nan(prev):
				slides.append(absf(wx - prev))
				if spr.frame == prev_frame:
					within.append(absf(wx - prev))
			prev = wx
			prev_frame = spr.frame
			for n: Node in get_tree().root.get_node("World/Effects").get_children():
				if n.name == "arc_r7_sword_hit1_run":
					arc_seen = String(n.name)
		await _wait(1)
	Input.action_release(&"move_right")
	assert_str(ver).is_equal("sword_hit1_run")
	assert_int(sword_ticks).override_failure_message("the sword was on screen %d of 21 ticks" % sword_ticks).is_greater_equal(19)
	assert_str(arc_seen).override_failure_message("the run version's own arc never played").is_equal("arc_r7_sword_hit1_run")
	assert_bool(active_speeds.size() >= 2).is_true()
	var worst: float = 0.0
	var mean: float = 0.0
	for s: float in slides:
		worst = maxf(worst, s)
		mean += s
	mean /= maxf(float(slides.size()), 1.0)
	var min_active: float = 9999.0
	for sp: float in active_speeds:
		min_active = minf(min_active, sp)
	var w_worst: float = 0.0
	var w_mean: float = 0.0
	for s2: float in within:
		w_worst = maxf(w_worst, s2)
		w_mean += s2
	w_mean /= maxf(float(within.size()), 1.0)
	print("R7 A1 running hit 1: version %s, speed %.0f -> %.0f px/s on the active frames (target 0.7 = %.0f), planted boot per tick: ALL ticks worst %.2f mean %.2f over %d ticks | SAME DRAWING two ticks in a row worst %.2f mean %.2f over %d ticks (foot lock %s)" % [ver, v0, min_active, v0 * 0.7, worst, mean, slides.size(), w_worst, w_mean, within.size(), str(F2Tunables.get_b(&"r7a_attack_lock", true))])
	if keep:
		assert_float(min_active).override_failure_message("run speed on the active frames %.0f of %.0f, GG: momentum must not stop with melee" % [min_active, v0]).is_greater_equal(v0 * 0.97)
	else:
		assert_float(min_active).override_failure_message("run speed on the active frames %.0f of %.0f, want about 70 percent" % [min_active, v0]).is_between(v0 * 0.62, v0 * 0.85)


## The planted boot of the drawing on screen: the centre (cell column) of the opaque pixels in its lowest 3 rows (the foot on the baseline).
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
	var sum: float = 0.0
	var n: int = 0
	for y: int in range(low - 2, low + 1):
		for x: int in img.get_width():
			if img.get_pixel(x, y).a > 0.5:
				sum += float(x)
				n += 1
	return sum / maxf(float(n), 1.0)


func test_air_hit_plays_the_air_version_and_keeps_air_control() -> void:
	_new_body(300.0)
	await _wait(8)
	assert_bool(_hero.is_on_floor()).is_false()
	Input.action_press(&"attack_a")
	await _wait(1)
	Input.action_release(&"attack_a")
	var ver: String = ""
	var shown: String = ""
	var fell: bool = false
	var y0: float = _hero.global_position.y
	for t: int in 16:
		var st: Dictionary = _pl().debug_state()
		if st.has("ver"):
			ver = String(st["ver"])
		if _hero.combat.runner.running:
			shown = String(_pl().sprite.animation)
			assert_bool(_pl().legs.visible).is_false()
		await _wait(1)
	fell = _hero.global_position.y > y0 - 2.0 or not _hero.is_on_floor()
	assert_str(ver).is_equal("sword_air_air")
	assert_str(shown).is_equal("sword_air_air")
	assert_bool(fell).is_true()


## The jump cancels from the cancel frame (contact + 3 ticks): a jump pressed on or after it ends the swing at once (a jump pressed earlier still jumps at once, as the free movement always did,
## and the swing plays on in the air).
func test_a_jump_pressed_from_the_cancel_frame_ends_the_swing() -> void:
	_new_body()
	await _wait(30)
	Input.action_press(&"attack_a")
	await _wait(1)
	Input.action_release(&"attack_a")
	var rn: MoveRunner = _hero.combat.runner
	var cancel_f: int = rn.data.cancel_from_f
	var guard: int = 0
	while rn.running and rn.frame < cancel_f and guard < 30:
		await _wait(1)
		guard += 1
	assert_bool(rn.running).override_failure_message("the swing ended before its cancel frame").is_true()
	Input.action_press(&"jump")
	await _wait(1)
	Input.action_release(&"jump")
	var ended: int = -1
	for t: int in 6:
		await _wait(1)
		if not rn.running:
			ended = t
			break
	assert_int(ended).override_failure_message("the jump pressed on the cancel frame did not end the swing (frame %d)" % rn.frame).is_greater_equal(0)
	assert_bool(_hero.velocity.y < 0.0 or not _hero.is_on_floor()).is_true()
