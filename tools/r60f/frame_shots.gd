extends Node
## Run 60 F: the lead's eye on the frame, IN GAME at 1x (the ROW set, never a private pin): a place of the route (the Forest) with the Esc menu
## open, row UI > R60 FRAME OFF then ON; the credits card at 4 moments; the title's corner. Stills are converted linear -> sRGB after
## RenderingServer.force_draw. Writes <out>/<name>.png and prints one line per still.
##   python tools/godot_slot.py --timeout 200 -- --path . --resolution 640x360 --windowed res://tools/r60f/frame_shots.tscn -- --out=<abs dir>

var _out: String = ""
var _t: int = 0
var _phase: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
	DirAccess.make_dir_recursive_absolute(_out)
	var me: Node = self
	get_parent().remove_child.call_deferred(me)
	get_tree().root.add_child.call_deferred(me)
	_scene(ForestRoute.SCENE)


func _scene(p: String) -> void:
	get_tree().change_scene_to_file.call_deferred(p)


func _key(k: Key) -> void:
	for down: bool in [true, false]:
		var e: InputEventKey = InputEventKey.new()
		e.keycode = k
		e.physical_keycode = k
		e.pressed = down
		Input.parse_input_event(e)


func _shot(name: String) -> void:
	RenderingServer.force_draw()
	var img: Image = get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	img.linear_to_srgb()
	img.convert(Image.FORMAT_RGB8)
	img.save_png(_out.path_join(name + ".png"))
	print("FRAME_SHOT %s" % name)


func _process(_d: float) -> void:
	_t += 1
	match _phase:
		0:
			if _t == 120:
				F2Tunables.set_value(R60Scope.ROW_FRAME, false)
				_key(KEY_ESCAPE)
			elif _t == 135:
				_shot("pause_r60_frame_off")
				_key(KEY_ESCAPE)
			elif _t == 150:
				F2Tunables.set_value(R60Scope.ROW_FRAME, true)
				_key(KEY_ESCAPE)
			elif _t == 165:
				_shot("pause_r60_frame_on")
				_key(KEY_ESCAPE)
			elif _t == 180:
				get_tree().paused = false
				R60Credits.then = func() -> void: pass
				_scene(R60Credits.SCENE)
				_phase = 1
				_t = 0
		1:
			if _t in [40, 400, 900, 1500]:
				_shot("credits_%04d" % _t)
			elif _t > 1500:
				F2Tunables.set_value(R60Scope.ROW_FRAME, true)
				_scene(Showcase.TITLE_SCENE)
				_phase = 2
				_t = 0
		2:
			if _t == 300:
				_shot("title_r60_frame_on")
				F2Tunables.set_value(R60Scope.ROW_FRAME, false)
				_scene(Showcase.TITLE_SCENE)
				_phase = 3
				_t = 0
		3:
			if _t == 300:
				_shot("title_r60_frame_off")
				print("FRAME_SHOTS DONE")
				get_tree().quit()
