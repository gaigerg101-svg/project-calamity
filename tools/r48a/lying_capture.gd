extends Node
## Run 48 lane A: the ending's choice at 1x, every tick, for the lying breath's strips (ON vs OFF beside each other).
##   python tools/godot_slot.py --timeout 200 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r48a/lying_capture.tscn -- --out=<abs dir> --ticks=132 --f2.r48_lying_breath=on|off
## Saves c_<s>.png (640x360, sRGB) for the choice shot's first `ticks` ticks and a log line per tick (s, d_i), then skips the rest and quits.
## Never writes GG's files: every persist switch is off first (godot_slot gives the run its own user://).

var out: String = ""
var ticks: int = 132


func _ready() -> void:
	Loadout.persist = false
	Loadout.save_path = ""
	F2Tunables.persist = false
	SkillNodes.persist = false
	GrimoireHelp.persist = false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--ticks="):
			ticks = maxi(1, int(a.substr(8)))
	DirAccess.make_dir_recursive_absolute(out)
	await get_tree().physics_frame
	print("lying_capture: row r48_lying_breath = ", EndingShot.lying_breath_on())
	var s: EndingShot = EndingShot.play(get_tree())
	var got: int = 0
	var n: int = 0
	var line: PackedStringArray = PackedStringArray()
	while got < ticks and n < 1200:
		await RenderingServer.frame_post_draw
		if s.shot == 2:
			var img: Image = get_viewport().get_texture().get_image()
			img.convert(Image.FORMAT_RGBA8)
			img.linear_to_srgb()  # the 2D buffer is linear (HDR 2D): what is on screen
			img.save_png(out.path_join("c_%04d.png" % got))
			line.append(str(s.d_i))
			got += 1
		n += 1
		await get_tree().physics_frame
	print("lying_capture: d_i ", ",".join(line))
	s.skip()
	get_tree().quit(0)
