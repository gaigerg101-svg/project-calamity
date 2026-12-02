extends Node
## Run 25 lane C: each chain room in game with F2 WORLD > R25 ROOM PROPS OFF (Run 24) and ON, the camera at the room's left, middle and right
## (no waves, the hero at the camera's centre): <out>/<room>_<off|on>_<k>.png (640 x 360).
##   python tools/godot_slot.py --timeout 200 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r25/c_room_stills.tscn -- --out=<dir>

const ROOM: String = "res://rooms/trials/trials_room.tscn"


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	SkillNodes.persist = false
	Beats.persist = false
	HeroHud.card_seen = true
	var out: String = "user://c_rooms"
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	DirAccess.make_dir_recursive_absolute(out)
	await get_tree().process_frame
	TrialsRoom.register_f2()
	Trials.active = true
	Trials.chain = true
	for k: int in Trials.room_count():
		var id: String = String(Trials.room(k).get("id", ""))
		for on: bool in [false, true]:
			F2Tunables.set_value(TrialsRoom.PROPS_ROW, on)
			Trials.room_index = k
			var r: TrialsRoom = (load(ROOM) as PackedScene).instantiate() as TrialsRoom
			r.name = "World"
			get_tree().root.add_child(r)
			get_tree().current_scene = r
			r.wave = 99
			r.hero.invulnerable = true
			await _phys(2)
			var w: float = r.room_w
			for i: int in 3:
				var x: float = [320.0, w * 0.5, w - 320.0][i]
				r.hero.global_position = Vector2(x, float(r.floor_y))
				r.cam.reset()
				await _phys(20)
				await RenderingServer.frame_post_draw
				var img: Image = get_viewport().get_texture().get_image()
				img.convert(Image.FORMAT_RGBA8)
				img.linear_to_srgb()
				img.save_png("%s/%s_%s_%d.png" % [out, id, "on" if on else "off", i])
			print("R25C ROOMSTILL ", id, " ", on)
			r.get_parent().remove_child(r)
			r.queue_free()
			await _phys(2)
	get_tree().quit()


func _phys(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame
