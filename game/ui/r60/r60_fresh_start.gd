class_name R60FreshStart
extends Node
## Run 60 F (G3): a stranger's first minutes driven INSIDE a build (the exe too) with real key events (InputEventKey through
## Input.parse_input_event, as the OS sends them). Only with the user argument `--r60-fresh` (never in a player's launch): the title adds
## this node. It waits the title's intro out, picks NEW GAME (Enter), stands 1.5 s on the name card, Enter, then holds RIGHT through the home
## and the town (Q every half second for the lines and the doors, a jump when he stands still), into the yard, until its first lesson gate is
## OPEN. With `--r60-continue` it picks CONTINUE instead and reports where it lands. It writes user://r60f_fresh.json (times, scenes, the
## debug words seen in the visible text, the result) and six stills (sRGB) in user://r60f_fresh/, then quits with 0 (reached) or 1.
##   python tools/r60f/fresh_start.py --exe <exe> [--user=--f2.r60_frame=on,...]

const ARG: String = "--r60-fresh"
const ARG_CONTINUE: String = "--r60-continue"
const DIR: String = "user://r60f_fresh"
const FILE: String = "user://r60f_fresh.json"
const NAME_S: float = 1.5  ## a person reads the name card and keeps the default name
const LIMIT_S: float = 420.0
const DEBUG_WORDS: Array[String] = ["DIVE", "DEBUG", "TODO", "FIXME", "NaN", "null", "placeholder", "PLACEHOLDER", "(wip)", "WIP", "PLAYTEST", "BREAK"]  ## the walk's list (tools/bots/walkthrough.gd)
const YARD: String = "res://rooms/story/tutorial58/tutorial58.tscn"

var _cont: bool = false
var _phase: StringName = &"title"
var _t_start_ms: int = 0
var _t_new_game: int = -1
var _t_name: int = -1
var _shots: int = 0
var _scenes: Array[String] = []
var _texts: Dictionary = {}
var _debug: Array[String] = []
var _out: Dictionary = {}
var _held_right: bool = false
var _last_pos: Vector2 = Vector2.INF
var _still_f: int = 0
var _f: int = 0
var _yard_f: int = 0
var _quit_at: int = -1
var _quit_code: int = 0


static func wanted() -> bool:
	return OS.get_cmdline_user_args().has(ARG)


static func attach(title: Node) -> void:
	var tree: SceneTree = title.get_tree()
	if tree == null or tree.root.get_node_or_null(^"R60FreshStart") != null:
		return
	var n: R60FreshStart = R60FreshStart.new()
	n.name = "R60FreshStart"
	n.process_mode = Node.PROCESS_MODE_ALWAYS
	tree.root.add_child.call_deferred(n)


func _ready() -> void:
	_cont = OS.get_cmdline_user_args().has(ARG_CONTINUE)
	_t_start_ms = Time.get_ticks_msec()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	_out = {"mode": "continue" if _cont else "new_game", "engine_ms_at_title": _t_start_ms}
	var alive: FileAccess = FileAccess.open(FILE.trim_suffix(".json") + "_alive.txt", FileAccess.WRITE)  # the runner's sign that the driver exists
	if alive != null:
		alive.store_string(str(_t_start_ms))
		alive.close()


func _secs() -> float:
	return float(Time.get_ticks_msec()) / 1000.0


func _key(k: Key, down: bool) -> void:
	var e: InputEventKey = InputEventKey.new()
	e.keycode = k
	e.physical_keycode = k
	e.pressed = down
	Input.parse_input_event(e)


var _release: Dictionary = {}  ## key -> the frame it is let go (a tap is held a few frames: the sampler reads once a tick)


func _tap(k: Key) -> void:
	if k == KEY_NONE or _release.has(k):
		return
	_key(k, true)
	_release[k] = _f + 5


