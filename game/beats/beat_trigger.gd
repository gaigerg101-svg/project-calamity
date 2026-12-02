class_name BeatTrigger
extends Node2D
## Run 13 lane C: one post in the beat sampler room. Stand at it and press Q: its beat plays. Drawn in code, whole pixels, the HUD's font.

const REACH_PX: float = 20.0
const INK: Color = Color("0b0912")
const STONE: Color = Color("4a4166")
const LIT: Color = Color("b5b4d0")
const IVORY: Color = Color("f4eee0")

signal fired(id: StringName)

var beat_id: StringName = &""
var row: int = 0  ## which height its plate hangs at, so neighbours never overlap
var near: bool = false
var _hero: Hero = null


func _ready() -> void:
	queue_redraw()


func _physics_process(_delta: float) -> void:
	if _hero == null or not is_instance_valid(_hero):
		_hero = get_tree().get_first_node_in_group(&"hero") as Hero
		if _hero == null:
			return
	var close: bool = absf(_hero.global_position.x - global_position.x) <= REACH_PX and absf(_hero.global_position.y - global_position.y) <= 8.0
	if close != near:
		near = close
		queue_redraw()
	if near and _hero.input.enabled and _hero.input.pressed(&"interact"):
		fired.emit(beat_id)


func _draw() -> void:
	var text: String = String(beat_id).to_upper()
	var tw: int = UiStyle.width(text)
	var top: int = -28 - row * 15
	draw_rect(Rect2(-1, top, 2, -top), LIT if near else STONE)
	draw_rect(Rect2(-5, -4, 10, 4), LIT if near else STONE)
	var px: int = -tw / 2 - 4
	draw_rect(Rect2(px, top - 12, tw + 8, 12), LIT if near else STONE)
	draw_rect(Rect2(px + 1, top - 11, tw + 6, 10), INK)
	UiStyle.text(self, Vector2(float(px + 4), float(top - 10)), text, IVORY if near else LIT)
