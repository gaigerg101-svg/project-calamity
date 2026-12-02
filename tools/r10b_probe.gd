extends Node
## Run 10 lane B probe (measure before / after; prints JSON lines, no frames). One Godot run per mode:
##   python tools/godot_slot.py --timeout 180 -- --headless --fixed-fps 60 --path . res://tools/r10b_probe.tscn -- --mode=greaves
## Modes:
##   greaves   hold Right for 150 ticks on the combat lab floor wearing the Ember Greaves; a sword swing at tick 70, a jump at 100:
##             prints the px/s per tick (GREAVES_CURVE) and the tick top speed was reached / lost
##   parry     the lab turret fires gold shots only (period 90, speed --speed= px/tick, default 2); a bot presses parry a planned
##             3 ticks before the shot touches his body, plus a seeded human error of +-E ticks, for E = 3, 6, 9, 12: 30 shots each.
##             Prints the perfect / late / hit counts per E (PARRY_RESULT)
##   feel      a fixed input script (run, stop, turn, jump, land, dash, run again) on the movement lab; per tick: the hero's x on screen
##             (rounded hero x - camera x), velocity, state, drawing; prints FEEL_ROWS (one JSON array) and FEEL_SUMMARY
##   shots     WINDOWED (no --headless): --scene=warp|dust|parry|wings saves 640x360 frames to proofs/r10/b/raw/<tag>_<tick>.png and
##             the hero's screen position per frame to <tag>.json (tag = --tag=, default the scene); tools/r10b_sheets.py builds the sheets

const COMBAT_LAB: String = "res://rooms/combat/combat_lab.tscn"
const MOVE_LAB: String = "res://rooms/test/movement_lab.tscn"

var _mode: String = "greaves"
var _args: Dictionary[String, String] = {}
var _lab: Node = null
var _hero: Hero = null
var _cam: Camera2D = null
var _f: int = 0
var _rows: Array = []
var _done: bool = false

# parry
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _errs: Array[int] = [3, 6, 9, 12]
var _err_i: int = 0
var _shot_n: int = 0
var _press_at: int = -1
var _shot: Projectile = null
var _res: Dictionary = {}
var _cur: Dictionary = {}
var _hp_before: int = 0
var _speed: int = 2
var _shots_seen: int = 0
const SHOTS_PER: int = 30


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		var s: String = a.trim_prefix("--")
		var eq: int = s.find("=")
		if eq >= 0:
			_args[s.substr(0, eq)] = s.substr(eq + 1)
		else:
			_args[s] = ""  # a bare flag (--no_fx, --hide_hero)
	_mode = _args.get("mode", "greaves")
	_speed = int(_args.get("speed", "2"))
	pass  # no clear_for_test: headless never reads the saved file, and --f2.<id>= arguments must stay
	HeroHud.enabled = false
	var path: String = MOVE_LAB if _mode == "jumps" else COMBAT_LAB  # the flat lab floor (the movement lab clamps the camera at its left wall where the hero starts)
	_lab = (load(path) as PackedScene).instantiate()
	get_tree().root.add_child.call_deferred(_lab)
	_hero = _lab.get_node("Hero") as Hero
	_cam = _lab.get_node_or_null("Camera") as Camera2D
	Events.parried.connect(_on_parried)
	process_physics_priority = -100
	_rng.seed = 1010


func _on_parried(_v: Node, _h: HitInfo, perfect: bool) -> void:
	if _mode != "parry":
		return
	_cur["result"] = "perfect" if perfect else "late"


func _physics_process(_delta: float) -> void:
	_f += 1
	if _done:
		return
	if _f < 4:
		return
	match _mode:
		"greaves":
			_greaves()
		"parry":
			_parry()
		"feel":
			_feel()
		"shots":
			_shots_tick()
		"jumps":
			_jumps()
	if _done and _mode == "shots":
		return  # the last shot is saved in _process, which quits
	if _done:
		get_tree().quit()


