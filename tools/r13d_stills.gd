extends Node
## Run 13 lane D: stills and glow numbers. Windowed, one shot set per run:
##   python tools/godot_slot.py --timeout 200 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r13d_stills.tscn -- --shot=shots --tag=before
## Writes proofs/r13/d/<tag>_<name>_on.png and _off.png (the same paused frame, glow on and off); tools/r13d_measure.py reads the pairs.

const OUT: String = "res://proofs/r13/d/"

var shot: String = "shots"
var tag: String = "before"
var style: int = -1


func _ready() -> void:
	# Before anything else (lead, Run 13): a still never writes GG's user:// files.
	Loadout.persist = false
	Loadout.save_path = ""
	F2Tunables.persist = false
	SkillNodes.persist = false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			shot = a.substr(7)
		elif a.begins_with("--tag="):
			tag = a.substr(6)
		elif a.begins_with("--style="):
			style = int(a.substr(8))
	HeroHud.card_seen = true
	Loadout.reset_to_defaults()  # a still never depends on GG's saved weapons
	for w: StringName in WeaponTiers.WEAPONS:
		WeaponTiers.forced[w] = 1
	F2Tunables.persist = false
	Loadout.persist = false  # never write GG's user://loadout.cfg from a still run
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	match shot:
		"shots":
			await _shots()
		"dark":
			await _dark()
		"row":
			await _row()
		"sword":
			await _sword()
		"tiers":
			await _tiers()
		"clarity":
			await _clarity()
		"worm":
			await _worm()
		"finale":
			await _finale()
		"moods":
			await _moods()
		"flash":
			await _flash()
		"aura":
			await _aura()
		"wet":
			await _wet()
		"gold":
			await _gold()
		"opening":
			await _opening()
	get_tree().quit(0)


func _room(path: String) -> Node:
	var room: Node = (load(path) as PackedScene).instantiate()
	add_child(room)
	await _frames(20)
	var hero: Hero = room.get_node(^"Hero") as Hero
	var hud: Node = hero.get_node_or_null(^"HeroHud")
	if hud != null and hud.has_method(&"dismiss_card"):
		hud.call(&"dismiss_card")
	HeroCombat.showcase_only = false
	if style >= 0:
		PostGrade.register_f2()
		F2Tunables.set_value(PostGrade.LOOK_ROW, float(style))
	return room


func _shots() -> void:
	var room: Node = await _room("res://rooms/combat/combat_lab.tscn")
	var hero: Hero = room.get_node(^"Hero") as Hero
	await _phys(60)
	hero.input.mouse_override = hero.global_position + Vector2(260.0, -28.0)
	hero.facing = 1
	hero.combat.select_weapon(&"arcanum")
	await _phys(10)
	hero.combat.gain_mana(100.0)
	Input.action_press(&"attack_a")
	await _phys(26)
	Input.action_release(&"attack_a")
	await _ab(room, "bolt")
	await _phys(50)
	hero.combat.select_weapon(&"sagitta")
	await _phys(10)
	Input.action_press(&"attack_a")
	await _phys(40)
	Input.action_release(&"attack_a")
	await _phys(4)
	await _ab(room, "arrow")
	await _phys(50)
	hero.combat.select_weapon(&"arcanum")
	await _phys(10)
	hero.combat.gain_mana(100.0)
	Input.action_press(&"attack_b")
	await _phys(40)
	Input.action_release(&"attack_b")
	await _phys(6)
	await _ab(room, "beam")


## The pick row: the hero in armour with a tier-8 bow, an aura, a live arrow, an Ichor shard and a parry shot, in one frame.
func _row() -> void:
	var room: Node = await _room("res://rooms/combat/combat_lab.tscn")
	var hero: Hero = room.get_node(^"Hero") as Hero
	Loadout.test_mode = true
	for g: StringName in [&"arcanum_vestments", &"storm_choker"]:
		Inventory.buy(g)
		Inventory.equip(g)
	hero.global_position = Vector2(300.0, hero.global_position.y)
	hero.facing = 1
	hero.input.mouse_override = hero.global_position + Vector2(200.0, -28.0)
	await _phys(70)
	hero.combat.select_weapon(&"arcanum")
	await _phys(6)
	hero.combat.gain_mana(100.0)
	Input.action_press(&"attack_a")
	await _phys(16)
	Input.action_release(&"attack_a")
	var drop: IchorDrop = IchorDrop.spawn(get_tree(), hero.global_position + Vector2(-46.0, -92.0), 1)  # in open air, beside the parry shot
	var shot: Projectile = Projectile.spawn(get_tree(), &"gold", hero.global_position + Vector2(-84.0, -92.0), Vector2.ZERO, 1, room)
	print("[r13d] drop %s shot %s" % [drop != null, shot != null])
	await _phys(6)
	var tg: TrimGlow = (room.get_node(^"Lighting") as LightRig).trim
	print("[r13d] trim px %d colour %s" % [tg.count, tg.color])
	await _ab(room, "row")


