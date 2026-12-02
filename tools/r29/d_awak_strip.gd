extends Node
## Run 29 lane D: a 12 fps strip of the new awakening alone (F2 STORY > R29 AWAKENING on, the R28 route), no walk, no fight.
## usage (through godot_slot): --path . --resolution 640x360 --windowed --fixed-fps 60 res://tools/r29/d_awak_strip.tscn -- --out=<dir> [--class=magic]
## Writes <dir>/NNNN.png every 5 ticks and a beats line; quits when the scene leaves (or at 2400 ticks).

var out: String = ""
var room: Node = null
var t: int = 0
var n: int = 0
var ended: bool = false
var _frames: Array = []


func _ready() -> void:
	var cls: StringName = &"sword"
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
		elif a.begins_with("--class="):
			cls = StringName(a.trim_prefix("--class="))
	DirAccess.make_dir_recursive_absolute(out)
	Story.headless_on = true
	Story.register_f2()
	F2Tunables.set_value(Story.F2_AWAKE29, true)
	Story.active = true
	Story.bot_class = cls
	Story.drop_at = Vector2(300.0, 110.0)
	Story.drop_v = Vector2(0.0, 60.0)
	Story.scene_handler = func(p: String) -> void: print("STRIP next -> ", p)
	room = (load("res://rooms/story/awakening29.tscn") as PackedScene).instantiate()
	add_child(room)


func _physics_process(_d: float) -> void:
	t += 1
	if t % 5 == 0 and not ended:
		var img: Image = get_viewport().get_texture().get_image()
		img.convert(Image.FORMAT_RGBA8)
		img.linear_to_srgb()  # the 2D buffer is linear (as the walkthrough does)
		img.convert(Image.FORMAT_RGB8)
		img.save_png(out.path_join("%04d.png" % n))
		var rects: Array = []
		var d: Node2D = room.get(&"desire") as Node2D if room != null and is_instance_valid(room) else null
		if d != null and d.visible:  # GG decision 1: Desire's antique brass is legal (tools/r26/detect.py brass_ok_rects)
			rects.append([int(d.global_position.x), int(d.global_position.y), 128, 128])
		_frames.append({"file": "%04d.png" % n, "room": "awakening29", "floor_y": 360, "cam_top": 0, "stop": "seq", "brass_ok_rects": rects})
		n += 1
	if not ended and room != null and is_instance_valid(room) and bool(room.get(&"done")):
		ended = true
		print("STRIP beats ", room.get(&"beats"))
		var fj: FileAccess = FileAccess.open(out.path_join("frames.json"), FileAccess.WRITE)
		fj.store_string(JSON.stringify({"frames": _frames}))
		fj.close()
		get_tree().create_timer(0.8).timeout.connect(func() -> void: get_tree().quit())
	if t > 2400 and not ended:
		ended = true
		print("STRIP timeout beats ", room.get(&"beats") if room != null else [])
		get_tree().quit()
