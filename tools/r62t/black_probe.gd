extends RefCounted
## Run 62 T (the joins, the lead's walk 1: "yard -> road fully black between 108 and 116 s", "Wasteland -> Cairnspire black 3.7 s"): what a
## person SEES at a join. A walk loads it by path (`--probe=res://tools/r62t/black_probe.gd`); every 2nd frame it reads the drawn screen
## (the viewport's image cut to 40x23) and calls it black when no cell is brighter than BLACK_LUM. A black run is timed in WALL milliseconds
## (a scene load's long frame counts as the person waits it) and noted "R62T BLACK <ms> from <ctx> to <ctx>" when it ends (>= 100 ms).
## The R60O control events of tools/r60o/probe.gd come along (it is called too), so tools/r62t/joins.py reads both from one walk.

const BLACK_LUM: float = 0.07
const R60O_PROBE: String = "res://tools/r60o/probe.gd"

var walk: Node = null
var _inner: RefCounted = null
var _f: int = 0
var _black_ms: int = -1
var _from: String = ""


func attach(w: Node) -> void:
	walk = w
	if ResourceLoader.exists(R60O_PROBE):
		_inner = (load(R60O_PROBE) as GDScript).new() as RefCounted
		_inner.call(&"attach", w)


func tick(scene: Node) -> void:
	if _inner != null:
		_inner.call(&"tick", scene)
	_f += 1
	if _f % 2 != 0 or walk == null:
		return
	var vp: Viewport = walk.get_viewport()
	if vp == null:
		return
	var img: Image = vp.get_texture().get_image()
	if img == null or img.is_empty():
		return
	img.resize(40, 23, Image.INTERPOLATE_NEAREST)
	var lit: bool = false
	for y: int in img.get_height():
		for x: int in img.get_width():
			if img.get_pixel(x, y).get_luminance() > BLACK_LUM:
				lit = true
				break
		if lit:
			break
	var ctx: String = _ctx(scene)
	if not lit and _black_ms < 0:
		_black_ms = Time.get_ticks_msec()
		_from = ctx
	elif lit and _black_ms >= 0:
		var ms: int = Time.get_ticks_msec() - _black_ms
		if ms >= 100:
			_note("R62T BLACK %d ms from %s to %s" % [ms, _from, ctx])
		_black_ms = -1


func _ctx(scene: Node) -> String:
	if walk != null and walk.has_method(&"_context"):
		return String(walk.call(&"_context"))
	return scene.scene_file_path.get_file() if scene != null else "?"


func _note(s: String) -> void:
	if walk != null and walk.has_method(&"_note"):
		walk.call(&"_note", s)
	else:
		print(s)
