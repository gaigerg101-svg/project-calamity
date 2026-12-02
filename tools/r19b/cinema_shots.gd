extends Node
## Run 19 lane B: a drawn cutscene (game/story/*_shot.gd) on its own, every `every`-th tick saved as a 640x360 frame (12 fps = every 5).
##   python tools/godot_slot.py --timeout 300 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r19b/cinema_shots.tscn -- --shot=ride --out=<abs dir> [--every=5] [--arg=kill]
## Never writes GG's files: every persist switch is off first.

var out: String = ""
var every: int = 5
var shot_name: String = "ride"
var arg: String = ""


func _ready() -> void:
	Loadout.persist = false
	Loadout.save_path = ""
	F2Tunables.persist = false
	SkillNodes.persist = false
	GrimoireHelp.persist = false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--every="):
			every = maxi(1, int(a.substr(8)))
		elif a.begins_with("--shot="):
			shot_name = a.substr(7)
		elif a.begins_with("--arg="):
			arg = a.substr(6)
		elif a.begins_with("--hit="):
			EndingShot.test_hit_ticks = int(a.substr(6))
	DirAccess.make_dir_recursive_absolute(out)
	var bg: ColorRect = ColorRect.new()
	bg.color = Color("ff00ff")  # anything magenta in a frame is a hole in the shot
	bg.size = Vector2(640, 360)
	add_child(bg)
	await get_tree().physics_frame
	var s: CinemaShot = null
	if shot_name == "hand_catch":  # the opening's catch close-up (a CanvasLayer of its own): frames until it frees itself
		var hc: HandCatchShot = HandCatchShot.show_shot(get_tree(), &"hand_catch", 132)
		var k: int = 0
		while is_instance_valid(hc) and k < 600:
			await RenderingServer.frame_post_draw
			if k % every == 0:
				var im: Image = get_viewport().get_texture().get_image()
				im.convert(Image.FORMAT_RGBA8)
				im.linear_to_srgb()
				im.save_png(out.path_join("c_%04d.png" % k))
			k += 1
			await get_tree().physics_frame
		print("cinema_shots: hand_catch ended after %d ticks" % k)
		get_tree().quit(0)
		return
	match shot_name:
		"ride":
			s = RideShot.play(get_tree())
		"ending":
			EndingShot.auto_choice = StringName(arg if arg != "" else "killed")
			s = EndingShot.play(get_tree())
		_:
			if ClassDB.class_exists(shot_name):
				pass
			var scr: Script = load("res://game/story/%s_shot.gd" % shot_name) as Script
			s = scr.new() as CinemaShot
			s.id = StringName(shot_name)
			if arg != "":
				s.set_meta(&"arg", arg)
			get_tree().root.add_child(s)
	var fin: Array[bool] = [false]
	var cuts: Array = []
	var holds: Dictionary = {}
	s.finished.connect(func() -> void:
		fin[0] = true
		cuts.append_array(s.cut_ticks)
		if s.get(&"holds") != null:
			holds.merge(s.get(&"holds") as Dictionary))
	var n: int = 0
	while not fin[0] and n < 4000:
		await RenderingServer.frame_post_draw
		if n % every == 0:
			var img: Image = get_viewport().get_texture().get_image()
			img.convert(Image.FORMAT_RGBA8)
			img.linear_to_srgb()  # the 2D buffer is linear (HDR 2D): what is on screen
			img.save_png(out.path_join("c_%04d.png" % n))
		if n % 30 == 0 and OS.get_environment("R19B_DEBUG") != "":
			print("DEBUG n ", n, " t ", s.t, " shot ", s.shot, " smash ", s.smash, " scale ", s.frame.scale, " back mat ", s.back.material != null)
		n += 1
		await get_tree().physics_frame
	print("cinema_shots: %s ended after %d ticks, cuts %s" % [shot_name, n, cuts])
	if not holds.is_empty():
		var worst: String = ""
		var w: int = 0
		var h: Dictionary = holds
		for k: Variant in h.keys():
			if int(h[k]) > w:
				w = int(h[k])
				worst = String(k)
		print("cinema_shots: longest hold %s %d ticks" % [worst, w])
	get_tree().quit(0)
