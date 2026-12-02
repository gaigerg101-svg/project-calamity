extends Node
## Bridge: drives the game from a JSON input tape at a fixed 60 Hz and writes a
## per-frame state log. Powers replay tests, feel fingerprints, captures and
## bug repro. Runs before every other node each physics tick (priority -1000).
##
## Tape format (frames are physics ticks counted from play start):
##   {"name": "jump_test", "length": 120, "preset": "crisp",      # movement preset (F9 tapes always store it; a tape FILE
##                                                                  # without one plays on Crisp, the pre-Day-01 default)
##    "relics": ["rampart", "sigh"],                               # optional: exactly these movement relics are ON (F9 tapes store them)
##    "holds": {"move_right": [[0, 60]], "jump": [[10, 52], [80, 83]]},
##    "strength": {"move_right": [[0, 30, 0.5]]},      # optional analog spans
##    "playtest": {"god": true, "show_hitboxes": true},  # optional: playtest menu values for the run (PlaytestMenu ids)
##    "mouse": [[0, 60, 40.0, -40.0]]}                   # optional (Day 02): the aim, see below
## A hold [a, b] presses on frame a and releases on frame b (b exclusive).
##
## AIM (Day 02, game/components/input_sampler.gd): "mouse" spans [from, to, dx, dy] say where the mouse (or a stick) points
## during frames from..to-1, as an offset in px from the hero's chest (28 px above its origin; +x right, +y down, 0.1 px steps).
## The hero's InputSampler turns it into `aim`. Frames outside every span aim by the held direction keys, else the facing, so a
## tape without "mouse" (every tape made before Day 02) replays exactly as before with aim = facing. While a tape plays the real
## mouse is ignored. F9 recordings store the aim the hero actually used each tick. (The older "aim" key, world POINTS
## [from, to, x, y] for the grapple only, is unchanged and still read by game/relics/grapple.gd.)
##
## While the tree is paused (the playtest menu is open) the tape does not advance: no frame, no presses, no log row
## and no recorded frame, so a tape stays in step with the hero's own ticks (a frame step is an unpaused tick).
##
## Command line (after `--`): --tape=res://tests/tapes/x.json
##   --log=user://logs/x.json   --quit-after-tape   --record (F9 toggles too)

signal tape_finished(log: Array[Dictionary])

const ACTIONS: Array[StringName] = [
	&"move_left", &"move_right", &"move_up", &"move_down", &"jump", &"attack_a",
	&"attack_b", &"dash", &"parry", &"interact", &"vial", &"pause", &"grapple",
]

var frame: int = -1  ## ticks since the tape started (-1 = no tape)
var playing: bool = false
var tape: Dictionary = {}
var log_rows: Array[Dictionary] = []
var events: Array[Dictionary] = []  ## one-off facts systems report with event(): the unlock ceremony beats, a wall that broke ...
var watched: Array[Node] = []
var playtest: Dictionary = {}  ## the playtest menu's values that differ from their defaults (PlaytestMenu.changes())
var extra: Dictionary = {}  ## Run 34 T: keys the next saved tape also carries (TestTools: "jump", the beat a take started at)
var log_path: String = ""
var quit_after_tape: bool = false

var _held: Dictionary[StringName, float] = {}
var _length: int = 0
var _late: Node = null
var _recording: bool = false
var _rec_frame: int = 0
var _rec_spans: Dictionary[StringName, Array] = {}
var _rec_open: Dictionary[StringName, int] = {}
var _rec_preset: String = ""  ## movement preset in force when the recording started (stored in the tape)
var _rec_cur_preset: String = ""
var _rec_relics: Array = []  ## relics that were on when the recording started (stored in the tape)
var _rec_switches: Array = []  ## [[frame, preset_id], ...] F3 presses during the recording (noted, not replayed)
var _play_snapped: bool = false  ## the log header's preset and relics were taken when the tape started
var _play_preset: String = ""
var _play_relics: Array = []
var _mouse_src: Variant = null  ## the tape's "mouse" array the sorted copy below was made from
var _mouse_spans: Array = []  ## its spans sorted by start frame
var _mouse_i: int = 0  ## first span that may still cover the current frame
var _rec_mouse: Array = []  ## finished aim spans of the recording [[from, to, dx, dy], ...]
var _rec_mouse_open: Array = []  ## the span being recorded: [from, last_frame, dx, dy], or empty


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_physics_priority = -1000
	_late = _LateLogger.new()
	_late.name = "LateLogger"
	_late.process_physics_priority = 1000
	add_child(_late)
	var args: Dictionary[String, String] = cmdline()
	if args.has("log"):
		log_path = args["log"]
	quit_after_tape = args.has("quit-after-tape")
	if args.has("record"):
		start_recording()
	if args.has("tape"):
		var t: Dictionary = load_tape(args["tape"])
		if not t.is_empty():
			play(t)


