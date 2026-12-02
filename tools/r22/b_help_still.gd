extends Node
## Run 22 lane B: the still set of the Grimoire's help additions (lead: keyboard and pad for the i, the level table; GG L7 / K3). The combat lab, the hero, his HUD:
##   help_01 header with the LV tag, help_02 the level table, help_03 guide card 4, help_04 explainer panel 1, help_05 the tip by key I
##   tier_02_tip       the 1 s tooltip on the tier pip (numbers, why)
##   tier_03_gear_tip  the tooltip on a gear item (ember greaves)
##   tier_04_upgrade   the gear panel's UPGRADE button: the next tier's numbers and colours
##   tier_05_guide     the first-open guide card
##   tier_06_moment    after buying the tier and closing the book: the tier-up burst + card, +8 ticks
##   tier_07_fly / _land   an Ichor shard on its way to the HUD counter, and the counter as it lands
## Windowed, capped at 5 minutes:
##   python tools/godot_slot.py --timeout 240 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r22/b_help_still.tscn

const OUT: String = "res://proofs/r22/b/"


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	GrimoireHelp.persist = false
	var room: Node = (load("res://rooms/combat/combat_lab.tscn") as PackedScene).instantiate()
	add_child(room)
	await _frames(20)
	var hero: Hero = room.get_node(^"Hero") as Hero
	var hud: HeroHud = hero.get_node_or_null(^"HeroHud") as HeroHud
	if hud != null:
		hud.dismiss_card()
	Loadout.xp = 0
	Loadout.set_level(1)
	Loadout.add_xp(44)  # level 4 with progress towards 5
	Loadout.moment.clear_card()
	TreePages.set_tier(&"ferrum", 1)
	var s: SkillTreeScreen = SkillTreeScreen.open_for(hero)
	s.set_page(&"ferrum")
	await _frames(6)
	await _save("help_01_header.png")
	s.open_levels()
	await _frames(4)
	await _save("help_02_levels.png")
	s.close_levels()
	s.show_intro()
	s.intro_next()
	s.intro_next()
	s.intro_next()
	await _frames(4)
	await _save("help_03_guide4.png")
	s.intro_skip()
	s.open_explainer()
	await _frames(4)
	await _save("help_04_panel1.png")
	s.close_explainer()
	s.select(&"gitem:ember_greaves")
	s.toggle_tip_at_cursor()
	await _frames(4)
	await _save("help_05_tip_key.png")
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
