extends Node
## Run 58 lane Y: lane T's 14 rooms as GREY stand-ins (groups and metas of the handshake, docs/goal58/TUTORIAL_DESIGN.md section 7) from
## tools/r58y/rooms_paper.json, dressed by R58TutorialArt exactly as T's scene will be, and filmed IN GAME at 1x, one still per room
## (the camera framing the room whole), with the hero's idle drawing standing at the room's "hero" x for scale (a picture, not the actor).
## Raw call (windowed: the viewport is read back):
##   python tools/godot_slot.py --timeout 240 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r58y/preview_rooms.tscn
##     -- --out=<abs dir> [--rooms=0,1,2] [--grey=1 (T's grey only, no art)] [--data=res://tools/r58y/rooms_paper.json] [--slide=1]
## Writes <out>/room_<NN>_<id>.png and prints "R58Y PREVIEW DONE <n> built=<what was dressed>".

const SETTLE_F: int = 4
const FakeGate: GDScript = preload("res://tools/r58y/fake_gate.gd")
const FakeTrainer: GDScript = preload("res://tools/r58y/fake_trainer.gd")

var out: String = ""
var data_path: String = "res://tools/r58y/rooms_paper.json"
var only: Array[int] = []
var grey: bool = false
var slide: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	F2Tunables.persist = false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--rooms="):
			for v: String in a.substr(8).split(",", false):
				only.append(int(v))
		elif a.begins_with("--grey="):
			grey = a.substr(7) == "1"
		elif a.begins_with("--data="):
			data_path = a.substr(7)
		elif a.begins_with("--slide="):
			slide = a.substr(8) == "1"
	if out == "":
		push_error("preview_rooms: --out=<dir> is required")
		get_tree().quit(2)
		return
	DirAccess.make_dir_recursive_absolute(out)
	await get_tree().process_frame  # the root is busy setting up its children during _ready
	var rooms: Array = (JSON.parse_string(FileAccess.get_file_as_string(data_path)) as Dictionary).get("rooms", []) as Array
	var world: Node2D = Node2D.new()
	world.name = "Tutorial58Preview"
	get_tree().root.add_child(world)
	get_tree().current_scene = world
	for i: int in rooms.size():
		_build_room(world, i, rooms[i] as Dictionary)
	var hero: Sprite2D = Sprite2D.new()
	hero.texture = load("res://assets/approved/hero_pl/idle.png") as Texture2D
	hero.region_enabled = true
	hero.region_rect = Rect2(0.0, 0.0, 64.0, 64.0)
	hero.centered = false
	hero.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	world.add_child(hero)
	var cam: Camera2D = Camera2D.new()
	world.add_child(cam)
	cam.make_current()
	var t0: int = Time.get_ticks_usec()
	var art: R58TutorialArt = null
	if not grey:
		art = R58TutorialArt.dress(world)
	print("R58Y DRESS us=%d timing=%s" % [Time.get_ticks_usec() - t0, str(art.timing) if art != null else "{}"])
	var n: int = 0
	for i: int in rooms.size():
		if not only.is_empty() and not only.has(i):
			continue
		var r: Dictionary = rooms[i] as Dictionary
		cam.global_position = Vector2(640.0 * float(i) + 320.0, 180.0)
		cam.reset_smoothing()
		hero.global_position = Vector2(640.0 * float(i) + float(r.get("hero", 300)) - 32.0, float(r.get("hero_y", 320)) - 60.0)
		for _f: int in SETTLE_F:
			await get_tree().process_frame
		if art != null:
			art.dress_room(i)
		await get_tree().process_frame
		var img: Image = get_viewport().get_texture().get_image()
		img.convert(Image.FORMAT_RGBA8)
		img.linear_to_srgb()
		img.convert(Image.FORMAT_RGB8)
		img.save_png(out.path_join("room_%02d_%s.png" % [i, String(r.get("id", ""))]))
		n += 1
	print("R58Y PREVIEW DONE %d built=%s grey_hidden=%d" % [n, str(art.built) if art != null else "{}", art.grey_hidden if art != null else 0])
	get_tree().quit(0)


func _grey_rect(parent: Node2D, r: Rect2, c: Color) -> void:
	var cr: ColorRect = ColorRect.new()
	cr.position = r.position
	cr.size = r.size
	cr.color = c
	cr.add_to_group(&"r58t_grey")
	parent.add_child(cr)


