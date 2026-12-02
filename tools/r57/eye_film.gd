extends "res://tools/r42e/eye_balance.gd"
## Run 57 lead (tools): the Warden's Eye's REAL fight on film, the "before" picture the new boss is compared to (tonight's walk hops the Eye's gate).
## It IS tools/r42e/eye_balance.gd (extended by path, never a copy): the Eye's own person-pace bot at real damage on its stage; this only adds a JPEG
## of the viewport per tick (640 x 360 view, quality 90) into --film=<abs dir>, and stops at the fight's end or at --wall_s of wall time (default 270 = 4.5 min).
## Windowed (no --headless):
##   python tools/godot_slot.py --timeout 330 -- --fixed-fps 60 --path C:/Users/gaige/calamity-demo-3 res://tools/r57/eye_film.tscn -- --fights=1 --film=<abs dir> [--seed=1] [--hp=5] [--every=2] [--wall_s=270]
## Prints "R57 EYE FILM frames=<n> dir=<dir> wall_s=<s>" and eye_balance's own "R42E EYE 1 {...}" line.

var film_dir: String = ""
var wall_s: float = 270.0
var frames: int = 0
var every: int = 1  ## --every=N: one JPEG every N ticks (2 = a 30 fps film that fits a ~110 s fight inside the wall cap)
var _tick_n: int = 0
var _cam: Camera2D = null
var _t0: int = 0


func _ready() -> void:
	fights = 1
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--film="):
			film_dir = a.substr(7)
		elif a.begins_with("--every="):
			every = maxi(1, int(a.substr(8)))
		elif a.begins_with("--wall_s="):
			wall_s = float(a.substr(9))
	if film_dir != "":
		DirAccess.make_dir_recursive_absolute(film_dir)
	_t0 = Time.get_ticks_msec()
	super()


func _physics_process(_d: float) -> void:
	if film_dir == "" or eye == null or not is_instance_valid(eye):
		return
	_frame_cam()
	_tick_n += 1
	if _tick_n % every != 0:
		return
	var img: Image = ColliderDump.to_srgb8(get_viewport().get_texture().get_image())
	if img.get_width() != 640 or img.get_height() != 360:
		img.resize(640, 360, Image.INTERPOLATE_NEAREST)
	frames += 1
	img.save_jpg("%s/f%05d.jpg" % [film_dir, frames], 0.9)
	var el: float = float(Time.get_ticks_msec() - _t0) / 1000.0
	if el > wall_s:
		print("R57 EYE FILM frames=%d dir=%s wall_s=%.0f (wall cap)" % [frames, film_dir, el])
		film_dir = ""
		get_tree().quit(0)


## EyeStage has no camera: the film's own, fixed in y (the view 0..360 like the arena's), in x the middle of him and the lens (him first when far apart).
func _frame_cam() -> void:
	if hero == null or not is_instance_valid(hero):
		return
	if _cam == null or not is_instance_valid(_cam):
		_cam = Camera2D.new()
		_cam.name = "FilmCam"
		hero.get_parent().add_child(_cam)
		_cam.make_current()
	var lx: float = eye.lens.x
	var mx: float = (hero.global_position.x + lx) * 0.5
	if absf(hero.global_position.x - lx) > 440.0:
		mx = hero.global_position.x + signf(lx - hero.global_position.x) * 200.0
	_cam.global_position = Vector2(roundf(mx), 180.0)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE or what == NOTIFICATION_WM_CLOSE_REQUEST:
		if frames > 0 and film_dir != "":
			print("R57 EYE FILM frames=%d dir=%s wall_s=%.0f" % [frames, film_dir, float(Time.get_ticks_msec() - _t0) / 1000.0])
