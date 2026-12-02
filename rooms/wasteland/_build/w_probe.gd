extends Node
## Run 31 W: a direct launch of the Wasteland (never the whole game), a simple bot that walks it at a person's pace (walk right, jump walls,
## jump wire, ride the vents holding Jump, swing at a soldier in reach), a still every --every ticks, then quit. --god=1 keeps him unhurt
## (stills), --x=<world x> starts him there. Prints "W PROBE x=.. y=.. lifts=.. kills=.. stills=..".
##   python tools/godot_slot.py --timeout 200 -- --path . --resolution 640x360 --windowed --audio-driver Dummy
##     res://rooms/wasteland/_build/w_probe.tscn -- --out=<abs dir> --secs=60

var out: String = ""
var scene_path: String = "res://rooms/wasteland/wasteland.tscn"
var every: int = 120
var secs: float = 60.0
var god: bool = true
var start_x: float = -1.0
var shots_at: Array[float] = []  ## world x marks: one still when he first passes each
var _t: int = 0
var _n: int = 0
var _room: WastelandRoom = null
var _keys: Dictionary[StringName, bool] = {}
var _jump_f: int = 0
var _kills: int = 0
var _max_x: float = 0.0
var _asked: bool = false
var _hits: int = 0
var _deaths: int = 0
var _last_hp: int = -1
var _wait_f: int = 0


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
		elif a.begins_with("--every="):
			every = int(a.substr(8))
		elif a.begins_with("--secs="):
			secs = float(a.substr(7))
		elif a.begins_with("--god="):
			god = a.substr(6) == "1"
		elif a.begins_with("--x="):
			start_x = float(a.substr(4))
		elif a.begins_with("--at="):
			for s: String in a.substr(5).split(",", false):
				shots_at.append(float(s))
	if out != "":
		DirAccess.make_dir_recursive_absolute(out)
	await get_tree().process_frame
	if start_x >= 0.0:
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://rooms/wasteland/wasteland.json")) as Dictionary
		d["start_x"] = start_x
		WastelandRoom.data_override = d
	WastelandRoom.scene_handler = func(_p: String) -> void: print("W PROBE LEFT")
	HeroHud.card_seen = true  # the keys card stays shut (the stills are of the place)
	# S's merge of data/story/wasteland.json (its next head) done here for the probe only, so the stills show the lines on screen
	var base: Dictionary = StoryLines.data()
	var wl: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/story/wasteland.json"))
	if wl is Dictionary and base.has("lines"):
		(base["lines"] as Dictionary).merge((wl as Dictionary).get("lines", {}) as Dictionary, false)
	var sc: Node = (load(scene_path) as PackedScene).instantiate()
	get_tree().root.add_child(sc)
	get_tree().current_scene = sc
	_room = sc as WastelandRoom
	Events.enemy_died.connect(func(_e: Node2D, _p: Vector2, _i: int) -> void: _kills += 1)


func _physics_process(_d: float) -> void:
	_t += 1
	if _room != null and is_instance_valid(_room) and _room.hero != null:
		_bot(_room.hero)
	if out != "" and _t % every == 0:
		_shot("t%05d" % _t)
	if float(_t) / 60.0 >= secs:
		var h: Hero = _room.hero if _room != null else null
		var lifts: int = 0
		for c: Node in _room.chunks_host.get_children():
			var ch: WastelandChunk = c as WastelandChunk
			if ch != null:
				for v: HotVent in ch.vent_nodes:
					lifts += v.lift_ticks
		print("W PROBE x=%d y=%d max_x=%d lifts=%d kills=%d stills=%d hp=%s" % [int(h.global_position.x) if h else -1,
			int(h.global_position.y) if h else -1, int(_max_x), lifts, _kills, _n, "%d/%d hits=%d deaths=%d" % [h.hp, h.max_hp, _hits, _deaths] if h else "?"])
		for k: StringName in _keys.keys():
			Input.action_release(k)
		get_tree().quit(0)


