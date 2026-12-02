extends Node
## Run 10 C3 (lane C): stills of the Grimoire's skill pages with the new skill-node column (specials, then skills) in each state:
## equipped, owned, can buy (gold price), can't pay (red price), locked (padlock). Nothing is saved (persist stays off for the run).
##   python tools/godot_slot.py --timeout 240 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r10c_tree_still.tscn
## Writes proofs/r10/c/tree_<page>.png.

const OUT: String = "res://proofs/r10/c/"


func _ready() -> void:
	Loadout.persist = false
	SkillNodes.reset_for_test()
	var room: Node = (load("res://rooms/combat/combat_lab.tscn") as PackedScene).instantiate()
	add_child(room)
	await _frames(20)
	var hero: Hero = room.get_node(^"Hero") as Hero
	Loadout.test_mode = false
	Loadout.ichor = 8
	SkillNodes.buy(&"sword_spin")
	SkillNodes.buy(&"sword_spin_pull")
	SkillNodes.buy(&"bow_triple")
	SkillNodes.buy(&"magic_pillar")
	SkillNodes.buy(&"move_parry_mana")
	Loadout.ichor = 1
	var scr: SkillTreeScreen = hero.get_node_or_null(^"SkillTreeScreen") as SkillTreeScreen
	if scr == null:
		scr = SkillTreeScreen.attach(hero)
	scr.open()
	for p: StringName in [&"ferrum", &"arcanum", &"sagitta", &"movement"]:
		scr.set_page(p)
		var pick: StringName = &""
		for n: Dictionary in scr.tree_nodes():
			if n["kind"] == &"snode" and pick == &"":
				pick = n["id"]
		for n2: Dictionary in scr.tree_nodes():
			if n2["kind"] == &"snode" and n2.get("snode_kind", &"") == &"mod":
				pick = n2["id"]
				break
		scr.select(pick)
		await _frames(40)
		await _save("tree_%s.png" % p)
	scr.close()
	get_tree().quit(0)


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().process_frame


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
	print("[tree-still] saved %s" % file)
