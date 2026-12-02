"""Run 53 lane V: one-shot source patch (adds the drifting fog band to R53Look); kept for the record."""
p = "game/world/r53/r53_look.gd"
s = open(p, encoding="utf-8").read()
old = """	_make_front()
"""
new = """	_make_front()
	_make_fog()
"""
assert s.count(old) == 1
s = s.replace(old, new)
old = """## Never the hero, Desire, an enemy, a danger mark or the HUD: the haze is on the painted bands only and the grade is the room's existing pass.
"""
new = """##   fog    [{colour, y, h, dens, scroll, drift, z}]: a FOG band that moves at its depth (VISUAL.md 7: in front of the mid band, drifting the way he goes):
##          a 256 px tileable strip baked once in an ordered dither (alpha 0/255; denser in its middle rows and in slow clumps along x), drawn as a repeating
##          region on a holder the room moves with its bands at `scroll`, its region sliding `drift` px a tick (whole pixels).
## Never the hero, Desire, an enemy, a danger mark or the HUD: the haze is on the painted bands only and the grade is the room's existing pass.
"""
assert s.count(old) == 1
s = s.replace(old, new)
s += '''

# ------------------------------------------------------------------ drifting fog bands
const FOG_TILE: int = 256
var fogs: Array[Sprite2D] = []  ## tests
var _fog_drift: Array[float] = []
var _fog_acc: Array[float] = []


func _make_fog() -> void:
	var list: Array = cfg.get("fog", []) as Array
	var layers: Variant = room.get("far_layers")
	var factors: Variant = room.get("far_factors")
	if list.is_empty() or not (layers is Array) or not (factors is Array):
		return
	for i: int in list.size():
		var d: Dictionary = list[i] as Dictionary
		var hh: int = int(d.get("h", 40))
		var img: Image = Image.create(FOG_TILE, hh, false, Image.FORMAT_RGBA8)
		img.fill(Color(0, 0, 0, 0))
		var col: Color = Color(str(d.get("colour", "8a90b0")))
		var dmax: float = float(d.get("dens", 0.45))
		for y: int in hh:
			var vy: float = 1.0 - absf(float(y) - float(hh) * 0.5) / (float(hh) * 0.5)  # 1 in the middle row -> 0 at the edges
			for x: int in FOG_TILE:
				var clump: float = 0.55 + 0.3 * sin(TAU * float(x) / float(FOG_TILE)) + 0.15 * sin(TAU * 3.0 * float(x) / float(FOG_TILE) + 1.7)  # tiles: whole periods
				var th: float = (float([0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5][(y & 3) * 4 + (x & 3)]) + 0.5) / 16.0
				if vy * clump * dmax > th:
					img.set_pixel(x, y, col)
		var tex: ImageTexture = ImageTexture.create_from_image(img)
		var h: Node2D = Node2D.new()
		h.name = "Band_fog_r53%d" % i
		h.z_index = int(d.get("z", -80))
		room.add_child(h)
		(layers as Array).append(h)
		(factors as Array).append(float(d.get("scroll", 0.3)))
		var sp: Sprite2D = Sprite2D.new()
		sp.name = "Fog"
		sp.texture = tex
		sp.centered = false
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sp.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		sp.region_enabled = true
		var w: float = float(d.get("w", 4096))
		sp.region_rect = Rect2(0.0, 0.0, w, float(hh))
		sp.position = Vector2(float(d.get("x", 0.0)), float(d.get("y", 0.0)))
		h.add_child(sp)
		fogs.append(sp)
		_fog_drift.append(float(d.get("drift", 0.25)))
		_fog_acc.append(0.0)


func _fog_tick() -> void:
	for i: int in fogs.size():
		_fog_acc[i] += _fog_drift[i]
		var step: int = int(_fog_acc[i])
		if step != 0:
			_fog_acc[i] -= float(step)
			var r: Rect2 = fogs[i].region_rect
			r.position.x = float(posmod(int(r.position.x) - step, FOG_TILE))  # the strip slides the way he goes (region moves back)
			fogs[i].region_rect = r
'''
old = """func _physics_process(_d: float) -> void:
	if _fl == null:
		return"""
new = """func _physics_process(_d: float) -> void:
	_fog_tick()
	if _fl == null:
		return"""
assert s.count(old) == 1
s = s.replace(old, new)
open(p, "w", encoding="utf-8", newline="\n").write(s)
print("patched fog")
