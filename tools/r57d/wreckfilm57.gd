extends Node
## Run 57 lane D: the MOONSHOT's wreck pieces filmed IN GAME (the lead 04:20: "the fall per tick and at rest, both facings, beside today's").
## The arena as lane W's probe kit builds it (the rows pinned ON: R57 WASTELAND BOSS, R57 MOONSHOT); the boss stood at x 900 with the given facing;
## W's own R57Arena.r57_wreck(&"turret") and (&"pod") throw both pieces (they fall over WRECK_FALL_F ticks and land); one 640x360 sRGB shot every
## --every ticks for --ticks; four takes: drawn (X11) facing -1 / +1, then today's pieces (R57ArenaArt.drawn_wreck = false) facing -1 / +1.
##   python tools/godot_slot.py --timeout 200 -- --path . --resolution 640x360 --windowed --fixed-fps 60 --audio-driver Dummy res://tools/r57d/wreckfilm57.tscn -- --out=<abs dir> [--ticks=40] [--every=2]

var out: String = ""
var ticks: int = 40
var every: int = 2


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
	R57Scope.register_f2()
	F2Tunables.set_value(R57Scope.ROW_BOSS, true)
	F2Tunables.set_value(R57Scope.ROW_MOONSHOT, true)
	await get_tree().process_frame
	for take: Array in [["drawn_left", true, -1], ["drawn_right", true, 1], ["today_left", false, -1], ["today_right", false, 1]]:
		await _take(String(take[0]), bool(take[1]), int(take[2]))
	R57ArenaArt.drawn_wreck = true
	get_tree().quit(0)


func _take(name: String, drawn: bool, facing: int) -> void:
	var dir: String = out.path_join(name)
	DirAccess.make_dir_recursive_absolute(dir)
	R57ArenaArt.drawn_wreck = drawn
	var room: R57Arena = R57ProbeKit.make(get_tree())
	for i: int in 20:
		await get_tree().physics_frame
	var b: R57Boss = room.boss
	b.global_position = Vector2(900.0, b.floor_y)
	b.facing = facing
	b.process_mode = Node.PROCESS_MODE_DISABLED  # it stands still (drawn, not thinking): only the pieces move
	room.hero.global_position = Vector2(700.0 if facing < 0 else 1100.0, 296.0)
	room.hero.max_hp = 50
	room.hero.hp = 50
	await get_tree().physics_frame
	room.r57_wreck(&"turret")
	room.r57_wreck(&"pod")
	var log: PackedStringArray = []
	for t: int in ticks:
		await get_tree().physics_frame
		room.hero.hp = room.hero.max_hp
		var at: PackedStringArray = []
		for w: Dictionary in room.wrecks:
			var n: Node2D = w["node"] as Node2D
			at.append("%s %d,%d" % [String(w["id"]), int(n.global_position.x), int(n.global_position.y)])
		log.append("%d %s" % [t, " | ".join(at)])
		if t % every == 0 or t == ticks - 1:
			await RenderingServer.frame_post_draw
			ColliderDump.to_srgb8(get_viewport().get_texture().get_image()).save_png("%s/tick_%04d.png" % [dir, t])
	var f: FileAccess = FileAccess.open(dir.path_join("states.txt"), FileAccess.WRITE)
	if f != null:
		f.store_string("\n".join(log) + "\n")
	print("R57D WRECK FILM ", name, " floor_y ", room.floor_y, " ", log[log.size() - 1])
	room.queue_free()
	for i: int in 3:
		await get_tree().process_frame
