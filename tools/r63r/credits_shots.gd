extends Node
## Run 63 R (L1): the title at 1x (the grading entry unlit, then lit) and the credits card at three moments (the thank-you, the makers, the
## licences), IN GAME at the shipped defaults (no row set: L1 ships plain). Stills are converted linear -> sRGB. Writes <out>/<name>.png.
##   python tools/godot_slot.py --timeout 200 -- --path . --audio-driver Dummy --fixed-fps 60 --resolution 640x360 --windowed res://tools/r63r/credits_shots.tscn -- --out=<abs dir>

const CREDIT_SHOTS: Array[int] = [330, 720, 1500]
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
	ShowcaseTitle.r60_skip_intro = false
	get_tree().change_scene_to_file.call_deferred(Showcase.TITLE_SCENE)


func _shot(name: String) -> void:
	RenderingServer.force_draw()
	var img: Image = get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	img.linear_to_srgb()
	img.convert(Image.FORMAT_RGB8)
	img.save_png(_out.path_join(name + ".png"))
	print("R63R_SHOT %s" % name)


func _title() -> ShowcaseTitle:
	return get_tree().current_scene as ShowcaseTitle


func _process(_d: float) -> void:
	_t += 1
	match _phase:
		0:
			if _t == 360:
				var t: ShowcaseTitle = _title()
				print("R63R_TITLE entries=%s" % (str(t.shown) if t != null else "?"))
				_shot("title_1x")
			elif _t == 362:
				var t2: ShowcaseTitle = _title()
				if t2 != null:
					t2.entry = t2.shown.find(ShowcaseTitle.R60_CREDITS)
			elif _t == 380:
				_shot("title_1x_grading_lit")
				R60Credits.then = func() -> void: pass
				get_tree().change_scene_to_file.call_deferred(R60Credits.SCENE)
				_phase = 1
				_t = 0
		1:
			if _t in CREDIT_SHOTS:
				_shot("credits_%04d" % _t)
			elif _t > CREDIT_SHOTS[CREDIT_SHOTS.size() - 1]:
				print("R63R_SHOTS DONE")
				get_tree().quit()
