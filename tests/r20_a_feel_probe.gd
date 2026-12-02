extends RefCounted
## Run 20 lane A: the input-to-response probe (docs/design/FEEL_AUDIT.md). Drives the real hero on a MoveKit floor with real
## Input.action_press calls (the same path the keyboard takes: InputSampler samples them in the hero's tick) and reads, after
## every physics frame, the hero's state, speed, the drawing on screen and the combat runner. Each scenario returns
## {name, press_f, resp_f (ticks from the first tick that could see the press to the first visible change; 0 = the same tick),
## swallowed (true when nothing happened within the scenario), note}. run_all() writes the whole table as JSON.
##
## Tick convention: the press is made between frames; the next physics frame is "tick 0" (the hero's first chance to read it).
## A response on tick 0 is the best possible: one frame of input latency at 60 Hz.

const FLOOR_Y: float = MoveKit.FLOOR_Y
const WAIT_MAX: int = 40

var tree: SceneTree
var hero: Hero
var rows: Array[Dictionary] = []


func _init(t: SceneTree) -> void:
	tree = t


func _snap() -> Dictionary:
	var spr: AnimatedSprite2D = hero.get_node_or_null(^"Sprite") as AnimatedSprite2D
	var r: Dictionary = {
		"state": String(hero.state), "vx": hero.velocity.x, "vy": hero.velocity.y, "floor": hero.is_on_floor(),
		"facing": hero.facing, "anim": String(spr.animation) if spr != null else "", "fr": spr.frame if spr != null else -1,
		"busy": hero.combat.runner.running, "move": String(hero.combat.runner.data.id) if hero.combat.runner.running and hero.combat.runner.data != null else "",
		"mf": hero.combat.runner.frame, "hit_on": hero.combat.hitbox.active, "gp": String(hero.grapple.phase),
		"shots": hero.combat.shots, "dj": hero.double_jumps_total, "x": hero.global_position.x, "y": hero.global_position.y,
		"hs": hero.hitstop_f, "inv": hero.invulnerable,
	}
	return r


var dj: bool = true  ## the next setup() gives him the double jump (the buffer and coyote scenarios switch it off)


func setup(pos: Vector2 = Vector2(0, FLOOR_Y), ledge: bool = false, weapon: StringName = &"ferrum") -> void:
	release_all()
	if is_instance_valid(hero):
		MoveKit.drop(hero)
	Hero.body_new()
	F2Tunables.set_value(&"hero_body_new", true)  # the PixelLab body GG plays (headless suites default to the rig)
	hero = MoveKit.arena(tree, pos, "crisp", ledge)
	hero.has_double_jump = dj
	hero.relics.set_on(&"line", true)
	await frames(4)
	hero.combat.set_slot(&"a", weapon)
	hero.combat.set_option(&"infinite_mana", true)
	await frames(4)
	rows.clear()


func teardown() -> void:
	release_all()
	if is_instance_valid(hero):
		MoveKit.drop(hero)
	hero = null


func release_all() -> void:
	for a: StringName in InputSampler.ACTIONS:
		Input.action_release(a)


## Advance n frames; a snapshot after each is appended to rows.
func frames(n: int) -> void:
	for i: int in n:
		await tree.physics_frame
		await tree.process_frame  # the physics frame's nodes have run by now
		if is_instance_valid(hero) and hero.is_inside_tree():
			rows.append(_snap())


## Press `a` now (between frames) and release it after `hold` frames; returns the rows index of tick 0.
func tap(a: StringName, hold: int = 2) -> int:
	Input.action_press(a)
	var t0: int = rows.size()
	await frames(hold)
	Input.action_release(a)
	return t0


func first(from: int, cond: Callable) -> int:
	for i: int in range(from, rows.size()):
		if cond.call(rows[i]):
			return i - from
	return -1


func _row(name: String, resp: int, note: String, extra: Dictionary = {}) -> Dictionary:
	var d: Dictionary = {"name": name, "resp_f": resp, "swallowed": resp < 0, "note": note}
	d.merge(extra)
	return d


