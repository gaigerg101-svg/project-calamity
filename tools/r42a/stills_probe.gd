extends Node
## Run 42 A: 1x stills of any room scene (the Forest, the Snow, the Wasteland): the hero is put at each spot, the camera and the chunk stream warmed there, one 640 x 360 still after 70 ticks.
##   python tools/godot_slot.py --timeout 300 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r42a/stills_probe.tscn -- --out=<abs dir> --scene=res://rooms/forest/join_hall.tscn --at=x:y,x:y [--f2.<row>=on|off]
## (the stills are named at_<x>_<y>.png). Works with any room that has `hero`, `cam` and optionally `stream` (ForestRoom, SnowRoom, WastelandRoom).

var out: String = ""
var scene_path: String = ""
var spots: Array[Vector2] = []
var f2_set: Array = []
var kit: String = "weapon,parry,dash,double_jump,grapple"
var _room: Node = null
var _spot_i: int = 0
var _spot_f: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	SkillNodes.persist = false
	Beats.persist = false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--scene="):
			scene_path = a.substr(8)
		elif a.begins_with("--kit="):
			kit = a.substr(6)
		elif a.begins_with("--f2."):
			var kv: PackedStringArray = a.substr(5).split("=")
			f2_set.append([kv[0], kv[1] == "on"])
		elif a.begins_with("--at="):
			for s: String in a.substr(5).split(",", false):
				var p: PackedStringArray = s.split(":")
				spots.append(Vector2(float(p[0]), float(p[1])))
	if out != "":
		DirAccess.make_dir_recursive_absolute(out)
	await get_tree().process_frame
	HeroHud.card_seen = true
	Kit.force_active = 1
	Kit.reset_story()
	for k: String in kit.split(",", false):
		Kit.unlock(StringName(k))
	WastelandRoom.register_f2()
	for kv: Array in f2_set:
		F2Tunables.set_value(StringName(String(kv[0])), bool(kv[1]))
	var sc: Node = (load(scene_path) as PackedScene).instantiate()
	get_tree().root.add_child(sc)
	get_tree().current_scene = sc
	_room = sc


func _physics_process(_d: float) -> void:
	if _room == null or not is_instance_valid(_room):
		return
	var h: Hero = _room.get("hero") as Hero
	if h == null:
		return
	h.invulnerable = true
	if _spot_i >= spots.size():
		get_tree().quit(0)
		return
	_spot_f += 1
	h.global_position = spots[_spot_i]
	h.velocity = Vector2.ZERO
	var st: Variant = _room.get("stream")
	if _spot_f == 1:
		if st != null:
			(st as AreaStream).warm(spots[_spot_i].x)
			(st as AreaStream).step(spots[_spot_i].x)
		var cm: Variant = _room.get("cam")
		if cm != null:
			(cm as PixelCamera).reset()
	if _spot_f == 70:
		_shot("at_%d_%d" % [int(spots[_spot_i].x), int(spots[_spot_i].y)])
	elif _spot_f > 74:
		_spot_f = 0
		_spot_i += 1


func _shot(tag: String) -> void:
	if out == "":
		return
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	ColliderDump.to_srgb8(img)
	img.save_png(out.path_join("%s.png" % tag))
