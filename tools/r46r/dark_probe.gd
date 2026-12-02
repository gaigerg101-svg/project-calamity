extends Node
## Run 46 lane R: why F's fight runner shows the shaft near-black: the runner's way in (add_child, then current_scene, then Beats.skip()), windowed;
## prints the LightRig's ambient and the entrance's log each 20 ticks for 120 ticks.
##   python tools/godot_slot.py --timeout 60 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r46r/dark_probe.tscn

var _r: Node2D = null
var _t: int = 0


func _ready() -> void:
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	Beats.persist = false
	await get_tree().process_frame
	if "--clear=1" in OS.get_cmdline_user_args():
		F2Tunables.clear_for_test()  # as F's runner does
	Arena46.fresh_visit()
	_r = (load(Arena46.SCENE) as PackedScene).instantiate() as Node2D
	_r.name = "World"
	get_tree().root.add_child(_r)
	get_tree().current_scene = _r
	if Beats.is_playing():
		Beats.skip()


func _physics_process(_d: float) -> void:
	if _r == null:
		return
	_t += 1
	if _t % 20 == 0:
		var rig: LightRig = null
		for c: Node in _r.get_children():
			if c is LightRig:
				rig = c as LightRig
		var e: Variant = _r.get(&"entrance")
		print("DARK t=%d ambient=%s canvas=%s entrance_log=%s dimmed=%s reveal=%s" % [_t, str(rig.ambient) if rig else "-", str(rig.room_ambient()) if rig else "-", str((e as Entrance46).log) if e is Entrance46 else "-", str((e as Entrance46).get(&"_dimmed")) if e is Entrance46 else "-", str((e as Entrance46).get(&"_reveal_i")) if e is Entrance46 else "-"])
	if _t == 100:
		await RenderingServer.frame_post_draw
		var img: Image = get_viewport().get_texture().get_image()
		ColliderDump.to_srgb8(img)
		var sum: float = 0.0
		for y: int in range(40, 360, 4):
			for x: int in range(0, 640, 4):
				sum += img.get_pixel(x, y).get_luminance()
		print("DARK mean luma %.1f" % (sum / float(80 * 160) * 255.0))
		for a: String in OS.get_cmdline_user_args():
			if a.begins_with("--out="):
				img.save_png(a.substr(6))
	if _t >= 120:
		get_tree().quit(0)
