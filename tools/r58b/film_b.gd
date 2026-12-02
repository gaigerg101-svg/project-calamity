extends Node
## Run 58 lane B (a copy of Run 57 lane W's tools/r57w/grey_film.gd, which stays frozen): --phase=N for the move segment; segment "blow": a hull blow at a fixed
## contact on tick 3, the hero still, 14 ticks filmed (the local hit flash). Run 57 lane W's header follows.
## Run 57 lane W: the grey box filmed IN GAME, one PNG a tick (the 01:43 gate: ONE attack with its tell, the part break, the death; capped well under 5 minutes).
## Not headless (it renders). Three scripted segments in the arena (rooms/boss/wasteland_r57.tscn, the stage's statics, the row pinned ON):
##   stomp  the boss at x 900 facing left, the hero standing 140 px in front (no god: the blow lands), the stomp from its first tick to its last wave (~100 ticks)
##   break  the turret one blow from 0: the blow, the 6-tick flash, the stump (30 ticks)
##   death  1 HP: the plea (30 ticks), the killing blow, BossDeath's freeze, poses and dither (up to 200 ticks)
##   python tools/godot_slot.py --timeout 280 -- --path . res://tools/r57w/grey_film.tscn -- --out=<abs dir> [--seg=stomp,break,death] [--move=stomp]
## Writes <out>/<seg>/NNNN.png (640 x 360 at 1x) and prints "R57W FILM <seg> <n> frames crop=x,y,w,h" (the boss's screen box for tools/r50/tick_strip.py --crop).

const SCENE: String = "res://rooms/boss/wasteland_r57.tscn"
var out: String = ""
var segs: Array[String] = ["stomp", "break", "death"]
var move: StringName = &"stomp"
var bx: float = 700.0
var dx: float = 140.0
var ticks: int = 110
var parry: bool = false  ## --parry=1: he presses PARRY when a gold mark is within 30 px of him (read off the drawn marks)
var room: R57Arena = null
var _last_us: int = 0
var nosave: bool = false  ## --nosave=1: render but write no PNG (a clean frame-time log)
var moon: bool = false  ## --moon=1: WORLD > R57 MOONSHOT pinned ON (the broken parts stay as wreck)
var phase: int = -1  ## --phase=N: the move segment's phase (default: W's rule)
# R63H begin
var r63h_rows: PackedStringArray = PackedStringArray()
# R63H end


func _ready() -> void:
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	SkillNodes.persist = false
	Beats.persist = false
	HeroHud.card_seen = true
	HeroHud.enabled = false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--seg="):
			segs.clear()
			for s: String in a.substr(6).split(",", false):
				segs.append(s)
		elif a.begins_with("--move="):
			move = StringName(a.substr(7))
		elif a.begins_with("--bx="):
			bx = float(a.substr(5))
		elif a.begins_with("--dx="):
			dx = float(a.substr(5))
		elif a.begins_with("--ticks="):
			ticks = int(a.substr(8))
		elif a == "--parry=1":
			parry = true
		elif a == "--nosave=1":
			nosave = true
		elif a == "--moon=1":
			moon = true
		elif a.begins_with("--phase="):
			phase = int(a.substr(8))
		# R63H begin
		elif a.begins_with("--rows="):
			r63h_rows = a.substr(7).split(",", false)  # Run 63 H: rows ON for the film (BOSSES > R63 WAR + HALL BOSS: the big rings, the lead shot)
		# R63H end
	await get_tree().process_frame
	F2Tunables.clear_for_test()
	R57Scope.register_f2()
	F2Tunables.set_value(R57Scope.ROW_BOSS, true)
	F2Tunables.set_value(R57Scope.ROW_MOONSHOT, moon)
	# R63H begin
	for r: String in r63h_rows:
		F2Tunables.set_value(StringName(r), true)
	# R63H end
	Kit.force_active = 1
	Kit.reset_story()
	for k: StringName in [&"weapon", &"parry", &"dash", &"double_jump", &"grapple"]:
		Kit.unlock(k)
	room = R57ProbeKit.make(get_tree())
	get_tree().current_scene = room
	for i: int in 3:
		await get_tree().physics_frame
	for s: String in segs:
		match s:
			"stomp":
				await _seg_move()
			"break":
				await _seg_break()
			"death":
				await _seg_death()
			"blow":
				await _seg_blow()
	get_tree().quit(0)


