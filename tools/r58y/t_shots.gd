extends Node
## Run 58 lane Y: lane T's REAL tutorial scene (rooms/story/tutorial58/) filmed IN GAME at 1x, one still per room as he enters it (T's own
## JUMP TO a lesson: set_jump_lesson), with lane Y's art ON (R58TutorialArt.dress, called by T's scene) or OFF (--art=0: T's grey only).
## Loaded by path at run time (T's files exist only where T's branch is merged). Raw call (windowed: the viewport is read back):
##   python tools/godot_slot.py --timeout 300 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r58y/t_shots.tscn
##     -- --out=<abs dir> [--rooms=0-14] [--art=1] [--settle=40]
## Writes <out>/t_<NN>_<id>.png and prints "R58Y TSHOTS DONE <n>" plus each room's dress cost "R58Y ROOM <i> dress_us=<n>".

const SCENE: String = "res://rooms/story/tutorial58/tutorial58.tscn"
const T58_PATH: String = "res://rooms/story/tutorial58/tutorial58.gd"

var out: String = ""
var a0: int = 0
var a1: int = 14
var settle: int = 40
var art_on: bool = true


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	F2Tunables.persist = false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--rooms="):
			var r: PackedStringArray = a.substr(8).split("-")
			a0 = int(r[0])
			a1 = int(r[r.size() - 1])
		elif a.begins_with("--settle="):
			settle = int(a.substr(9))
		elif a.begins_with("--art="):
			art_on = a.substr(6) == "1"
	if out == "" or not ResourceLoader.exists(SCENE):
		push_error("t_shots: --out=<dir> and T's scene are required")
		get_tree().quit(2)
		return
	DirAccess.make_dir_recursive_absolute(out)
	await get_tree().process_frame
	F2Tunables.set_value(&"r58_tutorial", true)
	var t58: GDScript = load(T58_PATH) as GDScript
	var n: int = 0
	for i: int in range(a0, a1 + 1):
		Kit.reset_for_test()
		Kit.force_active = 1
		Kit.reset_story()
		t58.call(&"set_jump_lesson", i)
		var room: Node2D = (load(SCENE) as PackedScene).instantiate() as Node2D
		if not art_on:
			room.set_meta(&"r58y_no_art", true)
		get_tree().root.add_child(room)
		get_tree().current_scene = room
		for _f: int in settle:
			await get_tree().process_frame
		var art: Node = room.get_node_or_null(^"R58TutorialArt")
		if art != null:
			print("R58Y ROOM %d dress=%s" % [i, str(art.get(&"timing"))])
		var img: Image = get_viewport().get_texture().get_image()
		img.convert(Image.FORMAT_RGBA8)
		img.linear_to_srgb()
		img.convert(Image.FORMAT_RGB8)
		var rid: String = String(room.call(&"room_id", i)) if room.has_method(&"room_id") else str(i)
		img.save_png(out.path_join("t_%02d_%s.png" % [i, rid]))
		n += 1
		get_tree().root.remove_child(room)
		room.free()
		await get_tree().process_frame
	Kit.force_active = -1
	print("R58Y TSHOTS DONE %d" % n)
	get_tree().quit(0)
