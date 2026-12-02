extends Node
## Run 58 F: THE DEATH-TO-CONTROL PROBE (capture-free). For each spot (a JUMP TO id) it plays INTO the spot (the jump, then it holds right
## until the hero moves: the first visit's control, an entrance skipped by the hold where one is skippable; then 90 more ticks to the right,
## into the room or the fight), kills him (a lethal Hero.take_hit), and counts from the lethal hit to the FIRST ACCEPTED INPUT: it taps right, then left,
## 4 ticks in every 8 (a tap never makes a 30-tick hold, so no hold-to-skip fires) and control is the first tick a tap moves the hero
## (> 0.3 px, the same hero two ticks running, not hurt / stagger / dead, no input lock). Twice per spot: the second death is the retry's.
## Per death: ticks (game time at 60 Hz), the wall seconds a player at 60 Hz feels (every frame counted at max(its wall time, 16.7 ms):
## a reload's long frame counts whole), whether the scene reloaded, the ticks from the reload to control (> 60 = the entrance or a hold
## replayed), the worst frame in the window, Beats playing after the reload (an entrance beat), and the arena's own entrance flags.
## Run: python tools/r58f/death_probe.py [--spots=a,b] [--f2.<row>=<v>] (a windowed Godot through godot_slot, its own user://).

const DEFAULT_SPOTS: Array[String] = ["forest_wake", "deep_mid", "snow_s1", "snow_s4", "wasteland_w1", "wasteland_w2", "sapheart", "snow_boss46", "wasteland_r57_trench", "wasteland_eye_trench"]
const SETTLE_F: int = 30  ## ticks after the jump before the hold starts
const FIRST_CAP_F: int = 2400  ## 40 s: no control on the first visit = the spot is reported and skipped
const INTO_F: int = 90  ## ticks held right after the first control (into the room or the fight)
const DEAD_CAP_F: int = 1500  ## 25 s: no control after a death
const WATCH_F: int = 260  ## every death is watched this long at least: a respawn that moves, then a reload at RESTART_F (110), counts only from the reload
const TAP_ON: int = 4
const TAP_EVERY: int = 8
const DEATHS: int = 2
const MOVED_PX: float = 0.3

var driver: bool = false
var spots: Array[String] = []
var out_path: String = ""
var t: int = 0
var phase: StringName = &"idle"
var phase_t: int = 0
var spot_i: int = -1
var death_n: int = 0
var results: Array = []
var cur: Dictionary = {}
var _death_seen: bool = false
var _last_us: int = 0
var _hero_id: int = 0
var _hero_x: float = 0.0
var _scene_id: int = 0
var _right: bool = false
var _left: bool = false
var _kill_tries: int = 0


func _ready() -> void:
	if driver:
		_setup()
		return
	var d: Node = Node.new()
	d.set_script(load("res://tools/r58f/death_probe.gd"))
	d.set(&"driver", true)
	d.name = "R58FDeathProbe"
	get_tree().root.add_child.call_deferred(d)


func _setup() -> void:
	Loadout.persist = false
	Loadout.save_path = ""
	F2Tunables.persist = false
	SkillNodes.persist = false
	Beats.persist = false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_path = a.trim_prefix("--out=")
		elif a.begins_with("--spots="):
			for s: String in a.trim_prefix("--spots=").split(",", false):
				spots.append(s)
	if spots.is_empty():
		spots = DEFAULT_SPOTS.duplicate()
	if out_path == "":
		out_path = ProjectSettings.globalize_path("res://proofs/r58/f/death_probe.json")
	DirAccess.make_dir_recursive_absolute(out_path.get_base_dir())
	Story.headless_on = true
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	CheatsPage.register_f2()
	process_physics_priority = -100  # its presses are down before the hero's tick, as a key press is
	Events.hero_died.connect(func(_p: Vector2) -> void: _death_seen = true)
	_next_spot()


func _hero() -> Hero:
	return get_tree().get_first_node_in_group(&"hero") as Hero


func _press(on: bool, left: bool = false) -> void:
	var want_r: bool = on and not left
	var want_l: bool = on and left
	if want_r != _right:
		_right = want_r
		if want_r:
			Input.action_press(&"move_right")
		else:
			Input.action_release(&"move_right")
	if want_l != _left:
		_left = want_l
		if want_l:
			Input.action_press(&"move_left")
		else:
			Input.action_release(&"move_left")


