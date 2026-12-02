extends Node
## Run 55 lane D: a Wasteland PAIR per tick at 1x in its real room (place44), the hero invulnerable and standing still where both can reach him.
##   python tools/godot_slot.py --timeout 280 -- --path . --resolution 640x360 --windowed --fixed-fps 60 --audio-driver Dummy res://tools/r55d/look_pair.tscn --
##     --out=<abs dir> --x=6620 --y=300 --ticks=420 [--f2.r55_attack_sets=on|off] [--kinds=wl_trooper,wl_grenadier]
## Writes tick_NNNN.png (640x360, every tick) and states.txt ("t <kind> <state> <state_f> <tell colour> | <kind> ..." per tick); every enemy not in --kinds is removed.

var out: String = ""
var ticks: int = 420
var at: Vector2 = Vector2(6620.0, 300.0)
var kinds: PackedStringArray = PackedStringArray(["wl_trooper", "wl_grenadier"])
var pins: Dictionary = {}
var room: WastelandRoom = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	SkillNodes.persist = false
	Beats.persist = false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--ticks="):
			ticks = int(a.substr(8))
		elif a.begins_with("--x="):
			at.x = float(a.substr(4))
		elif a.begins_with("--y="):
			at.y = float(a.substr(4))
		elif a.begins_with("--kinds="):
			kinds = a.substr(8).split(",")
		elif a.begins_with("--f2."):
			var kv: PackedStringArray = a.substr(5).split("=")
			pins[StringName(kv[0])] = kv[1] in ["true", "on", "1"]
	DirAccess.make_dir_recursive_absolute(out)
	seed(1)
	await get_tree().process_frame
	HeroHud.card_seen = true
	HeroHud.enabled = false
	GameState.reset()
	F2Tunables.set_value(&"hero_body_new", true)
	F2Tunables.register_r55()
	for k: StringName in pins.keys():
		F2Tunables.set_value(k, bool(pins[k]))
	SnowEnemies.busy_until = 0
	SnowEnemies.register_f2()
	R55AttackSets.clear()
	WastelandRoom.killed.clear()
	WastelandRoom.entry = at
	Kit.force_active = 1
	Kit.reset_story()
	for k2: StringName in [&"weapon", &"parry", &"ichor", &"tab", &"dash"]:
		Kit.unlock(k2)
	WalkFirst.force = -1
	R35Move.approach_seen = true
	var sc: Node = (load("res://rooms/wasteland/place44.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(sc)
	get_tree().current_scene = sc
	room = sc as WastelandRoom
	await _phys(60)
	room.hero.invulnerable = true
	var keep: Vector2 = room.hero.global_position
	for e: Node in get_tree().get_nodes_in_group(&"enemies"):
		var ie: IchorEnemy = e as IchorEnemy
		if ie == null:
			continue
		if not (String(ie.enemy_id) in kinds) or absf(ie.global_position.x - at.x) > 600.0:
			ie.queue_free()
		else:
			ie.wake_px = 0.0
	var log: PackedStringArray = []
	for t: int in ticks:
		await _phys(1)
		room.hero.global_position.x = keep.x
		var row: String = "%d" % t
		for e: Node in get_tree().get_nodes_in_group(&"enemies"):
			var ie2: IchorEnemy = e as IchorEnemy
			if ie2 != null and is_instance_valid(ie2) and not ie2.dead:
				row += " | %s %s %d %s x%d" % [ie2.enemy_id, ie2.state, ie2.state_f, String(ie2.tell_kind_now()) if ie2.state == &"tell" else "-", int(ie2.global_position.x)]
		log.append(row)
		await RenderingServer.frame_post_draw
		var img: Image = ColliderDump.to_srgb8(get_viewport().get_texture().get_image())
		img.save_png("%s/tick_%04d.png" % [out, t])
	var f: FileAccess = FileAccess.open(out.path_join("states.txt"), FileAccess.WRITE)
	if f != null:
		f.store_string("\n".join(log) + "\n")
	print("R55D LOOK PAIR ", ticks, " ticks at ", at, " -> ", out)
	get_tree().quit()


func _phys(n: int) -> void:
	for _i: int in n:
		await get_tree().physics_frame