# ------------------------------------------------------------------ scenarios
func run() -> Dictionary:
	await setup()
	Input.action_press(&"move_right")
	var t0: int = rows.size()
	await frames(20)
	var r: int = first(t0, func(s: Dictionary) -> bool: return s["vx"] > 0.0)
	var full: int = first(t0, func(s: Dictionary) -> bool: return s["vx"] >= hero.run_speed() * 0.95)
	var anim: int = first(t0, func(s: Dictionary) -> bool: return s["anim"] != "idle")
	release_all()
	return _row("run (idle -> right)", r, "full speed on tick %d; drawing leaves idle on tick %d" % [full, anim], {"full_f": full, "anim_f": anim})


func turn() -> Dictionary:
	await setup()
	Input.action_press(&"move_right")
	await frames(20)
	Input.action_release(&"move_right")
	Input.action_press(&"move_left")
	var t0: int = rows.size()
	await frames(20)
	var fc: int = first(t0, func(s: Dictionary) -> bool: return s["facing"] < 0)
	var neg: int = first(t0, func(s: Dictionary) -> bool: return s["vx"] < 0.0)
	var full: int = first(t0, func(s: Dictionary) -> bool: return s["vx"] <= -hero.run_speed() * 0.95)
	var anims: Array[String] = []
	for i: int in range(t0, mini(t0 + 8, rows.size())):
		anims.append(String(rows[i]["anim"]))
	release_all()
	return _row("turnaround (run right -> left)", fc, "facing tick %d, speed crosses 0 on %d, full speed back on %d; drawings %s" % [fc, neg, full, ",".join(anims)], {"full_f": full})


func stop() -> Dictionary:
	await setup()
	Input.action_press(&"move_right")
	await frames(20)
	Input.action_release(&"move_right")
	var t0: int = rows.size()
	await frames(20)
	var r: int = first(t0, func(s: Dictionary) -> bool: return s["vx"] < hero.run_speed() * 0.95)
	var still: int = first(t0, func(s: Dictionary) -> bool: return absf(s["vx"]) < 1.0)
	return _row("stop (let go of a run)", r, "stands still on tick %d" % still, {"still_f": still})


func jump() -> Dictionary:
	await setup()
	var t0: int = await tap(&"jump", 12)
	await frames(10)
	var r: int = first(t0, func(s: Dictionary) -> bool: return s["vy"] < 0.0)
	var a0: String = String(rows[t0 - 1]["anim"])
	var anim: int = first(t0, func(s: Dictionary) -> bool: return s["anim"] != a0)
	return _row("jump", r, "drawing on tick %d" % anim, {"anim_f": anim})


func double_jump() -> Dictionary:
	await setup()
	await tap(&"jump", 12)
	await frames(14)
	var t0: int = await tap(&"jump", 4)
	await frames(10)
	var r: int = first(t0, func(s: Dictionary) -> bool: return int(s["dj"]) > 0)
	var anim: int = first(t0, func(s: Dictionary) -> bool: return s["anim"] == "double_jump")
	return _row("double jump", r, "flip drawing on tick %d" % anim, {"anim_f": anim})


func dash() -> Dictionary:
	await setup()
	var t0: int = await tap(&"dash", 2)
	await frames(10)
	var r: int = first(t0, func(s: Dictionary) -> bool: return s["state"] == "dash")
	var inv: int = first(t0, func(s: Dictionary) -> bool: return bool(s["inv"]))
	return _row("dash (ground)", r, "i-frames on tick %d" % inv)


func air_dash() -> Dictionary:
	await setup()
	await tap(&"jump", 12)
	await frames(4)
	var t0: int = await tap(&"dash", 2)
	await frames(10)
	var r: int = first(t0, func(s: Dictionary) -> bool: return s["state"] == "dash")
	return _row("dash (air)", r, "")


