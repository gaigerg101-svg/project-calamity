extends Node
## Run 29 W: a 12 fps strip of a ForestRoom layout (the Forest, the climb out), art ON, the room's own bot running right; a still every
## --every ticks (default 5) from camera left >= --from to hero x >= --to; frames.json in Run 26's format for tools/r29/checks.py frames:
## hero_screen (his feet on screen) and "sprites" = the Forest's props (art/arenas/forest/props.json, mapped to this layout's chunks by id).
## Enemies off (the space alone) unless --enemies=1. Prints "R29W STRIP n worst=..".
##   python tools/godot_slot.py --timeout 200 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r29/w_strip.tscn -- --out=<abs dir> --scene=res://rooms/forest/join_hall.tscn --from=0 --to=1900

var out: String = ""
var scene_path: String = "res://rooms/forest/join_hall.tscn"
var from_left: float = 0.0
var to_x: float = 1.0e9
var every: int = 5
var max_f: int = 60 * 60
var props_on: bool = false
var r: ForestRoom = null
var n: int = 0
var f: int = 0
var times: Array[float] = []
var last_us: int = 0
var shooting: bool = false
var done: bool = false
var frames: Array[Dictionary] = []
var _hist: Array[Vector2] = []  ## the hero's world position over the last 12 ticks (newest last)
var props: Array[Dictionary] = []  ## {name, texture, rect (world x0,y0,x1,y1)}


func _ready() -> void:
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	HeroHud.card_seen = true
	ForestRoute.scene_handler = func(_p: String) -> void: pass
	var enemies: bool = false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--scene="):
			scene_path = a.substr(8)
		elif a.begins_with("--from="):
			from_left = float(a.substr(7))
		elif a.begins_with("--to="):
			to_x = float(a.substr(5))
		elif a.begins_with("--every="):
			every = maxi(1, int(a.substr(8)))
		elif a.begins_with("--max_s="):
			max_f = int(float(a.substr(8)) * 60.0)
		elif a == "--enemies=1":
			enemies = true
		elif a == "--props=1":
			props_on = true
	DirAccess.make_dir_recursive_absolute(out)
	await get_tree().process_frame
	CheatsPage.register_f2()
	F2Tunables.set_value(CheatsPage.GOD, true)
	ForestChunk.spawn_on = enemies
	ForestRoom.register_f2()
	F2Tunables.set_value(ForestRoom.ART_ROW, true)
	ShowcaseRoute.register_f2()
	F2Tunables.set_value(ShowcaseRoute.PROPS_ROW, props_on)
	r = (load(scene_path) as PackedScene).instantiate() as ForestRoom
	r.name = "World"
	get_tree().root.add_child(r)
	get_tree().current_scene = r
	r.hero.invulnerable = true
	_props()
	last_us = Time.get_ticks_usec()


## The Forest's props (baked into the play art) at their place in this layout: a prop of chunk `id` in forest.json moves with that chunk.
func _props() -> void:
	var pv: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://art/arenas/forest/props.json"))
	var fv: Variant = JSON.parse_string(FileAccess.get_file_as_string(ForestRoom.DATA_PATH))
	if not (pv is Dictionary) or not (fv is Dictionary):
		return
	var home: Dictionary = {}
	for c: Variant in ((fv as Dictionary).get("chunks", []) as Array):
		home[String((c as Dictionary)["id"])] = c
	for c: Variant in (r.rd.get("chunks", []) as Array):
		var cd: Dictionary = c as Dictionary
		var h: Dictionary = home.get(String(cd["id"]), {}) as Dictionary
		if h.is_empty():
			continue
		var dx: float = float(cd["x0"]) - float(h["x0"])
		for it: Variant in ((pv as Dictionary).get("items", []) as Array):
			var d: Dictionary = it as Dictionary
			if String(d.get("class", "")) != "prop":
				continue
			var rc: Array = d["rect"] as Array
			var x: float = float(rc[0])
			if x < float(h["x0"]) or x >= float(h["x1"]):
				continue
			props.append({"name": String(d["id"]), "texture": String(d.get("piece", "")), "flip_differs": bool(d.get("flip_differs", false)),
				"rect": [x + dx, float(rc[1]), x + dx + float(rc[2]), float(rc[1]) + float(rc[3])]})


