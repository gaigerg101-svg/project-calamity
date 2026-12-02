extends Node
## Run 59 lane Y: three stills per tutorial room (ticks 30 / 90 / 150 of its room, the camera settled), in ROOM ORDER, converted to sRGB
## (the 2D buffer is linear: hdr_2d), with WORLD > R59 TUTORIAL PASS set by --row=1|0 (persist false). At tick 30 it also writes the same
## frame with the play layer hidden (the band right behind it) + every play piece's screen rect, for tools/r59y/contrast.py (N9).
## Windowed (it renders). One command: `python tools/r59y/shots.py --row=1 --out=proofs/r59/y/after` (reads its header first).
## Script errors: none expected; the caller greps the log.

const T58: GDScript = preload("res://rooms/story/tutorial58/tutorial58.gd")
const SCENE: String = "res://rooms/story/tutorial58/tutorial58.tscn"
var TICKS: Array[int] = [30, 90, 150]

var out_dir: String = ""
var row: bool = true
var only: Array[int] = []
var n_rooms: int = 0
var k: int = -1
var room: Node2D = null
var f: int = 0
var pieces: Dictionary = {}


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.trim_prefix("--out=")
		elif a.begins_with("--row="):
			row = a.trim_prefix("--row=") == "1"
		elif a.begins_with("--ticks="):
			TICKS.clear()
			for s2: String in a.trim_prefix("--ticks=").split(",", false):
				TICKS.append(int(s2))
		elif a.begins_with("--rooms="):
			for s: String in a.trim_prefix("--rooms=").split(",", false):
				only.append(int(s))
	if out_dir == "":
		out_dir = ProjectSettings.globalize_path("res://proofs/r59/y/shots")
	DirAccess.make_dir_recursive_absolute(out_dir)
	F2Tunables.persist = false
	R59Scope.register_f2()
	F2Tunables.set_value(R59Scope.ROW_TUTORIAL, row)
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	RecordMode.launched = true
	RecordMode.state = &"clean"
	var path: String = "res://data/story/r59_tutorial.json" if row and FileAccess.file_exists("res://data/story/r59_tutorial.json") else "res://data/story/r58_tutorial.json"
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	n_rooms = ((data as Dictionary).get("rooms", []) as Array).size() if data is Dictionary else 15
	_next()


func _next() -> void:
	if room != null:
		room.queue_free()
		room = null
	k += 1
	while not only.is_empty() and k < n_rooms and not only.has(k):
		k += 1
	if k >= n_rooms:
		var fa: FileAccess = FileAccess.open(out_dir.path_join("pieces.json"), FileAccess.WRITE)
		if fa != null:
			fa.store_string(JSON.stringify(pieces, "  "))
			fa.close()
		print("R59Y_SHOTS rooms=%d row=%s dir=%s" % [n_rooms, str(row), out_dir])
		Kit.force_active = -1
		get_tree().quit(0)
		return
	Kit.reset_for_test()
	Kit.force_active = 1
	Kit.reset_story()
	T58.set_jump_lesson(k)
	room = (load(SCENE) as PackedScene).instantiate() as Node2D
	add_child(room)
	f = 0


func _grab() -> Image:
	var img: Image = get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	img.linear_to_srgb()
	return img


func _name() -> String:
	var rid: String = String(room.call(&"room_id", k)) if room.has_method(&"room_id") else str(k)
	return "%02d_%s" % [k + 1, rid]


## The play layer's nodes (the hero, the trainers' drawings, the frames, the planks, the ground, the plates, the gates).
func _play_nodes() -> Array[CanvasItem]:
	var out: Array[CanvasItem] = []
	var art: Node = room.get_node_or_null("R58TutorialArt")
	if art != null:
		for c: Node in art.get_children():
			var nm: String = String(c.name)
			if nm.begins_with("Trainer_") or nm.begins_with("R59Frames") or nm.begins_with("R59Plank") or nm.begins_with("Plank_") or nm.begins_with("Ground_") or nm.begins_with("Plate_") or nm.begins_with("Gate_") or nm.begins_with("Corbel") or nm.begins_with("Post_") or nm.begins_with("Trapdoor"):
				out.append(c as CanvasItem)
	var h: Node = _hero()
	if h != null:
		out.append(h as CanvasItem)
	return out


func _hero() -> Node2D:
	for n: Node in room.find_children("*", "Hero", true, false):
		return n as Node2D
	return null


func _rects() -> Array:
	var out: Array = []
	var ct: Transform2D = get_viewport().get_canvas_transform()
	var art: Node = room.get_node_or_null("R58TutorialArt")
	if art == null:
		return out
	for c: Node in art.get_children():
		var nm: String = String(c.name)
		if not (nm.begins_with("Trainer_") or nm.begins_with("R59Plank") or nm.begins_with("Plank_") or nm.begins_with("Plate_")):
			continue
		var ci: CanvasItem = c as CanvasItem
		if ci == null or not ci.is_visible_in_tree():
			continue
		var r: Rect2 = _bounds(ci)
		if r.size.x <= 0.0:
			continue
		var tl: Vector2 = ct * r.position
		out.append({"name": nm, "rect": [roundi(tl.x), roundi(tl.y), roundi(r.size.x), roundi(r.size.y)]})
	var h: Node2D = _hero()
	if h != null:
		var hp: Vector2 = ct * h.global_position
		out.append({"name": "hero", "rect": [roundi(hp.x) - 12, roundi(hp.y) - 48, 24, 50]})
	return out


## A node's drawn bounds in the canvas (its Sprite2D children's rects; a plate's board).
func _bounds(n: CanvasItem) -> Rect2:
	var r: Rect2 = Rect2()
	var first: bool = true
	var stack: Array[Node] = [n]
	while not stack.is_empty():
		var c: Node = stack.pop_back()
		for cc: Node in c.get_children():
			stack.append(cc)
		var sp: Sprite2D = c as Sprite2D
		if sp != null and sp.texture != null and sp.is_visible_in_tree() and String(sp.name) != "OpalRim":
			var sz: Vector2 = sp.region_rect.size if sp.region_enabled else Vector2(sp.texture.get_size())
			var gr: Rect2 = Rect2(sp.global_position, sz)
			r = gr if first else r.merge(gr)
			first = false
	if first and n is R58PlateArt:
		var pa: R58PlateArt = n as R58PlateArt
		if pa.board != null:
			r = Rect2(pa.global_position, Vector2(pa.board.get_size()))
	return r


func _process(_d: float) -> void:
	if room == null:
		return
	f += 1
	if TICKS.has(f):
		await RenderingServer.frame_post_draw
		if room == null:
			return
		var img: Image = _grab()
		img.save_png(out_dir.path_join("%s_t%03d.png" % [_name(), f]))
		if f == TICKS[0]:
			pieces[_name()] = _rects()
			var hidden: Array[CanvasItem] = _play_nodes()  # hidden by modulate (the art sets `visible` itself every tick)
			var was: Array[Color] = []
			for c: CanvasItem in hidden:
				was.append(c.modulate)
				c.modulate = Color(1.0, 1.0, 1.0, 0.0)
			get_tree().paused = true  # nothing moves between the two grabs
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			_grab().save_png(out_dir.path_join("%s_band.png" % _name()))
			for i: int in hidden.size():
				if is_instance_valid(hidden[i]):
					hidden[i].modulate = was[i]
			get_tree().paused = false
		print("R59Y shot %s t%d" % [_name(), f])
	elif f > TICKS[TICKS.size() - 1] + 2:
		_next()
