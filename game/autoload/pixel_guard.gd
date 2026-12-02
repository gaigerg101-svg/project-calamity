extends Node
## PixelGuard (debug builds only): every 60 frames, walks the visible
## CanvasItems and logs any global scale other than (+-1, 1) or any rotation.
## Zero-mixel rule 2: never scale, rotate or skew in Godot; flip_h only.

const EVERY_F: int = 60

var violations: Array[String] = []
var _tick: int = 0


func _ready() -> void:
	if not OS.is_debug_build():
		set_physics_process(false)


func _physics_process(_delta: float) -> void:
	_check_zoom()
	_tick += 1
	if _tick % EVERY_F != 0:
		return
	violations.clear()
	_walk(get_tree().root)
	for v: String in violations:
		push_warning("PixelGuard: " + v)


## Run 13 lane C (BEATS.md rule 3), every tick so a smooth zoom cannot slip between two walks: the camera stays at zoom (1, 1); the only magnification is the beat player's
## smash, while a beat runs or keeps it. Returns what is wrong ("" = nothing).
func zoom_problem(cam_zoom: Vector2, smash_on: bool, beat_running: bool) -> String:
	if cam_zoom != Vector2.ONE:
		return "Camera2D zoom %s: it stays (1, 1); the smash zoom is a screen copy" % cam_zoom
	if smash_on and not beat_running:
		return "smash zoom is on with no beat running"
	return ""


func _check_zoom() -> void:
	var cam: Camera2D = get_tree().root.get_camera_2d()
	var smash_on: bool = Beats.overlay != null and Beats.overlay.smash_on
	var problem: String = zoom_problem(cam.zoom if cam != null else Vector2.ONE, smash_on, Beats.is_playing() or Beats.keeps_smash())
	if problem != "":
		violations.append(problem)
		push_warning("PixelGuard: " + problem)


func _walk(n: Node) -> void:
	var ci: CanvasItem = n as CanvasItem
	if ci != null:
		if not ci.is_visible_in_tree():
			return
		if not ci.has_meta(&"pixel_ok"):
			_check(ci)
	for c: Node in n.get_children():
		_walk(c)


func _check(ci: CanvasItem) -> void:
	var xf: Transform2D = ci.get_global_transform()
	var sx: float = xf.get_scale().x
	var sy: float = xf.get_scale().y
	var rot: float = xf.get_rotation()
	# A negative x scale (a flip) shows up as rotation PI with negative y scale.
	var flipped: bool = absf(absf(rot) - PI) < 0.001 and is_equal_approx(sy, -1.0)
	if flipped:
		return
	if not is_equal_approx(absf(sx), 1.0) or not is_equal_approx(absf(sy), 1.0):
		violations.append("%s has global scale %s" % [ci.get_path(), xf.get_scale()])
	elif absf(rot) > 0.001:
		violations.append("%s has global rotation %.3f rad" % [ci.get_path(), rot])