## G15: the sword at its top tier, mid swing, with the effects hidden: nothing of it may pass the glow threshold.
func _sword() -> void:
	WeaponTiers.forced[&"ferrum"] = 8
	var room: Node = await _room("res://rooms/combat/combat_lab.tscn")
	var hero: Hero = room.get_node(^"Hero") as Hero
	await _phys(60)
	hero.input.mouse_override = hero.global_position + Vector2(200.0, -28.0)
	hero.combat.select_weapon(&"ferrum")
	await _phys(10)
	Input.action_press(&"attack_a")
	await _phys(7)
	Input.action_release(&"attack_a")
	room.process_mode = Node.PROCESS_MODE_DISABLED
	var root: Node = FxSpawner.fx_root(get_tree())
	if root != null:
		for c: Node in root.get_children():
			if c is CanvasItem:
				(c as CanvasItem).visible = false
	await _frames(3)
	var sw: Variant = hero.visual.get(&"sword")
	print("[r13d] sword tier %d shown %s self_modulate %s" % [WeaponTiers.tier_of(&"ferrum"), (sw as CanvasItem).visible if sw is CanvasItem else false, (sw as CanvasItem).self_modulate if sw is CanvasItem else Color.BLACK])
	var p: Vector2 = get_viewport().get_canvas_transform() * hero.global_position
	await _hdr_scan("sword", Rect2i(int(p.x) - 70, int(p.y) - 90, 140, 110))
	await _ab(room, "sword")


## Bow and magic at their top tier.
func _tiers() -> void:
	WeaponTiers.forced[&"sagitta"] = 8
	WeaponTiers.forced[&"arcanum"] = 8
	var room: Node = await _room("res://rooms/combat/combat_lab.tscn")
	var hero: Hero = room.get_node(^"Hero") as Hero
	await _phys(60)
	hero.input.mouse_override = hero.global_position + Vector2(260.0, -28.0)
	hero.combat.select_weapon(&"sagitta")
	await _phys(10)
	Input.action_press(&"attack_a")
	await _phys(30)
	await _ab(room, "t8_bow")
	Input.action_release(&"attack_a")
	await _phys(50)
	hero.combat.select_weapon(&"arcanum")
	await _phys(10)
	hero.combat.gain_mana(100.0)
	Input.action_press(&"attack_a")
	await _phys(20)
	Input.action_release(&"attack_a")
	await _ab(room, "t8_magic")


func _hdr_scan(label: String, r: Rect2i) -> void:
	await RenderingServer.frame_post_draw
	var raw: Image = get_viewport().get_texture().get_image()
	var n: int = 0
	var mx: float = 0.0
	for y: int in range(maxi(r.position.y, 0), mini(r.end.y, raw.get_height())):
		for x: int in range(maxi(r.position.x, 0), mini(r.end.x, raw.get_width())):
			var c: Color = raw.get_pixel(x, y)
			var m: float = maxf(c.r, maxf(c.g, c.b))
			mx = maxf(mx, m)
			if m > 1.15:
				n += 1
	print("[r13d] %s: pixels over the glow threshold %d, brightest %.3f" % [label, n, mx])


## Hero clarity: the same frozen frame with him and without him (his mask), in the dark room with and without gear, and in the lab mid-beam.
func _clarity() -> void:
	var room: Node = await _room("res://rooms/light/pitch_room.tscn")
	var hero: Hero = room.get_node(^"Hero") as Hero
	hero.global_position = Vector2(300.0, hero.global_position.y)
	await _phys(60)
	await _hero_pair(room, hero, "cl_dark")
	Loadout.test_mode = true
	for g: StringName in [&"ichor_touched", &"ember_greaves", &"storm_choker"]:
		Inventory.buy(g)
		Inventory.equip(g)
	await _phys(60)
	await _hero_pair(room, hero, "cl_dark_gear")
	room.queue_free()
	await _frames(4)
	var lab: Node = await _room("res://rooms/combat/combat_lab.tscn")
	var h2: Hero = lab.get_node(^"Hero") as Hero
	await _phys(60)
	h2.input.mouse_override = h2.global_position + Vector2(260.0, -28.0)
	h2.facing = 1
	h2.combat.select_weapon(&"arcanum")
	await _phys(10)
	h2.combat.gain_mana(100.0)
	Input.action_press(&"attack_b")
	await _phys(40)
	Input.action_release(&"attack_b")
	await _phys(6)
	await _hero_pair(lab, h2, "cl_beam")


