class_name FinaleHud
extends Control
## Run 13 lane A: the small things on screen in the finale: the depth at the edge, the one-word prompt, the two choices and their hold bars, the placeholder end line.
## Native pixel font, whole-pixel rects. Story text is placeholder only.

const INK: Color = Color("0b0912")
const IVORY: Color = Color("d9cbb0")
const LAV: Color = Color("766c98")
const CHOICE_W: int = 96

var _depth: Label = Label.new()
var _prompt: Label = Label.new()
var _end: Label = Label.new()
var _left: Label = Label.new()
var _right: Label = Label.new()
var _choosing: bool = false
var _kill_k: float = 0.0
var _spare_k: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(640, 360)
	for l: Label in [_depth, _prompt, _end, _left, _right]:
		l.add_theme_font_override(&"font", DamageNumber.pixel_font())
		l.add_theme_font_size_override(&"font_size", 16)
		l.add_theme_color_override(&"font_color", IVORY)
		l.add_theme_color_override(&"font_outline_color", INK)
		l.add_theme_constant_override(&"outline_size", 2)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.visible = false
		add_child(l)
	_depth.position = Vector2(568, 330)
	_prompt.position = Vector2(0, 92)
	_prompt.size = Vector2(640, 20)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end.position = Vector2(0, 150)
	_end.size = Vector2(640, 20)
	_end.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_left.position = Vector2(112, 290)
	_left.text = "HOLD ATTACK"
	_right.position = Vector2(432, 290)
	_right.text = "HOLD GRAPPLE"


func show_depth(on: bool) -> void:
	_depth.visible = on


func set_depth(m: int) -> void:
	_depth.text = "%d M" % m


func prompt(text: String) -> void:
	_prompt.text = text
	_prompt.visible = text != ""


## Run 19 C (GG's r18 03: "LEFT // RIGHT sits on top of the hero"): the prompt never covers his drawing. With `avoid` set (the opening sets
## him), the prompt stands PROMPT_GAP px over his head when there is room on the screen, else the same under his feet; its default row
## (y 92) is only used while he is well clear of it.
const PROMPT_GAP: float = 40.0
const PROMPT_Y: float = 92.0
const HERO_H: float = 56.0
var avoid: Node2D = null


func _process(_delta: float) -> void:
	if not _prompt.visible or avoid == null or not is_instance_valid(avoid):
		return
	var feet: float = avoid.get_global_transform_with_canvas().origin.y
	var head: float = feet - HERO_H
	var y: float = PROMPT_Y
	if y + 20.0 > head - 12.0 and y < feet + 12.0:  # the default row would touch him
		y = head - PROMPT_GAP - 20.0
		if y < 24.0:
			y = feet + 16.0
	_prompt.position.y = roundf(clampf(y, 4.0, 336.0))


## Tests: the prompt's screen rect now.
func prompt_rect() -> Rect2:
	return Rect2(_prompt.position, _prompt.size)


func end_card(text: String) -> void:
	_end.text = text
	_end.visible = true


func choice(on: bool, kill_k: float, spare_k: float) -> void:
	_choosing = on
	_kill_k = kill_k
	_spare_k = spare_k
	_left.visible = on
	_right.visible = on
	queue_redraw()


func _draw() -> void:
	if not _choosing:
		return
	for pair: Array in [[112, _kill_k], [432, _spare_k]]:
		var x: int = int(pair[0])
		draw_rect(Rect2(x, 312, CHOICE_W, 4), LAV)
		draw_rect(Rect2(x, 312, roundi(float(CHOICE_W) * clampf(float(pair[1]), 0.0, 1.0)), 4), IVORY)
