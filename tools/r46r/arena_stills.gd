extends Node
## Run 46 lane R: 1x stills of the frozen shaft at a phase (the room comes back at that phase as a death reload would: its collapses done, its rings live),
## the entrance off (F2 row), the hero put at each spot, one 640 x 360 still after 70 ticks: at_<x>_<y>.png.
##   python tools/godot_slot.py --timeout 200 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r46r/arena_stills.tscn -- --out=<abs dir> --phase=2 --at=x:y,x:y

var out: String = ""
var phase: int = 1
var spots: Array[Vector2] = []
var _room: Node = null
var _i: int = 0
var _f: int = 0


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
		elif a.begins_with("--phase="):
			phase = int(a.substr(8))
		elif a.begins_with("--at="):
			for s: String in a.substr(5).split(",", false):
				var p: PackedStringArray = s.split(":")
				spots.append(Vector2(float(p[0]), float(p[1])))
	DirAccess.make_dir_recursive_absolute(out)
	await get_tree().process_frame
	HeroHud.card_seen = true
	Kit.force_active = 1
	Kit.reset_story()
	for k: String in ["weapon", "parry", "dash", "double_jump", "grapple"]:
		Kit.unlock(StringName(k))
	F2Tunables.set_value(&"beat_rimefang_entrance", false)
	Arena46.resume_phase = phase
	Arena46.resume_cp = phase
	Arena46._from_death = phase > 1
	if get_tree().current_scene == self:
		get_tree().current_scene = null
	get_tree().change_scene_to_packed(load(Arena46.SCENE) as PackedScene)
	await get_tree().process_frame
	await get_tree().process_frame
	_room = get_tree().current_scene


func _physics_process(_d: float) -> void:
	if _room == null or not is_instance_valid(_room):
		return
	var h: Hero = _room.get("hero") as Hero
	if h == null:
		return
	h.invulnerable = true
	if _i >= spots.size():
		get_tree().quit(0)
		return
	_f += 1
	h.global_position = spots[_i]
	h.velocity = Vector2.ZERO
	if _f == 1:
		(_room.get("cam") as PixelCamera).reset()
	if _f == 70:
		_shot("p%d_at_%d_%d" % [phase, int(spots[_i].x), int(spots[_i].y)])
	elif _f > 74:
		_f = 0
		_i += 1


func _shot(tag: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	ColliderDump.to_srgb8(img)
	img.save_png(out.path_join("%s.png" % tag))
