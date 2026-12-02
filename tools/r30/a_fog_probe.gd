extends Node
## Run 30 lane A: the ground fog in a story space (rooms/story/spaces/<id>.tscn with a GroundFog child): the hero walks right at run
## speed from HeroSpot, the camera follows (the space's CamLeft..CamRight), a still every --every ticks; then stands 60 ticks (the wake
## closing). Measures the frame time of the fog pass (the fog's strip on vs off, 120 ticks each) and prints "A FOG ms_on=.. ms_off=..".
##   python tools/godot_slot.py --timeout 150 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r30/a_fog_probe.tscn -- --out=<abs dir> --space=training

const HERO: String = "res://game/actors/hero.tscn"

var out: String = ""
var space_id: String = "training"
var every: int = 10
var from_x: float = -1.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	SkillNodes.persist = false
	Beats.persist = false
	HeroHud.card_seen = true
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--space="):
			space_id = a.substr(8)
		elif a.begins_with("--from="):
			from_x = float(a.substr(7))
		elif a.begins_with("--every="):
			every = int(a.substr(8))
	DirAccess.make_dir_recursive_absolute(out)
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	await get_tree().process_frame
	var world: Node2D = Node2D.new()
	world.name = "World"
	get_tree().root.add_child(world)
	get_tree().current_scene = world
	var sp: StorySpace = (load("res://rooms/story/spaces/%s.tscn" % space_id) as PackedScene).instantiate() as StorySpace
	world.add_child(sp)
	var fx: Node2D = Node2D.new()
	fx.name = "Effects"
	fx.add_to_group(&"fx_layer")
	world.add_child(fx)
	var hero: Hero = (load(HERO) as PackedScene).instantiate() as Hero
	world.add_child(hero)
	hero.invulnerable = true
	var cam: Camera2D = Camera2D.new()
	world.add_child(cam)
	cam.make_current()
	var x: float = sp.spot(&"HeroSpot").x if from_x < 0.0 else from_x
	var x_end: float = minf(float(sp.room_w) - 40.0, x + 520.0)
	var cl: float = sp.spot(&"CamLeft").x
	var cr: float = sp.spot(&"CamRight").x
	var t: int = 0
	var n: int = 0
	while x < x_end or t < 400:
		if x < x_end:
			x += 2.0
		hero.global_position = Vector2(x, float(sp.floor_y))
		hero.velocity = Vector2.ZERO
		cam.global_position = Vector2(roundf(clampf(x, cl, cr)), 180.0)
		await get_tree().physics_frame
		t += 1
		if t % every == 0:
			await RenderingServer.frame_post_draw
			var img: Image = get_viewport().get_texture().get_image()
			img.convert(Image.FORMAT_RGBA8)
			img.linear_to_srgb()
			img.save_png(out.path_join("fog_%04d.png" % t))
			n += 1
	var fog: GroundFog = sp.find_child("GroundFog", true, false) as GroundFog
	var ms_on: float = await _ms(120)
	if fog != null:
		fog.strip.visible = false
	var ms_off: float = await _ms(120)
	print("A FOG frames=%d ms_on=%.3f ms_off=%.3f fog=%s" % [n, ms_on, ms_off, str(fog != null)])
	get_tree().quit(0)


func _ms(frames: int) -> float:
	var sum: float = 0.0
	for i: int in frames:
		await RenderingServer.frame_post_draw
		sum += RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid())
	return sum / float(frames)
