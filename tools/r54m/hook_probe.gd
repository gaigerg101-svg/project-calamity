extends Node
## Run 54 lane M (BUGS C1): the Cairn Trail hooks the walk bot needs an ASSIST at, replayed tick by tick in the real room (rooms/snow/trail.tscn,
## enemies off, the S2 kit + the hook). Per step: the rings that really stand within 320 px of the step's ring (the layout the game loads), then the
## bot's own rhythm (run right from 110 px before the lip, E held 3 ticks the tick he passes the lip, aimed at the step's ring, Right held) and the
## same press aimed at the nearest REAL ring. Per-tick rows to <out>/hook_<ri>.txt; one line a step to stdout:
##   HOOK_PROBE ri=<n> ring_step=(x,y) ring_real=(x,y)|none d=<px> bot_aim=<latched kind @tick|miss> real_aim=<...> enabled=<..>
##   python tools/godot_slot.py --timeout 240 -- --headless --fixed-fps 60 --path C:/Users/gaige/calamity-demo-3-r54m res://tools/r54m/hook_probe.tscn -- --out=C:/Users/gaige/calamity-demo-3-r54m/proofs/r54/m/hook

const STEPS: Array[Dictionary] = [
	{"ri": 102, "x": 7894.0, "rx": 7995.0, "ry": -130.0, "y": -40.0},
	{"ri": 112, "x": 8964.0, "rx": 9220.0, "ry": -122.0, "y": -40.0},
	{"ri": 125, "x": 10544.0, "rx": 10780.0, "ry": -190.0, "y": -40.0},
	{"ri": 156, "x": 14142.0, "rx": 14318.0, "ry": -135.0, "y": -40.0},
]

var _out: String = ""
var _lines: PackedStringArray = PackedStringArray()
var _only_ri: int = -1  ## --ri=<n>: that step only
var _via_shrine: bool = false  ## --via=shrine: the S2 kit WITHOUT the hook and no Chain.grant; the hook comes from Kit.unlock as SnowShrine gives it


func _ready() -> void:
	F2Tunables.persist = false
	Loadout.persist = false
	F2Tunables.register_r54()
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
		elif a.begins_with("--ri="):
			_only_ri = int(a.substr(5))
		elif a == "--via=shrine":
			_via_shrine = true
		elif a.begins_with("--f2."):
			var kv: PackedStringArray = a.substr(5).split("=")
			if kv.size() == 2:
				F2Tunables.set_value(StringName(kv[0]), kv[1] == "on")
	if _out == "":
		_out = ProjectSettings.globalize_path("user://r54m_hook")
	DirAccess.make_dir_recursive_absolute(_out)
	await get_tree().process_frame  # the root is still setting up its children on the first frame
	for st: Dictionary in STEPS:
		if _only_ri >= 0 and int(st["ri"]) != _only_ri:
			continue
		for aim_real: bool in [false, true]:
			await _trial(st, aim_real)
	get_tree().quit(0)


func _trial(st: Dictionary, aim_real: bool) -> void:
	var b: Dictionary = JumpTo.beat("snow_s2").duplicate(true)
	var kit: Array = (b.get("kit", []) as Array).duplicate()
	if not _via_shrine:
		kit.append("grapple")
	b["kit"] = kit
	JumpTo._begin(get_tree(), b, true)
	Chain.where = &"forest"
	if not _via_shrine:
		Chain.grant(&"grapple")
	SnowRoom.spawn_on = false
	SnowRoom.killed.clear()
	var lip: float = float(st["x"])
	SnowRoom.entry = Vector2(lip - 110.0, float(st["y"]))
	var room: SnowRoom = (load("res://rooms/snow/trail.tscn") as PackedScene).instantiate() as SnowRoom
	get_tree().root.add_child(room)
	for i: int in 30:
		await get_tree().physics_frame
	while room.hero == null:
		await get_tree().physics_frame
	var h: Hero = room.hero
	if _via_shrine:
		Kit.unlock(&"grapple", h.global_position)  # what SnowShrine._physics_process does at the altar
	h.global_position = Vector2(lip - 110.0, float(st["y"]))
	h.velocity = Vector2.ZERO
	h.relics.set_on(&"line", true)  # live play: SnowRoom's RelicSet.apply_live_defaults turns the hook on outside a headless run
	for i: int in 20:
		await get_tree().physics_frame
	var ring_step: Vector2 = Vector2(float(st["rx"]), float(st["ry"]))
	var best: Node2D = null
	var rings: PackedStringArray = PackedStringArray()
	for n: Node in get_tree().get_nodes_in_group(Grapple.RING_GROUP):
		var r: Node2D = n as Node2D
		if r == null or not r.is_inside_tree():
			continue
		var d: float = r.global_position.distance_to(ring_step)
		if d < 400.0:
			rings.append("(%d,%d)%s" % [int(r.global_position.x), int(r.global_position.y), "" if r.visible else "hidden"])
			if best == null or d < best.global_position.distance_to(ring_step):
				best = r
	var aim: Vector2 = best.global_position if (aim_real and best != null) else ring_step
	var rows: PackedStringArray = PackedStringArray()
	var gates: String = "enabled=%s kit_grapple=%s line=%s prog_unlocked=%s chain_gates=%s chain_owns=%s relic_allowed=%s via=%s" % [h.grapple.enabled(), Kit.has(&"grapple"), h.relics.has(&"line"),
		Progression.unlocked(&"grapple"), Chain.gates(), Chain.owns(&"grapple"), SkillTree.relic_allowed(&"line"), "shrine" if _via_shrine else "grant"]
	rows.append("# ri=%d aim=%s (%s) hero start %s %s range=%.0f rings near: %s" % [int(st["ri"]), str(aim), "real ring" if aim_real else "the step's ring",
		str(h.global_position), gates, h.grapple.range_px(), " ".join(rings)])
	var pressed: int = -1
	var latched: String = "miss"
	Input.action_press(&"move_right")
	for t: int in 150:
		if pressed < 0 and h.global_position.x >= lip:
			pressed = t
			h.grapple.aim_point = aim
			Input.action_press(&"grapple")
		if pressed >= 0 and t == pressed + 3:
			Input.action_release(&"grapple")
		await get_tree().physics_frame
		var gp: String = String(h.grapple.phase)
		if latched == "miss" and (gp == "pull" or gp == "hold"):
			latched = "%s@%d (%d,%d)" % [String(h.grapple.anchor_kind), t - pressed, int(h.grapple.anchor.x), int(h.grapple.anchor.y)]
		rows.append("t=%d x=%.1f y=%.1f vx=%.0f vy=%.0f st=%s gp=%s hook=(%.0f,%.0f) gust=%.2f" % [t, h.global_position.x, h.global_position.y, h.velocity.x, h.velocity.y,
			String(h.state), gp, h.grapple.hook_pos.x, h.grapple.hook_pos.y, room.gust])
	Input.action_release(&"move_right")
	Input.action_release(&"grapple")
	var line: String = gates + " | HOOK_PROBE ri=%d aim=%s ring_step=(%d,%d) ring_real=%s pressed_t=%d -> %s" % [int(st["ri"]), "real" if aim_real else "step", int(ring_step.x), int(ring_step.y),
		("(%d,%d) d=%.0f" % [int(best.global_position.x), int(best.global_position.y), best.global_position.distance_to(ring_step)]) if best != null else "none", pressed, latched]
	print(line)
	rows.append(line)
	var f: FileAccess = FileAccess.open(_out.path_join("hook_%d_%s.txt" % [int(st["ri"]), "real" if aim_real else "step"]), FileAccess.WRITE)
	if f != null:
		f.store_string("\n".join(rows) + "\n")
		f.close()
	get_tree().root.remove_child(room)
	room.queue_free()
	await get_tree().physics_frame
