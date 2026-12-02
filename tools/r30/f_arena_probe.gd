extends Node
## Run 30 F item 3's probe: the Sapheart's arena launched directly (god mode), stills from fixed spots and times; numbers to probe.json.
##   --out=<abs dir> [--spots=x,y;x,y...] [--ticks=N] [--queue=move,move] [--every=F]
var out: String = ""
var room: Node2D = null
var res: Dictionary = {}
var spots: Array[Vector2] = []
var ticks: int = 600
var every: int = 60
var queue: Array[String] = []


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--spots="):
			for p: String in a.substr(8).split(";"):
				var xy: PackedStringArray = p.split(",")
				spots.append(Vector2(float(xy[0]), float(xy[1])))
		elif a.begins_with("--ticks="):
			ticks = int(a.substr(8))
		elif a.begins_with("--every="):
			every = int(a.substr(8))
		elif a.begins_with("--queue="):
			queue.assign(a.substr(8).split(","))
	DirAccess.make_dir_recursive_absolute(out)
	F2Tunables.persist = false
	HeroHud.card_seen = true
	await get_tree().process_frame
	CheatsPage.register_f2()
	F2Tunables.set_value(CheatsPage.GOD, true)
	room = (load(ForestRoute.BOSS_SCENE) as PackedScene).instantiate() as Node2D
	room.name = "World"
	get_tree().root.add_child(room)
	get_tree().current_scene = room
	var boss: Sapheart = room.get(&"boss") as Sapheart
	for q: String in queue:
		boss.forced_queue.append(StringName(q))
	var hero: Hero = room.get(&"hero") as Hero
	var n: int = 0
	for t: int in ticks:
		await get_tree().physics_frame
		if not spots.is_empty() and t % every == 0:
			var sp: Vector2 = spots[(t / every) % spots.size()]
			hero.global_position = sp
			hero.velocity = Vector2.ZERO
		if t % every == every - 1:
			res["s%03d" % n] = [String(boss.state), String(boss.attack_id), boss.state_f, roundi(boss.sweep_x), roundi(boss.global_position.x), roundi(boss.global_position.y)]
			await _snap("a_%03d" % n)
			n += 1
	var ids: Array[String] = []
	for m: Dictionary in boss.move_log:
		ids.append(String(m.get("id", "")))
	res["boss_moves"] = ids
	res["boss_hp"] = boss.health.hp
	var f: FileAccess = FileAccess.open(out.path_join("probe.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(res, " "))
	f.close()
	print("F ARENA PROBE ", JSON.stringify(res))
	get_tree().quit()


func _snap(name: String) -> void:
	await RenderingServer.frame_post_draw
	var raw: Image = get_viewport().get_texture().get_image()
	if raw.get_format() == Image.FORMAT_RGBH or raw.get_format() == Image.FORMAT_RGBAH:
		var f: FileAccess = FileAccess.open(out.path_join(name + ".rgbah"), FileAccess.WRITE)
		f.store_32(raw.get_width())
		f.store_32(raw.get_height())
		f.store_32(4 if raw.get_format() == Image.FORMAT_RGBAH else 3)
		f.store_buffer(raw.get_data())
		f.close()
	else:
		raw.convert(Image.FORMAT_RGBA8)
		raw.save_png(out.path_join(name + "_fine.png"))