## User args after `--` as {key: value} ("--a=b" -> a: b, "--flag" -> flag: "").
static func cmdline() -> Dictionary[String, String]:
	var out: Dictionary[String, String] = {}
	for a: String in OS.get_cmdline_user_args():
		var s: String = a.trim_prefix("--")
		var eq: int = s.find("=")
		if eq >= 0:
			out[s.substr(0, eq)] = s.substr(eq + 1)
		else:
			out[s] = ""
	return out


static func load_tape(path: String) -> Dictionary:
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("Bridge: cannot open tape %s" % path)
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if parsed is Dictionary:
		var d: Dictionary = parsed
		if not d.has("preset"):
			# made before Day 01, when Crisp was the default: it replays unchanged. A NEW tape must name its preset (Classic is
			# the default now), so the fall-back is loud: tests/movement_presets_test fails on any tape file without one.
			push_warning("Bridge: tape %s names no preset; it plays on '%s'" % [path, Hero.LEGACY_TAPE_PRESET])
			d["preset"] = Hero.LEGACY_TAPE_PRESET
		return d
	push_error("Bridge: tape %s is not a JSON object" % path)
	return {}


func play(t: Dictionary) -> void:
	release_all()
	tape = t
	# a tape names the movement preset it was made under; a hero that already exists switches to it,
	# a hero created later picks it itself (Hero._pick_preset) so replay and live play match
	var want: String = String(t.get("preset", ""))
	if want != "":
		for n: Node in watched:
			if is_instance_valid(n) and n.has_method("load_preset") and String(n.get("preset_id")) != want:
				n.call("load_preset", want)
	# the same for relics: a tape that names them sets exactly those on every hero that exists
	if t.has("relics"):
		for n: Node in watched:
			if is_instance_valid(n) and "relics" in n:
				(n.get("relics") as RelicSet).set_from(t["relics"] as Array)
	_length = int(t.get("length", 0))
	_mouse_src = null
	_mouse_i = 0
	frame = -1
	_play_snapped = false  # taken at tick 0 (not here: a hero a test just dropped is still alive until the end of the frame)
	log_rows.clear()
	events.clear()
	playing = true


func stop() -> void:
	playing = false
	_play_snapped = false
	release_all()


func watch(n: Node) -> void:
	if not watched.has(n):
		watched.append(n)


func unwatch(n: Node) -> void:
	watched.erase(n)


func release_all() -> void:
	for a: StringName in _held:
		Input.action_release(a)
	_held.clear()


func _physics_process(_delta: float) -> void:
	if get_tree().paused:
		return  # the playtest menu (or a frame step's paused gap): nothing advances
	if _recording:
		_record_tick()
	if not playing:
		return
	frame += 1
	if not _play_snapped:
		_snap_header()  # a hero made after play() (it picks the tape's preset and relics itself) is there by tick 0
	if frame >= _length:
		_finish()
		return
	var want: Dictionary[StringName, float] = _wanted(frame)
	for a: StringName in _held.keys():
		if not want.has(a):
			Input.action_release(a)
			_held.erase(a)
	for a: StringName in want:
		if not _held.has(a) or not is_equal_approx(_held[a], want[a]):
			Input.action_press(a, want[a])
			_held[a] = want[a]


## The tape's aim at the current frame: the offset (a Vector2, px from the hero's chest) of the "mouse" span that covers it, or
## null (no tape, or no span: aim by keys / facing). Read by InputSampler once per hero tick; frames only move forward.
func tape_mouse_offset() -> Variant:
	if not playing or frame < 0 or not tape.has("mouse"):
		return null
	var raw: Variant = tape["mouse"]
	if not (raw is Array):
		return null
	if not is_same(raw, _mouse_src):
		_mouse_src = raw
		_mouse_spans = (raw as Array).duplicate()
		_mouse_spans.sort_custom(func(a: Array, b: Array) -> bool: return int(a[0]) < int(b[0]))
		_mouse_i = 0
	while _mouse_i < _mouse_spans.size() and frame >= int((_mouse_spans[_mouse_i] as Array)[1]):
		_mouse_i += 1
	var i: int = _mouse_i
	while i < _mouse_spans.size() and int((_mouse_spans[i] as Array)[0]) <= frame:
		var s: Array = _mouse_spans[i]
		if frame < int(s[1]):
			return Vector2(float(s[2]), float(s[3]))
		i += 1
	return null


