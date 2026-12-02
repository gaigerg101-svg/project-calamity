extends "res://tools/r58t/check_b.gd"
## Run 61 O: check_b (a bot plays rooms --from to --to of the yard) with STORY > R61 YARD set for the run: `--yard=1` ON, `--yard=0` OFF,
## absent = the row's default. The value lives in memory only (a headless run neither reads nor writes the saved F2 file).
## Stills (a windowed run only): `--shots=<abs dir>` grabs the view (force_draw, linear -> sRGB, PNG) as he enters each room, on every lamp
## of the room he is in and 20 ticks after it, every `--every=<ticks>` (0 = none), and 30 ticks after the last gate opened (the run then ends).

var shots_dir: String = ""
var every: int = 0
var _reps_seen: int = -1
var _room_seen: int = -1
var _pending: Array[int] = []  ## ticks at which to grab
var _finishing: int = -1
var _done_flag: bool = false


func _ready() -> void:
	F2Tunables.persist = false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--yard="):
			F2Tunables.set_value(R61Scope.ROW_YARD, a.trim_prefix("--yard=") == "1")
		elif a.begins_with("--shots="):
			shots_dir = a.trim_prefix("--shots=")
		elif a.begins_with("--every="):
			every = int(a.trim_prefix("--every="))
	if shots_dir != "":
		DirAccess.make_dir_recursive_absolute(shots_dir)
	print("R61O run_room yard %s" % R61Scope.yard())
	super()


func _physics_process(d: float) -> void:
	if _finishing >= 0:
		_finishing -= 1
		_grab_due()
		if _finishing == 0:
			_grab("end")
			super._finish(_done_flag)
		return
	super(d)
	if room == null or shots_dir == "":
		return
	var ls: R58Lessons = room.get(&"lessons") as R58Lessons
	var ci: int = int(room.get(&"cur_room"))
	if ls == null or ci < 0 or ci >= ls.reps.size():
		return
	if ci != _room_seen:
		_room_seen = ci
		_reps_seen = ls.reps[ci]
		_pending.append(f + 20)
	if ls.reps[ci] != _reps_seen:
		_reps_seen = ls.reps[ci]
		_grab("r%02d_lamp%d" % [ci, _reps_seen])
		_pending.append(f + 20)
	if every > 0 and f % every == 0:
		_grab("t")
	_grab_due()


func _finish(done: bool) -> void:
	if shots_dir == "" or _finishing >= 0:
		super(done)
		return
	_done_flag = done
	_finishing = 30
	_pending.append(f + 1)


func _grab_due() -> void:
	for at: int in _pending.duplicate():
		if f >= at:
			_pending.erase(at)
			_grab("after")


func _grab(tag: String) -> void:
	if shots_dir == "" or DisplayServer.get_name() == "headless":
		return
	RenderingServer.force_draw()
	var img: Image = get_viewport().get_texture().get_image()
	if img == null:
		return
	img.convert(Image.FORMAT_RGBA8)
	img.linear_to_srgb()
	img.convert(Image.FORMAT_RGB8)
	img.save_png(shots_dir.path_join("f%05d_%s.png" % [f, tag]))
