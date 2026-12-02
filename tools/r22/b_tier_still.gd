extends Node
## Run 22 lane B: the still set of the tiers, the Grimoire's help and the Ichor counter (GG G8 / B1 / L7 / K3 / F4). The combat lab, the hero, his HUD:
##   tier_01_page      the sword page, tier 2 picked: damage now > at the tier and the colour chips in the info box
##   tier_02_tip       the 1 s tooltip on the tier pip (numbers, why)
##   tier_03_gear_tip  the tooltip on a gear item (ember greaves)
##   tier_04_upgrade   the gear panel's UPGRADE button: the next tier's numbers and colours
##   tier_05_guide     the first-open guide card
##   tier_06_moment    after buying the tier and closing the book: the tier-up burst + card, +8 ticks
##   tier_07_fly / _land   an Ichor shard on its way to the HUD counter, and the counter as it lands
## Windowed, capped at 5 minutes:
##   python tools/godot_slot.py --timeout 240 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r22/b_tier_still.tscn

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
	TreePages.set_tier(&"ferrum", 1)  # a slot's F2 file carries the last run's tier
	Loadout.ichor = 9
	var s: SkillTreeScreen = SkillTreeScreen.open_for(hero)
	s.set_page(&"ferrum")
	await _frames(6)
	s.select(&"tier:2")
	await _frames(4)
	await _save("tier_01_page.png")
	s.show_tip(&"tier:2")
	await _frames(4)
	await _save("tier_02_tip.png")
	s.hide_tip()
	s.select(&"gitem:ember_greaves")
	s.show_tip(&"gitem:ember_greaves")
	await _frames(4)
	await _save("tier_03_gear_tip.png")
	s.hide_tip()
	s.select(&"gitem:ferrum")
	s.select(&"gupgrade")
	await _frames(4)
	await _save("tier_04_upgrade.png")
	s.select(&"gitem:ferrum")
	s.show_intro()
	await _frames(4)
	await _save("tier_05_guide.png")
	s.intro_skip()
	s.take(&"gupgrade")  # buys tier 2
	print("[tier-still] tier now %d, purse %d" % [Inventory.tier_of(&"ferrum"), Inventory.ichor()])
	s.close()
	await _physics(8)
	await _save("tier_06_moment.png")
	print("[tier-still] tier-up plays %d, card '%s', gold beam on him: %s" % [TierUpMoment.plays, TierUpMoment.last_card, hero.get_node_or_null(^"Ichor_unlock") != null])
	await _physics(120)
	Loadout.ichor = 9
	EnemyIchor.spawn(get_tree(), hero.global_position + Vector2(140.0, -50.0), 6)
	await _physics(20)
	await _save("tier_07_fly.png")
	for i: int in 40:
		await _physics(1)
		if Inventory.ichor() == 15:
			await _physics(2)
			await _save("tier_08_land.png")
			break
	print("[tier-still] ichor %d, counter shows %s" % [Inventory.ichor(), hud.ichor_text() if hud != null else "-"])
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
