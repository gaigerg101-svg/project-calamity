class_name ChainVeil
extends CanvasLayer
## Run 24 lane B (the joins, second pass: the flow critic's three worst): a threshold of ink across a join of BEGIN's chain. An ordered
## dither (lane A's DeathFall tiles: 4 x 4 Bayer, 17 steps, whole pixels, alpha 0 / 255 only) that
##   * follows the hero to a door (set_level by distance: the last steps before the door darken, walking back lightens them again), or
##   * closes on a clock (the opening's end card: 16 steps in 16 ticks),
## holds full ink only across the scene change (one load, ~0.15-0.25 s), then opens on the next room in four whole steps (a stair down into the
## dark and out). It lives on the root (a scene change does not take it) and frees itself when open. Never over 0.6 s of full ink.

const LAYER: int = 53  ## over the HUD (50) and the level card (52), under lane A's death fade (54) and the room card (60)
const FOLLOW_LAYER: int = 39  ## Run 24 lead (the final walk: the HUD's bars dithered into dotted rows at a door): a veil that follows him to a door darkens the room, never the HUD (40)
const OPEN_FROM: int = 4  ## ticks after the new room is current before the ink opens (its first frame is drawn under the ink)
const OPEN_STEP_F: int = 2
const OPEN_STEP_LEVELS: int = 4
const MAX_F: int = 300  ## never stays more than 5 s (a door that never came)

static var current: ChainVeil = null
static var opened: int = 0  ## veils that opened on a new room (tests, the probe)

var level: int = 0  ## 0 (clear) .. 16 (ink)
var mode: StringName = &"follow"  ## follow | close | open
var f: int = 0
var _scene_id: int = 0
var _open_f: int = 0
var _face: Control = null


## The veil (made on the root when there is none).
static func ensure(tree: SceneTree) -> ChainVeil:
	if current != null and is_instance_valid(current) and not current.is_queued_for_deletion():
		return current
	var v: ChainVeil = ChainVeil.new()
	v.name = "ChainVeil"
	v._scene_id = tree.current_scene.get_instance_id() if tree.current_scene != null else 0
	tree.root.add_child(v)
	current = v
	return v


## True while a veil is up (any ink on screen).
static func up() -> bool:
	return current != null and is_instance_valid(current) and current.level > 0


# R59F begin
## Run 59 F (N12; GG 30 Nov 18:20: "needs proper resswan and screen fade rather than a snappy black screen"): the ONE fade for every cut on
## the route (a room door, a story step, a death's reload, a boss retry, the yard's lesson restart, the title's entries). With FEEL > R59
## FADES ON (R59Scope.fades(); never the finale) the ink comes down one dither level a tick (R59_CLOSE_F ticks from clear), `then` runs at full
## ink, the ink holds until the next scene is current (or R59_SAME_F ticks after `then` when the scene stays: an in-place restart), then opens
## one level a tick (R59_OPEN_F ticks). Row OFF: `then.call()` at once (Run 58 exactly). A second call while one is closing joins it: its
## `then` runs too, once, at full ink. Never more than one veil.
##   ChainVeil.fade_then(tree, then)
const R59_CLOSE_F: int = 16  ## 0.27 s: clear -> ink, one level a tick
const R59_OPEN_F: int = 16  ## 0.27 s: ink -> clear, one level a tick (after OPEN_FROM ticks on the new room)
const R59_SAME_F: int = 4  ## an in-place restart: ticks at full ink after `then` before the ink opens
const R59_RETRY_OPEN_F: int = 8  ## a boss retry opens in 8 ticks (the locked 1.2-1.6 s death-to-control bar: the reload keeps its tick)
const R59_MAX_WAIT_F: int = 240  ## a scene change that never came: open anyway (never a black screen held)
static var r59_fades: int = 0  ## fades begun (tests, the probe)
var r59: bool = false  ## this veil runs Run 59's timing
var _r59_then: Array[Callable] = []
var _r59_fired_f: int = -1  ## the tick `then` ran (-1 = not yet)
var _r59_fired_scene: int = 0
var _r59_open_f: int = R59_OPEN_F


