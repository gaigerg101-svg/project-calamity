extends Node
## Windowed: python tools/godot_slot.py --timeout 120 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r22/b_results_still.tscn

const OUT: String = "res://proofs/r22/b/"


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	Loadout.xp = 0
	Loadout.set_level(1)
	Loadout.add_xp(108)  # a whole run: level 6
	Loadout.moment.clear_card()
	Trials.active = true
	Trials.stats = {"kills": 33, "ichor": 108, "dropped": 108, "deaths": 0, "time_s": 262.0, "rooms": 3, "level_start": 1, "level": Loadout.level()}
	var card: Node = (load("res://rooms/trials/results.tscn") as PackedScene).instantiate()
	add_child(card)
	await _frames(40)
	await _save("results_card.png")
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
	print("[tier-still] saved %s" % file)
