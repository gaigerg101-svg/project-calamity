class_name InputSampler
extends RefCounted
## Samples every action once per physics tick and derives presses and releases
## itself (not Input.is_action_just_pressed), so live play and Bridge tapes
## behave identically. Press stamps power the jump and input buffers.
## Double-tap left/right (the dash) is derived here from sampled presses too, never from OS key repeat.
##
## Day 02 AIM (the whole point of sampling it here: live play and Bridge tapes give the same aim). Every tick `sample()` also
## works out `aim`, a unit vector in world space from the hero's chest (CHEST, 28 px above the origin) to where the player
## points. Who points, in order: the MOUSE once it has moved (or clicked), unless a right STICK was pushed after the last mouse
## move; with neither, the held direction keys (8 ways); with none held, the facing. Keys never steal the aim from a mouse that
## has moved: a mouse + WASD player keeps aiming at the cursor (the keys only matter to a keyboard-only player, and left/right
## already are the facing). The mouse and the stick are the ANALOG sources: their chest -> pointer offset (`aim_offset`, in px,
## 0.1 px steps) is what a tape stores (Bridge "mouse" spans) and replays. While a tape plays the real mouse is ignored.
## Consumers: aim_facing(), aim_index(grounded). Nothing else needs to know where the aim came from.

const ACTIONS: Array[StringName] = [
	&"move_left", &"move_right", &"move_up", &"move_down", &"jump", &"attack_a",
	&"attack_b", &"dash", &"parry", &"interact", &"vial", &"grapple",
	&"weapon_1", &"weapon_2", &"weapon_3", &"weapon_4", &"weapon_next", &"weapon_prev", &"skills",  # Night 02 A2
	&"skill",  # Run 12 contract 3 (lane C): the class skill key (G)
]
const NONE: int = -100000
const CHEST: Vector2 = Vector2(0.0, -28.0)  ## the aim starts here, relative to the hero's origin (feet centre)
const MIN_AIM_PX: float = 2.0  ## a pointer closer to the chest than this gives no aim (falls back to keys / facing)
const STICK_AIM_PX: float = 64.0  ## a stick aim is stored as an offset this long (only its direction matters)
const AIM_STEPS: int = 16  ## drawings across the front half: elevation -90 + 12 * i degrees, 0 = down, 15 = up
const AIM_STEP_DEG: float = 12.0
const GROUND_MIN_INDEX: int = 3  ## on the ground the sword cannot aim lower than -54 degrees (GG): index 3
const STICK_ON: float = 0.5  ## the right stick starts to aim past this deflection ...
const STICK_OFF: float = 0.3  ## ... and keeps aiming until it falls under this (no flicker around one number); under it = at rest
const AIM_FACING_DEAD_X: float = 0.05  ## |aim.x| under this (about 3 degrees off vertical) keeps the current facing

var tick: int = 0
# R59F begin
## Run 59 F (N13): the last physics frame a story line was up with STORY > R59 TALK KEY ON (StoryLines writes it; nothing else does, so with
## the row OFF it never blocks). Plain numbers only: the sampler names no story class (a hero-only suite then crashed on exit).
static var r59f_line_f: int = -1000
const R59F_AFTER_F: int = 6
# R59F end
var move_x: float = 0.0  ## -1..1 (analog strength)
var move_y: float = 0.0  ## -1 up .. 1 down
var prev_move_x: float = 0.0
## Input is ON only when nobody holds a lock. Every system that switches the hero's input off (the F2 menu, the unlock
## ceremony card) takes its OWN reason with set_lock(reason, true) and gives it back with set_lock(reason, false), so
## one of them closing can never switch on input that another still wants off. `enabled = false/true` (the old
## switch) is the lock named "legacy".
var enabled: bool:
	get:
		return _locks.is_empty()
	set(value):
		set_lock(&"legacy", not value)
var _locks: Dictionary[StringName, bool] = {}
var dtap_window_f: int = 13  ## two presses of the same direction within this many ticks = a double-tap

