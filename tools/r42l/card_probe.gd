extends Node
## Run 42 lane L: the Cairnspire card at 1x (stills at chosen frames). python tools/godot_slot.py --timeout 120 -- --path . --resolution 640x360 --windowed --audio-driver Dummy
##   res://tools/r42l/card_probe.tscn -- --out=<abs dir> --tag=before --at=20,60,100,140
var out: String = ""
var tag: String = "card"
var at: Array[int] = [20, 60, 100, 150]
var _f: int = 0
var _card: Node = null


func _ready() -> void:
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--tag="):
			tag = a.substr(6)
		elif a.begins_with("--at="):
			at.clear()
			for s: String in a.substr(5).split(",", false):
				at.append(int(s))
	DirAccess.make_dir_recursive_absolute(out)
	PlaceLights.register_f2()
	F2Tunables.set_value(PlaceLights.ROW, tag != "before")
	await get_tree().process_frame
	ForestRoute.scene_handler = func(_p: String) -> void: print("CARD LEFT")
	_card = (load("res://rooms/forest/cairnspire_card.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(_card)
	get_tree().current_scene = _card


func _physics_process(_d: float) -> void:
	if _card == null:
		return
	_f += 1
	if _f in at:
		await RenderingServer.frame_post_draw
		var img: Image = get_viewport().get_texture().get_image()
		ColliderDump.to_srgb8(img)
		img.save_png(out.path_join("%s_%03d.png" % [tag, _f]))
	if _f > at[at.size() - 1] + 4:
		get_tree().quit(0)