## One still per mood for GG (K10).
func _moods() -> void:
	for m: int in 3:
		MoodRoom.start_mood = m
		var room: Node = await _room("res://rooms/light/mood_room.tscn")
		var hero: Hero = room.get_node(^"Hero") as Hero
		hero.global_position = Vector2(220.0, hero.global_position.y)
		await _phys(90)
		await _hero_pair(room, hero, "mood_%s" % String(Mood.IDS[m]))
		room.queue_free()
		await _frames(6)


## The beam's release frame (item 9): the frames right after a full charge lets go.
func _flash() -> void:
	var room: Node = await _room("res://rooms/combat/combat_lab.tscn")
	var hero: Hero = room.get_node(^"Hero") as Hero
	await _phys(60)
	hero.input.mouse_override = hero.global_position + Vector2(260.0, -28.0)
	hero.combat.select_weapon(&"arcanum")
	await _phys(10)
	hero.combat.gain_mana(100.0)
	Input.action_press(&"attack_b")
	await _phys(40)
	Input.action_release(&"attack_b")
	await _phys(3)
	Juice._last_impact = -100000
	print("[r13d] impact shown %s" % Juice.impact_frame(0, 1.0, &"beam"))
	for i: int in 3:
		await _save("flash_%d" % i)
		await get_tree().physics_frame


## The aura (item 5): idle, running, jumping, 3x crops round him.
func _aura() -> void:
	var room: Node = await _room("res://rooms/combat/combat_lab.tscn")
	var hero: Hero = room.get_node(^"Hero") as Hero
	Loadout.test_mode = true
	for g: StringName in [&"storm_choker", &"veil_hollow"]:
		Inventory.buy(g)
		Inventory.equip(g)
	hero.global_position = Vector2(hero.global_position.x - 120.0, hero.global_position.y)
	hero.facing = 1
	await _phys(90)
	for step: String in ["idle", "run", "run2", "jump"]:
		if step == "run":
			Input.action_press(&"move_right")
			await _phys(24)
		elif step == "run2":
			await _phys(12)
		elif step == "jump":
			Input.action_press(&"jump")
			await _phys(14)
		var sp: Vector2 = get_viewport().get_canvas_transform() * hero.global_position
		var au: Aura = Aura.of(hero)
		if au != null:
			var info: Array = []
			for k: int in Aura.MAX_WISPS:
				if au._kind[k] == 4 and au._wisp[k].size() > 1:
					info.append([(au._wisp[k][0] - hero.global_position).round(), (au._wisp[k][au._wisp[k].size() - 1] - hero.global_position).round(), au._age[k]])
			print("[r13d] aura %s kinds %s wisps %s" % [step, Array(au._kind).count(4), info])
		await RenderingServer.frame_post_draw
		var raw: Image = get_viewport().get_texture().get_image()
		var r: Rect2i = Rect2i(clampi(int(sp.x) - 60, 0, 520), clampi(int(sp.y) - 74, 0, 270), 120, 90)
		var part: Image = Image.create(r.size.x, r.size.y, false, Image.FORMAT_RGBA8)
		for y: int in r.size.y:
			for x: int in r.size.x:
				var c: Color = raw.get_pixel(r.position.x + x, r.position.y + y).linear_to_srgb()
				c.a = 1.0
				part.set_pixel(x, y, c)
		part.resize(r.size.x * 3, r.size.y * 3, Image.INTERPOLATE_NEAREST)
		part.save_png(ProjectSettings.globalize_path(OUT + "%s_aura_%s.png" % [tag, step]))
	Input.action_release(&"move_right")
	Input.action_release(&"jump")


## Reflections (item 7): the rain room mid-beam, the same frozen frame with R13 REFLECTIONS on and off.
func _wet() -> void:
	var room: Node = await _room("res://rooms/light/rain_room.tscn")
	var hero: Hero = room.get_node(^"Hero") as Hero
	await _phys(80)
	hero.input.mouse_override = hero.global_position + Vector2(240.0, -24.0)
	hero.facing = 1
	hero.combat.select_weapon(&"arcanum")
	await _phys(10)
	hero.combat.gain_mana(100.0)
	Input.action_press(&"attack_b")
	await _phys(40)
	Input.action_release(&"attack_b")
	await _phys(5)
	room.process_mode = Node.PROCESS_MODE_DISABLED
	var wet: WetFloor = room.get_node_or_null(^"WetFloor") as WetFloor
	print("[r13d] wet floor %s" % (wet != null))
	await _frames(2)
	await _save("wet_on")
	F2Tunables.set_value(&"r13d_reflections", false)
	if wet != null:
		wet._push()
	await _frames(3)
	await _save("wet_off")
	F2Tunables.set_value(&"r13d_reflections", true)