var _down: Dictionary[StringName, bool] = {}
var _press_tick: Dictionary[StringName, int] = {}
var _release_tick: Dictionary[StringName, int] = {}
var _last_dir: int = 0  ## direction of the last move press (-1/+1)
var _last_dir_tick: int = NONE
var _dtap_tick: int = NONE
var _dtap_dir: int = 0
## Presses seen while the hero's tick was skipped (hit-stop): the action went up->down on a frozen frame. They are stamped
## on the first unfrozen tick, so a jump or dash tap made inside a freeze is not lost (night 01 E2 carry-over).
var _frozen_edge: Dictionary[StringName, bool] = {}
var _frozen_last: Dictionary[StringName, bool] = {}
var frozen_frames: int = 0  ## frozen frames polled (tests read it)
var frozen_presses: int = 0  ## presses kept from inside a freeze (tests read it)

## ---- aim (Day 02), see the header ----
var aim: Vector2 = Vector2.RIGHT  ## unit vector, world space, chest -> where the player points; set every sample()
var aim_offset: Vector2 = Vector2.ZERO  ## chest -> mouse / stick in px (0.1 px steps) when `aim_analog`, else ZERO
var aim_analog: bool = false  ## true when the mouse or the stick gave this tick's aim (a tape stores exactly these ticks)
var aim_source: StringName = &"facing"  ## &"mouse" | &"stick" | &"keys" | &"facing"
var aim_frame: int = -1  ## the physics frame sample() last worked the aim out on (the tape recorder skips frozen frames)
var facing_hint: int = 1  ## the hero's facing, copied every sample(); aim_facing() keeps it when the aim is straight up / down
var scene_move_x: float = 0.0  ## Run 16 E, cutscene seam: while input is LOCKED this stands in for left / right (a scene walks him with his own run); 0 = nothing. Live input and tapes never read it
var mouse_override: Variant = null  ## test seam: a world position standing in for the mouse (null = the real mouse)
var stick_override: Variant = null  ## test seam: a Vector2 (-1..1) standing in for the right stick (null = the real pad)
static var pad_aim_sim: bool = false  ## Run 35 U item 8: the pad-only walk (tools/bots/walkthrough.gd --pad=1): mouse_override becomes the right stick
var _pad_target: Variant = null
var _owner: Node2D = null
var _mouse_seen: bool = false
var _mouse_tick: int = NONE
var _stick_tick: int = NONE
var _stick_prev: bool = false
var _stick_armed: bool = false  ## a stick counts only once it has been seen at rest: a pad that rests off-centre (or a device that
## reports a stuck axis) must never take the aim away from the mouse
var _vp_mouse_prev: Vector2 = Vector2.ZERO
var _vp_mouse_known: bool = false


func _init() -> void:
	for a: StringName in ACTIONS:
		_down[a] = false
		_press_tick[a] = NONE
		_release_tick[a] = NONE


func set_lock(reason: StringName, locked: bool) -> void:
	if locked:
		_locks[reason] = true
	else:
		_locks.erase(reason)


func is_locked(reason: StringName = &"") -> bool:
	return _locks.has(reason) if reason != &"" else not _locks.is_empty()


## Called on every physics frame the hero's tick is skipped (hit-stop): polls the actions and remembers presses, so a tap
## made inside the freeze is handed out by the next sample() instead of being lost. Does not advance the tick.
func sample_frozen() -> void:
	if not enabled:
		return
	frozen_frames += 1
	for a: StringName in ACTIONS:
		var d: bool = Input.is_action_pressed(a)
		var prev: bool = _frozen_last.get(a, _down[a])
		if d and not prev:
			_frozen_edge[a] = true
		_frozen_last[a] = d


func sample() -> void:
	tick += 1
	prev_move_x = move_x
	if not enabled:
		move_x = scene_move_x
		move_y = 0.0
		for a: StringName in ACTIONS:
			if _down[a]:
				_down[a] = false
				_release_tick[a] = tick
		_frozen_edge.clear()
		_frozen_last.clear()
		_sample_aim()
		return
	for a: StringName in ACTIONS:
		var d: bool = Input.is_action_pressed(a)
		var kept: bool = _frozen_edge.get(a, false)
		if ((d and not _down[a]) or kept) and not (a == &"interact" and Engine.get_physics_frames() - r59f_line_f <= R59F_AFTER_F):  # R59F: Run 59 F (N13): Q while a line is up (and 6 ticks after) is the line's, never the world's
			_press_tick[a] = tick
			if kept and not (d and not _down[a]):
				frozen_presses += 1
			if a == &"move_left" or a == &"move_right":
				_note_move_press(-1 if a == &"move_left" else 1)
		if not d and (_down[a] or kept):
			_release_tick[a] = tick  # a tap that came and went inside the freeze is a press and a release on the same tick
		_down[a] = d
	_frozen_edge.clear()
	_frozen_last.clear()
	move_x = Input.get_action_strength(&"move_right") - Input.get_action_strength(&"move_left")
	move_y = Input.get_action_strength(&"move_down") - Input.get_action_strength(&"move_up")
	_sample_aim()