func _shot(dir: String, i: int) -> void:
	await RenderingServer.frame_post_draw
	if nosave:
		return
	var img: Image = ColliderDump.to_srgb8(get_viewport().get_texture().get_image())  # the viewport is linear: the PNG in sRGB as the eye sees it (D, 01:42)
	DirAccess.make_dir_recursive_absolute(dir)
	img.save_png(dir.path_join("%04d.png" % i))


func _crop(seg: String, n: int) -> void:
	var b: R57Boss = room.boss
	var sp: Vector2 = b.get_global_transform_with_canvas().origin
	var x: int = clampi(int(sp.x) - 200, 0, 640 - 400)
	var y: int = clampi(int(sp.y) - 190, 0, 360 - 220)
	print("R57W FILM %s %d frames crop=%d,%d,400,220" % [seg, n, x, y])


func _seg_move() -> void:
	R57ProbeKit.start(room, move, bx, dx, phase if phase > 0 else (3 if move in [&"leap_slam", &"vent_fan", &"charge_stomp"] else 1))
	room.hero.max_hp = 50
	room.hero.hp = 50
	var n: int = 0
	var pressed: int = -1
	for t: int in ticks:
		if parry:
			var near: bool = false
			for m: Dictionary in room.boss.danger_marks():
				if m["kind"] == &"gold" and (m["rect"] as Rect2).grow(30.0).has_point(room.hero.global_position + Vector2(0.0, -24.0)):
					near = true
			if near and pressed < 0:
				pressed = t
				room.hero.input.mouse_override = room.boss.global_position + Vector2(0.0, -80.0)
				Input.action_press(&"parry")
			elif pressed >= 0 and t == pressed + 4:
				Input.action_release(&"parry")
		await get_tree().physics_frame
		room.boss.gap_f = 9999
		await _shot(out.path_join(String(move)), n)
		var shapes: Array[String] = []
		for m: Dictionary in room.boss.danger_marks():
			shapes.append("%s/%s" % [String(m["shape"]), String(m["stage"])])
		var now_us: int = Time.get_ticks_usec()
		print("R57W FILM %s frame %d move_t %d pose %s ms %.1f marks %s" % [String(move), n, room.boss.move_t, String(room.boss.drawn_pose()), float(now_us - _last_us) / 1000.0, ",".join(shapes)])
		_last_us = now_us
		n += 1
		if room.boss.state not in [&"move", &"kneel"] and t > 60:
			break
	_crop(String(move), n)


func _blow(hb: Hurtbox, dmg: int) -> void:
	var info: HitInfo = HitInfo.new()
	info.team = &"hero"
	info.damage = dmg
	info.attacker = room.hero
	info.hitstop_f = 4
	info.contact = hb.global_rect().get_center()
	hb.receive(info)


func _seg_break() -> void:
	var b: R57Boss = room.boss
	b.gap_f = 9999
	(b.parts[&"turret"] as Dictionary)["hp"] = 3
	var n: int = 0
	for t: int in (60 if moon else 30):
		if t == 4:
			_blow(b.turret_box, 3)
		await get_tree().physics_frame
		b.gap_f = 9999
		await _shot(out.path_join("break"), n)
		n += 1
	_crop("break", n)


func _seg_death() -> void:
	var b: R57Boss = room.boss
	b.gap_f = 9999
	b.health.hp = 4
	_blow(b.hull_box, 3)
	room.hero.global_position = Vector2(b.global_position.x - 110.0, 296.0)
	var n: int = 0
	for t: int in 230:
		if t == 30:
			_blow(b.hull_box, 3)
		await get_tree().physics_frame
		await _shot(out.path_join("death"), n)
		n += 1
		if b.state == &"done" and t > 60:
			break
	_crop("death", n)


func _seg_blow() -> void:
	var b: R57Boss = room.boss
	b.global_position = Vector2(bx, b.floor_y)
	b.facing = -1
	room.hero.global_position = Vector2(bx - dx, 296.0)
	room.hero.max_hp = 50
	room.hero.hp = 50
	b.begin_fight()
	var n: int = 0
	for t: int in 14:
		b.gap_f = 9999
		if t == 3:
			var info: HitInfo = HitInfo.new()
			info.team = &"hero"
			info.damage = 1
			info.attacker = room.hero
			info.hitstop_f = 4
			info.contact = Vector2(bx - 20.0, b.floor_y - 96.0)
			b.hull_box.receive(info)
		await get_tree().physics_frame
		await _shot(out.path_join("blow"), n)
		n += 1
	_crop("blow", n)
