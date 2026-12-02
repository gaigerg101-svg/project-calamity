"""Run 53 lane V: one-shot source patch: the front band sinks below his feet when he stands near the screen's bottom (the room's lowest floor)."""
p = "game/world/r53/r53_look.gd"
s = open(p, encoding="utf-8").read()
old = """	if front != null:
		front.queue_redraw()
"""
new = """	if front != null:
		_sink_front()
		front.queue_redraw()
"""
assert s.count(old) == 1
s = s.replace(old, new)
old = """	var y: float = 360.0 - float(h) + float(_front_cfg.get("bottom", 0))
"""
new = """	var y: float = 360.0 - float(h) + float(_front_cfg.get("bottom", 0)) + front_sink
"""
assert s.count(old) == 1
s = s.replace(old, new)
old = """func _draw_front() -> void:"""
new = """const FRONT_CLEAR: float = 6.0  ## the band's top stays this far under his feet
const FRONT_SINK_STEP: float = 2.0  ## px a frame the band sinks or rises (no one-frame jump)
var front_sink: float = 0.0  ## px the band is pushed down now (tests)


## On the room's lowest floor the camera stops and his feet can be ~40 px from the screen's bottom: the band sinks (2 px a frame) so its top stays
## FRONT_CLEAR px under his feet, and rises back when he climbs. It never covers him.
func _sink_front() -> void:
	var cam: Camera2D = get_viewport().get_camera_2d()
	var h: Variant = room.get("hero")
	if cam == null or not (h is Node2D) or not is_instance_valid(h):
		return
	var feet: float = (h as Node2D).global_position.y - (cam.get_screen_center_position().y - 180.0)
	var top: float = 360.0 - float(_front_tex[0].get_height()) + float(_front_cfg.get("bottom", 0))
	var want: float = clampf(feet + FRONT_CLEAR - top, 0.0, float(_front_tex[0].get_height()))
	front_sink = move_toward(front_sink, want, FRONT_SINK_STEP)
	front_sink = roundf(front_sink)


func _draw_front() -> void:"""
assert s.count(old) == 1
s = s.replace(old, new)
open(p, "w", encoding="utf-8", newline="\n").write(s)
print("patched front sink")
