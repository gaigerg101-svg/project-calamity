extends Node
## Run 22 lane C (D4): each enemy type's attack with its nature touch, in the yard: the enemy begins its first attack, a frame is taken a few ticks
## after the strike starts; one crop (160 x 100 round the enemy) per type into --out=<dir>/<id>_<k>.png (k = the ticks after the strike).
##   python tools/godot_slot.py --timeout 200 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r22/c_fx_still.tscn -- --out=<dir> [--only=ox_carrier]

const ROOM: String = "res://rooms/trials/trials_room.tscn"
const IDS: Array[StringName] = [&"ichor_thrall", &"thrall_lancer", &"bloat_hound", &"hollow_acolyte", &"gilt_duelist", &"warded_pilgrim", &"gullet_miner",
	&"lens_warden", &"mote_moth", &"ox_carrier"]
const AFTER: Array[int] = [4, 14]


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	SkillNodes.persist = false
	Beats.persist = false
	HeroHud.card_seen = true
	var out: String = "user://c_fx"
	var only: String = ""
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--only="):
			only = a.substr(7)
	DirAccess.make_dir_recursive_absolute(out)
	await get_tree().process_frame
	Trials.room_index = 0
	var r: TrialsRoom = (load(ROOM) as PackedScene).instantiate() as TrialsRoom
	r.name = "World"
	get_tree().root.add_child(r)
	get_tree().current_scene = r
	r.wave = 99
	await _phys(2)
	r.hero.invulnerable = true
	for id: StringName in IDS:
		if only != "" and String(id) != only:
			continue
		r.hero.global_position = Vector2(560.0, 320.0)
		r.cam.reset()
		var e: IchorEnemy = r.spawn(id, 640.0 if id != &"mote_moth" else 600.0)
		if e == null:
			continue
		e.facing = -1
		await _phys(40)  # spawn state done
		e.hero = r.hero
		var aid: StringName = StringName(String((e.data.get("attacks", {}) as Dictionary).keys()[0]))
		e.cooldown_f = 0
		e.begin_attack(aid)
		var guard: int = 0
		while e.state != &"attack" and guard < 200:
			r.hero.global_position = Vector2(560.0, 320.0)
			await _phys(1)
			guard += 1
		var done: int = 0
		for k: int in AFTER:
			await _phys(k - done)
			done = k
			await RenderingServer.frame_post_draw
			var img: Image = get_viewport().get_texture().get_image()
			img.convert(Image.FORMAT_RGBA8)
			img.linear_to_srgb()
			var c: Vector2i = Vector2i(int(e.global_position.x - r.cam.get_screen_center_position().x + 320.0), int(e.global_position.y - 40.0 - r.cam.get_screen_center_position().y + 180.0))
			var box: Rect2i = Rect2i(c - Vector2i(80, 50), Vector2i(160, 100)).intersection(Rect2i(0, 0, 640, 360))
			img.get_region(box).save_png("%s/%s_%d.png" % [out, id, k])
		print("R22C FXSTILL ", id, " attack ", aid, " guard ", guard)
		if is_instance_valid(e):
			e.die()
		await _phys(60)
	get_tree().quit()


func _phys(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame
