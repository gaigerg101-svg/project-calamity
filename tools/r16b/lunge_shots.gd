extends Node2D
## Run 16 lane B: Desire's clips played by the real DesireVisual (body + glow layer, the gold tell, flip_h) in a bare dark room at 640x360, moved
## the way the contract moves it, and saved as crops round it: the look-at-it-in-the-game check for drawings no AI plays yet.
##   python tools/godot_slot.py --timeout 300 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r16b/lunge_shots.tscn -- --out=<abs dir> [--clips=a,b,c] [--loop=2]
## Writes <out>/<side>_<tick>.png (240x140 crops, its feet at the crop's bottom middle) every 5 ticks, and every tick while it flies.
## Never writes GG's files: every persist switch is off first.

const FLOOR_Y: float = 300.0
const CROP: Vector2i = Vector2i(240, 180)

var out: String = ""
var clips: PackedStringArray = PackedStringArray(["lunge_windup", "lunge_strike", "lunge_recover"])
var loops: int = 1
var form: StringName = &""  ## --form=true: the true form's sheet


func _ready() -> void:
	Loadout.persist = false
	Loadout.save_path = ""
	F2Tunables.persist = false
	SkillNodes.persist = false
	GrimoireHelp.persist = false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--clips="):
			clips = a.substr(8).split(",")
		elif a.begins_with("--form="):
			form = StringName(a.substr(7))
		elif a.begins_with("--loop="):
			loops = int(a.substr(7))
	if out == "":
		out = ProjectSettings.globalize_path("res://proofs/r16b/lunge_game")
	DirAccess.make_dir_recursive_absolute(out)
	var bg: ColorRect = ColorRect.new()
	bg.color = Color("1a1526")
	bg.size = Vector2(640.0, 360.0)
	add_child(bg)
	var line: ColorRect = ColorRect.new()
	line.color = Color("4a4166")
	line.position = Vector2(0.0, FLOOR_Y)
	line.size = Vector2(640.0, 1.0)
	add_child(line)
	var him: Sprite2D = Sprite2D.new()  # the hero's idle drawing, for size (not the live hero: this is a look at Desire's drawings)
	him.texture = load("res://assets/approved/hero_pl/idle.png") as Texture2D
	him.centered = false
	him.region_enabled = true
	him.region_rect = Rect2(0.0, 0.0, 64.0, 64.0)
	him.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	him.position = Vector2(320.0 - 32.0, FLOOR_Y - 60.0)
	add_child(him)
	for side: int in [1, -1]:
		await _run(side)
	get_tree().quit(0)


func _run(side: int) -> void:
	var v: DesireVisual = DesireVisual.new()
	add_child(v)
	if form != &"":
		v.set_form(form)
	v.set_flipped(side < 0)
	v.position = Vector2(150.0 if side > 0 else 490.0, FLOOR_Y)
	var lunge: bool = clips[0] == "lunge_windup"
	var t: int = 0
	for _n: int in loops:
		for clip: String in clips:
			v.play(StringName(clip))
			for _k: int in v.anim_ticks(StringName(clip)):
				if lunge:
					if t == 10:
						v.set_tell(&"gold")  # the contract: gold_from 10, gold_to 44
					elif t == 44:
						v.set_tell(&"")
					if t >= 44 and t < 52:
						v.position.x += float(side) * 30.0  # 240 px in the 8 travel ticks (the contract allows up to 320)
					elif t >= 52 and t < 60 and t % 2 == 0:
						v.position.x += float(side) * 2.0  # the 10 px skid, in whole pixels
				await RenderingServer.frame_post_draw
				if t % 5 == 0 or (lunge and t >= 42 and t <= 56):
					var img: Image = get_viewport().get_texture().get_image()
					var at: Vector2i = Vector2i(int(v.position.x) - CROP.x / 2, int(FLOOR_Y) + 6 - CROP.y)
					at.x = clampi(at.x, 0, 640 - CROP.x)
					img.get_region(Rect2i(at, CROP)).save_png(out.path_join("%s_%03d.png" % ["r" if side > 0 else "l", t]))
				v.tick()
				t += 1
	v.queue_free()
	await RenderingServer.frame_post_draw
