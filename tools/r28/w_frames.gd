extends Node
## Run 28 W: the Forest's judged frames, in game, windowed at the native 640x360 (the Run 26 gg_frames format): the hero standing at four
## camera stops (left, middle, right, door) plus the landing moment (he drops in at the LandSpot). Raw call:
##   python tools/godot_slot.py --timeout 200 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r28/w_frames.tscn -- --out=<abs dir> [--f2.<row>=0|1 ...]
## Writes <out>/forest_<stop>.png + <out>/frames.json; prints "R28W FRAMES DONE n".

const SCENE: String = "res://rooms/forest/forest.tscn"
const STOPS: Array[String] = ["left", "middle", "right", "door"]
const SETTLE_F: int = 40

var out: String = ""
var f2_over: Dictionary = {}
var index: Array[Dictionary] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	SkillNodes.persist = false
	Beats.persist = false
	HeroHud.card_seen = true
	ForestRoute.scene_handler = func(_p: String) -> void: pass
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--f2."):
			var kv: PackedStringArray = a.substr(5).split("=")
			if kv.size() == 2:
				f2_over[StringName(kv[0])] = kv[1] == "1"
	if out == "":
		push_error("w_frames: --out=<dir> is required")
		get_tree().quit(2)
		return
	DirAccess.make_dir_recursive_absolute(out)
	await get_tree().process_frame
	CheatsPage.register_f2()
	F2Tunables.set_value(CheatsPage.GOD, true)
	ForestRoom.register_f2()
	F2Tunables.set_value(ForestRoom.ART_ROW, not OS.get_cmdline_user_args().has("--greybox"))
	for k: StringName in f2_over:
		F2Tunables.set_value(k, bool(f2_over[k]))
	var r: ForestRoom = (load(SCENE) as PackedScene).instantiate() as ForestRoom
	r.name = "World"
	get_tree().root.add_child(r)
	get_tree().current_scene = r
	r.hero.invulnerable = true
	await _phys(14)
	await _shot(r, "land_a")
	await _phys(60)
	await _shot(r, "land_b")
	var w: float = r.room_w
	var span: float = maxf(0.0, w - 640.0)
	var xs: Array[float] = [200.0, 320.0 + span / 3.0, 320.0 + span * 2.0 / 3.0, w - 120.0]
	for i: int in STOPS.size():
		await _stand(r, xs[i])
		await _shot(r, STOPS[i])
	# Run 28 W: one still per screen (the brief's report wants a still per screen) and the climb's top
	for k: int in (r.rd.get("chunks", []) as Array).size():
		var cd: Dictionary = (r.rd["chunks"] as Array)[k] as Dictionary
		await _stand(r, (float(cd["x0"]) + float(cd["x1"])) * 0.5 - 60.0)
		await _shot(r, "s%d" % k)
	var climb: Array = r.rd.get("climb", []) as Array
	if not climb.is_empty():
		var top: Array = climb[climb.size() - 1] as Array
		r.hero.global_position = Vector2(float(top[0]), float(top[1]))
		r.hero.velocity = Vector2.ZERO
		for t: int in 120:
			r.stream.step(float(top[0]))
			if r.stream.pending.is_empty():
				break
			await get_tree().process_frame
		r.cam.reset()
		await _phys(SETTLE_F)
		await _shot(r, "climb_top")
	var f: FileAccess = FileAccess.open(out.path_join("frames.json"), FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"frames": index, "f2": f2_over.keys().map(func(x: StringName) -> String: return "%s=%s" % [x, f2_over[x]])}, " "))
		f.close()
	print("R28W FRAMES DONE %d" % index.size())
	get_tree().quit(0)


func _stand(r: ForestRoom, x: float) -> void:
	var fy: float = float(r.rd.get("floor_y", 320.0))
	r.hero.global_position = Vector2(clampf(x, 24.0, r.room_w - 40.0), fy)
	r.hero.velocity = Vector2.ZERO
	for t: int in 120:  # the stream brings the chunks round him in
		r.stream.step(x)
		if r.stream.pending.is_empty():
			break
		await get_tree().process_frame
	r.cam.reset()
	await _phys(SETTLE_F)
	if not OS.get_cmdline_user_args().has("--enemies"):  # the space as GG sees it after a fight (gg_frames' rule): no enemy tells in a judged still
		for e: Node in get_tree().get_nodes_in_group(&"enemies"):
			e.queue_free()
		await _phys(2)


func _shot(r: ForestRoom, stop: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	img.linear_to_srgb()
	var name: String = "forest_%s.png" % stop
	img.save_png(out.path_join(name))
	var ct: Transform2D = get_viewport().get_canvas_transform()
	var tl: Vector2 = ct.affine_inverse() * Vector2.ZERO
	var hs: Vector2 = ct * r.hero.global_position
	index.append({"file": name, "room": "forest", "stop": stop, "cam_left": roundi(tl.x), "cam_top": roundi(tl.y),
		"hero_screen": [roundi(hs.x), roundi(hs.y)], "room_w": int(r.room_w), "floor_y": int(r.rd.get("floor_y", 320))})


func _phys(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame
