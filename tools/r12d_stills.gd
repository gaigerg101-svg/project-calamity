extends Node
## Run 12 lane D: stills of the lane's new things. Windowed (one shot set per run, picked by the user arg):
##   python tools/godot_slot.py --timeout 240 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r12d_stills.tscn -- --shot=grimoire --tag=p1
## Writes proofs/r12d/<shot>_<name>_<tag>.png (1x, the whole screen) and <...>_3x.png (a crop at 3x, nearest).

const OUT: String = "res://proofs/r12d/"

var shot: String = "grimoire"
var tag: String = "p1"


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			shot = a.substr(7)
		elif a.begins_with("--tag="):
			tag = a.substr(6)
	HeroHud.card_seen = true
	F2Tunables.persist = false
	Loadout.persist = false  # never write GG's user://loadout.cfg from a still run
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var room: Node = (load("res://rooms/combat/combat_lab.tscn") as PackedScene).instantiate()
	add_child(room)
	await _frames(20)
	var hero: Hero = room.get_node(^"Hero") as Hero
	match shot:
		"grimoire":
			await _grimoire(hero)
		"sigil":
			await _sigil(room, hero)
		"cue":
			await _cue(hero)
		"cue_real":
			await _cue_real(hero)
		"sigil_boss":
			await _sigil_boss()
		"equipdiff":
			await _equipdiff(hero)
		"pickups":
			await _pickups(room, hero)
		"forms":
			await _forms(hero)
		"mana":
			await _mana(hero)
		"aura":
			await _aura(hero, "")
		"aura_eye":
			await _aura(hero, "eye")
	get_tree().quit(0)


func _screen(hero: Hero) -> SkillTreeScreen:
	for c2: Node in get_tree().root.find_children("*", "SkillTreeScreen", true, false):
		return c2 as SkillTreeScreen
	return SkillTreeScreen.attach(hero)


func _grimoire(hero: Hero) -> void:
	var screen: SkillTreeScreen = _screen(hero)
	SkillNodes.reset_for_test()
	GrimoireToggles.reset_for_test()
	Loadout.set_value("test_mode", false)
	Loadout.set_value("ichor", 40)
	screen.open()
	screen.set_page(&"ferrum")
	await _frames(4)
	await _save("limited_on", Rect2i(300, 300, 340, 60))
	await _save_full("limited_on_full")
	screen.hover_toggle = &"allow_all"
	screen.flip_toggle(&"allow_all")
	await _frames(3)
	await _save("allow_all_hover", Rect2i(300, 300, 340, 60))
	await _save_full("allow_all_full")
	screen.hover_toggle = &""
	screen.flip_toggle(&"limited")  # back to limited: test mode off, 40 Ichor back
	screen.flip_toggle(&"limited")  # limited off: real prices, unlimited purse
	await _frames(3)
	print("[r12d-still] unlimited: purse %d, limited %s, allow %s" % [Inventory.ichor(), GrimoireToggles.limited(), GrimoireToggles.allow_all()])
	await _save("both_off", Rect2i(300, 300, 340, 60))
	await _save("both_off_purse", Rect2i(440, 10, 200, 30))
	screen.flip_toggle(&"limited")
	print("[r12d-still] limited again: purse %d" % Inventory.ichor())
	screen.close()


## The tier 8 Ichor extra on a straw dummy, as the magic's third bolt fires it (at the hit point on the body): the new sigil, then the
## old column for comparison. Crops round the dummy at physics ticks 4, 10, 16 after the hit.
func _sigil(room: Node, hero: Hero) -> void:
	var dummy: Node2D = room.get_node(^"StrawA") as Node2D
	hero.global_position = Vector2(dummy.global_position.x - 70.0, dummy.global_position.y)
	hero.facing = 1
	await _phys(10)
	for id: StringName in [&"path_ichor_sigil", &"path_smite"]:
		var at: Vector2 = dummy.global_position + Vector2(0.0, -22.0)
		Finisher.fire(hero, id, at, 1, &"arcanum", StringName(String(id).trim_prefix("path_")))
		var cam: Camera2D = get_viewport().get_camera_2d()
		var sp: Vector2 = get_viewport().get_canvas_transform() * dummy.global_position
		var crop: Rect2i = Rect2i(int(sp.x) - 110, int(sp.y) - 120, 180, 140)
		for t: int in [4, 10, 16]:
			await _phys(4 if t == 4 else 6)
			await _save("%s_t%02d" % [id, t], crop)
		await _phys(40)
		if cam == null:
			pass


