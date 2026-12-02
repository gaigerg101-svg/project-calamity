class_name GapCap
extends Node2D
## Run 31 F (the Deep's canopy: nothing said the dash was for its 120 px gap): the DASH key cap (OpeningKeyPrompt, as the Forest's) shows
## while he stands on the floor facing this gap's lip (this node's position = the lip, chunk-local) within reach_px; it goes at his first
## dash past it or when he walks away. Under F2 WORLD > R31 DASH CAP AT THE GAP (OFF: never shown).

@export var lesson: String = "dash"
@export var reach_px: float = 90.0

var _keys: OpeningKeyPrompt = null
var _layer: CanvasLayer = null
var done: bool = false


func _physics_process(_d: float) -> void:
	var h: Hero = get_tree().get_first_node_in_group(&"hero") as Hero
	if h == null or done or not F2Tunables.get_b(ForestLevel.DASH_CAP_ROW, true):
		_hide()
		return
	var lip: Vector2 = global_position
	var p: Vector2 = h.global_position
	var near: bool = h.is_on_floor() and h.facing > 0 and p.x <= lip.x and lip.x - p.x <= reach_px and absf(p.y - lip.y) < 14.0
	if h.state == &"dash" and p.x > lip.x - 20.0:
		done = true
		_hide()
		return
	if near and _keys == null:
		_layer = CanvasLayer.new()
		_layer.layer = 50
		add_child(_layer)
		_keys = OpeningKeyPrompt.new()
		_keys.avoid = h
		_keys.plant_at = global_position + Vector2(-40.0, 0.0)  # Run 34 U: on the floor at the lip (this node's position = the lip), when R34 SHORT HINTS is ON
		_layer.add_child(_keys)
		_keys.show_lesson(lesson)
	elif not near and _keys != null and absf(p.x - lip.x) > reach_px + 60.0:
		_hide()


func _hide() -> void:
	if is_instance_valid(_layer):
		_layer.queue_free()
	_layer = null
	_keys = null
