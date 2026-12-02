class_name TestToast
extends CanvasLayer
## Run 06 C3: a one-line message in the top left corner while TEST MODE is on ("RIGHT CLICK: SPIN SLASH"). One node on the root, made on
## first use; it draws a small iron plate and the text in m6x11 at its native size, for about 2 seconds. Never pauses, never takes input.

const LIFE_F: int = 130
const POS: Vector2 = Vector2(8.0, 40.0)

var text: String = ""
var _left: int = 0
var _face: Control


static func say(tree: SceneTree, s: String) -> void:
	var t: TestToast = tree.root.get_node_or_null(^"TestToast") as TestToast
	if t == null:
		t = TestToast.new()
		t.name = "TestToast"
		tree.root.add_child(t)
	t.show_text(s)
	Events.hud_toast.emit(s, &"info")  # Run 10: the HUD draws it in the toast style when there is a HUD (this plate then stays hidden)


func _init() -> void:
	layer = 80
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	_face = Control.new()
	_face.size = Vector2(640.0, 360.0)
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_face.draw.connect(_draw_face)
	add_child(_face)


func show_text(s: String) -> void:
	text = s
	_left = LIFE_F
	if _face != null:
		_face.queue_redraw()


func _process(_delta: float) -> void:
	if _left > 0:
		_left -= 1
		if _left == 0 and _face != null:
			_face.queue_redraw()


func _draw_face() -> void:
	if _left <= 0:
		return
	if not get_tree().root.find_children("HeroHud", "HeroHud", true, false).is_empty():
		return  # Run 10: the HUD's toasts show it (Events.hud_toast), never two plates for one line
	var w: float = float(UiStyle.width(text)) + 14.0
	UiStyle.plate(_face, Rect2(POS, Vector2(w, 16.0)))
	UiStyle.text(_face, POS + Vector2(7.0, 4.0), text, UiStyle.GOLD_HI, false)