## Gold audit (critic b3): the grapple rope, a dummy combo (numbers, "N HITS"), sword hits on Desire. Saves stills, prints the parry-gold pixels in each.
func _gold() -> void:
	var room: Node = await _room("res://rooms/combat/combat_lab.tscn")
	var hero: Hero = room.get_node(^"Hero") as Hero
	await _phys(60)
	hero.relics.set_on(&"line", true)
	hero.input.mouse_override = hero.global_position + Vector2(90.0, -150.0)
	Input.action_press(&"grapple")
	await _phys(2)
	Input.action_release(&"grapple")
	await _phys(8)
	await _save_gold("gold_rope")
	await _phys(60)
	hero.combat.select_weapon(&"ferrum")
	var dummy: Node2D = null
	for c: Node in room.get_children():
		if c is StrawDummy:
			dummy = c as Node2D
			break
	if dummy != null:
		hero.global_position = dummy.global_position + Vector2(-26.0, 0.0)
		hero.facing = 1
		hero.input.mouse_override = dummy.global_position + Vector2(0.0, -24.0)
		await _phys(10)
		for k: int in 3:
			Input.action_press(&"attack_a")
			await _phys(3)
			Input.action_release(&"attack_a")
			await _phys(14)
		await _save_gold("gold_combo")
	room.queue_free()
	await _frames(6)
	FinaleRoom.start_checkpoint = 1
	FinaleRoom.skip_beats = true
	var fin: Node = await _room("res://rooms/finale/finale.tscn")
	_finale_hook(fin)
	var h2: Hero = fin.get_node(^"Hero") as Hero
	await _phys(120)
	var d: Node2D = fin.get(&"desire") as Node2D
	h2.combat.select_weapon(&"ferrum")
	if d != null:
		h2.global_position = Vector2(d.global_position.x - 30.0, h2.global_position.y)
		h2.facing = 1
		h2.input.mouse_override = d.global_position + Vector2(0.0, -30.0)
	await _phys(6)
	for k2: int in 4:
		Input.action_press(&"attack_a")
		await _phys(3)
		Input.action_release(&"attack_a")
		await _phys(4)
		await _save_gold("gold_sword_%d" % k2)
		await _phys(8)


## Saves a still and prints how many pixels below the HUD are the parry gold (ffc934 / fff08a, within 0.03 in sRGB).
func _save_gold(file: String) -> void:
	await RenderingServer.frame_post_draw
	var raw: Image = get_viewport().get_texture().get_image()
	var n: int = 0
	for y: int in range(60, raw.get_height()):
		for x: int in raw.get_width():
			var c: Color = raw.get_pixel(x, y).linear_to_srgb()
			var v: Vector3 = Vector3(c.r, c.g, c.b)
			if v.distance_to(Vector3(1.0, 0.788, 0.204)) < 0.05 or v.distance_to(Vector3(1.0, 0.941, 0.541)) < 0.05:
				n += 1
	var names: Array = []
	var root: Node = FxSpawner.fx_root(get_tree())
	if root != null:
		for ch: Node in root.get_children():
			if ch is CanvasItem and (ch as CanvasItem).visible:
				names.append(String(ch.name))
	print("[r13d] %s: parry-gold pixels %d, effects %s" % [file, n, names.slice(0, 8)])
	await _save(file)


## The opening fall (lane A's room) with the finale light attached, him with and without (clarity).
func _opening() -> void:
	var room: Node = await _room("res://rooms/finale/opening.tscn")
	if style != 9:  # --style=9: lane A's look alone (the before)
		_finale_hook(room)
	var hero: Hero = room.get_node(^"Hero") as Hero
	await _phys(150)
	await _hero_pair(room, hero, "opening")
	await _phys(90)
	await _hero_pair(room, hero, "opening2")


## The Veinwyrm in its arena (the gold audit's before / after).
func _worm() -> void:
	var room: Node = await _room("res://rooms/boss/worm_arena.tscn")
	await _phys(240)
	room.process_mode = Node.PROCESS_MODE_DISABLED
	await _frames(2)
	await _save("worm")


## The finale's three spaces, each with him and without him (clarity). --checkpoint=1|2|3 is passed by the caller as the style.
func _finale() -> void:
	for cp: int in [1, 2, 3]:
		FinaleRoom.start_checkpoint = cp
		FinaleRoom.skip_beats = true
		var room: Node = await _room("res://rooms/finale/finale.tscn")
		_finale_hook(room)
		var hero: Hero = room.get_node(^"Hero") as Hero
		await _phys(150 if cp == 1 else 110)
		await _hero_pair(room, hero, "fin%d" % cp)
		if cp == 2:  # the ledge late: her health low, the storm in
			var d: Node = room.get(&"desire") as Node
			if d != null and d.get(&"health") != null:
				var h: Node = d.get(&"health") as Node
				h.set(&"hp", int(float(h.get(&"max_hp")) * 0.15))
			await _phys(40)
			await _hero_pair(room, hero, "fin2s")
		room.queue_free()
		await _frames(6)


func _finale_hook(room: Node) -> void:
	FinaleLight.attach(room as Node2D)  # lane A adds this one line to FinaleRoom._ready


## Saves <name>_on.png (as it is) and <name>_off.png (him hidden) of one frozen frame, and prints his screen position.
func _hero_pair(room: Node, hero: Hero, file: String) -> void:
	room.process_mode = Node.PROCESS_MODE_DISABLED
	var sp: Vector2 = get_viewport().get_canvas_transform() * hero.global_position
	print("[r13d] %s hero screen %s" % [file, sp])
	await _frames(2)
	await _save(file + "_on")
	hero.visible = false
	await _frames(3)
	await _save(file + "_off")
	hero.visible = true
	room.process_mode = Node.PROCESS_MODE_INHERIT


func _dark() -> void:
	var room: Node = await _room("res://rooms/light/pitch_room.tscn")
	var hero: Hero = room.get_node(^"Hero") as Hero
	hero.global_position = Vector2(300.0, hero.global_position.y)
	await _phys(60)
	await _ab(room, "dark_plain")
	Loadout.test_mode = true
	for g: StringName in [&"ichor_touched", &"ember_greaves", &"storm_choker", &"veil_hollow", &"grave_lantern"]:
		Inventory.buy(g)
		Inventory.equip(g)
	await _phys(90)
	await _ab(room, "dark_gear")


## The same paused frame with every glow on, then off.
func _ab(room: Node, file: String) -> void:
	room.process_mode = Node.PROCESS_MODE_DISABLED  # (the tree's pause gets undone by the room's own menu code)
	var hero: Hero = room.get_node(^"Hero") as Hero
	var sp: Vector2 = get_viewport().get_canvas_transform() * hero.global_position
	print("[r13d] %s hero screen %s fx %s" % [file, sp, _fx_list()])
	await _frames(2)
	var mx: float = await _save(file + "_on")
	_glow(room, false)
	await _frames(3)
	var mx2: float = await _save(file + "_off")
	_glow(room, true)
	await _frames(2)
	print("[r13d] %s max linear on %.2f off %.2f" % [file, mx, mx2])
	room.process_mode = Node.PROCESS_MODE_INHERIT


func _fx_list() -> Array:
	var out: Array = []
	var root: Node = FxSpawner.fx_root(get_tree())
	if root == null:
		return out
	for c: Node in root.get_children():
		if c is Projectile and (c as Projectile).active:
			out.append([(get_viewport().get_canvas_transform() * (c as Node2D).global_position).round()])
	return out


func _glow(room: Node, on: bool) -> void:
	for we: Node in room.find_children("*", "WorldEnvironment", true, false):
		(we as WorldEnvironment).environment.glow_enabled = on
	var pg: Node = room.get_node_or_null(^"PostGrade")
	if pg != null and pg.has_method(&"set_glow_for_test"):
		pg.call(&"set_glow_for_test", on)


func _phys(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().process_frame


func _save(file: String) -> float:
	await RenderingServer.frame_post_draw
	var raw: Image = get_viewport().get_texture().get_image()
	var out: Image = Image.create(raw.get_width(), raw.get_height(), false, Image.FORMAT_RGBA8)
	var mx: float = 0.0
	for y: int in raw.get_height():
		for x: int in raw.get_width():
			var c: Color = raw.get_pixel(x, y)
			mx = maxf(mx, maxf(c.r, maxf(c.g, c.b)))
			var s: Color = c.linear_to_srgb()
			s.a = 1.0
			out.set_pixel(x, y, s)
	out.save_png(ProjectSettings.globalize_path(OUT + "%s_%s.png" % [tag, file]))
	return mx