func _key_of(action: StringName) -> Key:
	for e: InputEvent in InputMap.action_get_events(action):
		if e is InputEventKey:
			var k: InputEventKey = e as InputEventKey
			return k.physical_keycode if k.physical_keycode != KEY_NONE else k.keycode
	return KEY_NONE


var _pending_shots: Array = []  ## [frame, name]: a still is taken 60 frames after its moment (a cut's fade has opened by then)


func _shot(name: String) -> void:
	_pending_shots.append([_f + 60, name])


func _take(name: String) -> void:
	_shots += 1
	RenderingServer.force_draw()
	var img: Image = get_viewport().get_texture().get_image()
	if img == null:
		return
	img.convert(Image.FORMAT_RGBA8)
	img.linear_to_srgb()
	img.convert(Image.FORMAT_RGB8)
	img.save_png("%s/%02d_%s.png" % [DIR, _shots, name])


func _scan_text(n: Node) -> void:
	for c: Node in n.get_children():
		var s: String = ""
		if c is Label and (c as Label).is_visible_in_tree():
			s = (c as Label).text
		elif c is RichTextLabel and (c as RichTextLabel).is_visible_in_tree():
			s = (c as RichTextLabel).get_parsed_text()
		s = s.strip_edges()
		if s != "" and not _texts.has(s):
			_texts[s] = true
			for w: String in DEBUG_WORDS:
				if s.contains(w):
					_debug.append(s)
		_scan_text(c)


func _hero() -> Node2D:
	return get_tree().get_first_node_in_group(&"hero") as Node2D


func _control() -> bool:
	var h: Node2D = _hero()
	var sc: Node = get_tree().current_scene
	if h == null or sc == null or sc.scene_file_path == Showcase.TITLE_SCENE or not h.is_visible_in_tree():
		return false
	var inp: Variant = h.get(&"input")
	return inp is InputSampler and (inp as InputSampler).enabled


func _process(_d: float) -> void:
	_f += 1
	for k: Variant in _release.keys():
		if _f >= int(_release[k]):
			_key(k as Key, false)
			_release.erase(k)
	for ps: Variant in _pending_shots.duplicate():
		if _f >= int((ps as Array)[0]):
			_take(String((ps as Array)[1]))
			_pending_shots.erase(ps)
	if _quit_at > 0:
		if _f >= _quit_at:
			get_tree().quit(_quit_code)
		return
	var sc: Node = get_tree().current_scene
	var p: String = sc.scene_file_path if sc != null else ""
	if p != "" and (_scenes.is_empty() or _scenes[_scenes.size() - 1] != p):
		_scenes.append(p)
	if _f % 30 == 0 and sc != null:
		_scan_text(get_tree().root)
	if _secs() - float(_t_start_ms) / 1000.0 > LIMIT_S:
		_finish(false, "timeout in phase %s" % _phase)
		return
	match _phase:
		&"title":
			var t: ShowcaseTitle = sc as ShowcaseTitle
			if t != null and t.card == &"title" and t.intro_done():
				_out["title_drawn_s"] = snappedf(_secs(), 0.01)
				_shot("title")
				var want: String = ShowcaseTitle.CONTINUE if _cont else ("NEW GAME" if t.shown.has("NEW GAME") else "BEGIN")
				var i: int = t.shown.find(want)
				if i < 0 or (_cont and t.r59_dim(i)):
					_finish(not _cont, "no %s on the title (dim or missing)" % want)
					return
				t.entry = i
				_t_new_game = Time.get_ticks_msec()
				_tap(KEY_ENTER)
				_phase = &"after_pick"
		&"after_pick":
			var t2: ShowcaseTitle = sc as ShowcaseTitle
			if _cont:
				if t2 == null and _control():
					_out["continue_scene"] = p
					_out["continue_s"] = snappedf(float(Time.get_ticks_msec() - _t_new_game) / 1000.0, 0.01)
					_shot("continue")
					_finish(true, "CONTINUE landed in %s" % p)
				return
			if t2 != null and t2.card == &"name":
				if _t_name < 0:
					_t_name = Time.get_ticks_msec()
					_shot("name_card")
				elif float(Time.get_ticks_msec() - _t_name) / 1000.0 >= NAME_S:
					_tap(KEY_ENTER)
					_phase = &"to_control"
			elif t2 == null:
				_phase = &"to_control"  # an old title with no name card
		&"to_control":
			if _control():
				_out["new_game_to_control_s"] = snappedf(float(Time.get_ticks_msec() - _t_new_game) / 1000.0, 0.01)
				_out["first_control_scene"] = p
				_shot("first_control")
				_phase = &"walk"
		&"walk":
			_drive(p)


