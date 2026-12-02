extends Node
## Run 19 lane B: the hero's lit eye in the real Hall (checkpoint 1), Run 18's look (F2 EYE GLOW INSIDE THE HEAD off) beside Run 19's (on):
## 6 crops round his head each, 6x, one PNG.
##   python tools/godot_slot.py --timeout 200 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r19b/eye_stills.tscn -- --out=<abs png>

const FINALE: String = "res://rooms/finale/finale.tscn"
const S: int = 6
const C: int = 48
var out: String = ""


func _ready() -> void:
	Loadout.persist = false
	Loadout.save_path = ""
	F2Tunables.persist = false
	SkillNodes.persist = false
	GrimoireHelp.persist = false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	FinaleRoom.start_checkpoint = 1
	FinaleRoom.skip_beats = true
	var room: FinaleRoom = (load(FINALE) as PackedScene).instantiate() as FinaleRoom
	room.name = "World"
	get_tree().root.add_child.call_deferred(room)
	for i: int in 20:
		await get_tree().physics_frame
	room.hero.extra_iframes = true
	var sheet: Image = Image.create(6 * C * S, 2 * C * S, false, Image.FORMAT_RGBA8)
	for k: int in 6:
		for row: int in 2:
			F2Tunables.set_value(EyeTrail.INSIDE_ROW, row == 1)
			for i: int in 5:
				await get_tree().physics_frame
			await RenderingServer.frame_post_draw
			var cam: Camera2D = get_viewport().get_camera_2d()
			var e: EyeTrail = EyeTrail.of(room.hero)
			var scr: Vector2 = get_viewport().get_canvas_transform() * e.eye
			var r: Rect2i = Rect2i(int(scr.x) - C / 2, int(scr.y) - C / 2 + 8, C, C)
			var img: Image = get_viewport().get_texture().get_image()
			img.convert(Image.FORMAT_RGBA8)
			img.linear_to_srgb()  # the 2D buffer is linear (HDR 2D)
			r = r.intersection(Rect2i(0, 0, img.get_width(), img.get_height()))
			var crop: Image = img.get_region(r)
			crop.convert(Image.FORMAT_RGBA8)
			crop.resize(crop.get_width() * S, crop.get_height() * S, Image.INTERPOLATE_NEAREST)
			sheet.blit_rect(crop, Rect2i(0, 0, crop.get_width(), crop.get_height()), Vector2i(k * C * S, row * C * S))
	sheet.save_png(out)
	get_tree().quit(0)