func _wanted(f: int) -> Dictionary[StringName, float]:
	var want: Dictionary[StringName, float] = {}
	var holds: Dictionary = tape.get("holds", {})
	for a: String in holds:
		for span: Array in holds[a]:
			if f >= int(span[0]) and f < int(span[1]):
				want[StringName(a)] = 1.0
	var strength: Dictionary = tape.get("strength", {})
	for a: String in strength:
		for span: Array in strength[a]:
			if f >= int(span[0]) and f < int(span[1]):
				want[StringName(a)] = float(span[2])
	return want


## Runs after every other node each tick (the late logger): the state log row, then the recorded aim.
func _late_tick() -> void:
	_log_tick()
	_record_aim()


func _log_tick() -> void:
	if not playing or frame < 0 or get_tree().paused:
		return
	var row: Dictionary = {"f": frame}
	for n: Node in watched:
		if is_instance_valid(n) and n.has_method("log_state"):
			row[String(n.name)] = n.call("log_state")
	log_rows.append(row)


func _finish() -> void:
	playing = false
	release_all()
	if log_path != "":
		write_log(log_path)
	tape_finished.emit(log_rows)
	if quit_after_tape:
		get_tree().quit(0)


func write_log(path: String) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_error("Bridge: cannot write log %s" % path)
		return
	f.store_string(JSON.stringify({"tape": tape.get("name", ""), "header": header(), "rows": log_rows, "events": events}))


## Log header: the machine facts a feel judgement depends on (night 01 block B). refresh_hz is the monitor
## refresh rate (headless reports -1). A rate that is not a multiple of 60 means uneven frame repeats
## (60 Hz physics on a 144 Hz screen shows each tick 2 or 3 times).
func header() -> Dictionary:
	var hz: float = DisplayServer.screen_get_refresh_rate()
	return {
		"preset": _play_preset if _play_snapped else active_preset(),
		"relics": _play_relics.duplicate() if _play_snapped else active_relics(),
		"refresh_hz": hz,
		"physics_hz": Engine.physics_ticks_per_second,
		"vsync": int(DisplayServer.window_get_vsync_mode()),
		"uneven_pacing": hz > 61.0 and absf(hz / 60.0 - roundf(hz / 60.0)) > 0.02,
		"playtest": playtest.duplicate(),
	}


## A one-off fact for the log: event(&"ceremony", {"beat": "touch"}) adds {"f": frame, "kind": "ceremony", "beat": "touch"}.
## Tests read `events`; write_log() stores them next to the rows.
func event(kind: StringName, data: Dictionary = {}) -> void:
	var row: Dictionary = {"f": frame, "kind": String(kind)}
	row.merge(data)
	events.append(row)


## The header of a tape log is what the tape STARTED with: preset and relics are taken once at tick 0 (the per-row
## "rel" key keeps the live state, so an F2 toggle or a ceremony mid-tape never makes the header lie).
func _snap_header() -> void:
	if watched.is_empty():
		return
	_play_preset = active_preset()
	_play_relics = active_relics()
	_play_snapped = true


## The movement relics of the first watched node that has some (the hero): ["rampart", "sigh"] or [].
func active_relics() -> Array:
	for n: Node in watched:
		if is_instance_valid(n) and n.is_inside_tree() and "relics" in n:
			var out: Array = []
			for id: StringName in (n.get("relics") as RelicSet).ids_on():
				out.append(String(id))
			return out
	return []


## The movement preset of the first watched node that has one (the hero), or "" when there is none yet.
func active_preset() -> String:
	for n: Node in watched:
		if is_instance_valid(n) and n.is_inside_tree() and "preset_id" in n:
			return String(n.get("preset_id"))
	return ""


# ---------------------------------------------------------------- recording
func _unhandled_key_input(event: InputEvent) -> void:
	var k: InputEventKey = event as InputEventKey
	# R59F begin
	if k != null and k.physical_keycode == KEY_F9 and not (not R59Scope.title() or Loadout.test_mode):  # Run 59 F (N16): F9 only with TEST MODE when UI > R59 TITLE is ON
		return
	# R59F end
	if k != null and k.pressed and not k.echo and k.physical_keycode == KEY_F9:
		if _recording:
			stop_recording()
		else:
			start_recording()