func _bot(h: Hero) -> void:
	if god:
		h.invulnerable = true
	if _last_hp >= 0 and h.hp < _last_hp:
		_hits += 1
	if _last_hp > 0 and h.hp <= 0:
		_deaths += 1
	_last_hp = h.hp
	var p: Vector2 = h.global_position
	_max_x = maxf(_max_x, p.x)
	for i: int in range(shots_at.size() - 1, -1, -1):
		if p.x >= shots_at[i]:
			_shot("x%04d" % int(shots_at[i]))
			shots_at.remove_at(i)
	var foe: Node2D = null
	for e: Node in get_tree().get_nodes_in_group(&"enemies"):
		var n: Node2D = e as Node2D
		if n != null and n.global_position.x > p.x - 20.0 and n.global_position.x - p.x < 56.0 and absf(n.global_position.y - p.y) < 40.0:
			foe = n
	if not _asked and absf(p.x - WastelandBeats.FLASK_X) < 10.0 and h.is_on_floor():  # stop at the fallen soldier and press Q, as a person would
		_asked = true
		_wait_f = 300
		Input.action_press(&"interact")
	if _wait_f > 0:
		_wait_f -= 1
		if _wait_f == 298:
			Input.action_release(&"interact")
		_hold(&"move_right", false)
		return
	_hold(&"move_right", foe == null)
	_hold(&"attack_a", foe != null and _t % 14 < 7)
	var in_vent: bool = false
	for c: Node in _room.chunks_host.get_children():
		var ch: WastelandChunk = c as WastelandChunk
		if ch == null:
			continue
		for v: HotVent in ch.vent_nodes:
			var lp: Vector2 = p - v.global_position
			if lp.x > -30.0 and lp.x < v.column.size.x + 30.0 and lp.y > v.column.position.y - 20.0:
				in_vent = true
	if _jump_f > 0:
		_jump_f -= 1
		if _jump_f == 0 and not in_vent:
			_hold(&"jump", false)
	if in_vent:
		if h.is_on_floor() and _keys.has(&"jump"):
			_hold(&"jump", false)  # re-press so the jump fires
		else:
			_hold(&"jump", true)
	elif h.is_on_floor() and _jump_f == 0 and (h.is_on_wall() or _wire_ahead(p)):
		_hold(&"jump", true)
		_jump_f = 18


## A low block (wire, sandbags) just ahead at foot height.
func _wire_ahead(p: Vector2) -> bool:
	var space: PhysicsDirectSpaceState2D = _room.get_world_2d().direct_space_state
	var q: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(p + Vector2(0, -6), p + Vector2(34, -6), Actor.L_WORLD)
	return not space.intersect_ray(q).is_empty()


func _hold(a: StringName, on: bool) -> void:
	if on and not _keys.has(a):
		Input.action_press(a)
		_keys[a] = true
	elif not on and _keys.has(a):
		Input.action_release(a)
		_keys.erase(a)


var _frames: Array = []
var _acc: Dictionary = {}


## A still + its frames.json row (Run 26 format: cam_left/cam_top, the hero's feet on screen, the kit props as "sprites") + every static
## collider so far (colliders.json), for tools/r29/checks.py frames and tools/r30/checks30.py all.
func _shot(tag: String) -> void:
	if out == "":
		return
	await RenderingServer.frame_post_draw
	var tl: Vector2 = -get_viewport().get_canvas_transform().origin
	var img: Image = get_viewport().get_texture().get_image()
	ColliderDump.to_srgb8(img)
	var file: String = "%s.png" % tag
	img.save_png(out.path_join(file))
	_n += 1
	ColliderDump.collect(get_tree().root, _acc)
	var sprites: Array = []
	for pv: Variant in (_room.rd.get("props", []) as Array):
		var pr: Dictionary = pv as Dictionary
		var rc: Array = pr["rect"] as Array
		if float(rc[2]) - tl.x < 0.0 or float(rc[0]) - tl.x > 640.0:
			continue
		sprites.append({"kind": "prop", "name": pr["name"], "texture": pr["texture"],
			"rect": [roundi(float(rc[0]) - tl.x), roundi(float(rc[1]) - tl.y), roundi(float(rc[2]) - tl.x), roundi(float(rc[3]) - tl.y)]})
	var feet: Vector2 = (_room.hero.global_position - tl).round()
	_frames.append({"file": file, "hero_screen": [int(feet.x), int(feet.y)], "hero": true, "stop": "w_probe", "room": "wasteland",
		"floor_y": 320, "cam_top": int(tl.y), "cam_left": int(tl.x), "world_x": int(_room.hero.global_position.x), "sprites": sprites})
	var fa: FileAccess = FileAccess.open(out.path_join("frames.json"), FileAccess.WRITE)
	fa.store_string(JSON.stringify({"frames": _frames, "scene": scene_path}, " "))
	fa.close()
	ColliderDump.write(out, _acc)
