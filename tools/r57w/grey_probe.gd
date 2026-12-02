extends Node
## Run 57 lane W: the grey box's capture-free probe (docs/goal57/BOSS_DESIGN.md; the 01:43 gate). Loads rooms/boss/wasteland_r57.tscn as the current scene the way the lead's
## balance stage does (statics set first, R57Scope.force_arena = 1, the row pinned ON), puts a simple scripted hero in it (it steps out of every drawn warn mark, jumps the low
## ones, walks in and strikes in between, answers the plea with ATTACK = kill or HOLD INTERACT = spare) and prints what happened, reading the SCREEN lists only
## (drawn_pose + danger_marks, named through data/bosses/r57_boss.json "tells").
##   python tools/godot_slot.py --timeout 300 -- --headless --fixed-fps 60 --path . res://tools/r57w/grey_probe.tscn -- [--seed=1] [--dmg=10] [--god=1] [--max_s=150]
##        [--spare=1] [--only=stomp,ram] [--log=<abs path: one line a tick>]
## Prints "R57W PROBE TELL <tick> <tell> <move>" the first time each tell is named, "R57W PROBE EVENT ..." per phase / part / end, and "R57W PROBE SUMMARY {json}".

const SCENE: String = "res://rooms/boss/wasteland_r57.tscn"
var seed_v: int = 1
var dmg_x: int = 10
var god: bool = true
var max_s: float = 150.0
var spare: bool = false
var only: Array[StringName] = []
var log_path: String = ""
var walk_bot: bool = false  ## --bot=walk: the walk's own fight bot plays (R57Arena.r57_bot_tick), with the overlap rule read every tick
var room: Node = null
var hero: Hero = null
var boss: R57Boss = null
var hold: Dictionary[StringName, int] = {}
var tells: Dictionary = {}
var named: Dictionary = {}
var events: Array[String] = []
var unknown: Dictionary = {}
var hurt: int = 0
var died: bool = false
var _lines: PackedStringArray = PackedStringArray()
var _jump_cd: int = 0


func _ready() -> void:
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	SkillNodes.persist = false
	Beats.persist = false
	HeroHud.card_seen = true
	HeroHud.enabled = false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--seed="):
			seed_v = int(a.substr(7))
		elif a.begins_with("--dmg="):
			dmg_x = int(a.substr(6))
		elif a.begins_with("--god="):
			god = a.substr(6) == "1"
		elif a.begins_with("--max_s="):
			max_s = float(a.substr(8))
		elif a.begins_with("--spare="):
			spare = a.substr(8) == "1"
		elif a.begins_with("--only="):
			for s: String in a.substr(7).split(",", false):
				only.append(StringName(s))
		elif a == "--bot=walk":
			walk_bot = true
		elif a.begins_with("--log="):
			log_path = a.substr(6)
	tells = (R57Boss.data().get("tells", {}) as Dictionary)
	await get_tree().process_frame
	await _fight()
	get_tree().quit(0)


func _fight() -> void:
	GameState.reset()
	F2Tunables.clear_for_test()
	R57Scope.register_f2()
	F2Tunables.set_value(R57Scope.ROW_BOSS, true)
	F2Tunables.set_value(CheatsPage.DAMAGE_X, float(dmg_x))
	F2Tunables.set_value(CheatsPage.GOD, god)
	Kit.force_active = 1
	Kit.reset_story()
	for k: StringName in [&"weapon", &"parry", &"ichor", &"tab", &"dash", &"double_jump", &"grapple"]:
		Kit.unlock(k)
	R57Scope.force_arena = 1
	R57Arena.reset_for_test()
	R57Arena.skip_entrance = true
	R57Arena.seed = seed_v
	R57Arena.hero_spawn = Vector2(600.0, 296.0)
	R57Arena.no_auto_reload = true
	room = (load(SCENE) as PackedScene).instantiate()
	get_tree().root.add_child(room)
	get_tree().current_scene = room
	await get_tree().physics_frame
	hero = room.get(&"hero") as Hero
	boss = room.get(&"boss") as R57Boss
	if not only.is_empty():
		boss.set(&"only_moves", only)
	Events.hero_hurt.connect(func(_p: Vector2, _d: int) -> void: hurt += 1)
	Events.hero_died.connect(func(_p: Vector2) -> void: died = true)
	boss.phase_changed.connect(func(p: int) -> void: _event("phase %d" % p))
	boss.part_broken.connect(func(id: StringName) -> void: _event("part_broken %s" % String(id)))
	boss.fight_ended.connect(func(r: StringName) -> void: _event("fight_ended %s" % String(r)))
	var f: int = 0
	var t_end: int = int(max_s * 60.0)
	var plea_at: int = -1
	while f < t_end:
		await get_tree().physics_frame
		f += 1
		_read_screen(f)
		if walk_bot:
			room.call(&"r57_bot_tick", null)
			var why: String = String(room.call(&"r57_overlap_fail", hero))
			if why != "":
				_event("OVERLAP %s boss=%d hull=%s hero_v=%s floor=%s" % [why, int(boss.global_position.x), str(boss.hull_rect_world()), str(hero.velocity.round()), str(hero.is_on_floor())])
			if boss.state == &"done" and f > plea_at + 30 and plea_at >= 0:
				break
			if log_path != "":
				_lines.append("%d pose=%s st=%s mv=%s ph=%d hp=%d hero=(%d,%d) v=%s boss=%d mask=%d" % [f, String(boss.drawn_pose()), String(boss.state), String(boss.move_id), boss.phase, boss.health.hp, int(hero.global_position.x), int(hero.global_position.y), str(hero.velocity.round()), int(boss.global_position.x), hero.collision_mask])
			if boss.state == &"plea" and plea_at < 0:
				plea_at = f
			continue
		if boss.state == &"plea":
			if plea_at < 0:
				plea_at = f
				_event("plea")
			_plea(f)
		elif boss.state in [&"kill", &"spare", &"done"]:
			_release_all()
			if boss.state == &"done" and f > plea_at + 30:
				break
		else:
			_play(f)
		_apply()
		if log_path != "":
			_lines.append("%d %s pose=%s st=%s mv=%s ph=%d hp=%d hero=(%d,%d) boss=%d marks=%d" % [f, "", String(boss.drawn_pose()), String(boss.state), String(boss.move_id), boss.phase, boss.health.hp, int(hero.global_position.x), int(hero.global_position.y), int(boss.global_position.x), boss.danger_marks().size()])
		if died:
			_event("hero_died")
			break
	_release_all()
	if log_path != "":
		var fa: FileAccess = FileAccess.open(log_path, FileAccess.WRITE)
		if fa != null:
			fa.store_string("\n".join(_lines) + "\n")
			fa.close()
	var moves: Dictionary = {}
	for m: Dictionary in boss.move_log:
		moves[String(m["id"])] = int(moves.get(String(m["id"]), 0)) + 1
	var res: Dictionary = {"seconds": snappedf(float(f) / 60.0, 0.1), "result": String(boss.result), "state": String(boss.state), "phase": boss.phase, "boss_hp": boss.health.hp,
		"hits_taken": boss.hits_taken, "hero_hurt": hurt, "hits_log": boss.hits_log.size(), "moves": moves, "tells_named": named.keys(), "unknown_marks": unknown.keys(),
		"broken": boss.broken_parts(), "events": events, "turret_hp": boss.part_hp(&"turret"), "pod_hp": boss.part_hp(&"pod")}
	print("R57W PROBE SUMMARY %s" % JSON.stringify(res))


