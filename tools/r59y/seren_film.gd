extends Node
## Run 59 lane Y, N15: Seren's attack clips filmed IN GAME, per tick: the tutorial's real ring (rooms/story/tutorial58, the spar lesson), her
## real SerenSpar node, each clip played by her own `pose()` (NpcArt.index_at over the clip's holds, as the game plays a story clip), one
## grab per tick (--fixed-fps 60, a real window), cropped round her (120 x 90) into one strip per clip: <out>/<clip>_ticks_1x.png (+ _3x).
## The row WORLD > R59 TUTORIAL PASS is ON (persist false). `python tools/r59y/seren_film.py` runs it.

const T58: GDScript = preload("res://rooms/story/tutorial58/tutorial58.gd")
const SCENE: String = "res://rooms/story/tutorial58/tutorial58.tscn"
const CLIPS: Array[StringName] = [&"thrust", &"r59_thrust", &"r59_cut"]
const SETTLE: int = 70
const BOX: Vector2i = Vector2i(120, 90)

var out_dir: String = ""
var room: Node2D = null
var seren: Node2D = null
var f: int = 0
var ci: int = 0
var t0: int = -1
var frames: Array[Image] = []
var n_ticks: int = 0


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.trim_prefix("--out=")
	if out_dir == "":
		out_dir = ProjectSettings.globalize_path("res://proofs/r59/y/seren_film")
	DirAccess.make_dir_recursive_absolute(out_dir)
	F2Tunables.persist = false
	R59Scope.register_f2()
	F2Tunables.set_value(R59Scope.ROW_TUTORIAL, true)
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	RecordMode.launched = true
	RecordMode.state = &"clean"
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/story/r58_tutorial.json"))
	var spar: int = 14
	if data is Dictionary:
		var rs: Array = (data as Dictionary).get("rooms", []) as Array
		for i: int in rs.size():
			if String((rs[i] as Dictionary).get("id", "")) == "spar":
				spar = i
	Kit.reset_for_test()
	Kit.force_active = 1
	Kit.reset_story()
	T58.set_jump_lesson(spar)
	room = (load(SCENE) as PackedScene).instantiate() as Node2D
	add_child(room)


func _find() -> Node2D:
	for n: Node in room.find_children("*", "SerenSpar", true, false):
		return n as Node2D
	return null


func _process(_d: float) -> void:
	if room == null or ci >= CLIPS.size():
		return
	f += 1
	if seren == null:
		seren = _find()
		if seren == null and f > 400:
			print("R59Y_FILM no Seren in the ring")
			get_tree().quit(1)
		return
	if f < SETTLE:
		return
	if t0 < 0:
		var art: EnemyArt = seren.get(&"art") as EnemyArt
		var clip: StringName = CLIPS[ci]
		n_ticks = 0
		if art != null and art.has_clip(clip):
			for h: Variant in art.clips[clip].get("holds", []) as Array:
				n_ticks += int(h)
		if n_ticks == 0:
			print("R59Y_FILM clip %s missing" % clip)
			_next_clip()
			return
		seren.set(&"mode", &"wait")
		seren.call(&"pose", clip)
		t0 = f
		frames.clear()
	await RenderingServer.frame_post_draw
	if seren == null or not is_instance_valid(seren):
		return
	var img: Image = get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	img.linear_to_srgb()
	var sp: Vector2 = get_viewport().get_canvas_transform() * seren.global_position
	var r: Rect2i = Rect2i(int(sp.x) - 50, int(sp.y) - 78, BOX.x, BOX.y)
	r = r.intersection(Rect2i(0, 0, img.get_width(), img.get_height()))
	frames.append(img.get_region(r))
	if frames.size() >= n_ticks + 6:
		_save(CLIPS[ci])
		_next_clip()


func _save(clip: StringName) -> void:
	var cols: int = 20
	var rows: int = int(ceil(float(frames.size()) / float(cols)))
	var sheet: Image = Image.create(BOX.x * cols, BOX.y * rows, false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0, 0, 0, 1))
	for i: int in frames.size():
		var fr: Image = frames[i]
		sheet.blit_rect(fr, Rect2i(Vector2i.ZERO, fr.get_size()), Vector2i((i % cols) * BOX.x, (i / cols) * BOX.y))
	sheet.save_png(out_dir.path_join("%s_ticks_1x.png" % clip))
	print("R59Y_FILM %s ticks=%d (holds %d) -> %s" % [clip, frames.size(), n_ticks, out_dir])


func _next_clip() -> void:
	ci += 1
	t0 = -1
	if ci >= CLIPS.size():
		Kit.force_active = -1
		get_tree().quit(0)
		return
	f = SETTLE - 20  # 20 ticks of guard between clips
	seren.set(&"pose_clip", &"")
