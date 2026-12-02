extends Node
## Run 57 S: the road's far end as the game draws it, with nobody on it (the far bank's context image and its before / after look).
##   python tools/godot_slot.py --timeout 120 -- --path . res://tools/r57s/road_shot.tscn -- --out=<dir> [--nofall=1] [--hide=1] [--cam_x=<centre>]
## Loads rooms/story/road.tscn (Story active, the bot walk off: nobody moves), holds the camera at its last screen (or --cam_x), hides the hero
## and Seren with --hide=1, waits 40 ticks (the swaps and the layers settle), saves <out>/road_<cam_x>_<on|off>.png at 1x, then quits.

var _room: Node = null
var _f: int = 0
var _out: String = "user://road_shot"
var _cam_x: float = -1.0
var _hide: bool = true
var _tag: String = "off"


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		elif a.begins_with("--cam_x="):
			_cam_x = float(a.trim_prefix("--cam_x="))
		elif a == "--hide=0":
			_hide = false
		elif a == "--nofall=1":
			_tag = "on"
	F2Tunables.persist = false
	F2Tunables.set_value(R57Scope.ROW_NO_FALL, _tag == "on")
	Story.active = true
	Story.awake = true
	Story.bot_walk = false
	_room = (load("res://rooms/story/road.tscn") as PackedScene).instantiate()
	add_child(_room)


func _physics_process(_d: float) -> void:
	_f += 1
	var hero: Node2D = _room.get(&"hero") as Node2D
	var seren: Node2D = _room.get(&"seren") as Node2D
	var cam: Camera2D = _room.get(&"cam") as Camera2D
	_room.set(&"done", true)  # the road's own tick stops here (no camera follow, no break)
	if _hide:
		for n: Node2D in [hero, seren]:
			if n != null:
				n.visible = false
				n.global_position = Vector2(100.0, -4000.0)  # off the world (his drawing re-shows itself)
				if n is CharacterBody2D:
					(n as CharacterBody2D).velocity = Vector2.ZERO
	if cam != null:
		var rw: float = float(_room.get(&"room_w"))
		var x: float = _cam_x if _cam_x > 0.0 else rw - 320.0
		cam.global_position = Vector2(roundf(x), roundf(float(_room.call(&"_cam_y_at", x + 200.0))))
	if _f == 40:
		DirAccess.make_dir_recursive_absolute(_out)
		var img: Image = get_viewport().get_texture().get_image()
		img.convert(Image.FORMAT_RGBA8)
		img.linear_to_srgb()
		img.convert(Image.FORMAT_RGB8)
		var p: String = _out.path_join("road_%d_%s.png" % [int(_cam_x if _cam_x > 0.0 else -1.0), _tag])
		img.save_png(p)
		print("ROAD_SHOT ", p, " cam ", cam.global_position if cam != null else Vector2.ZERO)
		get_tree().quit(0)
