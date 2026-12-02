extends Node
## Run 23 lead: one still of the HUD's level rail (part filled) and one of the Trials results card with a kept and a beaten BEST.
## Windowed: python tools/godot_slot.py --timeout 120 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r23/lead_ui_still.tscn

const OUT: String = "res://proofs/r23/lead/"


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var room: Node = (load("res://rooms/combat/combat_lab.tscn") as PackedScene).instantiate()
	add_child(room)
	await _frames(20)
	var hero: Hero = room.get_node(^"Hero") as Hero
	var hud: Node = hero.get_node_or_null(^"HeroHud")
	if hud != null:
		hud.call(&"dismiss_card")
	Loadout.xp = 0
	Loadout.ichor = 7
	F2Tunables.set_value(Loadout.F2_LEVELS, true)
	Loadout.add_xp(8)
	await _physics(120)
	Loadout.add_xp(6)  # 14 of 20: part way to level 3
	await _physics(6)
	await _save("level_bar_after.png")
	room.queue_free()
	await _frames(4)
	# the card: a kept best time (4:00 beats this run's 4:22) and a beaten kill count (33 > 30)
	TrialsResults.best_path = "user://r23_still_best.cfg"
	var cfg: ConfigFile = ConfigFile.new()
	cfg.set_value("best", "time_s", 240)
	cfg.set_value("best", "kills", 30)
	var _e: Error = cfg.save(TrialsResults.best_path)
	Loadout.xp = 0
	Loadout.set_level(1)
	Loadout.add_xp(108)
	Loadout.moment.clear_card()
	Trials.active = true
	Trials.stats = {"kills": 33, "ichor": 108, "dropped": 108, "deaths": 0, "time_s": 262.0, "rooms": 3, "level_start": 1, "level": Loadout.level()}
	var card: Node = (load("res://rooms/trials/results.tscn") as PackedScene).instantiate()
	add_child(card)
	await _frames(40)
	await _save("results_card_after.png")
	get_tree().quit(0)


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().process_frame


func _physics(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _save(file: String) -> void:
	await RenderingServer.frame_post_draw
	var src: Image = get_viewport().get_texture().get_image()
	var img: Image = Image.create(src.get_width(), src.get_height(), false, Image.FORMAT_RGBA8)
	for y: int in src.get_height():
		for x: int in src.get_width():
			var c: Color = src.get_pixel(x, y).linear_to_srgb()
			c.a = 1.0
			img.set_pixel(x, y, c)
	img.save_png(ProjectSettings.globalize_path(OUT + file))
	print("[lead-still] saved %s" % file)
