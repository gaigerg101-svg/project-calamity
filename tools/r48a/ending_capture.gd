extends Node
## Run 48 lane A: the lying breath in a REAL ending run (the lead's report): --jump=fall_end = the Fall (checkpoint 3) and the moment he reaches it
## (FinaleRoom._begin_freeze: the ride, the Bottom, the choice: the drawn ending as played); any other --jump=<id> is a JUMP TO beat (its tape skips the
## drawn ending). Every tick of the choice shot (EndingShot shot 2) is saved at 1x.
##   python tools/godot_slot.py --timeout 240 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r48a/ending_capture.tscn -- --out=<abs dir> --jump=ending_spare --ticks=132 --f2.r48_lying_breath=on
## Prints the drawing index (d_i) of every saved tick. Persist switches off first (godot_slot gives the run its own user://).

var out: String = ""
var jump: String = "ending_spare"
var ticks: int = 132


func _ready() -> void:
	if not has_meta(&"driver"):
		Loadout.persist = false
		Loadout.save_path = ""
		F2Tunables.persist = false
		SkillNodes.persist = false
		GrimoireHelp.persist = false
		var drv: Node = (load("res://tools/r48a/ending_capture.gd") as Script).new() as Node
		drv.set_meta(&"driver", true)
		drv.name = "EndingCaptureDriver"
		drv.process_mode = Node.PROCESS_MODE_ALWAYS
		get_tree().root.add_child.call_deferred(drv)  # outlives the scene change the jump makes
		return
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--jump="):
			jump = a.substr(7)
		elif a.begins_with("--ticks="):
			ticks = maxi(1, int(a.substr(8)))
	DirAccess.make_dir_recursive_absolute(out)
	await get_tree().physics_frame
	if jump == "fall_end":
		# the finale's own flow, no tape (a JUMP TO ending plays a Bridge tape, and with a tape playing the finale skips the drawn ending:
		# finale.gd `_cinema_ending = EndingShot.on() and not Bridge.playing`): the Fall (JUMP TO DESIRE: THE FALL = checkpoint 3), then the
		# moment he reaches it (_begin_freeze): the ride, the Bottom and the choice, as in play
		FinaleRoom.jump_to(get_tree(), 3)
		var w: int = 0
		while not (get_tree().current_scene is FinaleRoom) and w < 600:
			await get_tree().physics_frame
			w += 1
		for i: int in 90:
			await get_tree().physics_frame
		print("ending_capture: row r48_lying_breath = ", EndingShot.lying_breath_on(), ", the Fall after ", w, " ticks, Bridge playing ", Bridge.playing)
		get_tree().current_scene.call(&"_begin_freeze")
	else:
		print("ending_capture: row r48_lying_breath = ", EndingShot.lying_breath_on(), ", jump ", jump, " -> ", JumpTo.go(get_tree(), jump))
	var s: EndingShot = null
	var n: int = 0
	while s == null and n < 60 * 120:
		await get_tree().physics_frame
		n += 1
		for c: Node in get_tree().root.get_children():
			if c is EndingShot:
				s = c as EndingShot
	if s == null:
		print("ending_capture: no EndingShot after %d ticks" % n)
		get_tree().quit(1)
		return
	print("ending_capture: the ending began after %d ticks" % n)
	var got: int = 0
	var line: PackedStringArray = PackedStringArray()
	var k: int = 0
	while got < ticks and k < 60 * 90:
		await RenderingServer.frame_post_draw
		s = null  # the finale may warm one EndingShot up held (drawn behind the world) and play another: take the one in its choice shot
		for c: Node in get_tree().root.get_children():
			if c is EndingShot and not (c as EndingShot).held and (c as EndingShot).shot == 2:
				s = c as EndingShot
		if s != null:
			var img: Image = get_viewport().get_texture().get_image()
			img.convert(Image.FORMAT_RGBA8)
			img.linear_to_srgb()
			img.save_png(out.path_join("c_%04d.png" % got))
			line.append(str(s.d_i))
			got += 1
		k += 1
		await get_tree().physics_frame
	print("ending_capture: d_i ", ",".join(line))
	get_tree().quit(0)
