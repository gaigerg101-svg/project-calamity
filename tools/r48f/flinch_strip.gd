extends Node
## Run 48 lane F: THE FLINCH STRIP PAIR for the lead's look. Three real landed hits on Desire (Desire._on_hit -> HitFeedback: the freeze, the outline
## flash, Run 47's 1 px jitter or, with F2 DESIRE > R48 FLINCH ON, the decaying shake), each hit once with the row OFF and once ON. Per hit, one PNG:
## every tick from the contact to 4 ticks after the freeze, a crop around Desire's drawing at 3x (nearest), the OFF row above the ON row.
##   python tools/godot_slot.py --timeout 200 -- --path . --resolution 640x360 --audio-driver Dummy --fixed-fps 60 res://tools/r48f/flinch_strip.tscn -- --cp=1 --out=<dir>
## (--cp=1 the Hall: side to side; --cp=3 the Fall: up and down). Linear 2D buffer -> sRGB before saving (as the walkthrough's grabs).

const HITS: int = 3  ## --hits=N overrides
const AFTER: int = 4
const PAD: int = 10
const SCALE: int = 3

var _room: FinaleRoom = null
var _out: String = "user://tests/r48_flinch_strip"
var _cp: int = 1


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--cp="):
			_cp = int(a.trim_prefix("--cp="))
		elif a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
	DirAccess.make_dir_recursive_absolute(_out)
	FinaleRoom.start_checkpoint = _cp
	FinaleRoom.skip_beats = true
	_room = (load("res://rooms/finale/finale.tscn") as PackedScene).instantiate() as FinaleRoom
	_room.name = "World"
	get_tree().root.add_child.call_deferred(_room)
	_run.call_deferred()


func _grab() -> Image:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	img.linear_to_srgb()
	img.convert(Image.FORMAT_RGB8)
	return img


## Desire's drawn body on screen (the body sprite's region at its canvas position), padded.
func _crop_rect(d: DesireFinale) -> Rect2i:
	var b: Sprite2D = d.visual.body
	var o: Vector2 = b.get_global_transform_with_canvas().origin + b.offset
	var r: Rect2i = Rect2i(Vector2i(o.round()) - Vector2i(PAD, PAD), Vector2i(b.region_rect.size) + Vector2i(PAD * 2, PAD * 2))
	return r.intersection(Rect2i(0, 0, 640, 360))


## One landed hit with the row set to `on`; returns the crops of every tick from the contact to AFTER ticks past the freeze.
func _hit(d: DesireFinale, on: bool) -> Array[Image]:
	F2Tunables.set_value(F2Tunables.R48_FLINCH, on)
	for i: int in 40:  # the last freeze over, the drawing settled
		await get_tree().physics_frame
	await get_tree().physics_frame
	var rect: Rect2i = _crop_rect(d)
	var info: HitInfo = HitInfo.new()
	info.attacker = _room.hero
	info.team = &"hero"
	info.damage = 1
	info.hitstop_f = 5
	d._on_hit(info)
	var n: int = d.hitstop_f
	var crops: Array[Image] = []
	var base: Vector2 = d.visual.position
	var trace: PackedStringArray = []
	crops.append((await _grab()).get_region(rect))
	trace.append("%s/%s/%d" % [str(d.visual.flinch_off), str(d.visual.position - base), d.hitstop_f])
	for t: int in n + AFTER:
		await get_tree().physics_frame
		crops.append((await _grab()).get_region(rect))
		trace.append("%s/%s/%d" % [str(d.visual.flinch_off), str(d.visual.position - base), d.hitstop_f])
	print("flinch_strip: trace (flinch_off / node offset / hitstop_f) " + " ".join(trace))
	print("flinch_strip: cp %d %s: freeze %d ticks, %d frames, crop %s" % [_cp, "ON" if on else "OFF", n, crops.size(), str(rect)])
	return crops


func _row(crops: Array[Image]) -> Image:
	var w: int = crops[0].get_width()
	var h: int = crops[0].get_height()
	var img: Image = Image.create(w * crops.size() + (crops.size() - 1), h, false, Image.FORMAT_RGB8)
	img.fill(Color(1, 0, 1))
	for i: int in crops.size():
		var c: Image = crops[i]
		img.blit_rect(c, Rect2i(0, 0, mini(w, c.get_width()), mini(h, c.get_height())), Vector2i(i * (w + 1), 0))
	return img


func _run() -> void:
	for i: int in 60:
		await get_tree().physics_frame
	_room.hero.invulnerable = true
	F2Tunables.set_value(&"desire_ai", false)
	var d: DesireFinale = _room.desire
	for k: int in HITS:
		var off: Array[Image] = await _hit(d, false)
		var on: Array[Image] = await _hit(d, true)
		var a: Image = _row(off)
		var b: Image = _row(on)
		var sheet: Image = Image.create(maxi(a.get_width(), b.get_width()), a.get_height() + b.get_height() + 2, false, Image.FORMAT_RGB8)
		sheet.fill(Color(1, 0, 1))
		sheet.blit_rect(a, Rect2i(Vector2i.ZERO, a.get_size()), Vector2i.ZERO)
		sheet.blit_rect(b, Rect2i(Vector2i.ZERO, b.get_size()), Vector2i(0, a.get_height() + 2))
		sheet.resize(sheet.get_width() * SCALE, sheet.get_height() * SCALE, Image.INTERPOLATE_NEAREST)
		var path: String = _out.path_join("flinch_cp%d_hit%d_off_over_on_3x.png" % [_cp, k + 1])
		sheet.save_png(path)
		print("flinch_strip: wrote %s" % ProjectSettings.globalize_path(path))
	F2Tunables.set_value(F2Tunables.R48_FLINCH, false)
	get_tree().quit(0)
