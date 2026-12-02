extends Node
## Run 57 lane D: the new arena's ENTRANCE filmed in game, per tick (the lead 02:41: "the dark machine, the lamp and the slit coming on, <= 4 s,
## skipped after a death"). The arena built as lane W's probe kit builds it, but with the entrance ON and the hero at the mouth; he steps over
## the entrance line (x 200) on tick 10; one 640x360 shot every --every ticks (sRGB) for --ticks; states.txt = "tick state drawn_pose eye".
## Then (--retry=1) a second take with R57Arena.from_death = true: the entrance must be skipped.
##   python tools/godot_slot.py --timeout 200 -- --path . --resolution 640x360 --windowed --fixed-fps 60 --audio-driver Dummy res://tools/r57d/entrance57.tscn -- --out=<abs dir> [--ticks=260] [--every=1] [--retry=1]

var out: String = ""
var ticks: int = 260
var every: int = 1
var retry: bool = false
var room: R57Arena = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	SkillNodes.persist = false
	Beats.persist = false
	HeroHud.card_seen = true
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--ticks="):
			ticks = int(a.substr(8))
		elif a.begins_with("--every="):
			every = maxi(1, int(a.substr(8)))
		elif a.begins_with("--retry="):
			retry = a.substr(8) == "1"
	R57Scope.register_f2()
	F2Tunables.set_value(R57Scope.ROW_BOSS, true)
	Kit.force_active = 1
	Kit.reset_story()
	for k: StringName in [&"weapon", &"parry", &"dash", &"double_jump", &"grapple"]:
		Kit.unlock(k)
	await get_tree().process_frame
	await _take(out.path_join("entrance"), false)
	if retry:
		await _take(out.path_join("retry"), true)
	get_tree().quit(0)


func _take(dir: String, from_death: bool) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	if room != null and is_instance_valid(room):
		room.queue_free()
		await get_tree().process_frame
	R57Arena.reset_for_test()  # the statics R57ProbeKit.make sets, with the entrance ON and the hero at the mouth
	R57Boss.reset_for_test()
	R57Arena.skip_entrance = false
	R57Arena.from_death = from_death
	R57Arena.hero_spawn = Vector2(150.0, 296.0)
	R57Arena.no_auto_reload = true
	R57Arena.seed = 1
	R57Scope.force_arena = 1
	room = (load(R57ProbeKit.SCENE) as PackedScene).instantiate() as R57Arena
	get_tree().root.add_child(room)
	get_tree().current_scene = room
	var log: PackedStringArray = []
	for t: int in ticks:
		if t == 10:
			room.hero.global_position = Vector2(280.0, 296.0)  # over the entrance line (data arena.entrance_x 232 + 24)
		await get_tree().physics_frame
		room.hero.hp = room.hero.max_hp
		var pose: String = String(room.boss.drawn_pose()) if room.boss != null and room.boss.has_method(&"drawn_pose") else "?"
		var art: Node = room.boss.get_node_or_null(^"Art") if room.boss != null else null
		var eye: String = String((art.get(&"glow") as Dictionary).get(&"eye", &"?")) if art != null and art.get(&"glow") is Dictionary else "?"
		log.append("%d %s %s %s" % [t, String(room.boss.state) if room.boss != null else "?", pose, eye])
		if t % every == 0:
			await RenderingServer.frame_post_draw
			ColliderDump.to_srgb8(get_viewport().get_texture().get_image()).save_png("%s/tick_%04d.png" % [dir, t])
	var f: FileAccess = FileAccess.open(dir.path_join("states.txt"), FileAccess.WRITE)
	if f != null:
		f.store_string("\n".join(log) + "\n")