# ------------------------------------------------------------------ greaves
func _greaves() -> void:
	if _f == 4:
		var t: TurretDummy = _lab.get("turret") as TurretDummy
		t.enabled = false
		_lab.call("apply_tape", {"walker": false})
		_hero.position = Vector2(80.0, 320.0)
		_hero.facing = 1
		if _args.get("gear", "ember_greaves") != "none":
			Loadout.test_mode = true
			Inventory.buy(&"ember_greaves")
			Inventory.equip(&"ember_greaves")
		Events.greaves_top_speed.connect(func(on: bool) -> void: _rows.append({"event": "top_speed", "on": on, "t": _f - 10}))
		return
	if _f < 10:
		return
	var t2: int = _f - 10
	if t2 == 0:
		Input.action_press(&"move_right")
	if t2 == 70:
		Input.action_press(&"attack_a")
	if t2 == 72:
		Input.action_release(&"attack_a")
	if t2 == 100:
		Input.action_press(&"jump")
	if t2 == 104:
		Input.action_release(&"jump")
	_rows.append({"t": t2, "vx": snappedf(_hero.velocity.x, 0.1), "state": String(_hero.state), "x": snappedf(_hero.global_position.x, 0.01)})
	if t2 >= 150:
		Input.action_release(&"move_right")
		var curve: Array = []
		var events: Array = []
		for r: Dictionary in _rows:
			if r.has("event"):
				events.append(r)
			else:
				curve.append(r["vx"])
		print("GREAVES_CURVE ", JSON.stringify({"vx": curve, "events": events}))
		_done = true


# ------------------------------------------------------------------ parry
func _parry() -> void:
	var t: TurretDummy = _lab.get("turret") as TurretDummy
	if _f == 4:
		_lab.call("apply_tape", {"walker": false})
		t.pattern = [&"gold"]
		t.period_f = 90
		t.speed_px_f = _speed
		t.position.x = 900.0
		_hero.position = Vector2(740.0, 320.0)
		_hero.facing = 1
		_hero.combat.set_slot(&"a", &"ferrum")
		return
	Input.action_release(&"parry")
	_hero.hp = _hero.max_hp
	if _hero.global_position.x > 760.0 or _hero.global_position.x < 700.0:
		_hero.global_position.x = 740.0
	_hero.facing = 1
	# a new shot: plan the press
	if t.shots > _shots_seen and t.last_shot != null:  # pooled shots are reused: count the turret's shots instead
		_shots_seen = t.shots
		_close_shot()
		_shot = t.last_shot
		_shot_n += 1
		_cur = {"result": "hit", "err": 0}
		_hp_before = _hero.hp
		var e: int = _errs[_err_i]
		var err: int = _rng.randi_range(-e, e)
		_cur["err"] = err
		var front: float = _hero.global_position.x + Hero.HALF_W
		var ticks: int = floori((_shot.global_position.x - _shot.half - front) / float(_speed))
		_press_at = _f + ticks - (3 + err)
	if _press_at == _f:
		Input.action_press(&"parry")
	if _err_i >= _errs.size():
		print("PARRY_RESULT ", JSON.stringify({"speed": _speed, "by_err": _res}))
		_done = true
	if _f > 60000:
		_done = true


func _close_shot() -> void:
	if _cur.is_empty():
		return
	var key: String = str(_errs[mini(_err_i, _errs.size() - 1)])
	if not _res.has(key):
		_res[key] = {"perfect": 0, "late": 0, "hit": 0, "n": 0}
	var r: Dictionary = _res[key]
	r[_cur["result"]] = int(r[_cur["result"]]) + 1
	r["n"] = int(r["n"]) + 1
	_cur = {}
	if int(r["n"]) >= SHOTS_PER:
		_err_i += 1


# ------------------------------------------------------------------ feel
## The input script: [tick, action, down]
const FEEL_SCRIPT: Array = [
	[0, "move_right", true], [90, "move_right", false],  # run 1.5 s, stop
	[120, "move_left", true], [150, "move_left", false],  # short run left
	[151, "move_right", true], [200, "move_right", false],  # instant reversal
	[230, "move_right", true], [240, "jump", true], [266, "jump", false], [300, "move_right", false],  # run-jump-land
	[330, "move_right", true], [345, "dash", true], [347, "dash", false], [400, "move_right", false],  # run + dash
	[430, "jump", true], [456, "jump", false],  # standing full jump
	[480, "move_left", true], [482, "move_left", false], [484, "move_left", true], [560, "move_left", false],  # tap then run left
]


