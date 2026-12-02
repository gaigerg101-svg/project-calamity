extends Node
## Run 13 lane B: in-engine stills of Desire's finale clips: the real DesireVisual on a dark sky, each clip played from its first tick, every drawing captured once (3x crops).
## Run: python tools/godot_slot.py --timeout 120 -- --path . --resolution 1920x1080 res://tools/pixellab/r13_desire_stills.tscn -- --out=proofs/r13/b/desire_game
## Writes nothing but the stills (no user:// file is touched).

const CLIPS: Array[StringName] = [&"calamity_idle", &"calamity_throw", &"calamity_slash", &"grab", &"clash", &"tumble", &"three_gifts", &"last_gift", &"dive_bomb", &"final_pose", &"idle", &"tele"]

var _out: String = "proofs/r13/b/desire_game"
var _v: DesireVisual = null
var _cam: Camera2D = null
var _i: int = -1
var _t: int = 0
var _seen: Dictionary = {}
var _shots: Array[Image] = []
var _labels: Array[String] = []


func _ready() -> void:
	F2Tunables.persist = false  # before anything else: a windowed run must never write GG's user:// files
	Loadout.persist = false
	Loadout.save_path = ""
	SkillNodes.persist = false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
	var bg: ColorRect = ColorRect.new()
	bg.color = Color("1b1c2a")
	bg.position = Vector2(-1000, -1000)
	bg.size = Vector2(3000, 3000)
	add_child(bg)
	_v = DesireVisual.new()
	_v.position = Vector2(320, 260)
	add_child(_v)
	_cam = Camera2D.new()
	_cam.position = Vector2(320, 220)
	add_child(_cam)
	_cam.make_current()
	_next()


func _next() -> void:
	_i += 1
	_t = 0
	_seen.clear()
	if _i >= CLIPS.size():
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://" + _out))
		for j: int in _shots.size():
			_shots[j].save_png("res://%s/%03d_%s.png" % [_out, j, _labels[j]])
		print("r13_desire_stills: %d stills -> %s" % [_shots.size(), _out])
		get_tree().quit()
		return
	if not _v.has_anim(CLIPS[_i]):
		print("MISSING ", CLIPS[_i])
		_next()
		return
	_v.play(CLIPS[_i])


func _physics_process(_delta: float) -> void:
	if _i < 0 or _i >= CLIPS.size():
		return
	var a: StringName = CLIPS[_i]
	if _t > 0:
		_v.tick()
	_t += 1
	var d: int = _v.drawing
	if not _seen.has(d):
		_seen[d] = true
		await RenderingServer.frame_post_draw
		_grab("%s_d%03d_t%03d" % [a, d, _t])
	if _t >= _v.anim_ticks(a):
		_next()


func _grab(label: String) -> void:
	var img: Image = get_viewport().get_texture().get_image()
	var k: int = maxi(1, img.get_width() / 640)
	var sp: Vector2 = _v.get_global_transform_with_canvas().origin
	var r: Rect2i = Rect2i(int(sp.x * float(k)) - 64 * k, int(sp.y * float(k)) - 104 * k, 128 * k, 112 * k).intersection(Rect2i(0, 0, img.get_width(), img.get_height()))
	var crop: Image = img.get_region(r)
	var out: Image = Image.create(crop.get_width(), crop.get_height(), false, Image.FORMAT_RGBA8)  # the project renders 2D in HDR: the viewport texture is linear
	for y: int in crop.get_height():
		for x: int in crop.get_width():
			var c: Color = crop.get_pixel(x, y).linear_to_srgb()
			c.a = 1.0
			out.set_pixel(x, y, c)
	out.resize(out.get_width() * 2 / k, out.get_height() * 2 / k, Image.INTERPOLATE_NEAREST)
	_shots.append(out)
	_labels.append(label)
