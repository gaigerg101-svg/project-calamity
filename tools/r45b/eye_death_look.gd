extends Node
## Run 45 lane B (reserve): 1x stills of the Warden's Eye's death on the one system, one every --step ticks from the killing blow (the stage of tools/r42e/eye_stage.gd: flat stone, no arena art).
##   python tools/godot_slot.py --timeout 200 -- --path . --resolution 640x360 --windowed --fixed-fps 60 --audio-driver Dummy res://tools/r45b/eye_death_look.tscn -- --out=<abs dir> [--step=6] [--ticks=190] [--f2.r45b_boss_death=false]

var out: String = ""
var step: int = 6
var ticks: int = 190
var pins: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	SkillNodes.persist = false
	Beats.persist = false
	HeroHud.card_seen = true
	HeroHud.enabled = false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--step="):
			step = int(a.substr(7))
		elif a.begins_with("--ticks="):
			ticks = int(a.substr(8))
		elif a.begins_with("--f2."):
			var kv: PackedStringArray = a.substr(5).split("=")
			pins[StringName(kv[0])] = kv[1] == "true"
	DirAccess.make_dir_recursive_absolute(out)
	await get_tree().process_frame
	BossDeath.register_f2()
	R43Soldiers.register_f2()
	F2Tunables.set_value(BossDeath.ROW, true)
	for k: StringName in pins.keys():
		F2Tunables.set_value(k, bool(pins[k]))
	Loadout.test_mode = true
	var st: Dictionary = EyeStage.build(get_tree(), 700.0)
	var hero: Hero = st["hero"] as Hero
	var eye: WardenEye = st["eye"] as WardenEye
	hero.invulnerable = true
	var cam: Camera2D = Camera2D.new()
	cam.position = Vector2(eye.lens.x - 60.0, 236.0)
	(st["world"] as Node).add_child(cam)
	cam.make_current()
	hero.global_position = Vector2(eye.lens.x - 190.0, 336.0)
	eye.begin_fight()
	eye.gap_f = 100000
	for _i: int in 30:
		await get_tree().physics_frame
	eye._begin_choice()
	for _i: int in 20:
		await get_tree().physics_frame
	await _shot("plea")
	eye._begin_kill()
	var n: int = 0
	for i: int in ticks:
		await get_tree().physics_frame
		if i % step == 0:
			await _shot("t%03d" % i)
			n += 1
	print("R45B EYE LOOK ", n, " -> ", out)
	get_tree().quit()


func _shot(tag: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	ColliderDump.to_srgb8(img)
	img.save_png(out.path_join("%s.png" % tag))