## Hold RIGHT, Q every half second (lines, doors), jump after 1.5 s standing still; stills on entering the town and the yard; done when the
## yard's first gate is open.
func _drive(p: String) -> void:
	var right: Key = _key_of(&"move_right")
	if not _held_right:
		_key(right, true)
		_held_right = true
	if _f % 30 == 0 and StoryLines.current != null:
		_tap(_key_of(&"interact"))  # a line is up: Q moves it on (Q while walking would open a resident's talk again and again)
	var h: Node2D = _hero()
	if h != null:
		if _last_pos != Vector2.INF and h.global_position.distance_to(_last_pos) < 0.5:
			_still_f += 1
		else:
			_still_f = 0
		_last_pos = h.global_position
		if _still_f > 90 and _f % 45 == 0:
			_tap(_key_of(&"interact") if (_f / 45) % 2 == 0 else _key_of(&"jump"))  # standing still: a door (Q) or a step (jump)
	if p.contains("town") and not _out.has("town_s"):
		_out["town_s"] = snappedf(_secs(), 0.01)
		_shot("town")
	if p == YARD:
		if not _out.has("yard_s"):
			_out["yard_s"] = snappedf(_secs(), 0.01)
			_out["new_game_to_yard_s"] = snappedf(float(Time.get_ticks_msec() - _t_new_game) / 1000.0, 0.01)
			_shot("yard")
			_yard_f = _f
		# the MOVE lesson asks "there and back": two seconds right, two seconds left (a person's first try), for a minute at most
		var phase_right: bool = ((_f - _yard_f) / 120) % 2 == 0
		var want: Key = right if phase_right else _key_of(&"move_left")
		var other: Key = _key_of(&"move_left") if phase_right else right
		_key(other, false)
		_key(want, true)
		var gates: Variant = get_tree().current_scene.get(&"gates")
		if gates is Array and not (gates as Array).is_empty() and (gates as Array)[0] != null and bool(((gates as Array)[0] as Object).call(&"is_open")):
			_out["first_gate_open_s"] = snappedf(_secs(), 0.01)
			_out["new_game_to_first_gate_s"] = snappedf(float(Time.get_ticks_msec() - _t_new_game) / 1000.0, 0.01)
			_shot("first_gate_open")
			_finish(true, "the yard's first lesson reached and its gate opened")
		elif _f - _yard_f > 3600:
			_out["first_gate_open_s"] = -1
			_shot("first_lesson")
			_finish(true, "the yard's first lesson reached (its gate not opened by the driver's there-and-back in 60 s)")


func _finish(ok: bool, why: String) -> void:
	if _held_right:
		_key(_key_of(&"move_right"), false)
	_out["ok"] = ok
	_out["why"] = why
	_out["scenes"] = _scenes
	_out["debug_words"] = _debug
	_out["stills"] = _shots
	var f: FileAccess = FileAccess.open(FILE, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(_out, " "))
		f.close()
	print("R60FRESH %s: %s" % ["OK" if ok else "FAIL", why])
	set_process(true)
	_quit_at = _f + 120  # the last still, then a calm second before the quit (a quit in the middle of a load printed engine leak lines)
	_quit_code = 0 if ok else 1
