extends Node
## Run 63 W (W1): every yard room on ONE sheet at 1x (one still per room, in game, windowed, the rows as shipped plus any --f2.<row>=on|off),
## linear -> sRGB, 4 columns; each room's still also on its own (<tag>_NN_<id>.png). No bot plays: the room is entered by its jump lesson and the
## still is taken once its art is dressed (frame 45). --room=<id> --lamps=N: that room only, the skilled bot plays until N lamps are lit, the
## still 20 ticks later (C4's lit iron and its RMB cap). Run (silent):
##   python tools/godot_slot.py --timeout 200 -- --path . --audio-driver Dummy res://tools/r63w/yard_sheet.tscn -- --out=<dir> [--tag=after] [--f2.r63_yard=on]
## Prints `R63W SHEET <path> rooms=<n>`.

const T58: GDScript = preload("res://rooms/story/tutorial58/tutorial58.gd")
const SCENE: String = "res://rooms/story/tutorial58/tutorial58.tscn"
const COLS: int = 4
const SHOT_F: int = 45

var out_dir: String = ""
var tag: String = "before"
var room: Node2D = null
var i: int = -1
var n: int = -1
var f: int = 0
var shots: Array[Image] = []
var ids: Array[String] = []
var only_room: String = ""
var lamps_want: int = 0
var taken_want: int = 0
var _lit_f: int = -1


func _ready() -> void:
	F2Tunables.persist = false
	R58Scope.register_f2()
	R59Scope.register_f2()
	R60Scope.register_f2()
	R61Scope.register_f2()
	R62Scope.register_f2()
	R63Scope.register_f2()
	for row: StringName in [R58Scope.ROW_TUTORIAL, R59Scope.ROW_TUTORIAL, R60Scope.ROW_OPENING, R61Scope.ROW_YARD, R62Scope.ROW_NO_DIALOGUE]:
		F2Tunables.set_value(row, true)
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.trim_prefix("--out=")
		elif a.begins_with("--tag="):
			tag = a.trim_prefix("--tag=")
		elif a.begins_with("--room="):
			only_room = a.trim_prefix("--room=")
		elif a.begins_with("--lamps="):
			lamps_want = int(a.trim_prefix("--lamps="))
		elif a.begins_with("--taken="):
			taken_want = int(a.trim_prefix("--taken="))
		elif a.begins_with("--f2.") and a.contains("="):
			var kv: PackedStringArray = a.trim_prefix("--f2.").split("=")
			F2Tunables.set_value(StringName(kv[0]), kv[1] == "on" or kv[1] == "true" or kv[1] == "1")
	if out_dir == "":
		out_dir = ProjectSettings.globalize_path("res://proofs/r63/w/yard_sheet")
	DirAccess.make_dir_recursive_absolute(out_dir)
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	RecordMode.launched = true
	RecordMode.state = &"clean"
	Story.bot_class = &"sword"
	_next(false)


func _next(save: bool) -> void:
	if room != null:
		var id: String = String(room.call(&"room_id", i))
		n = (room.get(&"rooms") as Array).size()
		if save:
			var im: Image = _grab()
			shots.append(im)
			ids.append(id)
			var nm: String = "%s_%02d_%s%s%s.png" % [tag, i + 1, id, ("_lamps%d" % lamps_want) if lamps_want > 0 else "", ("_taken%d" % taken_want) if taken_want > 0 else ""]
			im.save_png(out_dir.path_join(nm))
		room.queue_free()
		room = null
	i += 1
	if n >= 0 and i >= n:
		if only_room == "":
			var rows: int = int(ceil(float(shots.size()) / float(COLS)))
			var sheet: Image = Image.create(640 * COLS, 360 * rows, false, Image.FORMAT_RGBA8)
			sheet.fill(Color(0.05, 0.03, 0.08))
			for k: int in shots.size():
				sheet.blit_rect(shots[k], Rect2i(0, 0, 640, 360), Vector2i((k % COLS) * 640, (k / COLS) * 360))
			var p: String = out_dir.path_join("%s_yard_sheet_1x.png" % tag)
			sheet.save_png(p)
			print("R63W SHEET %s rooms=%d ids=%s" % [p, shots.size(), ",".join(ids)])
		else:
			print("R63W ROOM %s stills=%d dir=%s" % [only_room, shots.size(), out_dir])
		Kit.force_active = -1
		get_tree().quit(0)
		return
	Kit.reset_for_test()
	Kit.force_active = 1
	Kit.reset_story()
	R63Weapons.reset()
	T58.set_jump_lesson(i)
	room = (load(SCENE) as PackedScene).instantiate() as Node2D
	add_child(room)
	f = 0
	_lit_f = -1


func _grab() -> Image:
	RenderingServer.force_draw(false)
	var img: Image = get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	img.linear_to_srgb()
	if img.get_width() != 640 or img.get_height() != 360:
		img.resize(640, 360, Image.INTERPOLATE_NEAREST)
	return img


func _physics_process(_d: float) -> void:
	if room == null:
		return
	f += 1
	var id: String = String(room.call(&"room_id", i))
	if only_room != "" and id != only_room:
		if f >= 3:
			_next(false)
		return
	if taken_want > 0:  # C3: the skilled bot plays the spar and the waking until this many weapons are taken, then the still
		if _lit_f < 0 and R63Weapons.taken_n() < taken_want and f < 60 * 120:
			room.call(&"bot_tick", null)
			return
		if _lit_f < 0:
			_lit_f = f
		if f >= _lit_f + 8:
			_next(true)
		return
	if lamps_want > 0:
		var ls: R58Lessons = room.get(&"lessons") as R58Lessons
		if f < 3 or ls == null:
			return
		if _lit_f < 0 and ls.reps[i] < lamps_want and f < 60 * 90:
			room.call(&"bot_tick", null)
			return
		if _lit_f < 0:
			_lit_f = f
			for a: StringName in [&"move_left", &"move_right", &"attack_a", &"attack_b", &"jump"]:
				Input.action_release(a)
		if f >= _lit_f + 20:
			_next(true)
		return
	if f >= SHOT_F:
		_next(true)