func _event(s: String) -> void:
	events.append(s)
	print("R57W PROBE EVENT %d %s" % [boss.tick if boss != null else -1, s])


## The reader: the drawn pose + each mark's (shape, kind) -> a tell name from the data's table (never the move id).
func _read_screen(f: int) -> void:
	var pose: String = String(boss.drawn_pose())
	for m: Dictionary in boss.danger_marks():
		var key: String = "%s|%s|%s" % [pose, String(m["shape"]), String(m["kind"])]
		var hit: String = ""
		for tn: Variant in tells.keys():
			var td: Dictionary = tells[tn] as Dictionary
			if "%s|%s|%s" % [String(td["pose"]), String(td["shape"]), String(td["kind"])] == key:
				hit = String(tn)
				break
		if hit == "":
			if not unknown.has(key):
				unknown[key] = f
				print("R57W PROBE UNKNOWN %d %s" % [f, key])
		elif not named.has(hit):
			named[hit] = f
			print("R57W PROBE TELL %d %s %s" % [f, hit, String((tells[hit] as Dictionary)["move"])])


func _press(a: StringName, frames: int = 1) -> void:
	hold[a] = maxi(int(hold.get(a, 0)), frames)


func _apply() -> void:
	for a: StringName in hold.keys():
		var left: int = hold[a]
		if left > 0:
			Input.action_press(a)
			hold[a] = left - 1
		else:
			Input.action_release(a)


func _release_all() -> void:
	for a: StringName in [&"move_left", &"move_right", &"jump", &"dash", &"attack_a", &"parry", &"interact"]:
		Input.action_release(a)
	hold.clear()


## The scripted hero: out of every warn / live mark that covers him (jump a low one, else walk away from it), otherwise in to 40 px of the hull's side and strike.
func _play(f: int) -> void:
	_jump_cd = maxi(0, _jump_cd - 1)
	var body: Rect2 = Rect2(hero.global_position + Vector2(-10.0, -48.0), Vector2(20.0, 48.0))
	var threat: Dictionary = {}
	for m: Dictionary in boss.danger_marks():
		if (m["rect"] as Rect2).grow(12.0).intersects(body):
			threat = m
			break
	var bx: float = boss.global_position.x
	if not threat.is_empty():
		var r: Rect2 = threat["rect"] as Rect2
		var low: bool = r.position.y >= 296.0 - 30.0 and threat["shape"] != &"belly" and threat["shape"] != &"rings"
		if low and hero.is_on_floor() and _jump_cd == 0:
			_press(&"jump", 14)
			_jump_cd = 30
			return
		var away: float = signf(hero.global_position.x - r.get_center().x)
		if threat["shape"] in [&"stripe", &"plate"]:
			away = signf(hero.global_position.x - bx)
		if away == 0.0:
			away = 1.0
		_press(&"move_right" if away > 0.0 else &"move_left", 2)
		return
	var side: float = signf(hero.global_position.x - bx)
	if side == 0.0:
		side = -1.0
	var want: float = bx + side * 70.0
	if absf(hero.global_position.x - want) > 8.0:
		_press(&"move_right" if want > hero.global_position.x else &"move_left", 2)
	hero.input.mouse_override = boss.global_position + Vector2(0.0, -80.0)
	if f % 18 == 0:
		_press(&"attack_a", 3)


func _plea(f: int) -> void:
	var at: Vector2 = boss.plea_pos()
	var dx: float = at.x - hero.global_position.x
	if absf(dx) > 70.0:
		_press(&"move_right" if dx > 0.0 else &"move_left", 2)
		if hero.is_on_floor() and f % 24 == 0:
			_press(&"jump", 14)  # a pile in the way: hop it (the 01:07 finding: the probe's hero stood at pile B for 200 s)
		return
	if spare:
		_press(&"interact", 2)
	elif f % 20 == 0:
		hero.input.mouse_override = at
		_press(&"attack_a", 3)