func _note_move_press(dir: int) -> void:
	if dir == _last_dir and _last_dir_tick != NONE and tick - _last_dir_tick <= dtap_window_f:
		_dtap_tick = tick
		_dtap_dir = dir
		_last_dir_tick = NONE  # a third tap does not chain into another double-tap
	else:
		_last_dir = dir
		_last_dir_tick = tick


func held(a: StringName) -> bool:
	return _down[a]


func pressed(a: StringName) -> bool:
	return _press_tick[a] == tick


func released(a: StringName) -> bool:
	return _release_tick[a] == tick


## True if `a` was pressed within the last `window` ticks and not consumed.
func buffered(a: StringName, window: int) -> bool:
	return _press_tick[a] != NONE and tick - _press_tick[a] <= window


func press_age(a: StringName) -> int:
	return tick - _press_tick[a] if _press_tick[a] != NONE else NONE


func consume(a: StringName) -> void:
	_press_tick[a] = NONE


## Run 20 A (HURT CONTROL): a press of `a` made on or after tick `since` (and not consumed) counts as pressed NOW, so a press made while the
## hero could not act fires the tick he can. True when there was one.
func restamp(a: StringName, since: int) -> bool:
	if _press_tick[a] == NONE or _press_tick[a] < since:
		return false
	_press_tick[a] = tick
	return true


## -1, 0 or 1 from move_x with a small deadzone.
func dir_x() -> int:
	if move_x > 0.2:
		return 1
	if move_x < -0.2:
		return -1
	return 0


func down_held() -> bool:
	return move_y > 0.5


## Direction (-1/+1) if a double-tap happened within `window` ticks and was not consumed, else 0.
func dtap_dir(window: int) -> int:
	if _dtap_tick != NONE and tick - _dtap_tick <= window:
		return _dtap_dir
	return 0


## 0 = no dash wanted. Else the dash direction: the double-tap direction, or (for the dash button)
## the held direction, or `fallback` (the facing) when nothing is held.
func dash_request(window: int, fallback: int) -> int:
	var d: int = dtap_dir(window)
	if d != 0:
		return d
	if buffered(&"dash", window):
		var h: int = dir_x()
		return h if h != 0 else fallback
	return 0


func consume_dash() -> void:
	consume(&"dash")
	_dtap_tick = NONE
	_dtap_dir = 0


# ------------------------------------------------------------------ aim (Day 02)
## Tells the sampler whose chest the aim starts from. Optional: the sampler finds its own hero (the node in group "hero"
## whose `input` is this object) the first time it needs one.
func bind(node: Node2D) -> void:
	_owner = node


## -1 or +1: the side the aim points to. Straight up / down (|aim.x| about 0) keeps the current facing.
func aim_facing() -> int:
	if absf(aim.x) < AIM_FACING_DEAD_X:
		return -1 if facing_hint < 0 else 1
	return 1 if aim.x > 0.0 else -1


## 0..15 across the FRONT half (the side aim_facing() names): the drawing whose elevation -90 + 12 * i degrees is nearest
## the aim (0 = straight down, 7 / 8 = about horizontal (6 degrees below / above), 15 = straight up; exactly horizontal is a
## tie and rounds up to 8). `grounded` clamps to 3 or more: on the ground the sword cannot aim into the floor.
func aim_index(grounded: bool) -> int:
	return index_for(aim, grounded)


## The same from any aim vector (tests, previews, the art tools).
static func index_for(a: Vector2, grounded: bool) -> int:
	var elevation: float = rad_to_deg(atan2(-a.y, absf(a.x)))  # -90 straight down .. 0 level .. +90 straight up, either side
	var i: int = clampi(int(floorf((elevation + 90.0) / AIM_STEP_DEG + 0.5)), 0, AIM_STEPS - 1)
	return maxi(i, GROUND_MIN_INDEX) if grounded else i


## The core every source ends in: `analog` = the mouse or stick points `offset` px from the chest (a tape span or a live
## pointer); otherwise the held keys, else the facing. Public so a test (or a tool) can feed an aim without a mouse.
func resolve_aim(offset: Vector2, analog: bool, facing: int, source: StringName = &"mouse") -> void:
	facing_hint = -1 if facing < 0 else 1
	aim_frame = Engine.get_physics_frames()
	if analog:
		var q: Vector2 = Vector2(roundf(offset.x * 10.0) / 10.0, roundf(offset.y * 10.0) / 10.0)  # 0.1 px: tapes round-trip exactly
		if q.length() >= MIN_AIM_PX:
			aim_offset = q
			aim_analog = true
			aim_source = source
			aim = q.normalized()
			return
	aim_analog = false
	aim_offset = Vector2.ZERO
	var dx: int = dir_x()
	var dy: int = -1 if move_y < -0.5 else (1 if down_held() else 0)
	if dx == 0 and dy == 0:
		aim_source = &"facing"
		aim = Vector2(float(facing_hint), 0.0)
	else:
		aim_source = &"keys"
		aim = Vector2(float(dx), float(dy)).normalized()


## One tick of live or tape aim, called at the end of sample().
func _sample_aim() -> void:
	var node: Node2D = _find_owner()
	if node == null:
		resolve_aim(Vector2.ZERO, false, facing_hint)
		return
	var facing: int = int(node.get(&"facing"))
	var origin: Vector2 = node.global_position + CHEST
	if pad_aim_sim:  # Run 35 U item 8: a pad-only walk: the bots' mouse aim is the right stick (a point in the world -> a stick pushed toward it)
		if mouse_override is Vector2:
			_pad_target = mouse_override
			mouse_override = null
		if _pad_target is Vector2:
			var d: Vector2 = (_pad_target as Vector2) - origin
			stick_override = d.normalized() * 0.9 if d.length() > 4.0 else Vector2.ZERO
	if not enabled:
		resolve_aim(Vector2.ZERO, false, facing)  # a menu or a ceremony has the input: the cursor is not the sword's
		return
	if Bridge.playing:
		var off: Variant = Bridge.tape_mouse_offset()  # a tape never listens to the real mouse
		if off is Vector2:
			resolve_aim(off as Vector2, true, facing, &"mouse")
		else:
			resolve_aim(Vector2.ZERO, false, facing)
		return
	# live: who moved last, the mouse or the stick?
	var world_mouse: Vector2
	var vp_mouse: Vector2
	if mouse_override is Vector2:
		world_mouse = mouse_override as Vector2
		vp_mouse = world_mouse
	else:
		world_mouse = node.get_global_mouse_position()
		vp_mouse = node.get_viewport().get_mouse_position()
	var clicked: bool = Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) \
			or Input.is_mouse_button_pressed(MOUSE_BUTTON_MIDDLE)
	if clicked or (_vp_mouse_known and vp_mouse != _vp_mouse_prev):
		_mouse_seen = true
		_mouse_tick = tick
	_vp_mouse_prev = vp_mouse
	_vp_mouse_known = true
	var stick: Vector2 = stick_override as Vector2 if stick_override is Vector2 			else Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
	var mag: float = stick.length()
	if mag < STICK_OFF:
		_stick_armed = true
	var stick_on: bool = _stick_armed and (mag > STICK_ON or (_stick_prev and mag > STICK_OFF))
	if stick_on and not _stick_prev:
		_stick_tick = tick
	_stick_prev = stick_on
	if _mouse_seen and _mouse_tick >= _stick_tick:
		resolve_aim(world_mouse - origin, true, facing, &"mouse")
	elif stick_on and _stick_tick > _mouse_tick:
		resolve_aim(stick.normalized() * STICK_AIM_PX, true, facing, &"stick")
	else:
		resolve_aim(Vector2.ZERO, false, facing)
	if aim_analog and R35Assist.aim_on():  # Run 35 U item 6 (AIM HELP): the aim bends a little toward the nearest enemy in front (live play only; a tape is never bent)
		aim = R35Assist.bend(aim, origin, node.get_tree())


## The hero this sampler belongs to: the bound node, else the node in group "hero" whose `input` is this object.
func _find_owner() -> Node2D:
	if _owner != null and is_instance_valid(_owner) and _owner.is_inside_tree():
		return _owner
	_owner = null
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree == null:
		return null
	for n: Node in tree.get_nodes_in_group(&"hero"):
		if n.get(&"input") == self:
			_owner = n as Node2D
			return _owner
	return null
