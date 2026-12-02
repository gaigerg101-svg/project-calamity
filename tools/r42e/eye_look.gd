extends Node
## Run 42 lane E: 1x stills of the Warden's Eye on the stage (EyeStage: flat stone, no art): the sweep pale / crimson / the guns, the mortar line, the pipe burst, the drones, the cover breaker, the bolt's gold glint,
## the overheat, the choice, the spared beacon. 640x360, camera at (--cx, 236).
##   python tools/godot_slot.py --timeout 200 -- --path . --resolution 640x360 --windowed --fixed-fps 60 --audio-driver Dummy res://tools/r42e/eye_look.tscn -- --out=<dir>

var out: String = "user://eye_look"
var hero: Hero
var eye: WardenEye
var cam: Camera2D
var n: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	SkillNodes.persist = false
	Beats.persist = false
	HeroHud.card_seen = true
	HeroHud.enabled = false
	var cx: float = 820.0
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--cx="):
			cx = float(a.substr(5))
	DirAccess.make_dir_recursive_absolute(out)
	await get_tree().process_frame
	R43Soldiers.register_f2()  # Run 43 E: --motion=1 pins F2 BOSSES > R43 EYE MOTION ON (the animated clips)
	if OS.get_cmdline_user_args().has("--motion=1"):
		F2Tunables.set_value(R43Soldiers.EYE_ROW, true)
	Loadout.test_mode = true
	var st: Dictionary = EyeStage.build(get_tree(), 700.0)
	hero = st["hero"] as Hero
	eye = st["eye"] as WardenEye
	hero.invulnerable = true
	cam = Camera2D.new()
	cam.position = Vector2(cx, 236.0)
	(st["world"] as Node).add_child(cam)
	cam.make_current()
	eye.begin_fight()
	eye.gap_f = 100000
	await _phys(30)
	if OS.get_cmdline_user_args().has("--angles=1"):  # the shaft at three angles (the lead's ask): hero far left, right of the mast, far right
		for hx: float in [400.0, 1050.0, 1520.0]:
			cam.position.x = clampf((hx + 960.0) * 0.5, 480.0, 1280.0)
			hero.global_position = Vector2(hx, 336.0)
			eye.forced_queue.append(&"sweep")
			eye.gap_f = 0
			await _until(func() -> bool: return eye.move_id == &"sweep" and eye.shaft.visible and eye.mv.has("aim") and absf((eye.mv["aim"] as Vector2).x - hero.global_position.x) < 30.0, 900)
			await _phys(4)
			await _shot("angle_%d" % int(hx))
			await _until(func() -> bool: return eye.state == &"idle", 600)
		print("R42E EYE LOOK ", n, " -> ", out)
		get_tree().quit()
		return
	await _shot("idle")
	# the sweep: pale, crimson warning, the guns
	eye.forced_queue.append(&"sweep")
	eye.gap_f = 0
	await _until(func() -> bool: return eye.shaft.visible and not eye.shaft.warn, 80)
	await _phys(30)
	hero.global_position = Vector2(700.0, 336.0)
	await _shot("sweep_pale")
	await _until(func() -> bool: return eye.shaft.warn, 600)
	await _shot("sweep_warn")
	await _until(func() -> bool: return eye.shaft.fire, 200)
	await _shot("sweep_fire")
	await _until(func() -> bool: return eye.state == &"idle", 200)
	eye.forced_queue.append(&"mortar")
	eye.gap_f = 0
	await _until(func() -> bool: return eye.move_id == &"mortar" and eye.move_t >= 24, 120)
	await _shot("mortar_marks_hot")
	await _until(func() -> bool: return eye.move_t >= 62, 120)
	await _shot("mortar_shells")
	await _until(func() -> bool: return eye.state == &"idle", 200)
	eye.forced_queue.append(&"pipe")
	eye.gap_f = 0
	await _until(func() -> bool: return eye.move_id == &"pipe" and eye.move_t >= 28, 120)
	await _shot("pipe_bulge")
	await _until(func() -> bool: return eye.move_t >= 52, 120)
	await _shot("pipe_burst")
	await _until(func() -> bool: return eye.state == &"idle", 200)
	eye.forced_queue.append(&"drones")
	eye.gap_f = 0
	await _until(func() -> bool: return eye.move_id == &"drones" and eye.move_t >= 24, 120)
	await _shot("drones_lines")
	await _until(func() -> bool: return eye.move_t >= 52, 120)
	await _shot("drones_flares")
	await _until(func() -> bool: return eye.state == &"idle", 300)
	eye.forced_queue.append(&"cover")
	eye.gap_f = 0
	await _until(func() -> bool: return eye.move_id == &"cover" and eye.move_t >= 30, 120)
	await _shot("cover_sag")
	await _until(func() -> bool: return eye.state == &"idle", 200)
	hero.global_position = Vector2(560.0, 336.0)
	eye.forced_queue.append(&"bolt")
	eye.gap_f = 0
	await _until(func() -> bool: return eye.move_id == &"bolt" and eye.move_t >= 30, 120)
	await _shot("bolt_gold_glint")
	await _until(func() -> bool: return eye.bolt != null and is_instance_valid(eye.bolt), 60)
	await _phys(20)
	await _shot("bolt_flying")
	if is_instance_valid(eye.bolt):
		eye.bolt.on_parried(hero)
	await _until(func() -> bool: return eye.state == &"overheat", 200)
	await _phys(20)
	await _shot("overheat")
	eye.health.hp = 1
	eye._begin_choice()
	hero.global_position = eye.valve_pos() + Vector2(-40.0, 0.0)
	await _phys(20)
	cam.position.x = 1250.0
	await _shot("choice_valve")
	eye._begin_spare()
	await _phys(100)
	cam.position.x = 960.0
	await _shot("spared_beacon")
	print("R42E EYE LOOK ", n, " -> ", out)
	get_tree().quit()


func _until(c: Callable, max_f: int) -> void:
	var g: int = 0
	while not bool(c.call()) and g < max_f:
		await get_tree().physics_frame
		g += 1


func _shot(stop: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	img.save_png("%s/eye_%02d_%s.png" % [out, n, stop])
	n += 1


func _phys(k: int) -> void:
	for i: int in k:
		await get_tree().physics_frame
