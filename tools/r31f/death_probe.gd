extends Node
## Run 31 F item 1: the death bug's probe. Each enemy kind is spawned in the Forest beside him, brought to 1 HP, and killed by a real
## blow (attack_a held 3 ticks: the crunch, KillStop and HitFeedback run as in play). Per tick after the blow: the drawn clip, the drawing
## index, the body texture's id, visible, state, hitstop. A 3x strip of the enemy every 3 ticks to <out>/strip_<kind>.png (one row).
##   python tools/godot_slot.py --timeout 300 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r31f/death_probe.tscn -- --out=<abs dir> [--kinds=a,b]

const KINDS: Array[String] = [
	"forest/mawroot", "forest/rot_crow", "forest/hanging_husk", "forest/logroller",
	"bloat_hound/bloat_hound", "gilt_duelist/gilt_duelist", "gullet_miner/gullet_miner", "hollow_acolyte/hollow_acolyte",
	"ichor_thrall/ichor_thrall", "lens_warden/lens_warden", "mote_moth/mote_moth", "ox_carrier/ox_carrier",
	"thrall_lancer/thrall_lancer", "warded_pilgrim/warded_pilgrim",
]
const AFTER_F: int = 96
const SNAP_EVERY: int = 3

var out: String = ""
var only: PackedStringArray = []
var r: ForestRoom = null
var res: Dictionary = {}


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--kinds="):
			only = a.substr(8).split(",")
	DirAccess.make_dir_recursive_absolute(out)
	F2Tunables.persist = false
	await get_tree().process_frame
	CheatsPage.register_f2()
	F2Tunables.set_value(CheatsPage.GOD, true)
	ForestRoom.register_f2()
	HeroHud.card_seen = true
	Kit.force_active = 1
	Kit.reset_story()
	Kit.unlock(&"weapon")
	r = (load("res://rooms/forest/forest.tscn") as PackedScene).instantiate() as ForestRoom
	r.name = "World"
	get_tree().root.add_child(r)
	get_tree().current_scene = r
	await _w(120)
	for k: String in KINDS:
		if not only.is_empty() and not only.has(k.get_file()):
			continue
		await _kill(k)
	var f: FileAccess = FileAccess.open(out.path_join("death_probe.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(res, " "))
	f.close()
	print("F DEATH PROBE DONE ", out)
	get_tree().quit()


func _w(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _kill(k: String) -> void:
	var hx: float = 560.0
	r.hero.global_position = Vector2(hx, 320.0)
	r.hero.velocity = Vector2.ZERO
	r.hero.facing = 1
	r.cam.snap_now()
	await _w(10)
	var e: IchorEnemy = (load("res://game/enemies/%s.tscn" % k) as PackedScene).instantiate() as IchorEnemy
	r.add_child(e)
	e.global_position = Vector2(hx + 30.0, 320.0)
	if e is Mawroot:
		(e as Mawroot).dormant = true
	await _w(40)
	e.cooldown_f = 999
	e.health.hp = 1
	e.global_position.x = hx + 30.0
	var rows: Array = []
	var snaps: Array[Image] = []
	Input.action_press(&"attack_a")
	var t: int = 0
	var died_at: int = -1
	var last_tex: int = 0
	var tex_changes: int = 0
	while t < AFTER_F + 40:
		await _w(1)
		t += 1
		if t == 3:
			Input.action_release(&"attack_a")
		if not is_instance_valid(e):
			rows.append({"t": t, "gone": true})
			break
		if died_at < 0:
			if e.dead:
				died_at = t
			elif t == 30:  # the swing faced the mouse and missed: a direct blow (the death path is the same from on_hit)
				var info: HitInfo = HitInfo.new()
				info.attacker = r.hero
				info.damage = 99
				info.source_pos = r.hero.global_position
				info.hitstop_f = 5
				e.on_hit(info)
				res["direct_" + k.get_file()] = true
				continue
			elif t == 34:  # a guard stopped it (the Warden's pavise): the death itself is what this probe looks at
				e.die()
				res["die_call_" + k.get_file()] = true
				continue
			else:
				continue
		var tid: int = e.body_sprite.texture.get_rid().get_id() if e.body_sprite.texture != null else 0
		if tid != last_tex:
			tex_changes += 1
			last_tex = tid
		rows.append({"t": t - died_at, "clip": String(e.clip), "i": e._frame_index(), "tex": tid, "vis": e.visible,
			"state": String(e.state), "sf": e.state_f, "hs": e.hitstop_f, "clip_t": e.clip_t})
		if (t - died_at) % SNAP_EVERY == 0:
			snaps.append(await _crop(e))
	Input.action_release(&"attack_a")
	if is_instance_valid(e):
		e.queue_free()
	var name: String = k.get_file()
	res[name] = {"died_at": died_at, "tex_changes": tex_changes, "rows": rows}
	if not snaps.is_empty():
		var cw: int = 96
		var ch: int = 96
		var sheet: Image = Image.create(cw * snaps.size(), ch, false, Image.FORMAT_RGBA8)
		for i: int in snaps.size():
			sheet.blit_rect(snaps[i], Rect2i(0, 0, cw, ch), Vector2i(i * cw, 0))
		sheet.resize(sheet.get_width() * 3, sheet.get_height() * 3, Image.INTERPOLATE_NEAREST)
		sheet.save_png(out.path_join("strip_%s.png" % name))
	print("F DEATH ", name, " died_at=", died_at, " rows=", rows.size(), " tex_changes=", tex_changes)


func _crop(e: Node2D) -> Image:
	await RenderingServer.frame_post_draw
	var raw: Image = get_viewport().get_texture().get_image()
	var img: Image = raw.duplicate() as Image
	ColliderDump.to_srgb8(img)  # the 2D buffer is linear (hdr_2d): the sRGB curve in float, as the strips
	var p: Vector2 = Vector2(320, 200)
	if is_instance_valid(e):
		p = e.get_global_transform_with_canvas().origin
	var rr: Rect2i = Rect2i(int(p.x) - 48, int(p.y) - 80, 96, 96)
	rr = rr.intersection(Rect2i(0, 0, img.get_width(), img.get_height()))
	var c: Image = Image.create(96, 96, false, Image.FORMAT_RGBA8)
	c.fill(Color(0.1, 0.1, 0.12))
	if rr.size.x > 0 and rr.size.y > 0:
		c.blit_rect(img, rr, Vector2i.ZERO)
	return c