func _body(parent: Node2D, rects: Array, group: StringName, c: Color) -> void:
	var b: StaticBody2D = StaticBody2D.new()
	b.add_to_group(group)
	parent.add_child(b)
	for v: Variant in rects:
		var a: Array = v as Array
		var r: Rect2 = Rect2(float(a[0]), float(a[1]), float(a[2]), float(a[3]))
		var cs: CollisionShape2D = CollisionShape2D.new()
		var sh: RectangleShape2D = RectangleShape2D.new()
		sh.size = r.size
		cs.shape = sh
		cs.position = r.get_center()
		b.add_child(cs)
		_grey_rect(parent, r, c)


func _build_room(world: Node2D, i: int, r: Dictionary) -> void:
	var room: Node2D = Node2D.new()
	room.name = "Room%02d" % i
	room.position = Vector2(640.0 * float(i), 0.0)
	room.add_to_group(&"r58t_lesson")
	room.set_meta(&"index", i)
	room.set_meta(&"x0", 640.0 * float(i))
	room.set_meta(&"x1", 640.0 * float(i) + 640.0)
	world.add_child(room)
	_grey_rect(room, Rect2(0, 0, 640, 360), Color(0.22, 0.22, 0.25))
	_body(room, r.get("ground", []) as Array, &"r58t_ground", Color(0.45, 0.45, 0.48))
	if r.has("oneway"):
		_body(room, r["oneway"] as Array, &"r58t_oneway", Color(0.6, 0.6, 0.62))
	if not bool(r.get("open", false)) or true:
		var g: StaticBody2D = FakeGate.new() as StaticBody2D
		g.add_to_group(&"r58t_gate")
		g.set(&"reps_needed", int(r.get("gate_reps", 3)))
		g.set(&"reps_done", 1)
		room.add_child(g)
		var gy: Array = r.get("gate_y", [-480, 320]) as Array
		var cs: CollisionShape2D = CollisionShape2D.new()
		var sh: RectangleShape2D = RectangleShape2D.new()
		var top: float = -480.0 if gy.size() < 2 else -480.0
		var bot: float = float(gy[1]) if gy.size() >= 2 else 320.0
		sh.size = Vector2(24.0, bot - top)
		cs.shape = sh
		cs.position = Vector2(628.0, (top + bot) * 0.5)
		g.add_child(cs)
		_grey_rect(room, Rect2(616, 0, 24, bot), Color(0.7, 0.7, 0.72))
	for p: Variant in r.get("plates", []) as Array:
		var d: Dictionary = p as Dictionary
		var pn: Node2D = Node2D.new()
		pn.add_to_group(&"r58t_plate")
		pn.position = Vector2(float(d.get("x", 0)), float(d.get("floor_y", 320)))
		pn.set_meta(&"cap", String(d.get("cap", "")))
		pn.set_meta(&"picto", String(d.get("picto", "")))
		if d.has("floor_y"):
			pn.set_meta(&"floor_y", float(d["floor_y"]))
		room.add_child(pn)
		_grey_rect(room, Rect2(float(d.get("x", 0)) - 32.0, float(d.get("floor_y", 320)) - 48.0, 64, 32), Color(0.8, 0.8, 0.8))
	for t: Variant in r.get("trainers", []) as Array:
		var d2: Dictionary = t as Dictionary
		var tn: Node2D = FakeTrainer.new() as Node2D
		tn.add_to_group(&"r58t_trainer")
		tn.set_meta(&"kind", String(d2.get("kind", "")))
		if d2.has("w"):
			tn.set_meta(&"w", int(d2["w"]))
		tn.position = Vector2(float(d2.get("x", 0)), float(d2.get("y", 320)))
		for k: String in ["lit", "done", "down", "tell"]:
			if d2.has(k):
				tn.set(StringName(k), bool(d2[k]))
		if d2.has("bands"):
			tn.set(&"bands", int(d2["bands"]))
		if d2.has("angle"):
			tn.set(&"angle", float(d2["angle"]))
		room.add_child(tn)
		_grey_rect(room, Rect2(tn.position + Vector2(-8, -24), Vector2(16, 24)), Color(0.9, 0.5, 0.2))
