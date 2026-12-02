extends Node
## Run 10 C1 (lane C): the bow laser in the combat lab, one still per candidate look (rule 5), plus the numbers: beam length, wall flag,
## hits on the dummies, the hero's speed on the release tick (momentum rule), the share of his body under the beam. Windowed:
##   python tools/godot_slot.py --timeout 240 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r10c_laser_still.tscn
## Writes proofs/r10/c/laser_<k>.png (640x360, sRGB); tools/r10c_laser_sheet.py builds proofs/r10/c/laser_pick.png from them.

const OUT: String = "res://proofs/r10/c/"
const LOOKS: Array[String] = ["a"]  # lead pick 23:50 (B and C dropped; their stills stay)


func _ready() -> void:
	var room: Node = (load("res://rooms/combat/combat_lab.tscn") as PackedScene).instantiate()
	add_child(room)
	await _frames(20)
	var hero: Hero = room.get_node(^"Hero") as Hero
	var hud: Node = hero.get_node_or_null(^"HeroHud")
	if hud != null and hud.has_method(&"dismiss_card"):
		hud.call(&"dismiss_card")
	HeroCombat.showcase_only = false
	hero.combat.set_slot(&"a", &"sagitta")
	Loadout._rmb["sagitta"] = ""  # in memory only (GG's saved loadout is never written): the base special, the charged shot
	var dummy: Node2D = null
	for c: Node in room.get_children():
		if c is StrawDummy:
			dummy = c as Node2D
			break
	for k: String in LOOKS:
		HeroCombat._beams = {"bow_laser": {"look": "bow_laser_" + k, "piece20": "bow_laser_%s_20" % k, "piece10": "bow_laser_%s_10" % k, "head": "bow_laser_head", "tail": "bow_laser_end"}}
		hero.combat.gain_mana(100.0)
		var aim: Vector2 = (dummy.global_position + Vector2(0.0, -28.0)) if dummy != null else hero.global_position + Vector2(200.0, -28.0)
		hero.input.mouse_override = aim
		var hits0: int = dummy.get(&"hit_count") as int if dummy != null and &"hit_count" in dummy else 0
		Input.action_press(&"attack_b")
		await _physics(34)
		Input.action_release(&"attack_b")
		await _physics(2)
		var b: Beam = hero.combat.last_beam_node
		var bd: Dictionary = hero.combat.last_beam
		await _physics(5)
		await _save("laser_%s_final.png" % k)
		var head: AnimatedSprite2D = null
		for n: Node in FxSpawner.fx_root(get_tree()).get_children():
			if String(n.name).begins_with("bow_laser_head"):
				head = n as AnimatedSprite2D
		if head != null:
			print("[laser-still] muzzle: x %.0f (string %.0f, hero %.0f), body pixels under it: %.1f %%" % [head.global_position.x, float(bd.get("end", Vector2.ZERO).x) - float(bd.get("length", 0.0)), hero.global_position.x, _cover(hero, head) * 100.0])
		await _physics(30)
		var hits1: int = dummy.get(&"hit_count") as int if dummy != null and &"hit_count" in dummy else 0
		print("[laser-still] look %s: move %s, length %.1f px, wall %s, pieces %d, beam node %s, dummy hits +%d, hero vx %.1f" % [k, bd.get("id", "?"), float(bd.get("length", 0.0)), bd.get("wall", false), (bd.get("pieces", []) as Array).size(), b != null, hits1 - hits0, hero.velocity.x])
		await _physics(30)
	get_tree().quit(0)


## Share of the hero's opaque body pixels under an opaque pixel of `fx` (from tools/r9c_ichor_still.gd).
func _cover(hero: Hero, fx: AnimatedSprite2D) -> float:
	var body: AnimatedSprite2D = hero.get_node(^"Sprite") as AnimatedSprite2D
	var bt: Texture2D = body.sprite_frames.get_frame_texture(body.animation, body.frame)
	var ft: Texture2D = fx.sprite_frames.get_frame_texture(fx.animation, fx.frame)
	if bt == null or ft == null:
		return 0.0
	var bi: Image = bt.get_image()
	var fi: Image = ft.get_image()
	var bo: Vector2 = (body.get_global_transform() * (body.offset - (bt.get_size() * 0.5 if body.centered else Vector2.ZERO))).round()
	var fo: Vector2 = (fx.get_global_transform() * (fx.offset - (ft.get_size() * 0.5 if fx.centered else Vector2.ZERO))).round()
	var total: int = 0
	var hit: int = 0
	for y: int in bi.get_height():
		for x: int in bi.get_width():
			var sx: int = (bi.get_width() - 1 - x) if body.flip_h else x
			if bi.get_pixel(sx, y).a < 0.5:
				continue
			total += 1
			var q: Vector2i = Vector2i(int(bo.x) + x - int(fo.x), int(bo.y) + y - int(fo.y))
			if q.x >= 0 and q.y >= 0 and q.x < fi.get_width() and q.y < fi.get_height() and fi.get_pixel(q.x, q.y).a >= 0.5:
				hit += 1
	return float(hit) / float(maxi(total, 1))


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
	print("[laser-still] saved %s" % file)