func _feel() -> void:
	if _f == 4:
		(_lab.get("turret") as TurretDummy).enabled = false
		_lab.call("apply_tape", {"walker": false, "straw_a_x": 1560.0, "straw_b_x": 1580.0})
		_hero.position = Vector2(500.0, 320.0)
		_hero.facing = 1
		for g: String in _args.get("gear", "").split(",", false):
			Loadout.test_mode = true
			Inventory.buy(StringName(g))
			Inventory.equip(StringName(g))
		return
	if _f == 8 and _cam != null:
		_cam.call(&"reset")
		return
	if _f < 20:
		return
	var t2: int = _f - 20
	for s: Array in FEEL_SCRIPT:
		if int(s[0]) == t2:
			if bool(s[2]):
				Input.action_press(StringName(String(s[1])))
			else:
				Input.action_release(StringName(String(s[1])))
	if t2 >= 600 and t2 <= 700 and t2 % 12 == 0:
		_hero.facing = -_hero.facing  # aim turns while standing (an attack, cast or parry faces the mouse)
	var hx: float = _hero.global_position.x
	var cx: float = _cam.global_position.x if _cam != null else 0.0
	var anim: String = ""
	if _hero.visual != null and _hero.visual.has_method(&"current_anim"):
		anim = str(_hero.visual.call(&"current_anim"))
	elif _hero.visual != null and _hero.visual.sprite != null and _hero.visual.sprite is AnimatedSprite2D:
		anim = String((_hero.visual.sprite as AnimatedSprite2D).animation) + ":" + str((_hero.visual.sprite as AnimatedSprite2D).frame)
	_rows.append({"t": t2, "hx": snappedf(hx, 0.01), "sx": roundi(hx) - roundi(cx), "sy": roundi(_hero.global_position.y) - (roundi(_cam.global_position.y) if _cam != null else 0),
		"vx": snappedf(_hero.velocity.x, 0.1), "vy": snappedf(_hero.velocity.y, 0.1), "st": String(_hero.state), "anim": anim, "face": _hero.facing,
		"cx": roundi(cx), "cy": roundi(_cam.global_position.y) if _cam != null else 0})
	if t2 >= 720:
		var sorted: Array = Array(_dts)
		sorted.sort()
		var over: int = 0
		for d: float in _dts:
			if d > 0.020:
				over += 1
		print("FRAME_TIMES ", JSON.stringify({"frames": _dts.size(), "over_20ms": over, "max_ms": snappedf(float(sorted.back()) * 1000.0, 0.1) if not sorted.is_empty() else 0.0,
			"p99_ms": snappedf(float(sorted[int(sorted.size() * 0.99)]) * 1000.0, 0.1) if not sorted.is_empty() else 0.0, "spikes": _spikes, "physics_steps_per_frame": _steps, "refresh_hz": DisplayServer.screen_get_refresh_rate()}))
		print("FEEL_ROWS ", JSON.stringify(_rows))
		_done = true


# ------------------------------------------------------------------ shots (windowed)
var _queue: Array[String] = []
var _meta: Dictionary = {}
var _quit_after: bool = false


func _tag() -> String:
	return _args.get("tag", _args.get("scene", "warp"))


func _snap(name: String) -> void:
	var sp: Vector2 = _hero.global_position - (_cam.global_position if _cam != null else Vector2.ZERO) + Vector2(320.0, 180.0)
	_meta[name] = [roundi(sp.x), roundi(sp.y), String(_hero.state), _hero.facing]
	_queue.append(name)


var _dts: PackedFloat32Array = PackedFloat32Array()
var _spikes: Array = []
var _steps: Dictionary = {}  ## physics steps per drawn frame -> frames (1 everywhere = smooth; 0 / 2 = a held or a doubled frame)
var _last_pf: int = -1


func _process(delta: float) -> void:
	if _mode == "feel":
		_dts.append(delta)
		var pf: int = Engine.get_physics_frames()
		if _last_pf >= 0 and _f > 20:
			var k: String = str(pf - _last_pf)
			_steps[k] = int(_steps.get(k, 0)) + 1
		_last_pf = pf
		if delta > 0.020:
			_spikes.append([_f, snappedf(delta * 1000.0, 0.1), String(_hero.state) if _hero != null else ""])
	if _mode == "shots":
		_hide_for_cover()
	if _mode != "shots" or _queue.is_empty():
		return
	var names: Array[String] = _queue.duplicate()
	_queue.clear()
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://proofs/r10/b/raw"))
	for n: String in names:
		img.save_png("res://proofs/r10/b/raw/%s_%s.png" % [_tag(), n])
	if _done and _queue.is_empty():
		var f: FileAccess = FileAccess.open("res://proofs/r10/b/raw/%s.json" % _tag(), FileAccess.WRITE)
		f.store_string(JSON.stringify(_meta))
		f.close()
		get_tree().quit()


