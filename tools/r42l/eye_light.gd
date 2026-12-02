extends Node
## Run 42 lane L: the Warden's Eye on lane A's REAL arena (rooms/boss/wasteland_eye.tscn), 1x stills of the searchlight with the place light ON / OFF: pale sweep, crimson warning, the guns.
##   python tools/godot_slot.py --timeout 200 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r42l/eye_light.tscn -- --out=<abs dir> [--off=1] [--hx=1100]
var out: String = ""
var off: bool = false
var hx: float = 1100.0
var arena: EyeArena = null
var eye: Node2D = null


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
		elif a == "--off=1":
			off = true
		elif a.begins_with("--hx="):
			hx = float(a.substr(5))
	DirAccess.make_dir_recursive_absolute(out)
	await get_tree().process_frame
	PlaceLights.register_f2()
	F2Tunables.set_value(PlaceLights.ROW, not off)
	F2Tunables.set_value(PlaceLights.GLOW_ROW, not off)
	Kit.force_active = 1
	Kit.reset_story()
	for k: String in "weapon,parry,dash,double_jump,grapple".split(",", false):
		Kit.unlock(StringName(k))
	WastelandRoom.entry = Vector2(hx, 330.0)
	arena = (load(EyeArena.SCENE) as PackedScene).instantiate() as EyeArena
	get_tree().root.add_child(arena)
	get_tree().current_scene = arena
	await _phys(60)
	arena.hero.invulnerable = true
	eye = arena.eye
	print("EYE LIGHT eye=", eye, " place_lights=", PlaceLights.of(get_tree()) != null, " off=", off)
	if eye != null and eye.has_method(&"begin_fight"):
		eye.call(&"begin_fight")
	await _phys(30)
	eye.set(&"gap_f", 0)
	(eye.get(&"forced_queue") as Array).append(&"sweep")
	var shaft: Node2D = eye.get(&"shaft") as Node2D
	var n: int = 0
	while n < 900 and not (shaft != null and shaft.visible):
		await _phys(1)
		n += 1
	await _phys(30)
	await _shot("sweep_pale")
	n = 0
	while n < 900 and not bool(shaft.get(&"warn")):
		await _phys(1)
		n += 1
	await _phys(2)
	await _shot("sweep_warn")
	n = 0
	while n < 300 and not bool(shaft.get(&"fire")):
		await _phys(1)
		n += 1
	await _phys(2)
	await _shot("sweep_fire")
	var pl: PlaceLights = PlaceLights.of(get_tree())
	print("EYE LIGHT done pool_lights=", pl.lights.size() if pl != null else -1)
	get_tree().quit(0)


func _phys(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _shot(tag: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	ColliderDump.to_srgb8(img)
	img.save_png(out.path_join("%s%s.png" % [("off_" if off else "on_"), tag]))
