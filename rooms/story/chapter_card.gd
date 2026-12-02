class_name ChapterCard
extends Node2D
## Run 33 S (class note 21, Alex: frame it as Chapter 1, like Deltarune): "CHAPTER 1" after the name, before the home; "END OF CHAPTER 1"
## after either ending (kill or spare), before the title. Plain text in the body pixel font (m5x7 at its native 16), cream on ink black,
## no flash, no fade: it stands HOLD_F ticks (2 s; the end card END_HOLD_F), any key after GUARD_F moves on.
##   ChapterCard.open(tree, text, then)   the card scene; `then` runs once when it is done (a static callable)

const SCENE: String = "res://rooms/story/chapter_card.tscn"
const START_TEXT: String = "CHAPTER 1"
const END_TEXT: String = "END OF CHAPTER 1"
const HOLD_F: int = 120  ## 2 s
const END_HOLD_F: int = 180  ## the end card stands 3 s (the player leaves with questions)
const GUARD_F: int = 20  ## a key held over the cut never skips it

static var text: String = START_TEXT
static var hold_f: int = HOLD_F
static var then: Callable = Callable()
static var shown: Array[String] = []  ## every card shown, in order (tests, the walk)
static var in_tests: bool = false  ## tests: the card even when a scene_handler stands in for scene changes
static var scene_handler: Callable = Callable()  ## tests: called with SCENE instead of changing the scene

var f: int = 0
var done: bool = false
var _face: Control = null
var _my_text: String = ""
var _my_then: Callable = Callable()


static func open(tree: SceneTree, t: String, after: Callable, hold: int = HOLD_F) -> void:
	text = t
	hold_f = hold
	then = after
	shown.append(t)
	if tree != null:
		tree.paused = false  # Run 34 lead (DESIRE_BUGS bug 1): a pause left on never holds the card
	if scene_handler.is_valid():
		scene_handler.call(SCENE)
		return
	if tree != null:
		# R59F begin
		if R59Scope.fades():  # Run 59 F (N12): the card comes up out of ChainVeil's fade
			ChainVeil.fade_then(tree, func() -> void: tree.change_scene_to_file.call_deferred(SCENE))
			return
		# R59F end
		tree.change_scene_to_file.call_deferred(SCENE)


static func reset_for_test() -> void:
	text = START_TEXT
	hold_f = HOLD_F
	then = Callable()
	shown.clear()
	in_tests = false
	scene_handler = Callable()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # Run 34 lead: the card runs even under a paused tree
	_my_text = text
	_my_then = then
	then = Callable()
	var l: CanvasLayer = CanvasLayer.new()
	l.layer = 10
	add_child(l)
	var black: ColorRect = ColorRect.new()
	black.color = UiStyle.INK
	black.size = Vector2(640.0, 360.0)
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_child(black)
	_face = Control.new()
	_face.size = Vector2(640.0, 360.0)
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_face.draw.connect(_draw_face)
	l.add_child(_face)


func _physics_process(_d: float) -> void:
	if done:
		return
	f += 1
	if f >= hold_f or (f > GUARD_F and _any_key()):
		finish()


## Done: run `then` once (the next step).
func finish() -> void:
	if done:
		return
	done = true
	if _my_then.is_valid():
		_my_then.call()


## Any key, button or click (after the guard) moves on.
func _input(e: InputEvent) -> void:
	if done or f <= GUARD_F or e.is_echo() or not e.is_pressed():
		return
	if e is InputEventKey or e is InputEventMouseButton or e is InputEventJoypadButton:
		finish()


func _any_key() -> bool:
	# R59F begin
	if TalkKey.on():  # Run 59 F (N13): the talk key (interact as bound, or Enter) or Esc; Space and attack do nothing
		return TalkKey.just_pressed() or Input.is_action_just_pressed(&"pause") or Input.is_action_just_pressed(&"ui_cancel")
	# R59F end
	for a: StringName in [&"jump", &"attack_a", &"attack_b", &"interact", &"pause", &"ui_accept", &"ui_cancel"]:
		if InputMap.has_action(a) and Input.is_action_just_pressed(a):
			return true
	return false


func _draw_face() -> void:
	var font: Font = UiStyle.body()
	var w: int = UiStyle.width(_my_text, font, UiStyle.TITLE_SIZE)
	UiStyle.text(_face, Vector2(320 - w / 2, 172), _my_text, UiStyle.CREAM, false, font, UiStyle.TITLE_SIZE)
