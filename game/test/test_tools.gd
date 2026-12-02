extends Node
## Run 34 lane T: the test-mode tools that live outside any room (an autoload named TestTools; no class_name: it would hide the autoload).
##   --jump=<beat>      the launch flag: once the title is up, JumpTo.go(<beat>) (data/test/jumps.json); a flag, so it works in any mode
##   F6                 restart the current beat (test mode; frame step keeps F6 while the game is paused by it)
##   hold ` (backquote) the game runs at 3x while held (test mode only), a small ">>" mark top right; hold-to-skip is unchanged
##   a take             in test mode every jump starts a recording of YOUR inputs at the beat's start (Bridge, the F9 recorder): F9 saves the tape
##                      to user://tapes/rec_*.json with the beat in it ("jump"); tools/record.ps1 <beat> 0 <that tape> replays it under Movie Maker
##   --take=<s> [--route=<tape>] [--aim]   tools/record.ps1: when the beat is in place, RECORD on, the route's tape plays, "RECORD_START <frame>" is
##                      printed (the Movie Maker frame the take starts at), and the game quits <s> seconds later (never a player's flag)
##   --probe=<ticks> [--route=<tape>]        the replay probe (docs/goal34/REPLAY_TOOLS.md): the same, then one line "PROBE x= y= hp= ..." and quit
## --route is a name in data/test/routes/ or a path to a tape file. A beat marked "no_capture" (the far side of the Hall's gate) refuses --take and --probe.
## (--record is Bridge's own flag: it starts the F9 recorder at launch.)
## A player's normal build is unchanged: everything but the launch flags needs TEST MODE (Esc > CHEATS) and does nothing without it.

const FAST_KEY: Key = KEY_QUOTELEFT
const RESTART_KEY: Key = KEY_F6
const BOOT_WAIT_F: int = 4  ## the title's own first frames, then the jump
const READY_F: int = 30  ## after a jump: the scene's first frames; then the beat has started (a take records / replays from this tick)
const ROUTES: String = "res://data/test/routes/%s.json"

static var fast_held: bool = false  ## the key is down (tests)

var _boot_id: String = ""
var _boot_f: int = 0
var _scrub_f: int = 0
var _scrubbing: bool = false
var _take_s: float = 0.0  ## --take=
var _probe_ticks: int = 0  ## --probe=
var _route: String = ""
var _aim: bool = false
var _jumps_seen: int = 0  ## JumpTo.log.size() last looked at: a new entry is a new jump
var _wait: bool = false  ## a jump was made: waiting for its beat to start
var _wait_f: int = 0
var _run: bool = false  ## the take or the probe is running
var _run_end: int = 0
var _mark: _Mark = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_boot_id = JumpTo.cmdline_id()
	var a: Dictionary[String, String] = Bridge.cmdline()
	_take_s = float(a.get("take", "0"))
	_probe_ticks = int(a.get("probe", "0"))
	_route = String(a.get("route", ""))
	_aim = a.has("aim")


func _process(_d: float) -> void:
	if _boot_id != "":
		_boot_f += 1
		var cs: Node = get_tree().current_scene
		if cs != null and _boot_f >= BOOT_WAIT_F:
			var id: String = _boot_id
			_boot_id = ""
			if (_take_s > 0.0 or _probe_ticks > 0) and bool(JumpTo.beat(id).get("no_capture", false)):
				push_error("TestTools: beat '%s' is past the Hall's gate: no take and no probe there" % id)
				get_tree().quit(2)
				return
			if not JumpTo.go(get_tree(), id):
				push_error("TestTools: --jump=%s is not a beat in data/test/jumps.json" % id)
	if JumpTo.log.size() != _jumps_seen:
		_jumps_seen = JumpTo.log.size()
		_wait = true
		_wait_f = 0
	_wait_tick()
	_run_tick()
	_fast_tick()
	_scrub_tick()


## True once the jumped scene stands: a different scene, its hero in it, the Forest's placer done, READY_F ticks gone.
func _beat_ready() -> bool:
	var tree: SceneTree = get_tree()
	var cs: Node = tree.current_scene
	return _wait_f >= READY_F and cs != null and cs.get_instance_id() != JumpTo.from_scene \
		and tree.root.get_node_or_null(^"JumpPlacer") == null and tree.get_first_node_in_group(&"hero") != null


