class_name RecordMode
extends RefCounted
## Run 34 lane T (GG: "a fast way to ... record any part of the game"): Esc > CHEATS > RECORD (test mode). A clean screen for OBS: every test
## overlay, toast and mark is hidden: the F2 menu's closed-state banners (frame step, aim text, held keys), the hitbox and aim lines, the test
## toast plate, the HUD's toast lines, the ">>" of the 3x hold. The game's own HUD stays (it is the game); the reticle is an option.
##   OFF         today
##   CLEAN       the overlays above hidden, the reticle hidden and the OS cursor too
##   CLEAN+AIM   the same, the reticle stays
## Not saved: every launch starts OFF. A player's build (test mode off) is never affected.

const STATES: Array[StringName] = [&"off", &"clean", &"clean_aim"]
const SCRUB_EVERY_F: int = 6

static var state: StringName = &"off"
static var launched: bool = false  ## tools/record.ps1 (`--take=`): a scripted take needs no test mode (it never turns test mode's own effects on)
static var scrubbed: int = 0  ## nodes hidden by the last scrub (tests)


static func active() -> bool:
	return state != &"off" and (Loadout.test_mode or launched)


static func aim_shown() -> bool:
	return active() and state == &"clean_aim"


## The reticle and the OS cursor are both away (a clean take).
static func hides_cursor() -> bool:
	return active() and state == &"clean"


static func cycle(dir: int = 1) -> StringName:
	state = STATES[posmod(STATES.find(state) + dir, STATES.size())]
	return state


static func label() -> String:
	match state:
		&"clean":
			return "ON"
		&"clean_aim":
			return "ON + AIM"
	return "OFF"


## Hides what a clean take must not show. TestTools calls it every SCRUB_EVERY_F ticks while active (and once when it turns off, to show them again).
static func scrub(tree: SceneTree) -> int:
	var hide: bool = active()
	scrubbed = 0
	if tree == null or tree.root == null:
		return 0
	var toast: Node = tree.root.get_node_or_null(^"TestToast")
	if toast != null:
		(toast as CanvasLayer).visible = not hide
	_walk(tree.root, hide)
	return scrubbed


static func _walk(n: Node, hide: bool) -> void:
	if n is PlaytestMenu:
		var m: PlaytestMenu = n as PlaytestMenu
		m.visible = (not hide) or bool(m.get(&"is_open"))  # the F2 panel itself stays visible while it is open
		scrubbed += 1 if hide else 0
	elif n is HitboxOverlay or n is AimOverlay:
		(n as Node2D).visible = not hide
		scrubbed += 1 if hide else 0
	elif n is HeroHud and hide:
		(n as HeroHud).toasts.clear()
		scrubbed += 1
	for c: Node in n.get_children():
		_walk(c, hide)


static func reset_for_test() -> void:
	state = &"off"
	launched = false
	scrubbed = 0
