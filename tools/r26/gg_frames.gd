extends Node
## Run 26 (the lead): the GG frames. Every Trials chain room IN GAME, windowed at the native 640x360, lights and props ON, OPEN DOORS on (the
## room as GG sees it after a fight: no enemies, door open, shrine lit), the hero standing at four fixed camera stops (left, middle, right, the
## door), plus the moments: the Yard's shrine moment (the grapple's weapon moment over the shrine prompt), the Chapel's pickup moment (the
## Anchor Greaves at its altar), and the hero beside a light (the Loft's lantern, the Chapel's candle stand). No fight frames (not deterministic).
## Run it through tools/r26/gg_frames.py (it upscales the sheets and writes the frame index); the raw call:
##   python tools/godot_slot.py --timeout 280 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r26/gg_frames.tscn -- --out=<abs dir> [--rooms=yard,chapel] [--f2.<row>=0|1 ...]
## Writes <out>/<room>_<stop>.png (640x360) and <out>/frames.json (per frame: the room, the stop, the camera's left/top in room px).

const ROOM: String = "res://rooms/trials/trials_room.tscn"
const STOPS: Array[String] = ["left", "middle", "right", "door"]
const SETTLE_F: int = 30
const TITLE_F: int = 240

var out: String = ""
var only: Array[String] = []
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
	Chain.chain_path = "user://tests/r26_gg_frames_chain.cfg"
	Chain.scene_handler = func(_p: String) -> void: pass
	Trials.scene_handler = func(_p: String) -> void: pass
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--rooms="):
			only.assign(a.substr(8).split(",", false))
		elif a.begins_with("--f2."):
			var kv: PackedStringArray = a.substr(5).split("=")
			if kv.size() == 2:
				f2_over[StringName(kv[0])] = kv[1] == "1"
	if out == "":
		push_error("gg_frames: --out=<dir> is required")
		get_tree().quit(2)
		return
	DirAccess.make_dir_recursive_absolute(out)
	await get_tree().process_frame
	TrialsRoom.register_f2()
	RoomLights.register_f2()
	CheatsPage.register_f2()
	F2Tunables.set_value(TrialsRoom.PROPS_ROW, true)
	F2Tunables.set_value(RoomLights.ROW, true)
	F2Tunables.set_value(CheatsPage.GOD, true)
	F2Tunables.set_value(CheatsPage.OPEN_DOORS, true)
	for k: StringName in f2_over:
		F2Tunables.set_value(k, bool(f2_over[k]))
	if not f2_over.has(TrialsRoom.POLISH_ROW):  # Run 26: the detectors read the manifest the room really used (POLISH is ON by default)
		f2_over[TrialsRoom.POLISH_ROW] = F2Tunables.get_b(TrialsRoom.POLISH_ROW, true)
	Trials.active = true
	Trials.chain = true
	for k: int in Trials.room_count():
		var id: String = String(Trials.room(k).get("id", ""))
		if not only.is_empty() and not only.has(id):
			continue
		await _room(k, id)
	var f: FileAccess = FileAccess.open(out.path_join("frames.json"), FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"frames": index, "f2": f2_over.keys().map(func(x: StringName) -> String: return "%s=%s" % [x, f2_over[x]])}, " "))
		f.close()
	print("R26 GGFRAMES DONE %d" % index.size())
	get_tree().quit(0)


func _room(k: int, id: String) -> void:
	Trials.room_index = k
	var r: TrialsRoom = (load(ROOM) as PackedScene).instantiate() as TrialsRoom
	r.name = "World"
	get_tree().root.add_child(r)
	get_tree().current_scene = r
	r.hero.invulnerable = true
	await _phys(4)
	r.call(&"_open_doors")
	for e: Node in get_tree().get_nodes_in_group(&"enemies"):
		e.queue_free()
	var w: float = r.room_w
	var rd: Dictionary = Trials.room(k)
	var door_x: float = float(rd.get("exit_x", w - 48.0)) - 100.0  # clear of the exit's transition
	var span: float = maxf(0.0, w - 640.0)
	var xs: Array[float] = [320.0, 320.0 + span / 3.0, 320.0 + span * 2.0 / 3.0, door_x]  # the camera's left at 0, 1/3, 2/3, the end
	await _phys(TITLE_F)  # the room's entry title has gone (GG's screenshots show the top bar only)
	for i: int in STOPS.size():
		await _stand(r, xs[i])
		await _shot(r, id, STOPS[i])
	if id == "yard" and rd.has("shrine_x"):
		await _stand(r, float(rd["shrine_x"]) - 6.0)
		await _shot(r, id, "shrine_prompt")
		var wm: WeaponMoment = r.hero.get_node_or_null("WeaponMoment") as WeaponMoment
		if wm != null and wm.play(&"grapple"):
			await _ticks_then_shot(r, id, "shrine_moment_a", 30)
			await _ticks_then_shot(r, id, "shrine_moment_b", 60)
			await _phys(WeaponMoment.MAX_F)
	if id == "chapel":
		await _stand(r, float(rd.get("reward_x", w - 180.0)) - 30.0)
		BigMoment.reward(r.hero, &"anchor_greaves", &"worn", r.hero.global_position + Vector2(36.0, -30.0))
		await _ticks_then_shot(r, id, "pickup_a", 30)
		await _ticks_then_shot(r, id, "pickup_b", 60)
		await _phys(BigMoment.MAX_F)
		await _stand(r, _light_x(id, w))
		await _shot(r, id, "light")
	if id == "loft":
		await _stand(r, _light_x(id, w))
		await _shot(r, id, "light")
	print("R26 GGFRAMES ROOM ", id)
	r.get_parent().remove_child(r)
	r.free()
	await _phys(2)


## The hero beside the room's first light source in its props manifest (+18 px to its right).
func _light_x(id: String, w: float) -> float:
	var f: FileAccess = FileAccess.open(TrialsRoom.props_path(id), FileAccess.READ)
	if f != null:
		var d: Variant = JSON.parse_string(f.get_as_text())
		if d is Dictionary:
			for it: Variant in (d as Dictionary).get("items", []) as Array:
				var item: Dictionary = it as Dictionary
				if String(item.get("rule", "")) in ["lantern", "candle_stand"]:
					var rc: Array = item.get("rect", [0, 0, 0, 0]) as Array
					return float(rc[0]) + float(rc[2]) + 18.0
	return w * 0.5


func _stand(r: TrialsRoom, x: float) -> void:
	r.hero.global_position = Vector2(clampf(x, 24.0, r.room_w - 24.0), float(r.floor_y))
	r.hero.velocity = Vector2.ZERO
	r.cam.reset()
	await _phys(SETTLE_F)


func _ticks_then_shot(r: TrialsRoom, id: String, stop: String, at_f: int) -> void:
	await _phys(at_f)
	await _shot(r, id, stop)


func _shot(r: TrialsRoom, id: String, stop: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	img.linear_to_srgb()
	var name: String = "%s_%s.png" % [id, stop]
	img.save_png(out.path_join(name))
	var ct: Transform2D = get_viewport().get_canvas_transform()
	var tl: Vector2 = ct.affine_inverse() * Vector2.ZERO
	var hs: Vector2 = ct * r.hero.global_position
	index.append({"file": name, "room": id, "stop": stop, "cam_left": roundi(tl.x), "cam_top": roundi(tl.y),
		"hero_screen": [roundi(hs.x), roundi(hs.y)], "room_w": int(r.room_w), "floor_y": int(r.floor_y)})


func _phys(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame
