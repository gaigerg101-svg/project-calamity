extends Node
## Run 09 C4 check: the Ichor loop in the combat lab. Drops 2 Ichor at the first dummy, saves a still of the drop and of the pickup,
## measures how much of the hero's body each effect covers (opaque effect pixels over opaque body pixels / body pixels, the worst
## frame), logs the purse going up on pickup and down on an upgrade, then shows the unlock beam behind him. Windowed:
##   python tools/godot_slot.py --timeout 240 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r9c_ichor_still.tscn
## Writes proofs/r9c/ichor_drop.png, ichor_pickup.png, ichor_beam.png (640x360, sRGB).

const OUT: String = "res://proofs/r9c/"


func _ready() -> void:
	var room: Node = (load("res://rooms/combat/combat_lab.tscn") as PackedScene).instantiate()
	add_child(room)
	await _frames(20)
	var hero: Hero = room.get_node(^"Hero") as Hero
	var dummy: Node2D = null
	for c: Node in room.get_children():
		if c is StrawDummy:
			dummy = c as Node2D
			break
	Loadout.ichor = 0
	await _save("hud_lab.png")  # the HUD as the lab opens (KEYS card up), body text at 8 px
	var hud: Node = hero.get_node_or_null(^"HeroHud")
	if hud != null:
		hud.call(&"dismiss_card")  # the KEYS card would cover the dummy
	print("[ichor-still] purse at start %d" % Inventory.ichor())
	var d: IchorDrop = IchorDrop.spawn(get_tree(), dummy.global_position + Vector2(0.0, -30.0), 2)
	await _physics(10)
	await _save("ichor_drop.png")
	var worst_drop: float = 0.0
	var worst_pick: float = 0.0
	var saved_pick: bool = false
	for i: int in 120:
		await get_tree().physics_frame
		if is_instance_valid(d) and d._sprite != null:
			worst_drop = maxf(worst_drop, _cover(hero, d._sprite))
		var pick: AnimatedSprite2D = hero.get_node_or_null(^"Ichor_pickup") as AnimatedSprite2D
		if pick != null:
			worst_pick = maxf(worst_pick, _cover(hero, pick))
			if not saved_pick and pick.frame >= 6:
				saved_pick = true
				await _save("ichor_pickup.png")
	print("[ichor-still] cover of the hero's body: drop (flying in) worst %.1f %%, pickup flash worst %.1f %% (limit 50 %%)" % [worst_drop * 100.0, worst_pick * 100.0])
	print("[ichor-still] purse after pickup %d" % Inventory.ichor())
	var w: StringName = Inventory.equipped_in(&"weapon_main")
	Inventory.add_ichor(maxi(0, Inventory.upgrade_cost(w) - Inventory.ichor()))  # top up (logged) so the upgrade can be paid
	print("[ichor-still] topped up to %d for the upgrade (cost %d)" % [Inventory.ichor(), Inventory.upgrade_cost(w)])
	var before: int = Inventory.ichor()
	var ok: bool = Inventory.upgrade(w)
	print("[ichor-still] upgrade %s -> %s, purse %d -> %d" % [w, ok, before, Inventory.ichor()])
	IchorDrop.unlock_beam(get_tree())
	var beam: AnimatedSprite2D = hero.get_node_or_null(^"Ichor_unlock") as AnimatedSprite2D
	await _physics(16)
	if beam != null and is_instance_valid(beam):
		print("[ichor-still] beam z %d (hero body z 0), behind = %s, cover if it were in front %.1f %%" % [beam.z_index, beam.z_index < 0, _cover(hero, beam) * 100.0])
	await _save("ichor_beam.png")
	for l: String in IchorDrop.log_lines:
		print("[ichor-still] log: " + l)
	get_tree().quit(0)


## Share of the hero's opaque body pixels under an opaque pixel of `fx` (current frames, screen positions).
func _cover(hero: Hero, fx: AnimatedSprite2D) -> float:
	var body: AnimatedSprite2D = hero.get_node(^"Sprite") as AnimatedSprite2D
	var bt: Texture2D = body.sprite_frames.get_frame_texture(body.animation, body.frame)
	var ft: Texture2D = fx.sprite_frames.get_frame_texture(fx.animation, fx.frame)
	if bt == null or ft == null:
		return 0.0
	var bi: Image = bt.get_image()
	var fi: Image = ft.get_image()
	var bo: Vector2 = _top_left(body, bt)
	var fo: Vector2 = _top_left(fx, ft)
	var total: int = 0
	var hit: int = 0
	for y: int in bi.get_height():
		for x: int in bi.get_width():
			var sx: int = (bi.get_width() - 1 - x) if body.flip_h else x
			if bi.get_pixel(sx, y).a < 0.5:
				continue
			total += 1
			var p: Vector2i = Vector2i(int(bo.x) + x - int(fo.x), int(bo.y) + y - int(fo.y))
			if p.x >= 0 and p.y >= 0 and p.x < fi.get_width() and p.y < fi.get_height() and fi.get_pixel(p.x, p.y).a >= 0.5:
				hit += 1
	return float(hit) / float(maxi(total, 1))


func _top_left(s: AnimatedSprite2D, t: Texture2D) -> Vector2:
	var local: Vector2 = s.offset - (t.get_size() * 0.5 if s.centered else Vector2.ZERO)
	return (s.get_global_transform() * local).round()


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
	print("[ichor-still] saved %s" % file)
