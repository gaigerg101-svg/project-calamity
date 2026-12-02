extends Node
## Run 44 A: 1x stills of a room scene with its LIVING loops: tools/r42a/stills_probe.gd plus a short frame run per spot, every brazier lit, and a LivePlace override.
##   python tools/godot_slot.py --timeout 300 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r44a/live_probe.tscn -- --out=<abs dir>
##     --scene=res://rooms/snow/mountain.tscn --at=x:y,x:y [--frames=6 --every=6] [--lit=1] [--live=<abs json: LivePlace.override>] [--light=<abs json: PlaceLights.override>] [--f2.<row>=on|off]
## Stills: at_<x>_<y>.png (tick 70), then at_<x>_<y>_f<i>.png every `every` ticks when frames > 1. The hero stands at the spot (invulnerable, still).

var out: String = ""
var scene_path: String = ""
var spots: Array[Vector2] = []
var f2_set: Array = []
var kit: String = "weapon,parry,dash,double_jump,grapple"
var frames: int = 1
var every: int = 6
var lit_all: bool = false
var live_path: String = ""
var light_path: String = ""
var hook_x: float = -1.0  ## --hook=<x>: the hero's Grapple is held on the ring nearest x (a pulley's cue state for a still)
var hook_phase: String = "hold"  ## --hookphase=pull|hold|snap
var _room: Node = null
var _spot_i: int = 0
var _spot_f: int = 0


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
		elif a.begins_with("--kit="):
			kit = a.substr(6)
		elif a.begins_with("--frames="):
			frames = maxi(1, int(a.substr(9)))
		elif a.begins_with("--every="):
			every = maxi(1, int(a.substr(8)))
		elif a.begins_with("--lit="):
			lit_all = a.substr(6) == "1"
		elif a.begins_with("--live="):
			live_path = a.substr(7)
		elif a.begins_with("--hook="):
			hook_x = float(a.substr(7))
		elif a.begins_with("--hookphase="):
			hook_phase = a.substr(12)
		elif a.begins_with("--ground="):
			WlGroundLook.dir = a.substr(9)
		elif a.begins_with("--light="):
			light_path = a.substr(8)
		elif a.begins_with("--f2."):
			var kv: PackedStringArray = a.substr(5).split("=")
			f2_set.append([kv[0], kv[1] == "on"])
		elif a.begins_with("--at="):
			for s: String in a.substr(5).split(",", false):
				var p: PackedStringArray = s.split(":")
				spots.append(Vector2(float(p[0]), float(p[1])))
	if out != "":
		DirAccess.make_dir_recursive_absolute(out)
	if live_path != "":
		var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(live_path))
		if v is Dictionary:
			LivePlace.override = v as Dictionary
	if light_path != "":
		var v2: Variant = JSON.parse_string(FileAccess.get_file_as_string(light_path))
		if v2 is Dictionary:
			PlaceLights.override = v2 as Dictionary
	await get_tree().process_frame
	HeroHud.card_seen = true
	Kit.force_active = 1
	Kit.reset_story()
	for k: String in kit.split(",", false):
		Kit.unlock(StringName(k))
	WastelandRoom.register_f2()
	LivePlace.register_f2()
	PlaceLights.register_f2()
	for kv: Array in f2_set:
		F2Tunables.set_value(StringName(String(kv[0])), bool(kv[1]))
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
	if lit_all:
		for n: Node in get_tree().get_nodes_in_group(&"brazier"):
			if not bool(n.get(&"lit")):
				n.set(&"lit", true)
				(n as CanvasItem).queue_redraw()
	if hook_x >= 0.0:
		var best: Node2D = null
		for n: Node in get_tree().get_nodes_in_group(&"grapple_ring"):
			var r: Node2D = n as Node2D
			if r != null and (best == null or absf(r.global_position.x - hook_x) < absf(best.global_position.x - hook_x)):
				best = r
		if best != null:
			h.grapple.anchor_node = best
			h.grapple.phase = Grapple.PHASE_PULL if hook_phase == "pull" else Grapple.PHASE_HOLD
			h.grapple.set(&"_arrive_tick", h.tick if hook_phase == "snap" else h.tick - 100)
	if _spot_i >= spots.size():
		get_tree().quit(0)
		return
	_spot_f += 1
	h.global_position = spots[_spot_i]
	h.velocity = Vector2.ZERO
	var st: Variant = _room.get("stream")
	if _spot_f == 1:
		if st != null:
			(st as AreaStream).warm(spots[_spot_i].x)
			(st as AreaStream).step(spots[_spot_i].x)
		var cm: Variant = _room.get("cam")
		if cm != null:
			(cm as PixelCamera).reset()
	var tag: String = "at_%d_%d" % [int(spots[_spot_i].x), int(spots[_spot_i].y)]
	var last: int = 70 + every * (frames - 1)
	if _spot_f == 70:
		_shot(tag)
	elif frames > 1 and _spot_f > 70 and _spot_f <= last and (_spot_f - 70) % every == 0:
		_shot("%s_f%d" % [tag, (_spot_f - 70) / every])
	elif _spot_f > last + 4:
		_spot_f = 0
		_spot_i += 1


func _shot(tag: String) -> void:
	if out == "":
		return
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	ColliderDump.to_srgb8(img)
	img.save_png(out.path_join("%s.png" % tag))
