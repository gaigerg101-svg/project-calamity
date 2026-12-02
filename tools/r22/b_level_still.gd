extends Node
## Run 22 lane B: the still set of the level-up moment (GG F4). The combat lab, the hero, his HUD; frames:
##   00_before  R22 LEVELS off (Run 21's HUD)       01_bar  levels on, 14 of the 20 Ichor to level 3 (the rail on the plate)
##   02..05     the level-up to 3 at +6, +20, +40, +90 ticks (the beam and burst behind him, the card, the rail after)
## Windowed (a display is needed), capped at 5 minutes:
##   python tools/godot_slot.py --timeout 240 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r22/b_level_still.tscn
## Writes proofs/r22/b/level_*.png (640x360, sRGB); tools/r22/b_sheet.py tiles them.

const OUT: String = "res://proofs/r22/b/"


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
	F2Tunables.set_value(Loadout.F2_LEVELS, false)
	await _frames(6)
	await _save("level_00_before.png")
	F2Tunables.set_value(Loadout.F2_LEVELS, true)
	Loadout.add_xp(8)  # level 2 (its moment plays now; let it finish)
	await _physics(120)
	Loadout.add_xp(6)  # 14 of 20: the bar is part way to level 3
	await _physics(6)
	await _save("level_01_bar.png")
	print("[level-still] level %d, progress %.2f, hp %d/%d, mana max %.0f" % [Loadout.level(), Loadout.level_progress(), hero.hp, hero.max_hp, hero.combat.mana_max])
	Loadout.add_xp(6)  # 20: level 3
	await _physics(6)
	await _save("level_02_t06.png")
	var beam: AnimatedSprite2D = hero.get_node_or_null(^"LevelBeam") as AnimatedSprite2D
	if beam != null:
		print("[level-still] beam z %d behind %s frame %d" % [beam.z_index, beam.show_behind_parent, beam.frame])
	await _physics(14)
	await _save("level_03_t20.png")
	await _physics(20)
	await _save("level_04_t40.png")
	await _physics(50)
	await _save("level_05_t90.png")
	for l: String in LevelUpMoment.log_lines:
		print("[level-still] " + l)
	print("[level-still] plays %d, stop ticks %d, hues seen %s" % [LevelUpMoment.plays, LevelUpMoment.last_stop_f, LevelUpMoment.Burst.hues_seen])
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
	print("[level-still] saved %s" % file)
