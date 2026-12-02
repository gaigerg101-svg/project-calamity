class_name ChainRoomCard
extends Node2D
## Run 24 lane B (item 2, the joins): the room's name as he walks in, in BEGIN's chain only. A plain card in the upper third: the name in
## m5x7 at its native 16 px (cream, an ink shadow), a short steel rule under it that draws out from the middle. The letters come in one by one,
## the card stands, then the letters go out from the right: whole pixels, alpha 0 or 255, no fade, no scale. Nothing gold. It never stops the
## game: it draws over the room on its own CanvasLayer and frees itself (about 2.3 s).

const Y: int = 92
const IN_F: int = 2  ## ticks per letter coming in
const HOLD_F: int = 90
const OUT_F: int = 1  ## ticks per letter going out
const LAYER: int = 60

var text: String = ""
var f: int = 0

static var current: ChainRoomCard = null


## True while a room card is on screen (the level card waits behind it).
static func up() -> bool:
	return current != null and is_instance_valid(current) and not current.is_queued_for_deletion() and current.f <= current.total_f()


## Puts a card for `title` over `room` (its own CanvasLayer). Returns it (tests read `text`).
static func show_on(room: Node, title: String) -> ChainRoomCard:
	var layer: CanvasLayer = CanvasLayer.new()
	layer.layer = LAYER
	layer.name = "ChainRoomCardLayer"
	var c: ChainRoomCard = ChainRoomCard.new()
	c.name = "ChainRoomCard"
	c.text = title
	c.process_mode = Node.PROCESS_MODE_ALWAYS
	layer.add_child(c)
	room.add_child(layer)
	current = c
	return c


func total_f() -> int:
	return text.length() * IN_F + HOLD_F + text.length() * OUT_F


## Letters shown now (0 .. len).
func shown() -> int:
	var n: int = text.length()
	if f < n * IN_F:
		return f / IN_F
	if f < n * IN_F + HOLD_F:
		return n
	return maxi(0, n - (f - n * IN_F - HOLD_F) / OUT_F)


func _physics_process(_d: float) -> void:
	f += 1
	queue_redraw()
	if f > total_f():
		var p: Node = get_parent()
		(p if p is CanvasLayer else self).queue_free()


func _draw() -> void:
	var n: int = shown()
	if n <= 0:
		return
	var font: Font = DamageNumber.pixel_font()
	var w: int = UiStyle.width(text, font, UiStyle.TITLE_SIZE)
	var x0: int = 320 - w / 2
	UiStyle.text(self, Vector2(x0, Y), text.substr(0, n), UiStyle.CREAM, true, font, UiStyle.TITLE_SIZE)
	var half: int = mini(w / 2 + 6, f * 3)  # the rule draws out from the middle
	if f >= text.length() * IN_F + HOLD_F:
		half = mini(half, n * (w / 2 + 6) / maxi(1, text.length()))
	draw_rect(Rect2(320 - half, Y + 14, half * 2, 1), UiStyle.SOFT)
	draw_rect(Rect2(320 - half + 1, Y + 15, maxi(0, half * 2 - 2), 1), UiStyle.INK)
