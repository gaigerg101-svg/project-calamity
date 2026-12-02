extends Node2D
## Run 18 lane B: the tall form's p1_* clips played by the real DesireVisual (body + glow layer, the gold tell) at 1x on the night colour,
## floating 40 px over a floor line with the hero's idle drawing beside it for size. Saves a 220 x 170 crop every `--every` ticks:
##   python tools/godot_slot.py --timeout 300 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r18b/p1_shots.tscn -- --out=<abs dir> [--clips=a,b] [--every=2]
## Writes <out>/<clip>_<tick>.png. Never writes GG's files: every persist switch is off first.

const FLOOR_Y: float = 320.0
const LIFT: float = 40.0
const CROP: Vector2i = Vector2i(220, 170)

var out: String = ""
var clips: PackedStringArray = PackedStringArray(["p1_idle", "p1_drift", "p1_cast_a", "p1_cast_a_release", "p1_cast_recover", "p1_cast_b", "p1_cast_b_release",
	"p1_cast_c", "p1_cast_c_release", "p1_lunge_windup", "p1_lunge", "p1_lunge_recover", "p1_hurt", "p1_blink_out", "p1_blink_in", "p1_stagger"])
var every: int = 2
var lift: float = LIFT  ## --lift=0: on the floor (the crawl)
var speed: float = 0.0  ## --speed=px/tick: the node walks right (the crawl), floor ticks every 16 px show any slide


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
		elif a.begins_with("--lift="):
			lift = float(a.substr(7))
		elif a.begins_with("--speed="):
			speed = float(a.substr(8))
		elif a.begins_with("--every="):
			every = maxi(1, int(a.substr(8)))
	if out == "":
		out = ProjectSettings.globalize_path("res://proofs/r18/b/p1_game")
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
	for k: int in 40:  # floor ticks (a planted foot must stay on its tick)
		var tk: ColorRect = ColorRect.new()
		tk.color = Color("766c98")
		tk.position = Vector2(float(k * 16), FLOOR_Y + 1.0)
		tk.size = Vector2(1.0, 3.0)
		add_child(tk)
	var him: Sprite2D = Sprite2D.new()
	him.texture = load("res://assets/approved/hero_pl/idle.png") as Texture2D
	him.centered = false
	him.region_enabled = true
	him.region_rect = Rect2(0.0, 0.0, 64.0, 64.0)
	him.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	him.position = Vector2(330.0, FLOOR_Y - 60.0)
	add_child(him)
	var v: DesireVisual = DesireVisual.new()
	add_child(v)
	v.position = Vector2(250.0 if speed <= 0.0 else 120.0, FLOOR_Y - lift)
	for clip: String in clips:
		if not v.has_anim(StringName(clip)):
			push_error("p1_shots: no clip %s" % clip)
			continue
		v.play(StringName(clip))
		var n: int = v.anim_ticks(StringName(clip))
		for t: int in n:
			if clip == "p1_lunge_windup":
				v.set_tell(&"gold" if t >= 14 else &"")
			elif clip == "p1_lunge":
				v.set_tell(&"gold")
				v.position.x += 4.0
			elif clip == "p1_lunge_recover":
				v.set_tell(&"")
				if t < 10:
					v.position.x += 1.0
			if clip.begins_with("crawl"):
				v.position.x = roundf(120.0 + speed * float(t))
			await RenderingServer.frame_post_draw
			if t % every == 0:
				var img: Image = get_viewport().get_texture().get_image()
				var at: Vector2i = Vector2i(int(v.position.x) - CROP.x / 2 + 20, int(FLOOR_Y) + 10 - CROP.y)
				at.x = clampi(at.x, 0, 640 - CROP.x)
				img.get_region(Rect2i(at, CROP)).save_png(out.path_join("%s_%03d.png" % [clip, t]))
			v.tick()
		if clip == "p1_lunge_recover":
			v.position.x = 250.0
	get_tree().quit(0)
