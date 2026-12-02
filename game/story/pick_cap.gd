class_name PickCap
extends OpeningKeyPrompt
## Run 34 lane U (the lead, 02:50): at the awakening's pick each weapon gets ITS key on it: "1" over the sword, "2" over the next, "3" over the last (a cap above the weapon's drawing,
## following it), instead of one "1 2 3" plate over his head. Built by awakening29 after PICK_HINT_F ticks of a person not choosing (F2 FEEL > R34 SHORT HINTS); gone at the choice.

var target: Node2D = null  ## the weapon this key picks


func show_key(action: StringName, t: Node2D) -> void:
	target = t
	lesson_id = "pick_cap"
	glyphs.clear()
	glyphs.append(glyph(action))
	mouse_shown = false
	word = ""
	_plant = Vector2.INF
	_w = _measure()
	visible = true
	_place()
	queue_redraw()


## Above the weapon's drawing, on whole pixels, clear of it by 4 px.
func _place() -> void:
	if target == null or not is_instance_valid(target) or not target.is_inside_tree():
		return
	var at: Vector2 = target.get_global_transform_with_canvas().origin
	position = Vector2(roundf(at.x - float(_w) * 0.5), roundf(at.y - 34.0 - 14.0 - 4.0))
	size = Vector2(float(_w), 20.0)
