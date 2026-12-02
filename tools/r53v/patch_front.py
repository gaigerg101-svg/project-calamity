"""Run 53 lane V: one-shot source patch (adds the front band to R53Look); kept for the record of what changed."""
p = "game/world/r53/r53_look.gd"
s = open(p, encoding="utf-8").read()
old = """	_add_lights()
	_add_shafts()
"""
new = """	_add_lights()
	_add_shafts()
	_make_front()
"""
assert s.count(old) == 1
s = s.replace(old, new)
old = """## Never the hero, Desire, an enemy, a danger mark or the HUD: the haze is on the painted bands only and the grade is the room's existing pass.
"""
new = """##   front  {path, parallax, bottom, replace_drift}: the FRONT silhouette band (VISUAL.md 5: one dark plane nearer than the play layer, parallax > 1): a painted strip
##          (one PixelLab picture) along the screen's bottom edge in a CanvasLayer (20: over the world, under the grade at 38 and the HUD), tiled A|flip(A)
##          so it has no seam, moving `parallax` x the camera in whole pixels; its top never reaches the walk line (the camera keeps his floor 100+ px up).
##          replace_drift: the room's Run 45 FrontDrift layer is hidden (one front band, not two).
## Never the hero, Desire, an enemy, a danger mark or the HUD: the haze is on the painted bands only and the grade is the room's existing pass.
"""
assert s.count(old) == 1
s = s.replace(old, new)
s += '''

# ------------------------------------------------------------------ the front silhouette band
var front: Node2D = null  ## tests
var _front_tex: Array[Texture2D] = []
var _front_cfg: Dictionary = {}


func _make_front() -> void:
	_front_cfg = cfg.get("front", {}) as Dictionary
	var path: String = String(_front_cfg.get("path", ""))
	if path == "" or not ResourceLoader.exists(path):
		return
	var t: Texture2D = load(path) as Texture2D
	var img: Image = t.get_image()
	img.flip_x()  # the mirror copy, baked once (pixel-exact): A|flip(A) has no seam
	_front_tex = [t, ImageTexture.create_from_image(img)]
	var layer: CanvasLayer = CanvasLayer.new()
	layer.name = "R53Front"
	layer.layer = 20
	room.add_child(layer)
	front = Node2D.new()
	front.name = "Strip"
	front.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	layer.add_child(front)
	front.draw.connect(_draw_front)
	if bool(_front_cfg.get("replace_drift", false)):
		var fd: Node = room.get_node_or_null(^"FrontLayer")
		if fd is CanvasLayer:
			(fd as CanvasLayer).visible = false


func _process(_d2: float) -> void:
	if front != null:
		front.queue_redraw()


func _draw_front() -> void:
	if _front_tex.is_empty():
		return
	var cam: Camera2D = get_viewport().get_camera_2d()
	if cam == null:
		return
	var w: int = _front_tex[0].get_width()
	var h: int = _front_tex[0].get_height()
	var par: float = float(_front_cfg.get("parallax", 1.3))
	var lx: float = floorf((cam.get_screen_center_position().x - 320.0) * par)
	var period: int = w * 2
	var off: int = -int(posmod(int(lx), period))
	var y: float = 360.0 - float(h) + float(_front_cfg.get("bottom", 0))
	var x: int = off
	var i: int = 0
	while x < 640:
		front.draw_texture(_front_tex[i % 2], Vector2(float(x), y))
		x += w
		i += 1
'''
open(p, "w", encoding="utf-8", newline="\n").write(s)
print("patched front")
