extends Node
## Run 59 T: the 11 rooms of WORLD > R59 TUTORIAL PASS shot for the lead's look (windowed, real speed, the skilled bot playing): per room
## three 1x stills (entry / a lamp lit / the gate open), linear -> sRGB, side by side on one 1920 x 360 sheet NN_<id>.png; THE SPAR's fight
## (her bar, a red tell, r59_thrust and r59_cut mid-strike, a third's lamp, the end) on 10_spar_fight.png; PARRY's shot (the thrower's tell,
## the gold shot in flight, the shot going back, the timing bar after a late press) on 08_parry_shot.png. It prints the per-drawing holds of
## Seren's r59_ clips as played (`R59T HOLDS ...`, none > 12). Run: python tools/godot_slot.py --timeout 290 -- --path . res://tools/r59t/final_rooms.tscn
## (args after `--`: --out=<dir>). RenderingServer.force_draw before each grab.

const T58: GDScript = preload("res://rooms/story/tutorial58/tutorial58.gd")
const SCENE: String = "res://rooms/story/tutorial58/tutorial58.tscn"

var out_dir: String = ""
var room: Node2D = null
var i: int = -1
var n: int = 11
var f: int = 0
var shots: Array[Image] = []
var extra: Array[Image] = []
var _lamp_f: int = -1
var _open_f: int = -1
var _want: Dictionary = {}
var _holds: Dictionary = {}  ## clip -> [[drawing, ticks], ...]
var _last_draw: String = ""
var _run: int = 0
var _late_done: bool = false
var _late_f: int = -1
var _ended0: int = -1
var _t_room0: int = 0


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.trim_prefix("--out=")
	if out_dir == "":
		out_dir = ProjectSettings.globalize_path("res://proofs/r59/t/final_rooms")
	DirAccess.make_dir_recursive_absolute(out_dir)
	F2Tunables.persist = false
	R58Scope.register_f2()
	R59Scope.register_f2()
	F2Tunables.set_value(R58Scope.ROW_TUTORIAL, true)
	F2Tunables.set_value(R59Scope.ROW_TUTORIAL, true)  # the ROW itself (lane Y's kit asks R59Scope.tutorial(); a pin alone dressed Run 58's art)
	R58Lessons.pass59_pin = -1
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	RecordMode.launched = true
	RecordMode.state = &"clean"
	Story.bot_class = &"sword"
	_next()


func _next() -> void:
	if room != null:
		_save_room()
		room.queue_free()
		room = null
	i += 1
	if i >= n:
		for c: String in _holds.keys():
			var mx: int = 0
			for r: Variant in _holds[c] as Array:
				mx = maxi(mx, int((r as Array)[1]))
			print("R59T HOLDS %s max %d: %s" % [c, mx, str(_holds[c])])
		print("R59T FINAL ROOMS dir=%s" % out_dir)
		Kit.force_active = -1
		R58Lessons.pass59_pin = -1
		get_tree().quit(0)
		return
	Kit.reset_for_test()
	Kit.force_active = 1
	Kit.reset_story()
	T58.set_jump_lesson(i)
	room = (load(SCENE) as PackedScene).instantiate() as Node2D
	add_child(room)
	f = 0
	shots.clear()
	extra.clear()
	_lamp_f = -1
	_open_f = -1
	_want.clear()
	_late_done = false
	_late_f = -1
	_ended0 = -1


func _grab() -> Image:
	RenderingServer.force_draw(false)
	var img: Image = get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	img.linear_to_srgb()
	return img


func _sheet(imgs: Array[Image], cols: int) -> Image:
	var rows: int = int(ceil(float(imgs.size()) / float(cols)))
	var out: Image = Image.create(640 * cols, 360 * rows, false, Image.FORMAT_RGBA8)
	out.fill(Color(0.05, 0.03, 0.08))
	for k: int in imgs.size():
		var im: Image = imgs[k]
		if im.get_width() != 640 or im.get_height() != 360:
			im.resize(640, 360, Image.INTERPOLATE_NEAREST)
		out.blit_rect(im, Rect2i(0, 0, 640, 360), Vector2i((k % cols) * 640, (k / cols) * 360))
	return out


func _save_room() -> void:
	var id: String = String(room.call(&"room_id", i))
	while shots.size() < 3:
		shots.append(_grab())
	_sheet(shots, 3).save_png(out_dir.path_join("%02d_%s.png" % [i + 1, id]))
	if not extra.is_empty():
		var nm: String = "%02d_%s_%s.png" % [i + 1, id, "fight" if id == "spar" else "shot"]
		_sheet(extra, 3).save_png(out_dir.path_join(nm))
	print("R59T room %d %s stills %d extra %d" % [i + 1, id, shots.size(), extra.size()])


func _physics_process(_d: float) -> void:
	if room == null:
		return
	f += 1
	if f < 3:
		return
	var ls: R58Lessons = room.get(&"lessons") as R58Lessons
	var gates: Array = room.get(&"gates") as Array
	var hero: Hero = room.get(&"hero") as Hero
	var id: String = String(room.call(&"room_id", i))
	var g: R58Gate = gates[i] as R58Gate
	var parry_hold: bool = id == "parry" and not _late_done
	if parry_hold:
		_tick_late(ls, hero)
	else:
		room.call(&"bot_tick", null)
	if f == 30:
		shots.append(_grab())
	if _lamp_f < 0 and ls.reps[i] >= 1:
		_lamp_f = f
	if _lamp_f > 0 and f == _lamp_f + 8 and shots.size() == 1:
		shots.append(_grab())
	if _open_f < 0 and g.is_open():
		_open_f = f
	if _open_f > 0 and f == _open_f + 16:
		while shots.size() < 2:
			shots.append(_grab())
		shots.append(_grab())
	if id == "spar":
		_spar_shots(room.get(&"seren") as SerenSpar)
	if id == "parry":
		_parry_shots(ls, hero)
	var done: bool = (_open_f > 0 and f >= _open_f + 20) or f > 60 * 150
	if id == "spar" and _open_f > 0:
		done = f >= _open_f + 20
	if done:
		_next()


func _once(key: String) -> bool:
	if _want.has(key):
		return false
	_want[key] = true
	return true


func _spar_shots(s: SerenSpar) -> void:
	if s == null or not s.r59:
		return
	if s.state in [&"tell", &"attack", &"recover"] and String(s.clip).begins_with("r59_"):
		var dk: String = "%s:%d" % [s.clip, s._frame_index()]
		var rows: Array = _holds.get(String(s.clip), []) as Array
		if dk == _last_draw and not rows.is_empty():
			(rows.back() as Array)[1] = int((rows.back() as Array)[1]) + 1
		else:
			rows.append([s._frame_index(), 1])
		_holds[String(s.clip)] = rows
		_last_draw = dk
	else:
		_last_draw = ""
	if s.mode == &"spar" and s.r59_hp == s.r59_max and _once("bar"):
		_want["bar_f"] = f + 40
	if _want.has("bar_f") and f == int(_want["bar_f"]):
		extra.append(_grab())
	if s.state == &"tell" and s.state_f == 18 and _once("tell"):
		extra.append(_grab())
	if s.state == &"attack" and String(s.clip) == "r59_thrust" and s.state_f == 2 and _once("thrust"):
		extra.append(_grab())
	if s.state == &"attack" and String(s.clip) == "r59_cut" and s.state_f == 3 and _once("cut"):
		extra.append(_grab())
	if s.r59_third_n >= 1 and _once("third"):
		_want["third_f"] = f + 20
	if _want.has("third_f") and f == int(_want["third_f"]):
		extra.append(_grab())
	if s.r59_done() and _once("end"):
		_want["end_f"] = f + 10
	if _want.has("end_f") and f == int(_want["end_f"]):
		extra.append(_grab())


## The PARRY room's first gold shot taken on purpose with a LATE press (the timing bar tells it), then the skilled bot plays.
func _tick_late(ls: R58Lessons, hero: Hero) -> void:
	var th: R58Trainers.Thrower = ls.piece(i, "thrower") as R58Trainers.Thrower
	if th == null:
		_late_done = true
		return
	var spot: float = 640.0 * float(i) + 340.0
	if hero.global_position.x < spot - 3.0:
		Input.action_press(&"move_right")
	else:
		Input.action_release(&"move_right")
	if _ended0 < 0:
		_ended0 = th.shots_ended
	if _late_f < 0 and th.shots_ended > _ended0 and th.last_result == &"hit":
		_late_f = f
		Input.action_press(&"parry")
	elif _late_f > 0 and f == _late_f + 2:
		Input.action_release(&"parry")
	elif _late_f > 0 and f >= _late_f + 34:
		Input.action_release(&"move_right")
		_late_done = true


func _parry_shots(ls: R58Lessons, hero: Hero) -> void:
	var th: R58Trainers.Thrower = ls.piece(i, "thrower") as R58Trainers.Thrower
	if th == null:
		return
	if th.state == &"tell" and th.state_f == 24 and _once("ptell"):
		extra.append(_grab())
	if th.shot != null and is_instance_valid(th.shot) and not th.shot.returned and absf(th.shot.global_position.x - hero.global_position.x) < 90.0 and _once("flight"):
		extra.append(_grab())
	if th.shot != null and is_instance_valid(th.shot) and th.shot.returned and _once("back"):
		_want["back_f"] = f + 6
	if _want.has("back_f") and f == int(_want["back_f"]):
		extra.append(_grab())
	if _late_f > 0 and f == _late_f + 30 and _once("meter"):
		extra.append(_grab())
