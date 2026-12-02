class_name Reticle
extends CanvasLayer
## Run 33 S (class note 10: mouse aim is hard for new players): a 5x5 pixel cross at the mouse in play (not a dot), cream with a 1 px ink
## rim so it reads on any room, whole pixels (zero-mixel: 1 px rects at the floored game-pixel position). It replaces the OS cursor while
## it shows; hidden (and the OS cursor back) when the tree is paused (menus), a scene beat plays, or he is gone. HeroHud.attach adds it.

const ARM: int = 2  ## the cross is 2 + 1 + 2 = 5 px each way
const COL: Color = UiStyle.CREAM
const RIM: Color = UiStyle.INK

var _c: Control = null
var _hid_cursor: bool = false
var at: Vector2i = Vector2i(-100, -100)  ## the cross's centre in game pixels (tests)


## The cross's own pixels round `c` (the 9 cream pixels of a 5x5 plus).
static func cross_pixels(c: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for d: int in range(-ARM, ARM + 1):
		out.append(c + Vector2i(d, 0))
		if d != 0:
			out.append(c + Vector2i(0, d))
	return out


func _ready() -> void:
	layer = 118
	name = "Reticle"
	process_mode = Node.PROCESS_MODE_ALWAYS
	_c = Control.new()
	_c.size = Vector2(640.0, 360.0)
	_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_c.draw.connect(_draw_cross)
	add_child(_c)


func _process(_d: float) -> void:
	var beats: Node = get_tree().root.get_node_or_null(^"Beats")
	var on: bool = not get_tree().paused and not (beats != null and bool(beats.call(&"scene_playing")))
	if RecordMode.hides_cursor():  # Run 34 T: Esc > CHEATS > RECORD (a clean take): no cross and no OS cursor
		_c.visible = false
		_cursor(true)
		return
	_c.visible = on
	_cursor(on)
	if on:
		var m: Vector2 = get_viewport().get_mouse_position()
		at = Vector2i(floori(m.x), floori(m.y))
		_c.queue_redraw()


func _exit_tree() -> void:
	_cursor(false)


func _cursor(hide_it: bool) -> void:
	if DisplayServer.get_name() == "headless" or hide_it == _hid_cursor:
		return
	_hid_cursor = hide_it
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN if hide_it else Input.MOUSE_MODE_VISIBLE


func _draw_cross() -> void:
	for p: Vector2i in cross_pixels(at):
		_c.draw_rect(Rect2(p.x - 1, p.y - 1, 3, 3), RIM)
	for p: Vector2i in cross_pixels(at):
		_c.draw_rect(Rect2(p.x, p.y, 1, 1), COL)
