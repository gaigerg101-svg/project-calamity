extends Node
## Run 13 E: stills of the Grimoire (Tab) in a real window (a paused menu stops capture.py's tape). Windowed:
##   python tools/godot_slot.py --timeout 240 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r13e_grimoire_still.tscn
## Writes proofs/r13/e/grimoire_<name>.png, one per page plus a few hovered items and the first-time cards. Never saves GG's files:
## SkillNodes and F2 persist are off here and the intro's seen flag is memory only.

const OUT: String = "res://proofs/r13/e/"


func _ready() -> void:
	F2Tunables.persist = false
	Loadout.persist = false  # first, before any buy or equip: a windowed run has it ON and every change would rewrite GG's user://loadout.cfg
	Loadout.save_path = ""
	GrimoireHelp.persist = false
	HeroHud.card_seen = true
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var room: Node = (load("res://rooms/combat/combat_lab.tscn") as PackedScene).instantiate()
	add_child(room)
	await _frames(20)
	SkillNodes.persist = false
	var hero: Hero = room.get_node(^"Hero") as Hero
	var screen: SkillTreeScreen = null
	for c2: Node in get_tree().root.find_children("*", "SkillTreeScreen", true, false):
		screen = c2 as SkillTreeScreen
	if screen == null:
		screen = SkillTreeScreen.attach(hero)
	Loadout.test_mode = false
	Loadout.ichor = 14
	Inventory.buy(&"seraph_wings")
	Inventory.buy(&"ember_greaves")
	Inventory.equip(&"ember_greaves")
	screen.open()
	await _frames(6)
	if screen.has_method(&"show_intro"):
		screen.call(&"show_intro")
		for i: int in 4:
			await _frames(4)
			await _save("intro_%d" % (i + 1))
			screen.call(&"intro_next")
		await _frames(4)
	for p: StringName in screen.page_ids():
		screen.set_page(p)
		await _frames(6)
		await _save("page_%s" % p)
	screen.set_page(&"sagitta")
	await _hover(screen, &"sn:bow_ricochet", "bow_ricochet")
	screen.select(&"sn:bow_ricochet")
	await _frames(UpgradeDemo.PHASE_F + 20)
	await _save("hover_bow_ricochet_after")
	screen.set_page(&"arcanum")
	await _hover(screen, &"sn:magic_bolt_chain", "magic_chain")
	screen.set_page(&"accessories")
	await _hover(screen, &"acc:veil_hollow", "gear_veil")
	screen.set_page(&"movement")
	await _hover(screen, &"dash:blink", "move_blink")
	screen.set_page(&"ferrum")
	await _hover(screen, &"sn:sword_cleave_wave", "cleave_wave")
	await _hover(screen, &"tier:4:a", "tier_path")
	await _hover(screen, &"gitem:seraph_wings", "wings")
	await _hover(screen, &"gitem:ichor_touched", "armour_sale")
	await _hover(screen, &"gslot:acc2", "slot_empty")
	screen.set_page(&"arms")
	await _hover(screen, &"sn:magic_skill_fire", "arms_fire")
	await _hover(screen, &"gitem:grave_cleaver", "arms_cleaver")
	screen.set_page(&"movement")
	await _hover(screen, &"sn:move_parry_mana", "move_parry")
	get_tree().quit(0)


func _hover(screen: SkillTreeScreen, id: StringName, file: String) -> void:
	screen.select(id)
	await _frames(24)
	await _save("hover_%s" % file)


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().process_frame


func _to_srgb(src: Image) -> Image:
	var out: Image = Image.create(src.get_width(), src.get_height(), false, Image.FORMAT_RGBA8)
	for y: int in src.get_height():
		for x: int in src.get_width():
			var c: Color = src.get_pixel(x, y).linear_to_srgb()
			c.a = 1.0
			out.set_pixel(x, y, c)
	return out


func _save(file: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	if img.get_format() != Image.FORMAT_RGBA8 and img.get_format() != Image.FORMAT_RGB8:
		img = _to_srgb(img)
	img.resize(img.get_width() * 2, img.get_height() * 2, Image.INTERPOLATE_NEAREST)
	img.save_png(ProjectSettings.globalize_path(OUT + "grimoire_" + file + ".png"))
	print("[r13e-still] saved %s" % file)