static func fade_then(tree: SceneTree, then: Callable, open_f: int = R59_OPEN_F) -> void:
	var death_ink: bool = DeathFall.current != null and is_instance_valid(DeathFall.current) and DeathFall.current.level > 0
	if tree == null or not R59Scope.fades() or death_ink:  # OFF: Run 58; a death's own ink is up: no second veil under it
		if then.is_valid():
			then.call()
		return
	var v: ChainVeil = ensure(tree)
	v._r59_open_f = clampi(open_f, 1, 32)
	r59_fades += 1
	if v._r59_fired_f >= 0 or v.mode == &"open":  # a veil already past its full ink (opening on a room): a fresh close from where it is
		v._r59_fired_f = -1
		v._scene_id = tree.current_scene.get_instance_id() if tree.current_scene != null else 0
	v.r59 = true
	v.mode = &"close"
	v.layer = LAYER
	v.f = 0
	if then.is_valid():
		v._r59_then.append(then)


## Run 59 F: one tick of a fade_then veil (close -> then -> hold -> open). Returns true when the veil freed itself.
func _r59_tick(tree: SceneTree) -> bool:
	var cs: Node = tree.current_scene
	var cs_id: int = cs.get_instance_id() if cs != null else 0
	match mode:
		&"close":
			level = mini(16, level + 1)
			if level >= 16 and _r59_fired_f < 0:
				_r59_fired_f = f
				_r59_fired_scene = cs_id
				var calls: Array[Callable] = _r59_then.duplicate()
				_r59_then.clear()
				for c: Callable in calls:
					if c.is_valid():
						c.call()
			elif _r59_fired_f >= 0:
				var changed: bool = cs_id != 0 and cs_id != _r59_fired_scene
				if changed or f - _r59_fired_f >= R59_SAME_F and not _r59_pending(tree) or f - _r59_fired_f >= R59_MAX_WAIT_F:
					mode = &"open"
					_open_f = 0
		&"open":
			_open_f += 1
			if _open_f > OPEN_FROM:
				level = maxi(0, 16 - (_open_f - OPEN_FROM) * 16 / _r59_open_f)
			if level <= 0:
				opened += 1
				queue_free()
				return true
	if f >= R59_MAX_WAIT_F + 60:  # never held: a veil that lost its way frees itself
		queue_free()
		return true
	return false


## A scene change asked for and not landed yet (the old scene is gone, the new one lands on the next frame): the ink waits for it.
func _r59_pending(tree: SceneTree) -> bool:
	return tree.current_scene == null and _r59_fired_scene != 0
# R59F end


func _ready() -> void:
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	_face = Control.new()
	_face.size = Vector2(640.0, 360.0)
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_face.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_face.draw.connect(_draw_face)
	add_child(_face)


func _exit_tree() -> void:
	if current == self:
		current = null


## Following the hero to a door: the ink this close to it (0 frees the veil: he walked back).
func set_level(k: int) -> void:
	if mode != &"follow":
		return
	layer = FOLLOW_LAYER
	k = clampi(k, 0, 16)
	if k != level:
		level = k
		_face.queue_redraw()


## Shut on a clock (one step a tick), then hold until the next scene is current.
func close() -> void:
	mode = &"close"
	layer = LAYER


func _physics_process(_d: float) -> void:
	f += 1
	var was: int = level
	var tree: SceneTree = get_tree()
	# R59F begin
	if r59:  # Run 59 F: a fade_then veil runs its own clock (one level a tick each way)
		if _r59_tick(tree):
			return
		if level != was:
			_face.queue_redraw()
		return
	# R59F end
	var cs: Node = tree.current_scene
	var changed: bool = cs != null and cs.get_instance_id() != _scene_id
	if changed and mode != &"open":
		mode = &"open"
		level = 16  # the swap happened under the ink (or a short way into it): open from full
		_open_f = 0
	match mode:
		&"follow":
			if level <= 0 and f > 2:
				queue_free()
				return
		&"close":
			level = mini(16, level + 1)
		&"open":
			_open_f += 1
			if _open_f > OPEN_FROM and (_open_f - OPEN_FROM) % OPEN_STEP_F == 0:
				level = maxi(0, level - OPEN_STEP_LEVELS)
			if level <= 0:
				opened += 1
				queue_free()
				return
	if f >= MAX_F:
		queue_free()
		return
	if level != was:
		_face.queue_redraw()


func _draw_face() -> void:
	if level <= 0:
		return
	_face.draw_texture_rect(DeathFall.tile(level), Rect2(0.0, 0.0, 640.0, 360.0), true)