## The beat has started: a scripted take / probe starts its route; a play in test mode starts recording its inputs (F9 saves them).
func _wait_tick() -> void:
	if not _wait:
		return
	_wait_f += 1
	if not _beat_ready():
		if _wait_f > 1800:
			_wait = false
			push_error("TestTools: the beat never started")
			if _take_s > 0.0 or _probe_ticks > 0:
				get_tree().quit(1)
		return
	_wait = false
	if _take_s > 0.0 or _probe_ticks > 0:
		if _take_s > 0.0:
			RecordMode.launched = true
			RecordMode.state = &"clean_aim" if _aim else &"clean"
		var tape: Dictionary = load_route(_route)
		if not tape.is_empty():
			Bridge.play(tape)
		_run_end = Engine.get_physics_frames() + (int(_take_s * 60.0) if _take_s > 0.0 else _probe_ticks)
		_run = true
		print("%s %d" % ["RECORD_START" if _take_s > 0.0 else "PROBE_START", Engine.get_frames_drawn()])
	elif Loadout.test_mode and not Bridge.playing and not Bridge.is_recording():
		Bridge.extra = {"jump": JumpTo.last}
		Bridge.start_recording()
		TestToast.say(get_tree(), "TAKE: F9 SAVES")


## A route: a name in data/test/routes/ or a path to a tape file ({} = none).
static func load_route(route: String) -> Dictionary:
	if route == "":
		return {}
	if FileAccess.file_exists(route):
		return Bridge.load_tape(route)
	if FileAccess.file_exists(ROUTES % route):
		return Bridge.load_tape(ROUTES % route)
	push_error("TestTools: no route '%s'" % route)
	return {}


## The scripted take (--record) and the replay probe (--probe): run, report, quit.
func _run_tick() -> void:
	if not _run or Engine.get_physics_frames() < _run_end:
		return
	_run = false
	if _take_s > 0.0:
		print("RECORD_END %d" % Engine.get_frames_drawn())
	else:
		print(probe_line(get_tree()))
	get_tree().quit()


## One line of what a replay must reproduce: where he is, his health, the enemies (count and the sum of their positions), the purse.
static func probe_line(tree: SceneTree) -> String:
	var h: Node2D = tree.get_first_node_in_group(&"hero") as Node2D
	var hp: String = str(h.get(&"hp")) if h != null and h.get(&"hp") != null else "?"
	var n: int = 0
	var sum: Vector2 = Vector2.ZERO
	for e: Node in tree.get_nodes_in_group(&"enemies"):
		if e is Node2D:
			n += 1
			sum += (e as Node2D).global_position
	var p: Vector2 = h.global_position if h != null else Vector2.INF
	return "PROBE x=%.4f y=%.4f hp=%s enemies=%d esum=%.3f,%.3f ichor=%d tick=%d" % [p.x, p.y, hp, n, sum.x, sum.y, Inventory.ichor(), Engine.get_physics_frames()]


## RECORD (RecordMode): the test overlays hidden every few ticks while it is on; once more when it turns off, to show them again.
func _scrub_tick() -> void:
	var on: bool = RecordMode.active()
	if not on and not _scrubbing:
		return
	_scrub_f += 1
	if _scrub_f % RecordMode.SCRUB_EVERY_F == 0 or on != _scrubbing:
		RecordMode.scrub(get_tree())
		_scrubbing = on


func _input(event: InputEvent) -> void:
	var k: InputEventKey = event as InputEventKey
	if k == null:
		return
	if k.physical_keycode == FAST_KEY:
		fast_held = k.pressed and Loadout.test_mode
		_fast_tick()
		return
	if k.pressed and not k.echo and k.physical_keycode == RESTART_KEY and Loadout.test_mode and not get_tree().paused and JumpTo.last != "":
		get_viewport().set_input_as_handled()
		JumpTo.restart(get_tree())


## 3x while the key is held in test mode, 1x otherwise (never left on by a closed test mode or a lost key-up).
func _fast_tick() -> void:
	if fast_held and not Input.is_physical_key_pressed(FAST_KEY):
		fast_held = false  # the window lost focus with the key down
	var want: bool = FastForward.wants(fast_held, Loadout.test_mode, get_tree().paused)
	FastForward.apply(want)
	if want and _mark == null:
		_mark = _Mark.new()
		_mark.name = "FastMark"
		add_child(_mark)
	if _mark != null:
		_mark.visible = want and not RecordMode.active()  # a clean take has no ">>"


## The small ">>" top right (the body font at its native size, cream on ink, whole pixels).
class _Mark extends CanvasLayer:
	func _ready() -> void:
		layer = 121
		process_mode = Node.PROCESS_MODE_ALWAYS
		var c: Control = Control.new()
		c.size = Vector2(640.0, 360.0)
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.draw.connect(func() -> void: UiStyle.text(c, Vector2(640.0 - 12.0 - 16.0, 8.0), ">>", UiStyle.CREAM))
		add_child(c)