func attack_ground() -> Dictionary:
	await setup()
	var t0: int = await tap(&"attack_a", 2)
	await frames(30)
	var r: int = first(t0, func(s: Dictionary) -> bool: return bool(s["busy"]))
	var anim: int = first(t0, func(s: Dictionary) -> bool: return s["anim"] != "idle")
	var hb: int = first(t0, func(s: Dictionary) -> bool: return bool(s["hit_on"]))
	var end: int = first(t0 + 1, func(s: Dictionary) -> bool: return not bool(s["busy"]))
	return _row("attack (ground, sword)", r, "drawing tick %d, blow (hitbox) tick %d, move over on tick %d" % [anim, hb, end + 1], {"anim_f": anim, "hit_f": hb})


func attack_air() -> Dictionary:
	await setup()
	await tap(&"jump", 12)
	await frames(2)
	var t0: int = await tap(&"attack_a", 2)
	await frames(20)
	var r: int = first(t0, func(s: Dictionary) -> bool: return bool(s["busy"]))
	var hb: int = first(t0, func(s: Dictionary) -> bool: return bool(s["hit_on"]))
	var anim0: String = String(rows[t0 - 1]["anim"])
	var anim: int = first(t0, func(s: Dictionary) -> bool: return s["anim"] != anim0)
	return _row("attack (air, sword)", r, "drawing tick %d, blow tick %d" % [anim, hb], {"anim_f": anim, "hit_f": hb})


func parry() -> Dictionary:
	await setup()
	var t0: int = await tap(&"parry", 2)
	await frames(20)
	var r: int = first(t0, func(s: Dictionary) -> bool: return bool(s["busy"]))
	var anim: int = first(t0, func(s: Dictionary) -> bool: return s["anim"] != "idle")
	var mv: String = String(rows[t0 + maxi(r, 0)]["move"]) if r >= 0 else ""
	return _row("parry", r, "move %s, drawing tick %d" % [mv, anim], {"anim_f": anim})


func grapple() -> Dictionary:
	await setup()
	var t0: int = await tap(&"grapple", 2)
	await frames(20)
	var r: int = first(t0, func(s: Dictionary) -> bool: return s["gp"] != "none")
	return _row("grapple (throw)", r, "phase %s" % (String(rows[t0 + r]["gp"]) if r >= 0 else "none"))


func cast() -> Dictionary:
	await setup(Vector2(0, FLOOR_Y), false, &"arcanum")
	var t0: int = await tap(&"attack_a", 2)
	await frames(30)
	var r: int = first(t0, func(s: Dictionary) -> bool: return bool(s["busy"]))
	var shot: int = first(t0, func(s: Dictionary) -> bool: return int(s["shots"]) > 0)
	return _row("cast (magic bolt)", r, "bolt leaves on tick %d" % shot, {"shot_f": shot})


func shoot() -> Dictionary:
	await setup(Vector2(0, FLOOR_Y), false, &"sagitta")
	var t0: int = await tap(&"attack_a", 2)
	await frames(40)
	var r: int = first(t0, func(s: Dictionary) -> bool: return bool(s["busy"]))
	var shot: int = first(t0, func(s: Dictionary) -> bool: return int(s["shots"]) > 0)
	return _row("shoot (bow tap)", r, "arrow leaves on tick %d" % shot, {"shot_f": shot})


# ------------------------------------------------------------------ buffers, cancels, swallowed inputs
func jump_buffer_landing(early: int) -> Dictionary:
	await setup(Vector2(0, FLOOR_Y - 200))
	# fall until the feet are `early` ticks of the current fall speed above the floor, then press
	for i: int in 120:
		var left: float = FLOOR_Y - hero.global_position.y
		if hero.velocity.y > 0.0 and left <= hero.velocity.y / 60.0 * float(early) + 0.5:
			break
		await frames(1)
	var t0: int = await tap(&"jump", 3)
	await frames(early + 10)
	var landed: int = first(t0, func(s: Dictionary) -> bool: return bool(s["floor"]))
	var r: int = first(t0 + maxi(landed, 0), func(s: Dictionary) -> bool: return s["vy"] < 0.0)
	return _row("jump pressed %d f before landing" % early, (landed + r) if r >= 0 else -1, "lands tick %d, takes off %d tick(s) after landing" % [landed, r], {"after_land": r})


