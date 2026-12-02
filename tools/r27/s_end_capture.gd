extends Node
## Run 27 lane S: an ending's Seren beat as a 12 fps strip (every 5th tick), BEGIN's chain marked active so the ending builds her (EndingShot.seren_on).
## Saves NNNN.png from 12 frames before she first shows to the end of the shot; prints her longest held drawing.
##   python tools/godot_slot.py --timeout 290 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r27/s_end_capture.tscn -- --arg=killed|spared --out=<abs dir>

var out: String = ""
var arg: String = "killed"


func _ready() -> void:
	Loadout.persist = false
	Loadout.save_path = ""
	F2Tunables.persist = false
	SkillNodes.persist = false
	Beats.persist = false
	Chain.chain_path = "user://tests/r27_s_end_capture_chain.cfg"
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--arg="):
			arg = a.substr(6)
	DirAccess.make_dir_recursive_absolute(out)
	EndingShot.test_hit_ticks = 60
	Chain.active = true  # the chain's ending: Seren is in it
	Showcase.scene_handler = func(_p: String) -> void: pass
	Chain.scene_handler = func(_p: String) -> void: pass
	await get_tree().physics_frame
	EndingShot.auto_choice = StringName(arg)
	var s: EndingShot = EndingShot.play(get_tree())
	var fin: Array[bool] = [false]
	s.finished.connect(func() -> void: fin[0] = true)
	var buf: Array[Image] = []
	var saved: int = 0
	var started: bool = false
	var n: int = 0
	var last_k: String = ""
	var held: int = 0
	var worst: int = 0
	var worst_at: String = ""
	while not fin[0] and n < 5000 and is_instance_valid(s):
		await RenderingServer.frame_post_draw
		if not is_instance_valid(s):
			break
		var sv: Node2D = s.seren
		var vis: bool = sv != null and is_instance_valid(sv) and sv.visible
		if vis and sv is StoryNpc:
			var k: String = "%s:%d" % [(sv as StoryNpc).clip, (sv as StoryNpc).frame_index()]
			held = held + 1 if k == last_k else 1
			last_k = k
			if held > worst:
				worst = held
				worst_at = k
		if n % 5 == 0:
			var img: Image = get_viewport().get_texture().get_image()
			img.convert(Image.FORMAT_RGBA8)
			img.linear_to_srgb()
			if vis or started:
				if not started:
					started = true
					for b: Image in buf:
						b.save_png(out.path_join("%04d.png" % saved))
						saved += 1
				img.save_png(out.path_join("%04d.png" % saved))
				saved += 1
			else:
				buf.append(img)
				if buf.size() > 12:
					buf.pop_front()
		n += 1
		await get_tree().physics_frame
	print("R27 S END %s: %d ticks, %d frames saved, Seren's longest hold %d ticks (%s)" % [arg, n, saved, worst, worst_at])
	Chain.active = false
	get_tree().quit(0)
