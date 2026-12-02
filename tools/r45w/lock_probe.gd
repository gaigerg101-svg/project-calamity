extends Node
## Run 45 W: the arena lock probe. Loads the Deep Forest, stands the hero before the d0 arena's trigger, then walks him past it and takes a 1x still at each of `--shots=` ticks after the gate closes
## (and `--open_at=<tick>` a kill is faked: the gates open, stills go on).
##   python tools/godot_slot.py --timeout 200 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r45w/lock_probe.tscn -- --out=<abs dir> [--f2.r45w_locks=off] [--shots=0,6,12,18,24,32,48,80] [--scene=res://rooms/forest/deep.tscn] [--from=60:290] [--to=230:290]

var out: String = ""
var scene_path: String = "res://rooms/forest/deep.tscn"
var shots: Array[int] = [0, 6, 12, 18, 24, 32, 48, 80]
var from_at: Vector2 = Vector2(60.0, 290.0)
var to_at: Vector2 = Vector2(230.0, 290.0)
var open_at: int = -1
var f2_set: Array = []
var _room: Node = null
var _phase: int = 0  # 0 wait at start, 1 after the walk-in
var _t: int = 0
var _si: int = 0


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
		elif a.begins_with("--shots="):
			shots.clear()
			for s: String in a.substr(8).split(",", false):
				shots.append(int(s))
		elif a.begins_with("--from="):
			var p: PackedStringArray = a.substr(7).split(":")
			from_at = Vector2(float(p[0]), float(p[1]))
		elif a.begins_with("--to="):
			var p2: PackedStringArray = a.substr(5).split(":")
			to_at = Vector2(float(p2[0]), float(p2[1]))
		elif a.begins_with("--open_at="):
			open_at = int(a.substr(10))
		elif a.begins_with("--f2."):
			var kv: PackedStringArray = a.substr(5).split("=")
			f2_set.append([kv[0], kv[1] == "on"])
	if out != "":
		DirAccess.make_dir_recursive_absolute(out)
	await get_tree().process_frame
	HeroHud.card_seen = true
	Kit.force_active = 0
	for kv2: Array in f2_set:
		F2Tunables.set_value(StringName(String(kv2[0])), bool(kv2[1]))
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
	_t += 1
	if _phase == 0:
		h.global_position = from_at
		h.velocity = Vector2.ZERO
		if _t == 1:
			var st: Variant = _room.get("stream")
			if st != null:
				(st as AreaStream).warm(from_at.x)
				(st as AreaStream).step(from_at.x)
			var cm: Variant = _room.get("cam")
			if cm != null:
				(cm as PixelCamera).reset()
		if _t == 90:
			_shot("before")
			_phase = 1
			_t = 0
			h.global_position = to_at  # past the trigger: the entry gate closes behind him
		return
	if open_at >= 0 and _t == open_at:
		for n: Node in get_tree().get_nodes_in_group(&"root_gates"):
			(n as RootGate).open()
	h.global_position.x = to_at.x
	if _si < shots.size() and _t == maxi(1, shots[_si]):
		_shot("t%03d" % _t)
		_si += 1
	if _si >= shots.size() and (open_at < 0 or _t > open_at + 80):
		get_tree().quit(0)


func _shot(tag: String) -> void:
	if out == "":
		return
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	ColliderDump.to_srgb8(img)
	img.save_png(out.path_join("%s.png" % tag))