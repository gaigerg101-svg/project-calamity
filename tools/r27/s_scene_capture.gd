extends Node
## Run 27 lane S: one story scene (T's rooms/story/<name>.tscn) on its own, every --every ticks saved (NNNN.png) for --max_f ticks; prints the
## story people's longest held drawing (StoryNpc) and the closest x distance between a person and the hero.
##   python tools/godot_slot.py --timeout 290 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r27/s_scene_capture.tscn -- --scene=home --out=<abs dir> [--every=5] [--max_f=2400]

var out: String = ""
var scene: String = "home"
var every: int = 5
var max_f: int = 2400


func _ready() -> void:
	Loadout.persist = false
	Loadout.save_path = ""
	F2Tunables.persist = false
	SkillNodes.persist = false
	Beats.persist = false
	Chain.chain_path = "user://tests/r27_s_scene_capture_chain.cfg"
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--scene="):
			scene = a.substr(8)
		elif a.begins_with("--every="):
			every = int(a.substr(8))
		elif a.begins_with("--max_f="):
			max_f = int(a.substr(8))
	DirAccess.make_dir_recursive_absolute(out)
	await get_tree().process_frame
	var r: Node = (load("res://rooms/story/%s.tscn" % scene) as PackedScene).instantiate()
	get_tree().root.add_child(r)
	get_tree().current_scene = r
	var held: Dictionary = {}
	var last: Dictionary = {}
	var worst: Dictionary = {}
	var closest: float = 9999.0
	var saved: int = 0
	for f: int in max_f:
		await get_tree().physics_frame
		if not is_instance_valid(r) or not r.is_inside_tree():
			break
		var hero: Node2D = r.get(&"hero") as Node2D
		for n: Node in r.get_children():
			if n is StoryNpc and (n as StoryNpc).visible:
				var s: StoryNpc = n as StoryNpc
				var k: String = "%s:%d" % [s.clip, s.frame_index()]
				held[s.name] = int(held.get(s.name, 0)) + 1 if last.get(s.name, "") == k else 1
				last[s.name] = k
				if int(held[s.name]) > int((worst.get(s.name, [0, ""]) as Array)[0]):
					worst[s.name] = [held[s.name], k]
				if hero != null and s.name == "Seren":
					closest = minf(closest, absf(s.global_position.x - hero.global_position.x))
		if f % every == 0:
			await RenderingServer.frame_post_draw
			var img: Image = get_viewport().get_texture().get_image()
			img.convert(Image.FORMAT_RGBA8)
			img.linear_to_srgb()
			img.save_png(out.path_join("%04d.png" % saved))
			saved += 1
	print("R27 S SCENE %s: %d frames, longest holds %s, Seren-hero closest %.0f px" % [scene, saved, worst, closest])
	get_tree().quit(0)
