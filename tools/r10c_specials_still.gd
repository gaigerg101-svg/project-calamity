extends Node
## Run 10 C2 (lane C): the six specials with their own looks (picks 23-28) in the combat lab, the PixelLab body on. For each one it saves
## a crop round the hero (240 x 130) every 3 ticks from the press, and prints the effect sprites' z (behind him = -1). Windowed:
##   python tools/godot_slot.py --timeout 300 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r10c_specials_still.tscn
## Writes proofs/r10/c/specials/<alt>_<tick>.png; tools/r10c_specials_sheet.py makes the 3x contact sheet.

const OUT: String = "res://proofs/r10/c/specials/"
const MOVES: Array = [["ferrum", "spin_slash", 2], ["ferrum", "charged_cleave", 40], ["ferrum", "reaper", 2], ["arcanum", "rune_pillar", 2], ["arcanum", "starfall", 2], ["arcanum", "void_orb", 2],
	["ferrum", "reaper", 2, "sp_reap_a", Vector2(30.0, 22.0)], ["ferrum", "reaper", 2, "sp_reap_b", Vector2(-6.0, 26.0)], ["ferrum", "reaper", 2, "sp_reap_c", Vector2(-2.0, 26.0)]]  # the last three: Reaper candidates (rule 5)


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var room: Node = (load("res://rooms/combat/combat_lab.tscn") as PackedScene).instantiate()
	add_child(room)
	await _frames(20)
	var hero: Hero = room.get_node(^"Hero") as Hero
	var hud: Node = hero.get_node_or_null(^"HeroHud")
	if hud != null and hud.has_method(&"dismiss_card"):
		hud.call(&"dismiss_card")
	HeroCombat.showcase_only = false
	for m: Array in MOVES:
		HeroCombat.special_look_override = {&"alt_scythe_reap": [StringName(m[3]), m[4]]} if m.size() > 3 else {}
		var tag: String = String(m[1]) if m.size() <= 3 else "pick_" + String(m[3])
		hero.combat.set_slot(&"a", StringName(m[0]))
		Loadout._rmb[String(m[0])] = String(m[1])  # in memory only
		hero.combat.gain_mana(100.0)
		hero.input.mouse_override = hero.global_position + InputSampler.CHEST + Vector2(110.0, -10.0)
		await _physics(6)
		Input.action_press(&"attack_b")
		var hold: int = int(m[2])
		var zs: Dictionary = {}
		for tk: int in hold + 40:
			await _physics(1)
			if tk == hold:
				Input.action_release(&"attack_b")
			for n: Node in FxSpawner.fx_root(get_tree()).get_children():
				if String(n.name).begins_with("sp_"):
					zs[String(n.name)] = (n as CanvasItem).z_index
			if tk % 3 == 0:
				await _save_crop("%s_%02d.png" % [tag, tk], hero)
		Input.action_release(&"attack_b")
		print("[specials-still] %s: looks %s (z), move %s" % [m[1], str(zs), String(hero.combat.runner.data.id) if hero.combat.runner.data != null else "-"])
		await _physics(30)
	get_tree().quit(0)


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().process_frame


func _physics(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _save_crop(file: String, hero: Hero) -> void:
	await RenderingServer.frame_post_draw
	var src: Image = get_viewport().get_texture().get_image()
	var xf: Transform2D = hero.get_viewport().get_canvas_transform()
	var at: Vector2 = (xf * hero.global_position).round()
	var r: Rect2i = Rect2i(int(at.x) - 90, int(at.y) - 110, 240, 130).intersection(Rect2i(0, 0, src.get_width(), src.get_height()))
	var img: Image = Image.create(r.size.x, r.size.y, false, Image.FORMAT_RGBA8)
	for y: int in r.size.y:
		for x: int in r.size.x:
			var c: Color = src.get_pixel(r.position.x + x, r.position.y + y).linear_to_srgb()
			c.a = 1.0
			img.set_pixel(x, y, c)
	img.save_png(ProjectSettings.globalize_path(OUT + file))