func _next_spot() -> void:
	_press(false)
	spot_i += 1
	if spot_i >= spots.size():
		_finish()
		return
	cur = {"spot": spots[spot_i], "first_ctrl_f": -1, "deaths": [], "scene": ""}
	results.append(cur)
	print("R58F_PROBE spot %s" % spots[spot_i])
	if not JumpTo.go(get_tree(), spots[spot_i]):
		cur["error"] = "no such jump"
		_next_spot.call_deferred()
		return
	_set_phase(&"first")


func _set_phase(p: StringName) -> void:
	phase = p
	phase_t = 0


## True on the tick a press moved this same hero: control is back.
func _moved(h: Hero) -> bool:
	if h == null or not is_instance_valid(h):
		_hero_id = 0
		return false
	var id: int = h.get_instance_id()
	var x: float = h.global_position.x
	var same: bool = id == _hero_id
	var dx: float = x - _hero_x
	_hero_id = id
	_hero_x = x
	if not same:
		return false
	if String(h.state) in ["hurt", "stagger", "dead"] or h.input.is_locked() or get_tree().paused:
		return false
	return absf(dx) > MOVED_PX  # either way: a wall on one side never hides control (the taps go right, then left)


func _physics_process(_delta: float) -> void:
	if not driver:
		return
	t += 1
	phase_t += 1
	var now_us: int = Time.get_ticks_usec()
	var frame_ms: float = 0.0 if _last_us == 0 else float(now_us - _last_us) / 1000.0
	_last_us = now_us
	var scene: Node = get_tree().current_scene
	var sid: int = scene.get_instance_id() if scene != null else 0
	var reloaded: bool = sid != _scene_id
	_scene_id = sid
	var h: Hero = _hero()
	match phase:
		&"first":
			if phase_t < SETTLE_F:
				_press(false)
				_moved(h)
				return
			_press(true)
			if _moved(h):
				cur["first_ctrl_f"] = phase_t
				cur["scene"] = scene.scene_file_path if scene != null else ""
				_death_seen = false  # a death signal from the jump's own scene change is not his
				_set_phase(&"into")
			elif phase_t > FIRST_CAP_F:
				cur["error"] = "no control on the first visit in %d s" % (FIRST_CAP_F / 60)
				_next_spot()
		&"into":
			_press(true)
			_moved(h)
			if _death_seen and h != null and is_instance_valid(h) and String(h.state) == "hurt":  # he died on his own on the way in: that is the death
				_start_dead(h, true)
			elif phase_t >= INTO_F:
				_press(false)
				_kill_tries = 0
				_set_phase(&"kill")
			else:
				_death_seen = false
		&"kill":
			_press(false)
			_death_seen = false
			if h != null and is_instance_valid(h):
				h.take_hit(h.hp + 999, h.global_position + Vector2(-24.0 * float(h.facing), 0.0))
			_kill_tries += 1
			if _death_seen:
				_start_dead(h, false)
			elif _kill_tries > 120:
				cur["error"] = "the hero would not die (state %s)" % (String(h.state) if h != null else "none")
				_next_spot()
		&"dead":
			var d: Dictionary = cur["deaths"][cur["deaths"].size() - 1]
			d["player_ms"] = float(d["player_ms"]) + maxf(frame_ms, 1000.0 / 60.0)
			d["worst_ms"] = maxf(float(d["worst_ms"]), frame_ms)
			if reloaded and phase_t > 1:
				if not d.has("reloads"):
					d["reloads"] = []
				(d["reloads"] as Array).append([phase_t, scene.scene_file_path.get_file() if scene != null else "null"])
				d["reload_f"] = phase_t
				d["scene"] = scene.scene_file_path if scene != null else ""
				d["ctrl_f"] = -1  # a move before the reload was not control: the room came back after it
				d["early_move_f"] = int(d.get("early_move_f", -1)) if int(d.get("early_move_f", -1)) >= 0 else int(d.get("_first_move", -1))
			_trace(d, h, phase_t)
			if int(d["reload_f"]) >= 0 and Beats.is_playing():
				d["beat_after_reload"] = String(Beats.current())
			if int(d["reload_f"]) >= 0 and scene != null:
				_read_entrance_flags(scene, d)
			var ph: int = phase_t % (TAP_EVERY * 2)
			var moved: bool = _moved(h)
			_press(ph < TAP_ON or (ph >= TAP_EVERY and ph < TAP_EVERY + TAP_ON), ph >= TAP_EVERY)
			if moved and int(d["ctrl_f"]) < 0:
				d["ctrl_f"] = phase_t
				if int(d.get("_first_move", -1)) < 0:
					d["_first_move"] = phase_t
				d["ctrl_s_player"] = snappedf(float(d["player_ms"]) / 1000.0, 0.01)
				d["ctrl_s_ticks"] = snappedf(float(phase_t) / 60.0, 0.01)
				d["reload_to_ctrl_f"] = phase_t - int(d["reload_f"]) if int(d["reload_f"]) >= 0 else -1
			if int(d["ctrl_f"]) >= 0 and phase_t >= WATCH_F:
				print("R58F_PROBE %s death %d: control after %d ticks (%.2f s as played), reload %d, worst frame %.0f ms" % [cur["spot"], death_n, phase_t, float(d["player_ms"]) / 1000.0, int(d["reload_f"]), float(d["worst_ms"])])
				_press(false)
				if death_n >= DEATHS:
					_next_spot()
				else:
					_set_phase(&"into")
			elif phase_t > DEAD_CAP_F:
				d["error"] = "no control in %d s after the death" % (DEAD_CAP_F / 60)
				_next_spot()


