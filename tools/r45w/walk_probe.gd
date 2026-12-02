extends Node
## Run 45 W: a walking probe: loads a room scene, puts the hero at --from=x:y and moves him right at --speed px per tick (a run is ~3.5) for --ticks ticks, a 1x still every --every ticks, FrontDrift on with --front=1.
##   python tools/godot_slot.py --timeout 300 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r45w/walk_probe.tscn -- --out=<abs dir> --scene=res://rooms/snow/trail.tscn --from=2200:140 --speed=3.5 --ticks=600 --every=30 --front=1

var out: String = ""
var scene_path: String = "res://rooms/snow/trail.tscn"
var from_at: Vector2 = Vector2(2200.0, 140.0)
var speed: float = 3.5
var ticks: int = 600
var every: int = 30
var _room: Node = null
var _t: int = 0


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
		elif a.begins_with("--from="):
			var p: PackedStringArray = a.substr(7).split(":")
			from_at = Vector2(float(p[0]), float(p[1]))
		elif a.begins_with("--speed="):
			speed = float(a.substr(8))
		elif a.begins_with("--ticks="):
			ticks = int(a.substr(8))
		elif a.begins_with("--every="):
			every = int(a.substr(8))
		elif a.begins_with("--front="):
			FrontDrift.force = int(a.substr(8))
	if out != "":
		DirAccess.make_dir_recursive_absolute(out)
	await get_tree().process_frame
	HeroHud.card_seen = true
	Kit.force_active = 0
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
	if _t == 1:
		h.global_position = from_at
		var st: Variant = _room.get("stream")
		if st != null:
			(st as AreaStream).warm(from_at.x)
			(st as AreaStream).step(from_at.x)
		var cm: Variant = _room.get("cam")
		if cm != null:
			(cm as PixelCamera).reset()
	if _t > 60:  # let him land first
		h.global_position.x += speed
		h.velocity.x = 0.0
		if (_t - 60) % every == 0:
			_shot("w%04d" % (_t - 60))
		if _t - 60 >= ticks:
			get_tree().quit(0)


func _shot(tag: String) -> void:
	if out == "":
		return
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	ColliderDump.to_srgb8(img)
	img.save_png(out.path_join("%s.png" % tag))