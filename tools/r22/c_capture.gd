extends Node
## Run 22 lane C: one still of a Trials room with the hero and a few enemies staged (the look of the floor, the platforms, the doors). Lean: PNGs only.
##   python tools/godot_slot.py --timeout 120 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r22/c_capture.tscn -- --room=0 --x=300 --out=<png>
##   [--y=<hero feet y>] [--spawn=ichor_thrall:120,bloat_hound:180] (x offsets from the hero) [--wait=40] [--open=1] (the way on lit)

const ROOM: String = "res://rooms/trials/trials_room.tscn"
const LANDING: String = "res://rooms/showcase/landing.tscn"


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	SkillNodes.persist = false
	Beats.persist = false
	HeroHud.card_seen = true
	var out: String = "user://c_capture.png"
	var hx: float = 300.0
	var hy: float = 0.0
	var room_i: int = 0
	var spawn: String = ""
	var wait_f: int = 40
	var open: bool = false
	var landing: bool = false
	var f2: Array[String] = []
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--x="):
			hx = float(a.substr(4))
		elif a.begins_with("--y="):
			hy = float(a.substr(4))
		elif a.begins_with("--room="):
			room_i = int(a.substr(7))
		elif a.begins_with("--spawn="):
			spawn = a.substr(8)
		elif a.begins_with("--wait="):
			wait_f = int(a.substr(7))
		elif a.begins_with("--open="):
			open = a.substr(7) == "1"
		elif a == "--landing":
			landing = true
		elif a == "--chain":  # Run 24 C: the room index is the chain's (the chain_only rooms too); the checkpoint to a test path
			Trials.active = true
			Trials.chain = true
			Chain.chain_path = "user://tests/c_capture_chain.cfg"
			Chain.scene_handler = func(_p: String) -> void: pass
			Trials.scene_handler = func(_p: String) -> void: pass
		elif a.begins_with("--f2="):
			f2.append(a.substr(5))
	await get_tree().process_frame
	Trials.room_index = room_i
	for kv: String in f2:
		var pp: PackedStringArray = kv.split("=", false, 1)
		if pp.size() == 2:
			F2Tunables.set_value(StringName(pp[0]), pp[1] == "true" or pp[1] == "on")
	var r: Node2D = (load(LANDING if landing else ROOM) as PackedScene).instantiate() as Node2D
	r.name = "World"
	get_tree().root.add_child(r)
	get_tree().current_scene = r
	r.set(&"wave", 99)
	if landing:
		r.set(&"lancer_met", true)
	await _phys(2)
	var hero: Hero = r.get(&"hero") as Hero
	hero.global_position = Vector2(hx, hy if hy > 0.0 else 320.0)
	hero.invulnerable = true
	(r.get(&"cam") as PixelCamera).reset()
	if spawn != "":
		for tok: String in spawn.split(",", false):
			var p: PackedStringArray = tok.split(":", false)
			if p.size() == 2:
				if p[0] == "mote_swarm":
					r.call(&"spawn_swarm", hx + float(p[1]))
				else:
					r.call(&"spawn", StringName(p[0]), hx + float(p[1]))
	if open:
		r.set(&"exit_open", true)
	await _phys(wait_f)
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	img.linear_to_srgb()
	img.save_png(out)
	print("R22C CAPTURE ", out)
	get_tree().quit()


func _phys(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame
