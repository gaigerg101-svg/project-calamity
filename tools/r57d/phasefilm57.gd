extends Node
## Run 57 lane D: the PHASE LINES filmed in game (no pop when the hull changes: X7's worn armour at phase 2 under the part-break flash, X10's
## bare hull at the phase-3 shed). The arena as lane W's probe kit builds it; the hero 300 px away; on tick 20 the boss's own phase entry
## (_on_phase_entered(&"p2")), on tick 140 (&"p3"); its health set to the line each time. One 640x360 sRGB shot every --every ticks; states.txt =
## "tick state pose wear broken".
##   python tools/godot_slot.py --timeout 200 -- --path . --resolution 640x360 --windowed --fixed-fps 60 --audio-driver Dummy res://tools/r57d/phasefilm57.tscn -- --out=<abs dir> [--ticks=320] [--every=1]

var out: String = ""
var ticks: int = 320
var every: int = 1
var moon: int = -1  ## --moon=0|1: WORLD > R57 MOONSHOT pinned OFF / ON (default: the row's own default)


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
		elif a.begins_with("--moon="):
			moon = int(a.substr(7))
	R57Scope.register_f2()
	F2Tunables.set_value(R57Scope.ROW_BOSS, true)
	if moon >= 0:
		F2Tunables.set_value(R57Scope.ROW_MOONSHOT, moon == 1)
	print("R57D PHASE FILM moonshot ", R57Scope.moonshot())
	await get_tree().process_frame
	DirAccess.make_dir_recursive_absolute(out)
	var room: R57Arena = R57ProbeKit.make(get_tree())
	for i: int in 20:
		await get_tree().physics_frame
	var b: R57Boss = room.boss
	var log: PackedStringArray = []
	for t: int in ticks:
		if t == 20:
			b.health.hp = int(b.health.max_hp * 0.59)
			b._on_phase_entered(&"p2", &"p1")
		elif t == 140:
			b.health.hp = int(b.health.max_hp * 0.24)
			b._on_phase_entered(&"p3", &"p2")
		await get_tree().physics_frame
		room.hero.hp = room.hero.max_hp
		var art: Node = b.get_node_or_null(^"Art")
		var wear: int = int(art.get(&"wear")) if art != null else -1
		log.append("%d %s %s wear%d %s" % [t, String(b.state), String(b.drawn_pose()), wear, str(b.broken_parts())])
		if t % every == 0:
			await RenderingServer.frame_post_draw
			ColliderDump.to_srgb8(get_viewport().get_texture().get_image()).save_png("%s/tick_%04d.png" % [out, t])
	var f: FileAccess = FileAccess.open(out.path_join("states.txt"), FileAccess.WRITE)
	if f != null:
		f.store_string("\n".join(log) + "\n")
	print("R57D PHASE FILM ", log[log.size() - 1])
	get_tree().quit(0)
