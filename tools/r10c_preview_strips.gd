extends Node
## Run 10 C3 (GG: "the info box plays a short loop of the move"): records each right-click special being done in the combat lab (PixelLab
## body, a dummy in front) as a strip of 16 frames, every 2nd tick from the press, each frame an 80 x 88 window of the screen round him at
## native size. The Grimoire's info box plays the strip on a loop (SkillTreeScreen._show_preview). Windowed:
##   python tools/godot_slot.py --timeout 400 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r10c_preview_strips.tscn
## Writes assets/skill_previews/r10c/<node id>.png (16 frames side by side, 1280 x 88).

const OUT: String = "res://assets/skill_previews/r10c/"
const W: int = 80
const H: int = 88
const FRAMES: int = 16
## node id, weapon, Loadout alternate ("" = the base special), ticks the right button is held, [window x from his feet (default -24),
## pointer distance (default 110)]. Area specials frame the effect with his casting hand at the left edge. Dummies are moved away and the
## damage numbers / combo label are off, so the loop shows only him and the move.
const MOVES: Array = [
	["sword_dash_slash", "ferrum", "", 2], ["sword_spin", "ferrum", "spin_slash", 2], ["sword_cleave", "ferrum", "charged_cleave", 28],
	["sword_reaper", "ferrum", "reaper", 2], ["magic_beam", "arcanum", "", 28], ["magic_pillar", "arcanum", "rune_pillar", 2, 8, 44.0],
	["magic_starfall", "arcanum", "starfall", 2, 8, 44.0], ["magic_void", "arcanum", "void_orb", 2, 24], ["bow_laser", "sagitta", "", 28],
	["bow_ice", "sagitta", "ice_lance", 2], ["bow_spirit", "sagitta", "spirit_arrows", 2],
]


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var room: Node = (load("res://rooms/combat/combat_lab.tscn") as PackedScene).instantiate()
	add_child(room)
	await _frames(20)
	var hero: Hero = room.get_node(^"Hero") as Hero
	var hud: Node = hero.get_node_or_null(^"HeroHud")
	if hud != null:
		(hud as CanvasLayer).visible = false
	HeroCombat.showcase_only = false
	F2Tunables.set_value(&"hit_numbers", false)
	F2Tunables.set_value(&"hit_combo", false)
	for c: Node in room.get_children():
		if c is StrawDummy:
			(c as Node2D).global_position.x += 900.0
	for m: Array in MOVES:
		if String(m[1]) == "":
			continue
		hero.combat.set_slot(&"a", StringName(m[1]))
		Loadout._rmb[String(m[1])] = String(m[2])  # in memory only
		hero.combat.gain_mana(100.0)
		var reach: float = float(m[5]) if m.size() > 5 else 110.0
		_win_x = int(m[4]) - 24 if m.size() > 4 else -24
		hero.input.mouse_override = hero.global_position + InputSampler.CHEST + Vector2(reach, -6.0)
		await _physics(8)
		var hold: int = int(m[3])
		var strip: Image = Image.create(W * FRAMES, H, false, Image.FORMAT_RGBA8)
		var start: int = maxi(0, hold - 6)  # a held special: the strip starts just before the release
		Input.action_press(&"attack_b")
		var shot: int = 0
		for tk: int in start + FRAMES * 2 + 2:
			await _physics(1)
			if tk == hold:
				Input.action_release(&"attack_b")
			if tk >= start and (tk - start) % 2 == 0 and shot < FRAMES:
				await RenderingServer.frame_post_draw
				_grab(strip, shot, hero)
				shot += 1
		Input.action_release(&"attack_b")
		strip.save_png(ProjectSettings.globalize_path(OUT + String(m[0]) + ".png"))
		print("[preview] %s: %d frames" % [m[0], shot])
		await _physics(40)
	get_tree().quit(0)


var _win_x: int = -24


func _grab(strip: Image, i: int, hero: Hero) -> void:
	var src: Image = get_viewport().get_texture().get_image()
	var at: Vector2 = (hero.get_viewport().get_canvas_transform() * hero.global_position).round()
	var x0: int = int(at.x) + _win_x
	var y0: int = int(at.y) - 70
	for y: int in H:
		for x: int in W:
			var sx: int = clampi(x0 + x, 0, src.get_width() - 1)
			var sy: int = clampi(y0 + y, 0, src.get_height() - 1)
			var c: Color = src.get_pixel(sx, sy).linear_to_srgb()
			c.a = 1.0
			strip.set_pixel(i * W + x, y, c)


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().process_frame


func _physics(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame
