class_name SkipHold
extends RefCounted
## Run 33 S (class note 3: a player skipped phase 3's cutscene with a click): a cutscene skips only after the skip key is HELD for
## HOLD_F ticks (0.6 s), with a small pixel fill mark bottom right while it fills. The skip keys are keyboard/pad only (Jump = Space,
## Esc = pause / ui_cancel); a mouse click never skips. Used by Beats (scene beats), CinemaShot (and its chase/ride/ending shots) and
## StoryScene (Esc in the story's scenes). The Desire fight files have no skip code of their own (docs/goal33/ITER_S.md).
##   n = SkipHold.advance(n, down)   one tick: n counts the held ticks (0 when up), the mark shows the fill
##   SkipHold.done(n)                held long enough

const HOLD_F: int = 36  ## 0.6 s at 60 Hz
const MARK_NAME: String = "SkipHoldMark"

static var last_n: int = 0  ## the fill the mark draws (tests read it)
static var last_frame: int = -100  ## the physics frame of the last advance (the mark hides when nobody advanced for 2 frames)


## A skip key is down (never a mouse button).
static func keys_down() -> bool:
	# R59F begin
	if TalkKey.on():  # Run 59 F (N13): the hold is on the talk key (interact as bound, or Enter) and Esc; Space never skips
		return TalkKey.down() or Input.is_action_pressed(&"pause") or Input.is_action_pressed(&"ui_cancel")
	# R59F end
	return Input.is_action_pressed(&"jump") or Input.is_action_pressed(&"pause") or Input.is_action_pressed(&"ui_cancel")


static func advance(n: int, down: bool) -> int:
	var m: int = mini(n + 1, HOLD_F) if down else 0
	last_n = m
	last_frame = Engine.get_physics_frames()
	if m > 0:
		_ensure_mark()
	return m


static func done(n: int) -> bool:
	return n >= HOLD_F


# R58F begin
## Run 58 F (lane F item 2, R58Scope.flow(): FEEL > R58 FLOW): a skippable scene SAYS SO. While a scene that the hold can skip is live, its
## owner calls offer() every tick: the mark then shows before any key is down, as the existing words and key cap "[SPACE] HOLD" (the jump
## key's name from the input map, the UiStyle key line) above the empty fill frame, bottom right. OFF (nobody offers): the mark only
## while the key is held, as in Run 57.
const R58F_SHOW_AFTER_F: int = 45  ## a scene's prompt shows from its 45th offered tick (a scene that ends at once never flashes it)
static var r58f_offer_frame: int = -100
static var r58f_offered: int = 0  ## ticks offered in a row (tests)


static func offer() -> void:
	var f: int = Engine.get_physics_frames()
	r58f_offered = r58f_offered + 1 if f - r58f_offer_frame <= 2 else 1
	r58f_offer_frame = f
	if r58f_offered >= R58F_SHOW_AFTER_F:
		_ensure_mark()


static func r58f_showing() -> bool:
	return r58f_offered >= R58F_SHOW_AFTER_F and Engine.get_physics_frames() - r58f_offer_frame <= 2


static func r58f_reset() -> void:
	r58f_offer_frame = -100
	r58f_offered = 0
# R58F end


static func reset_for_test() -> void:
	last_n = 0
	last_frame = -100


static func _ensure_mark() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null or tree.root.get_node_or_null(NodePath(MARK_NAME)) != null:
		return
	var l: _Mark = _Mark.new()
	l.name = MARK_NAME
	tree.root.add_child.call_deferred(l)


## The fill mark: a 22x4 px frame bottom right (1 px steel rim, ink inside), cream fill growing left to right, 1 px rects only.
class _Mark extends CanvasLayer:
	var _c: Control = null

	func _ready() -> void:
		layer = 120
		process_mode = Node.PROCESS_MODE_ALWAYS
		_c = Control.new()
		_c.size = Vector2(640.0, 360.0)
		_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_c.draw.connect(_draw_mark)
		add_child(_c)

	func _process(_d: float) -> void:
		var live: bool = SkipHold.last_n > 0 and Engine.get_physics_frames() - SkipHold.last_frame <= 2
		live = live or SkipHold.r58f_showing()  # R58F: an offered scene shows its prompt before a key is down
		_c.visible = live
		if live:
			_c.queue_redraw()

	func _draw_mark() -> void:
		const W: int = 22
		const H: int = 4
		var x0: int = 640 - 12 - W
		var y0: int = 360 - 12 - H
		_c.draw_rect(Rect2(x0 - 1, y0 - 1, W + 2, H + 2), UiStyle.SOFT)
		_c.draw_rect(Rect2(x0, y0, W, H), UiStyle.INK)
		var fill: int = int(floor(float(W) * float(SkipHold.last_n) / float(SkipHold.HOLD_F)))
		if fill > 0 and Engine.get_physics_frames() - SkipHold.last_frame <= 2:  # R58F: an offered prompt's bar stays empty until the key is held (OFF: unchanged, the mark only shows while held)
			_c.draw_rect(Rect2(x0, y0, fill, H), UiStyle.CREAM)
		# R58F begin
		if SkipHold.r58f_showing():  # the key cap and the word, right-aligned over the bar: "[SPACE] HOLD"
			var key: String = InputPrompts.cap(CinemaShot.key_name(TalkKey.action()))  # R59F: the talk key with R59 TALK KEY ON (jump OFF)
			var w: int = UiStyle.width(key) + 4 + 3 + UiStyle.width("HOLD")
			UiStyle.key_line(_c, Vector2(float(640 - 12 - w), float(y0 - 13)), [[key, "HOLD"]])
		# R58F end