func _shots_tick() -> void:
	var sc: String = _args.get("scene", "warp")
	var t: TurretDummy = _lab.get("turret") as TurretDummy
	if _f == 4:
		_lab.call("apply_tape", {"walker": false})
		t.enabled = sc == "parry"
		_hero.position = Vector2(900.0 if sc != "parry" else 740.0, 320.0)  # clear of the straw dummies
		_hero.facing = 1
		Loadout.test_mode = true
		for g: String in _args.get("gear", "").split(",", false):
			Inventory.buy(StringName(g))
			Inventory.equip(StringName(g))
		_lab.call("apply_tape", {"straw_a_x": 1560.0, "straw_b_x": 1580.0})
		if sc == "warp":
			Inventory.buy(&"veil_hollow")
			Inventory.equip(&"veil_hollow")
		if sc == "dust":
			Inventory.buy(&"ember_greaves")
			Inventory.equip(&"ember_greaves")
		if sc == "parry":
			t.pattern = [&"gold"]
			t.period_f = 60
			t.speed_px_f = 3
			t.position.x = 900.0
			_hero.combat.set_slot(&"a", &"ferrum")
		return
	if _f < 12:
		return
	var k: int = _f - 12
	match sc:
		"warp":
			if k == 0:
				Input.action_press(&"move_right")
			if k == 40:
				Input.action_press(&"dash")
			if k == 42:
				Input.action_release(&"dash")
			if k >= 38 and k <= 56:
				_snap(str(k))
			if k == 56:
				Input.action_release(&"move_right")
				_done = true
		"dust":
			if k == 0:
				Input.action_press(&"move_right")
			if k >= 60 and k <= 84 and k % 2 == 0:
				_snap(str(k))
			if k == 84:
				Input.action_release(&"move_right")
				_done = true
		"parry":
			Input.action_release(&"parry")
			var shot: Projectile = t.last_shot
			if shot != null and shot.active and shot.team == &"enemy" and _press_at < 0:
				var front: float = _hero.global_position.x + Hero.HALF_W
				if shot.global_position.x - shot.half - front <= 54.0:  # early: the parry box catches it about 40 px in front
					Input.action_press(&"parry")
					_press_at = k
			if _press_at >= 0 and k == _press_at + 6:
				var names: Array[String] = []
				for c: Node in FxSpawner.fx_root(get_tree()).get_children():
					if c is Node2D:
						names.append("%s@%s" % [c.name, str((c as Node2D).global_position.round())])
				print("FX_AT_6 hero=", _hero.global_position.round(), " ", names)
			if _press_at >= 0 and k >= _press_at and k <= _press_at + 24 and (k - _press_at) % 2 == 0:
				_snap("%02d" % (k - _press_at))
			if _press_at >= 0 and k == _press_at + 24:
				_done = true
			if k > 400:
				_done = true
		"wings":
			if k == 0:
				Input.action_press(&"move_right")
			if k == 10:
				Input.action_press(&"jump")
			if k == 30:
				Input.action_press(&"attack_a")
			if k == 32:
				Input.action_release(&"attack_a")
			if k >= 20 and k <= 60 and k % 4 == 0:
				_snap(str(k))
			if k == 60:
				Input.action_release(&"jump")
				Input.action_release(&"move_right")
				_done = true


## The cover measure's plates (after the physics tick, before the frame is drawn): --no_fx hides every effect, --hide_hero hides him.
func _hide_for_cover() -> void:
	if _args.has("no_fx"):
		var roots: Array[Node] = [_lab.get_node("Effects"), FxSpawner.fx_root(get_tree())]
		for r: Node in roots:
			for c: Node in r.get_children():
				if c is CanvasItem and (c is AnimatedSprite2D or c is Sprite2D or c is ParryLine or c is WarpStreak or c is SpeedLines or r == roots[0]):
					(c as CanvasItem).visible = false
	if _args.has("hide_hero"):
		_hero.visible = false


# ------------------------------------------------------------------ jumps (movement lab: a room taller than the screen)
## Stand, then 3 full jumps in place: prints JUMPS {cam_y_travel, hero_rise} (the camera's vertical travel over the 3 jumps).
func _jumps() -> void:
	if _f < 30:
		return
	var k: int = _f - 30
	if k % 70 == 0 and k < 210:
		Input.action_press(&"jump")
	if k % 70 == 30:
		Input.action_release(&"jump")
	var cy: int = roundi(_cam.global_position.y)
	_rows.append([cy, roundi(_hero.global_position.y)])
	if k >= 230:
		var travel: int = 0
		var lo: int = 1 << 20
		var hi: int = -(1 << 20)
		for i: int in range(1, _rows.size()):
			travel += absi(int(_rows[i][0]) - int(_rows[i - 1][0]))
			lo = mini(lo, int(_rows[i][1]))
			hi = maxi(hi, int(_rows[i][1]))
		print("JUMPS ", JSON.stringify({"cam_y_travel_px": travel, "hero_rise_px": hi - lo}))
		_done = true