func coyote(late: int) -> Dictionary:
	await setup(Vector2(170, FLOOR_Y), true)
	Input.action_press(&"move_right")
	var t_run: int = rows.size()
	await frames(40)
	var off: int = first(t_run, func(s: Dictionary) -> bool: return not bool(s["floor"]))
	# replay to the frame `late` after leaving the floor
	await setup(Vector2(170, FLOOR_Y), true)
	Input.action_press(&"move_right")
	await frames(off + late)
	var t0: int = await tap(&"jump", 4)
	await frames(10)
	release_all()
	var r: int = first(t0, func(s: Dictionary) -> bool: return s["vy"] < -100.0)
	return _row("coyote jump %d f after running off a ledge" % late, r, "")


func jump_during_slash() -> Dictionary:
	await setup()
	await tap(&"attack_a", 2)
	await frames(2)
	var t0: int = await tap(&"jump", 8)
	await frames(10)
	var r: int = first(t0, func(s: Dictionary) -> bool: return s["vy"] < 0.0)
	var anims: Array[String] = []
	for i: int in range(t0, mini(t0 + 6, rows.size())):
		anims.append("%s:%d" % [rows[i]["anim"], rows[i]["fr"]])
	return _row("jump during a ground slash (tick 4 of the swing)", r, "drawings after the press %s" % ",".join(anims))


func dash_during_slash(at: int) -> Dictionary:
	await setup()
	await tap(&"attack_a", 2)
	await frames(maxi(at - 2, 0))
	var t0: int = await tap(&"dash", 2)
	await frames(30)
	var r: int = first(t0, func(s: Dictionary) -> bool: return s["state"] == "dash")
	return _row("dash during a ground slash (tick %d of the swing)" % at, r, "")


func attack_during_dash() -> Dictionary:
	await setup()
	await tap(&"dash", 2)
	await frames(3)
	var t0: int = await tap(&"attack_a", 2)
	await frames(30)
	var r: int = first(t0, func(s: Dictionary) -> bool: return bool(s["busy"]))
	var mv: String = String(rows[t0 + r]["move"]) if r >= 0 else ""
	return _row("attack during a dash (tick 5 of the dash)", r, "move %s" % mv)


func attack_after_dash_end() -> Dictionary:
	await setup()
	await tap(&"dash", 2)
	var t_d: int = rows.size() - 2
	await frames(30)
	var dash_len: int = first(t_d, func(s: Dictionary) -> bool: return s["state"] != "dash")
	await setup()
	await tap(&"dash", 2)
	await frames(maxi(dash_len - 4, 0))
	var t0: int = await tap(&"attack_a", 2)
	await frames(30)
	var r: int = first(t0, func(s: Dictionary) -> bool: return bool(s["busy"]))
	var mv: String = String(rows[t0 + r]["move"]) if r >= 0 else ""
	return _row("attack pressed 2 f before a dash ends", r, "move %s (dash is %d ticks)" % [mv, dash_len])


func attack_in_recovery() -> Dictionary:
	await setup()
	await tap(&"attack_a", 2)
	await frames(30)
	var t_a: int = 0
	var end: int = first(1, func(s: Dictionary) -> bool: return not bool(s["busy"]))
	await setup()
	await tap(&"attack_a", 2)
	await frames(maxi(end - 4, 0))
	var t0: int = await tap(&"attack_a", 2)
	await frames(30)
	var second: int = first(t0, func(s: Dictionary) -> bool: return s["move"] != "" and s["move"] != String(rows[t0 - 1]["move"]))
	return _row("attack pressed in the last ticks of a swing", second, "first swing busy %d ticks" % end)