func _start_dead(h: Hero, own: bool) -> void:
	death_n = (cur["deaths"] as Array).size() + 1
	_death_seen = false
	var d: Dictionary = {"n": death_n, "own_death": own, "ctrl_f": -1, "player_ms": 0.0, "worst_ms": 0.0, "reload_f": -1, "scene": "", "beat_after_reload": "", "flags": {}, "at": [h.global_position.x, h.global_position.y] if h != null and is_instance_valid(h) else []}
	(cur["deaths"] as Array).append(d)
	_hero_id = h.get_instance_id() if h != null and is_instance_valid(h) else 0
	_hero_x = h.global_position.x if h != null and is_instance_valid(h) else 0.0
	_set_phase(&"dead")


## A compact trace of the death window: one line each time the hero's state, his input locks, the hero node or the scene changes.
func _trace(d: Dictionary, h: Hero, at: int) -> void:
	var sig: String = "none"
	if h != null and is_instance_valid(h):
		sig = "%s|%s|%d" % [String(h.state), ",".join(PackedStringArray((h.input.get(&"_locks") as Dictionary).keys())) if h.input.get(&"_locks") is Dictionary else "", h.get_instance_id() % 10000]
	var sc: Node = get_tree().current_scene
	sig += "|" + (sc.scene_file_path.get_file() if sc != null else "-") + ("|paused" if get_tree().paused else "") + ("|beat:" + String(Beats.current()) if Beats.is_playing() else "")
	if String(d.get("_sig", "")) != sig:
		d["_sig"] = sig
		if not d.has("trace"):
			d["trace"] = []
		if (d["trace"] as Array).size() < 40:
			(d["trace"] as Array).append("%d %s" % [at, sig])


## The arenas' own "the entrance is playing" flags (read, never written): Rimefang's shaft, the new boss, the Eye, the Forest boss.
func _read_entrance_flags(scene: Node, d: Dictionary) -> void:
	var fl: Dictionary = d["flags"]
	for k: StringName in [&"entrance_on", &"entrance_f", &"_approach_f", &"_r54_wake_f", &"phase"]:
		var v: Variant = scene.get(k)
		if v == null:
			continue
		var key: String = String(k)
		if v is bool and v:
			fl[key] = true
		elif (v is int) and int(v) > int(fl.get(key + "_max", -999999)):
			fl[key + "_max"] = int(v)


func _finish() -> void:
	_press(false)
	var f: FileAccess = FileAccess.open(out_path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"results": results, "ticks": t}, " "))
		f.close()
	print("R58F_PROBE_DONE %s" % out_path)
	get_tree().quit(0)