func _process(_d: float) -> void:
	if r == null or done:
		return
	var now: int = Time.get_ticks_usec()
	if shooting:
		times.append(float(now - last_us) / 1000.0)
	last_us = now


func _physics_process(_d: float) -> void:
	if r == null or done:
		return
	f += 1
	r.bot_tick()
	_hist.append(r.hero.global_position)  # the drawn picture can trail the engine by a few ticks: w_refine_hero.py picks the lag
	if _hist.size() > 12:
		_hist.pop_front()
	var left: float = r.cam.get_screen_center_position().x - 320.0
	if not shooting and left >= from_left:
		shooting = true
	if shooting and f % every == 0:
		_shot()
	if r.hero.global_position.x >= to_x or r.left or f > max_f:
		_finish()


func _shot() -> void:
	await RenderingServer.frame_post_draw  # read the place and the picture at the same moment (the picture is the frame just drawn)
	var tl: Vector2 = -get_viewport().get_canvas_transform().origin
	var feet: Vector2 = (r.hero.global_position - tl).round()
	var sprites: Array = []
	for p: Dictionary in props:
		var rc: Array = p["rect"] as Array
		var sx0: float = float(rc[0]) - tl.x
		var sx1: float = float(rc[2]) - tl.x
		if sx1 < 0.0 or sx0 > 640.0:
			continue
		sprites.append({"kind": "prop", "name": p["name"], "texture": p["texture"], "flip_differs": p.get("flip_differs", false),
			"rect": [roundi(sx0), roundi(float(rc[1]) - tl.y), roundi(sx1), roundi(float(rc[3]) - tl.y)]})
	var dr: Dictionary = WHeroPx.drawn(r.hero, tl)  # his drawing on screen (not his origin)
	var file: String = "f_%03d.png" % n
	n += 1
	var img: Image = get_viewport().get_texture().get_image()
	ColliderDump.to_srgb8(img)  # Run 30 lead: the sRGB curve in float (F: 8-bit first crushes the darks; A: linear_to_srgb refuses float)  # the 2D buffer is linear (hdr_2d), as the walkthrough's captures
	img.save_png(out.path_join(file))
	var hist: Array = []
	for i: int in range(_hist.size() - 1, -1, -1):
		var q: Vector2 = (_hist[i] - tl).round()
		hist.append([int(q.x), int(q.y)])
	frames.append({"file": file, "hero_screen": dr.get("feet", [int(feet.x), int(feet.y)]), "hero_rect": dr.get("rect", []), "hero_hist": hist, "hero": true, "stop": "w_strip",
		"room": "forest_" + scene_path.get_file().get_basename(), "floor_y": int(r.rd.get("floor_y", 320)), "cam_top": int(tl.y), "cam_left": int(tl.x),
		"world_x": int(r.hero.global_position.x), "grade": str(r.grade_now), "sprites": sprites})


func _finish() -> void:
	done = true
	var s: Array[float] = times.duplicate()
	s.sort()
	var worst: float = s[s.size() - 1] if s.size() > 0 else 0.0
	var fa: FileAccess = FileAccess.open(out.path_join("frames.json"), FileAccess.WRITE)
	fa.store_string(JSON.stringify({"frames": frames, "worst_ms": worst, "p95_ms": s[int(float(s.size()) * 0.95)] if s.size() > 0 else 0.0,
		"stream_log": r.stream.log, "scene": scene_path}, " "))
	fa.close()
	print("R29W STRIP %d worst=%.1f" % [n, worst])
	get_tree().quit(0)
