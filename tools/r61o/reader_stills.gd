extends Node
## Run 61 O: one still per yard room for the blind readers, as tools/r58t/check_d.gd takes them (a JUMP into the room, the still at tick SHOT_F,
## 1x, sRGB, the pointer and the aiming cross hidden), with STORY > R61 YARD set (`--yard=1|0`) and the 11-room table (R59 + R60 rows at their
## defaults). Names room_01.png .. room_11.png in the lesson order (the lead's neutral names) in --out=<abs dir>.
## `python tools/r61o/repro.py stills [--yard=1]` (a window: it renders).

const T58: GDScript = preload("res://rooms/story/tutorial58/tutorial58.gd")
const SCENE: String = "res://rooms/story/tutorial58/tutorial58.tscn"
const SHOT_F: int = 30
const ORDER: Array[int] = [0, 1, 2, 3, 4, 5, 6, 7, 8, 10, 9]  ## the ring last: its greeting line must not hang over another still (check_d's rule)

var out_dir: String = ""
var n: int = 11
var k: int = -1
var room: Node2D = null
var f: int = 0


func _ready() -> void:
	F2Tunables.persist = false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.trim_prefix("--out=")
		elif a.begins_with("--yard="):
			F2Tunables.set_value(R61Scope.ROW_YARD, a.trim_prefix("--yard=") == "1")
	DirAccess.make_dir_recursive_absolute(out_dir)
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	RecordMode.launched = true
	RecordMode.state = &"clean"
	print("R61O stills yard %s -> %s" % [R61Scope.yard(), out_dir])
	_next()


func _next() -> void:
	if room != null:
		room.queue_free()
		room = null
	k += 1
	if k >= n:
		print("R61O stills done %d" % n)
		Kit.force_active = -1
		get_tree().quit(0)
		return
	Kit.reset_for_test()
	Kit.force_active = 1
	Kit.reset_story()
	T58.set_jump_lesson(ORDER[k])
	room = (load(SCENE) as PackedScene).instantiate() as Node2D
	add_child(room)
	f = 0


var _quiet_f: int = 0  ## ticks since the last line of talk ended (the still waits for SHOT_F of them: no line on the HUD)


func _process(_d: float) -> void:
	if room == null:
		return
	f += 1
	_quiet_f = 0 if StoryLines.busy() else _quiet_f + 1
	if (f >= SHOT_F and _quiet_f >= SHOT_F) or f >= 900:
		RenderingServer.force_draw()
		var img: Image = get_viewport().get_texture().get_image()
		if img != null:
			img.convert(Image.FORMAT_RGBA8)
			img.linear_to_srgb()
			img.convert(Image.FORMAT_RGB8)
			img.save_png(out_dir.path_join("room_%02d.png" % (ORDER[k] + 1)))
		_next()