## The HUD's cast-slow hint right of the mana bar, its 4 steps (forced fractions), magic in hand.
func _cue(hero: Hero) -> void:
	hero.combat.select_weapon(&"arcanum")
	await _phys(6)
	for f: float in [0.1, 0.5, 0.9, 1.0]:
		HeroHud.cue_force = f
		await _frames(3)
		await _save("hud_f%03d" % int(f * 100.0), Rect2i(40, 0, 160, 40))
	HeroHud.cue_force = -1.0


## The living aura: Storm Choker + Veil of the Hollow worn (storm + void), then he stands, runs, jumps and dashes; a crop round him
## at 3x for each. `mode` "eye": awakening 2 (the eye trail) with the Seraph Wings (holy) instead.
func _aura(hero: Hero, mode: String) -> void:
	Loadout.test_mode = true
	var gear: Array[StringName] = [&"storm_choker", &"veil_hollow"]
	if mode == "eye":
		gear = [&"gale_quill"]  # (the Seraph Wings' folded layer read as a pale strip down his back in the eye pass; it is the wings, not the aura)
	for a2: String in OS.get_cmdline_user_args():
		if a2.begins_with("--style="):
			Aura.style = StringName(a2.substr(8))
		elif a2.begins_with("--gear="):
			gear.clear()
			for g2: String in a2.substr(7).split(","):
				gear.append(StringName(g2))
	for g: StringName in gear:
		Inventory.buy(g)
		Inventory.equip(g)
	if mode == "eye":
		GameState.awakening = 2
	hero.global_position = Vector2(hero.global_position.x - 120.0, hero.global_position.y)
	hero.facing = 1
	await _phys(90)  # the camera catches up
	var a: Aura = Aura.of(hero)
	print("[r12d-still] aura %s elements %s strength %.2f" % [a != null, a.elements if a != null else [], a.strength if a != null else 0.0])
	await _shot_round(hero, "idle")
	Input.action_press(&"move_right")
	await _phys(24)
	await _shot_round(hero, "run")
	await _phys(10)
	await _shot_round(hero, "run2")
	Input.action_press(&"jump")
	await _phys(14)
	await _shot_round(hero, "jump")
	Input.action_release(&"jump")
	await _phys(12)
	await _shot_round(hero, "fall")
	Input.action_press(&"dash")
	await _phys(5)
	Input.action_release(&"dash")
	await _shot_round(hero, "dash")
	await _phys(8)
	await _shot_round(hero, "after_dash")
	Input.action_release(&"move_right")
	await _phys(30)
	await _shot_round(hero, "stop")
	print("[r12d-still] aura alive %d spawned %d step %d us" % [a.alive() if a != null else -1, a.spawned if a != null else -1, a.step_usec if a != null else -1])


func _shot_round(hero: Hero, label: String) -> void:
	var sp: Vector2 = get_viewport().get_canvas_transform() * hero.global_position
	await _save(label, Rect2i(clampi(int(sp.x) - 80, 0, 480), clampi(int(sp.y) - 70, 0, 280), 160, 80))


## The real thing: magic in hand, left click held, mana draining; a still of the HUD and the hand each time the step changes.
func _cue_real(hero: Hero) -> void:
	hero.combat.select_weapon(&"arcanum")
	await _phys(10)
	var seen: Dictionary = {}
	var hud: HeroHud = null
	for h2: Node in get_tree().root.find_children("*", "HeroHud", true, false):
		hud = h2 as HeroHud
	Input.action_press(&"attack_a")
	for t: int in 900:
		await _phys(1)
		var st: int = hud.cue_stage if hud != null else -1
		if not seen.has(st):
			seen[st] = t
			await _frames(1)
			print("[r12d-still] step %d at tick %d, mana %.1f / %.1f, frac %.2f" % [st, t, hero.combat.mana, hero.combat.mana_max, hero.combat.cast_slow_frac()])
			await _save("real_hud_s%d" % st, Rect2i(40, 0, 160, 40))
			var sp: Vector2 = get_viewport().get_canvas_transform() * hero.global_position
			await _save("real_hand_s%d" % st, Rect2i(clampi(int(sp.x) - 50, 0, 540), clampi(int(sp.y) - 60, 0, 280), 100, 70))
		if seen.has(3):
			await _phys(10)
			await _save("real_hud_s3b", Rect2i(40, 0, 160, 40))
			break
	Input.action_release(&"attack_a")


## The sigil in a real boss fight: on the Veinwyrm, the hero at sword range and at range.
func _sigil_boss() -> void:
	for c: Node in get_children():
		c.queue_free()
	await _frames(2)
	var room: Node = (load("res://rooms/bosses/worm_arena.tscn") as PackedScene).instantiate() if ResourceLoader.exists("res://rooms/bosses/worm_arena.tscn") else null
	if room == null:
		for d: String in ["res://rooms/combat/worm_arena.tscn", "res://rooms/arenas/worm_arena.tscn", "res://rooms/boss/worm_arena.tscn"]:
			if ResourceLoader.exists(d):
				room = (load(d) as PackedScene).instantiate()
	add_child(room)
	await _phys(150)
	var hero: Hero = null
	for c2: Node in room.find_children("*", "Hero", true, false):
		hero = c2 as Hero
	var boss: Node2D = null
	for c3: Node in room.find_children("*", "", true, false):
		if c3 is Veinwyrm:
			boss = c3 as Node2D
	print("[r12d-still] hero %s boss %s" % [hero, boss])
	for w: int in 500:
		var bp: Vector2 = get_viewport().get_canvas_transform() * boss.global_position
		if Rect2(60.0, 60.0, 520.0, 240.0).has_point(bp) and boss.visible:
			break
		await _phys(1)
	var ats: Array[Vector2] = [hero.global_position + Vector2(28.0, -24.0), boss.global_position + Vector2(0.0, -24.0)]
	for dist: float in [28.0, 120.0]:
		var at: Vector2 = ats[0 if dist < 100.0 else 1]
		Finisher.fire(hero, &"path_ichor_sigil", at, 1, &"arcanum", &"ichor_sigil")
		await _phys(10)
		var sp: Vector2 = get_viewport().get_canvas_transform() * at
		await _save("boss_d%d" % int(dist), Rect2i(clampi(int(sp.x) - 100, 0, 440), clampi(int(sp.y) - 70, 0, 240), 200, 120))
		await _save_full("boss_d%d_full" % int(dist))
		await _phys(40)


## What appears ON him when he wears each item, with the aura switched off: one crop per item at the same idle drawing (lead: don't guess, diff).
func _equipdiff(hero: Hero) -> void:
	Loadout.test_mode = true
	F2Tunables.set_value(Aura.F2_ROW, false)
	hero.global_position = Vector2(hero.global_position.x - 60.0, hero.global_position.y)
	hero.facing = 1
	await _phys(120)
	var items: Array[StringName] = [&"", &"seraph_wings", &"veil_hollow", &"storm_choker", &"gale_quill", &"skystep_anklet", &"grip_gauntlets", &"ember_greaves", &"ichor_touched", &""]
	var vis: Node = hero.get(&"visual") as Node
	var spr: AnimatedSprite2D = vis.get(&"sprite") as AnimatedSprite2D
	var idx: int = 0
	for id: StringName in items:
		var slot: StringName = &""
		if id != &"":
			Inventory.buy(id)
			Inventory.equip(id)
			slot = Inventory.equipped_in(&"acc1") if false else &""
		await _phys(70)
		for w: int in 200:
			if spr.frame == 0:
				break
			await _phys(1)
		var sp: Vector2 = get_viewport().get_canvas_transform() * hero.global_position
		await _save("%02d_%s" % [idx, id if id != &"" else &"none"], Rect2i(int(sp.x) - 40, int(sp.y) - 60, 80, 70))
		# the same item in motion: a run, then a dash: the crop is 200 px wide behind him
		var home: Vector2 = hero.global_position
		Input.action_press(&"move_right")
		await _phys(34)
		sp = get_viewport().get_canvas_transform() * hero.global_position
		await _save("run_%02d_%s" % [idx, id if id != &"" else &"none"], Rect2i(clampi(int(sp.x) - 120, 0, 460), clampi(int(sp.y) - 60, 0, 280), 160, 70))
		Input.action_press(&"dash")
		await _phys(5)
		Input.action_release(&"dash")
		sp = get_viewport().get_canvas_transform() * hero.global_position
		await _save("dash_%02d_%s" % [idx, id if id != &"" else &"none"], Rect2i(clampi(int(sp.x) - 120, 0, 460), clampi(int(sp.y) - 60, 0, 280), 160, 70))
		Input.action_release(&"move_right")
		await _phys(50)
		hero.global_position = home
		hero.velocity = Vector2.ZERO
		await _phys(90)
		idx += 1
		for s2: StringName in [&"acc1", &"acc2", &"acc3", &"boots"]:
			Inventory.unequip(s2)
		if id == &"ichor_touched":
			Inventory.equip(&"academy_robes")
		await _phys(4)
		if slot != &"":
			pass
	F2Tunables.set_value(Aura.F2_ROW, true)


## Several Ichor shards at once, as a kill drops them: the fan, the arcs, the flashes.
func _pickups(room: Node, hero: Hero) -> void:
	hero.facing = 1
	await _phys(30)
	var at: Vector2 = hero.global_position + Vector2(70.0, -30.0)
	for i: int in 6:
		IchorDrop.spawn(get_tree(), at, 1)
		await _phys(5)
	var sp: Vector2 = get_viewport().get_canvas_transform() * hero.global_position
	var crop: Rect2i = Rect2i(clampi(int(sp.x) - 60, 0, 480), clampi(int(sp.y) - 90, 0, 250), 160, 110)
	for t: int in [10, 25, 40, 50, 58, 66, 74, 84]:
		await _phys(9)
		await _save("t%02d" % t, crop)
	if room == null:
		pass


## Each form in hand mid-attack, the foci at the hand, the cloaks, and the arms row on each weapon page.
func _forms(hero: Hero) -> void:
	Loadout.test_mode = true
	hero.facing = 1
	await _phys(30)
	var sets: Array = [[&"ferrum", [&"", &"whisper_rapier", &"grave_cleaver"]], [&"sagitta", [&"", &"recurve_bow", &"war_bow"]], [&"arcanum", [&"", &"moon_orb", &"iron_sigil", &"prism_shard"]]]
	for row: Array in sets:
		var w: StringName = row[0]
		hero.combat.select_weapon(w)
		await _phys(10)
		for id: StringName in row[1]:
			if id != &"":
				Inventory.buy(id)
				Inventory.equip(id)
			else:
				var cur: StringName = Inventory.form_of(w)
				if cur != &"":
					Inventory.unwear(cur)
			await _phys(6)
			var sp: Vector2 = get_viewport().get_canvas_transform() * hero.global_position
			var crop: Rect2i = Rect2i(clampi(int(sp.x) - 60, 0, 440), clampi(int(sp.y) - 86, 0, 260), 190, 100)
			await _save("%s_%s_rest" % [w, id if id != &"" else &"base"], crop)
			Input.action_press(&"attack_a")
			await _phys(16 if w == &"sagitta" else 7)
			await _save("%s_%s_act" % [w, id if id != &"" else &"base"], crop)
			Input.action_release(&"attack_a")
			await _phys(50)
	for c: StringName in [&"apprentice_cloak", &"warden_cloak", &"sovereign_cloak"]:
		Inventory.buy(c)
		Inventory.equip(c)
		await _phys(10)
		var sp2: Vector2 = get_viewport().get_canvas_transform() * hero.global_position
		await _save("cloak_%s" % c, Rect2i(clampi(int(sp2.x) - 40, 0, 560), clampi(int(sp2.y) - 60, 0, 280), 80, 70))
	Loadout.test_mode = false
	Loadout.set_value("ichor", 40)
	var screen: SkillTreeScreen = _screen(hero)
	for page: StringName in [TreePages.ARMS_PAGE, &"sagitta"]:
		screen.open()
		screen.set_page(page)
		await _frames(4)
		await _save_full("page_%s" % page)
		screen.close()
		await _frames(2)


## The mana bar with no gear, one stone, all stones + the best cloak.
func _mana(hero: Hero) -> void:
	Loadout.test_mode = true
	hero.combat.select_weapon(&"arcanum")
	await _phys(20)
	await _save("base", Rect2i(40, 0, 160, 40))
	Inventory.buy(&"well_stone_1")
	await _phys(20)
	await _save("stone1", Rect2i(40, 0, 160, 40))
	Inventory.buy(&"well_stone_2")
	Inventory.buy(&"well_stone_3")
	Inventory.buy(&"sovereign_cloak")
	Inventory.equip(&"sovereign_cloak")
	await _phys(20)
	hero.combat.mana = hero.combat.mana_max * 0.6
	await _phys(2)
	print("[r12d-still] mana_max %.0f" % hero.combat.mana_max)
	await _save("all", Rect2i(40, 0, 160, 40))


func _phys(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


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


func _name(file: String) -> String:
	return "%s%s_%s_%s" % [OUT, shot, file, tag]


func _save(file: String, crop: Rect2i) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = _to_srgb(get_viewport().get_texture().get_image())
	var part: Image = img.get_region(crop)
	part.resize(crop.size.x * 3, crop.size.y * 3, Image.INTERPOLATE_NEAREST)
	part.save_png(ProjectSettings.globalize_path(_name(file) + "_3x.png"))
	print("[r12d-still] saved %s" % _name(file))


func _save_full(file: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = _to_srgb(get_viewport().get_texture().get_image())
	img.save_png(ProjectSettings.globalize_path(_name(file) + ".png"))
	print("[r12d-still] saved %s" % _name(file))