func attack_before_landing() -> Dictionary:
	await setup(Vector2(0, FLOOR_Y - 60))
	await frames(60)
	var land: int = first(0, func(s: Dictionary) -> bool: return bool(s["floor"]))
	await setup(Vector2(0, FLOOR_Y - 60))
	await frames(land - 3)
	var t0: int = await tap(&"attack_a", 2)
	await frames(20)
	var r: int = first(t0, func(s: Dictionary) -> bool: return bool(s["busy"]))
	return _row("attack pressed 3 f before landing", r, "")


func air_swing_landing() -> Dictionary:
	await setup()
	await tap(&"jump", 12)
	await frames(14)
	var t0: int = await tap(&"attack_a", 2)
	await frames(30)
	var land: int = first(t0, func(s: Dictionary) -> bool: return bool(s["floor"]))
	var anims: Array[String] = []
	for i: int in range(t0 + maxi(land - 2, 0), mini(t0 + land + 8, rows.size())):
		anims.append("%s:%d%s" % [rows[i]["anim"], rows[i]["fr"], "*" if rows[i]["floor"] else ""])
	return _row("air swing that lands mid-swing", land, "drawings around the landing (* = on floor) %s" % ",".join(anims))


func double_jump_during_air_attack() -> Dictionary:
	await setup()
	await tap(&"jump", 12)
	await frames(6)
	await tap(&"attack_a", 2)
	await frames(2)
	var t0: int = await tap(&"jump", 4)
	await frames(10)
	var r: int = first(t0, func(s: Dictionary) -> bool: return int(s["dj"]) > 0)
	return _row("double jump during an air swing", r, "")


func jump_in_stagger() -> Dictionary:
	await setup()
	hero.take_hit(1, hero.global_position + Vector2(20, 0))
	var t_hit: int = rows.size()
	await frames(4)
	var t0: int = await tap(&"jump", 2)
	await frames(40)
	var stag_end: int = first(t_hit, func(s: Dictionary) -> bool: return s["state"] != "stagger")
	var r: int = first(t0, func(s: Dictionary) -> bool: return s["vy"] < -100.0 and s["state"] != "stagger")
	return _row("jump pressed 4 f into a hurt stagger", r, "stagger lasts %d ticks" % stag_end, {"stagger_f": stag_end})


func attack_in_stagger_end() -> Dictionary:
	await setup()
	hero.take_hit(1, hero.global_position + Vector2(20, 0))
	var t_hit: int = rows.size()
	await frames(40)
	var stag_end: int = first(t_hit, func(s: Dictionary) -> bool: return s["state"] != "stagger")
	await setup()
	hero.take_hit(1, hero.global_position + Vector2(20, 0))
	await frames(maxi(stag_end - 3, 0))
	var t0: int = await tap(&"attack_a", 2)
	await frames(20)
	var r: int = first(t0, func(s: Dictionary) -> bool: return bool(s["busy"]))
	return _row("attack pressed 3 f before a stagger ends", r, "")


func dash_in_hitstop() -> Dictionary:
	await setup()
	hero.add_hitstop(6)
	var t0: int = await tap(&"dash", 2)
	await frames(20)
	var r: int = first(t0, func(s: Dictionary) -> bool: return s["state"] == "dash")
	return _row("dash tapped inside a 6 f hit-stop", r, "")


func land_pose() -> Dictionary:
	await setup(Vector2(0, FLOOR_Y - 120))
	await frames(80)
	var land: int = first(0, func(s: Dictionary) -> bool: return bool(s["floor"]))
	var anims: Array[String] = []
	for i: int in range(maxi(land - 1, 0), mini(land + 8, rows.size())):
		anims.append("%s:%d" % [rows[i]["anim"], rows[i]["fr"]])
	return _row("landing from a 120 px fall", 0, "drawings %s" % ",".join(anims))


func hurt() -> Dictionary:
	await setup()
	var t0: int = rows.size()
	hero.take_hit(1, hero.global_position + Vector2(20, 0))
	await frames(8)
	var second: bool = hero.take_hit(1, hero.global_position + Vector2(20, 0))  # a second blow 8 ticks later: stun-lock check
	await frames(50)
	var ctrl: int = first(t0, func(s: Dictionary) -> bool: return s["state"] != "stagger")
	var inv_n: int = 0
	var hold: int = 0
	var run_len: int = 1
	var anims: Array[String] = []
	for i: int in range(t0, rows.size()):
		if bool(rows[i]["inv"]):
			inv_n += 1
		if i > t0 and rows[i]["anim"] == rows[i - 1]["anim"] and rows[i]["fr"] == rows[i - 1]["fr"]:
			run_len += 1
			hold = maxi(hold, run_len)
		else:
			run_len = 1
		if i < t0 + 30:
			anims.append("%s:%d" % [rows[i]["anim"], rows[i]["fr"]])
	return _row("getting hit (ground)", 0, "control back on tick %d; a second blow 8 ticks later lands: %s; i-frame ticks %d; longest held drawing %d ticks; %s" % [ctrl, second, inv_n, hold, ",".join(anims)],
		{"ctrl_f": ctrl, "second_lands": second, "inv_ticks": inv_n, "hold_f": hold})


## The boss camera (Desire framed with him): the focus drifts at a fractional speed while he runs; counts his 1 px wobbles on screen.
func camera_jitter_boss(focus_px_f: float) -> Dictionary:
	await setup()
	var cam: PixelCamera = PixelCamera.new()
	cam.room_rect = Rect2(-4000, -4000, 12000, 8000)
	hero.get_parent().add_child(cam)
	cam.target_path = cam.get_path_to(hero)
	cam.make_current()
	cam.reset()
	var boss: Node2D = Node2D.new()
	hero.get_parent().add_child(boss)
	boss.global_position = hero.global_position + Vector2(200, -60)
	cam.set_boss_focus(boss, 0.4)
	await frames(10)
	Input.action_press(&"move_right")
	var xs: Array[int] = []
	var bx: Array[int] = []
	for i: int in 90:
		boss.global_position.x += focus_px_f
		await frames(1)
		var c: Vector2 = cam.get_screen_center_position()
		xs.append(roundi(hero.global_position.x) - roundi(c.x))
		bx.append(roundi(boss.global_position.x) - roundi(c.x))
	release_all()
	cam.queue_free()
	var back: int = 0
	for arr: Array[int] in [xs]:
		for i: int in range(2, arr.size()):
			var a: int = arr[i - 1] - arr[i - 2]
			var b: int = arr[i] - arr[i - 1]
			if a != 0 and b != 0 and signi(a) != signi(b):
				back += 1
	return _row("camera jitter, boss framing (focus drifts %.1f px/tick)" % focus_px_f, back, "hero screen x %s" % str(xs.slice(20, 70)), {"wobbles": back})


func camera_jitter(fall: bool) -> Dictionary:
	await setup(Vector2(0, FLOOR_Y - (400.0 if fall else 0.0)))
	var cam: PixelCamera = PixelCamera.new()
	cam.room_rect = Rect2(-4000, -4000, 12000, 8000)
	hero.get_parent().add_child(cam)
	cam.target_path = cam.get_path_to(hero)
	cam.make_current()
	Input.action_press(&"move_right")
	var xs: Array[int] = []
	var ys: Array[int] = []
	for i: int in 70:
		await frames(1)
		var c: Vector2 = cam.get_screen_center_position()
		xs.append(roundi(hero.global_position.x) - roundi(c.x))
		ys.append(roundi(hero.global_position.y) - roundi(c.y))
	release_all()
	cam.queue_free()
	# jitter = the hero's place on screen steps 1 px one way then 1 px straight back the next tick (a 1-0-1 wobble); a lean that
	# eases out after a landing is a move, not a wobble
	var back: int = 0
	for arr: Array[int] in [xs, ys]:
		for i: int in range(2, arr.size()):
			var a: int = arr[i - 1] - arr[i - 2]
			var b: int = arr[i] - arr[i - 1]
			if absi(a) == 1 and absi(b) == 1 and signi(a) != signi(b):
				back += 1
	return _row("camera jitter (%s)" % ("falling 400 px while running" if fall else "running from rest"), back, "screen x %s ; screen y %s" % [str(xs.slice(0, 40)), str(ys.slice(0, 40))], {"wobbles": back})