func start_recording() -> void:
	_recording = true
	_rec_frame = 0
	_rec_spans.clear()
	_rec_open.clear()
	_rec_preset = active_preset()
	_rec_cur_preset = _rec_preset
	_rec_relics = active_relics()
	_rec_switches.clear()
	_rec_mouse.clear()
	_rec_mouse_open.clear()
	print("Bridge: recording tape (F9 to stop)")


## Run 34 T: drops a recording without saving it (a new JUMP TO starts a fresh one).
func cancel_recording() -> void:
	_recording = false
	_rec_spans.clear()
	_rec_open.clear()
	_rec_mouse.clear()
	_rec_mouse_open = []
	extra = {}


func is_recording() -> bool:
	return _recording


func _record_tick() -> void:
	var now: String = active_preset()
	if _rec_preset == "":
		_rec_preset = now  # --record starts before the hero exists: take the first preset we see
		_rec_cur_preset = now
	elif now != "" and now != _rec_cur_preset:
		_rec_switches.append([_rec_frame, now])  # F3 during the recording: a tape holds ONE preset, so this is only noted
		_rec_cur_preset = now
	for a: StringName in ACTIONS:
		var down: bool = Input.is_action_pressed(a)
		if down and not _rec_open.has(a):
			_rec_open[a] = _rec_frame
		elif not down and _rec_open.has(a):
			if not _rec_spans.has(a):
				_rec_spans[a] = []
			_rec_spans[a].append([_rec_open[a], _rec_frame])
			_rec_open.erase(a)
	_rec_frame += 1


## After the hero's tick: stores the aim the hero's InputSampler used this tick (only the mouse / stick ticks; the others
## are keys or facing and replay by themselves), merging equal neighbours into spans.
func _record_aim() -> void:
	if not _recording or get_tree().paused:
		return
	var f: int = _rec_frame - 1  # _record_tick() already counted this tick
	if f < 0:
		return
	var s: InputSampler = _watched_sampler()
	if s != null and s.aim_analog and s.aim_frame == Engine.get_physics_frames():
		var o: Vector2 = s.aim_offset
		if _rec_mouse_open.size() == 4 and int(_rec_mouse_open[1]) == f - 1 and float(_rec_mouse_open[2]) == o.x and float(_rec_mouse_open[3]) == o.y:
			_rec_mouse_open[1] = f
			return
		_close_mouse_span()
		_rec_mouse_open = [f, f, o.x, o.y]
	else:
		_close_mouse_span()


func _close_mouse_span() -> void:
	if _rec_mouse_open.size() == 4:
		_rec_mouse.append([int(_rec_mouse_open[0]), int(_rec_mouse_open[1]) + 1, _rec_mouse_open[2], _rec_mouse_open[3]])
	_rec_mouse_open = []


## The InputSampler of the first watched node that has one (the hero), or null.
func _watched_sampler() -> InputSampler:
	for n: Node in watched:
		if is_instance_valid(n) and "input" in n:
			var s: InputSampler = n.get("input") as InputSampler
			if s != null:
				return s
	return null


func stop_recording() -> String:
	_recording = false
	_close_mouse_span()
	for a: StringName in _rec_open:
		if not _rec_spans.has(a):
			_rec_spans[a] = []
		_rec_spans[a].append([_rec_open[a], _rec_frame])
	_rec_open.clear()
	var holds: Dictionary = {}
	for a: StringName in _rec_spans:
		holds[String(a)] = _rec_spans[a]
	var t: Dictionary = {"name": "recorded", "length": _rec_frame, "holds": holds}
	if _rec_preset != "":
		t["preset"] = _rec_preset
	if not _rec_relics.is_empty():
		t["relics"] = _rec_relics
		t["beats"] = true  # Run 13 C: this tape was made with beats on (a tape without the key plays without them)
	if not _rec_mouse.is_empty():
		t["mouse"] = _rec_mouse.duplicate(true)  # the aim the hero used (see the header)
	if not playtest.is_empty():
		t["playtest"] = playtest.duplicate()  # cheats and tuning changes in force at the end (replayed by the menu)
	if not _rec_switches.is_empty():
		t["preset_switches"] = _rec_switches.duplicate()
		push_warning("Bridge: the preset was switched during the recording; the tape replays under '%s' only" % _rec_preset)
	t.merge(extra, true)
	extra = {}
	var path: String = "user://tapes/rec_%s.json" % Time.get_datetime_string_from_system().replace(":", "-")
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(t, "  "))
	print("Bridge: saved tape %s (%d frames)" % [ProjectSettings.globalize_path(path), _rec_frame])
	return path


class _LateLogger:
	extends Node

	func _physics_process(_delta: float) -> void:
		(get_parent() as Node).call("_late_tick")
