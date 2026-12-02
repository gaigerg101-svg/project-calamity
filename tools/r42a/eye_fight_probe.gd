extends Node
## Run 42 A: 6 stills at 1x of THE WARDEN'S EYE fight in the REAL arena (rooms/boss/wasteland_eye.tscn, my art, E's Eye with its row forced ON): the approach holding on the dark mast, the sweep, the shaft stopped by a pit's lip
## with him in it, the bolt parried and the lamp sagged (overheat), the kill/spare choice at the valve, the road out after the choice.
##   python tools/godot_slot.py --timeout 300 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r42a/eye_fight_probe.tscn -- --out=<abs dir> [--result=killed|spared]

var out: String = ""
var result: String = "spared"
var room: EyeArena = null
var n: int = 0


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
		elif a.begins_with("--result="):
			result = a.substr(9)
	DirAccess.make_dir_recursive_absolute(out)
	await get_tree().process_frame
	Kit.force_active = 1
	Kit.reset_story()
	for k: String in "weapon,parry,dash,double_jump,grapple".split(",", false):
		Kit.unlock(StringName(k))
	Loadout.test_mode = true
	R42Enemies.register_f2()
	WastelandRoom.register_f2()
	F2Tunables.set_value(R42Enemies.EYE_ROW, true)
	EyeArena.reset_for_test()
	WastelandRoom.entry = Vector2.INF
	var sc: Node = (load(EyeArena.SCENE) as PackedScene).instantiate()
	get_tree().root.add_child(sc)
	get_tree().current_scene = sc
	room = sc as EyeArena
	await _phys(2)
	room.hero.invulnerable = true
	# 1. the approach: held; the camera pans out and rests on the dark mast
	await _until(func() -> bool: return room.approach_log.has("pan"), 300)
	await _phys(190)
	await _shot("approach_hold_on_the_dark_mast")
	await _until(func() -> bool: return room.approach_f < 0, 600)
	var eye: WardenEye = room.eye as WardenEye
	eye.gap_f = 100000
	room.hero.global_position = Vector2(700.0, 336.0)
	room.cam.reset()
	await _phys(30)
	# 2. the sweep (pale, then the warning)
	eye.forced_queue.append(&"sweep")
	eye.gap_f = 0
	await _until(func() -> bool: return eye.shaft.visible and not eye.shaft.warn, 120)
	await _phys(40)
	await _shot("sweep_pale_shaft")
	await _until(func() -> bool: return eye.state == &"idle", 700)
	# 3. the lock on him in a pit: the shaft rests on a body under the lip; he stands in the pit's shade, then out of it
	room.hero.global_position = Vector2(560.0, 400.0)
	room.cam.reset()
	eye.forced_queue.append(&"sweep")
	eye.gap_f = 0
	await _until(func() -> bool: return eye.shaft.warn, 900)
	await _phys(6)
	await _shot("shaft_locking_him_in_a_pit")
	await _until(func() -> bool: return eye.state == &"idle", 700)
	# 4. the bolt parried: the lamp overheats and sags
	eye.gap_f = 100000
	room.hero.global_position = Vector2(780.0, 336.0)
	room.cam.reset()
	eye.forced_queue.append(&"bolt")
	eye.gap_f = 0
	await _until(func() -> bool: return eye.move_id == &"bolt" and eye.move_t >= 30, 200)
	await _until(func() -> bool: return eye.bolt != null and is_instance_valid(eye.bolt), 80)
	await _phys(15)
	if is_instance_valid(eye.bolt):
		eye.bolt.on_parried(room.hero)
	await _until(func() -> bool: return eye.state == &"overheat", 200)
	await _phys(25)
	await _shot("bolt_parried_lamp_sagged")
	# 5. the choice at the valve
	eye.health.hp = 1
	eye._begin_choice()
	room.hero.global_position = eye.valve_pos() + Vector2(-40.0, 0.0)
	room.cam.reset()
	await _phys(25)
	await _shot("choice_at_the_valve")
	if result == "killed":
		eye._begin_kill()
	else:
		eye._begin_spare()
	await _until(func() -> bool: return EyeArena.result_memory != &"", 400)
	await _phys(EyeArena.GATE_OPEN_F + 40)
	room.hero.global_position = Vector2(1880.0, 280.0)
	room.cam.reset()
	await _phys(40)
	await _shot("road_out_after_the_choice_%s" % result)
	print("R42A EYE FIGHT ", n, " -> ", out, " result ", result, " log ", EyeArena.log)
	get_tree().quit()


func _until(c: Callable, max_f: int) -> void:
	var g: int = 0
	while not bool(c.call()) and g < max_f:
		await get_tree().physics_frame
		g += 1


func _phys(k: int) -> void:
	for i: int in k:
		await get_tree().physics_frame


func _shot(tag: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	ColliderDump.to_srgb8(img)
	img.save_png("%s/fight_%02d_%s.png" % [out, n, tag])
	n += 1