## A press of `b` made `at` ticks into a move started by `a` (weapon `w`): ticks to the response `cond` (state / move / speed).
func chain(name: String, w: StringName, a: StringName, at: int, b: StringName, cond: Callable) -> Dictionary:
	await setup(Vector2(0, FLOOR_Y), false, w)
	await tap(a, 2)
	await frames(maxi(at - 2, 0))
	var mv0: String = String(rows[rows.size() - 1]["move"])
	var t0: int = await tap(b, 2)
	await frames(40)
	var r: int = first(t0, func(s: Dictionary) -> bool: return cond.call(s, mv0))
	return _row(name, r, "first move %s" % mv0)


func chains() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var is_dash: Callable = func(s: Dictionary, _m: String) -> bool: return s["state"] == "dash"
	var is_up: Callable = func(s: Dictionary, _m: String) -> bool: return s["vy"] < -100.0
	var new_move: Callable = func(s: Dictionary, m: String) -> bool: return s["move"] != "" and s["move"] != m
	out.append(await chain("dash during a parry (tick 4)", &"ferrum", &"parry", 4, &"dash", is_dash))
	out.append(await chain("jump during a parry (tick 4)", &"ferrum", &"parry", 4, &"jump", is_up))
	out.append(await chain("attack during a parry (tick 6)", &"ferrum", &"parry", 6, &"attack_a", new_move))
	out.append(await chain("dash during a cast (tick 3)", &"arcanum", &"attack_a", 3, &"dash", is_dash))
	out.append(await chain("jump during a cast (tick 3)", &"arcanum", &"attack_a", 3, &"jump", is_up))
	out.append(await chain("dash during a bow shot (tick 3)", &"sagitta", &"attack_a", 3, &"dash", is_dash))
	out.append(await chain("jump during a bow shot (tick 3)", &"sagitta", &"attack_a", 3, &"jump", is_up))
	out.append(await chain("parry during a sword swing (tick 3)", &"ferrum", &"attack_a", 3, &"parry", func(s: Dictionary, _m: String) -> bool: return String(s["move"]).contains("parry")))
	out.append(await chain("parry during a sword swing (tick 12)", &"ferrum", &"attack_a", 12, &"parry", func(s: Dictionary, _m: String) -> bool: return String(s["move"]).contains("parry")))
	return out


func run_all() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var names: Array[StringName] = [&"run", &"turn", &"stop", &"jump", &"double_jump", &"dash", &"air_dash", &"attack_ground",
		&"attack_air", &"parry", &"grapple", &"cast", &"shoot", &"jump_during_slash", &"attack_during_dash", &"attack_after_dash_end",
		&"attack_in_recovery", &"attack_before_landing", &"air_swing_landing", &"double_jump_during_air_attack", &"jump_in_stagger",
		&"attack_in_stagger_end", &"dash_in_hitstop", &"land_pose", &"hurt"]
	for n: StringName in names:
		var r: Dictionary = await Callable(self, n).call()
		out.append(r)
	dj = false
	for e: int in [3, 6, 8]:
		out.append(await jump_buffer_landing(e))
	for l: int in [2, 5, 7]:
		out.append(await coyote(l))
	dj = true
	for at: int in [2, 8]:
		out.append(await dash_during_slash(at))
	out.append(await camera_jitter(false))
	out.append(await camera_jitter(true))
	out.append(await camera_jitter_boss(1.3))
	out.append_array(await chains())
	teardown()
	return out


static func write(path: String, table: Array[Dictionary]) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path).get_base_dir())
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(table, "  "))
	f.close()
