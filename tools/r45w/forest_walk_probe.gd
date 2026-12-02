extends Node
## Run 45 W (the lead 17:40: Build 2's BEGIN walk was stuck in forest:s3 at (2513, 320) and (2629, 320)): a capture-free probe of the walk's Forest bot: the Forest room is loaded, the hero (god mode, the walk's) put at --x, the room's own bot_tick
## (ForestRoom.bot_tick, what WalkForest calls) plays it for --secs seconds. Prints "FWP stuck at (x, y) t=..." the tick he has not moved 3 s with what stands within 160 px, and "FWP end x=... t=...".
##   python tools/godot_slot.py --timeout 200 -- --headless --fixed-fps 60 --path . res://tools/r45w/forest_walk_probe.tscn -- --x=2300 --secs=60 [--f2.r45w_perches=off] [--f2.r45m_attacks=off]

var room: ForestRoom = null
var secs: float = 60.0
var start_x: float = 2300.0
var f2_set: Array = []
var _t: int = 0
var _last_x: float = -1.0
var _still: int = 0
var _reported: int = 0
var _hurt: int = 0
var no_dash: bool = false  ## --nodash=1: the walk's own order: the dash is NOT in the kit until the hero takes it at DASH_SPOT


func _ready() -> void:
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	SkillNodes.persist = false
	Beats.persist = false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--x="):
			start_x = float(a.substr(4))
		elif a.begins_with("--nodash="):
			no_dash = a.substr(9) == "1"
		elif a.begins_with("--secs="):
			secs = float(a.substr(7))
		elif a.begins_with("--f2."):
			var kv: PackedStringArray = a.substr(5).split("=")
			f2_set.append([kv[0], kv[1] == "on"])
	await get_tree().process_frame
	HeroHud.card_seen = true
	Kit.force_active = 1
	Kit.reset_story()
	for k: StringName in ([&"weapon", &"parry", &"ichor", &"tab"] if no_dash else [&"weapon", &"parry", &"ichor", &"tab", &"dash", &"double_jump"]):
		Kit.unlock(k)
	Events.hero_hurt.connect(func(_a: Variant = null, _b: Variant = null, _c: Variant = null) -> void: _hurt += 1)
	CheatsPage.register_f2()
	F2Tunables.set_value(CheatsPage.GOD, true)
	for kv2: Array in f2_set:
		F2Tunables.set_value(StringName(String(kv2[0])), bool(kv2[1]))
	var sc: Node = (load("res://rooms/forest/forest.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(sc)
	get_tree().current_scene = sc
	room = sc as ForestRoom
	await get_tree().physics_frame
	await get_tree().physics_frame
	room.hero.global_position = Vector2(start_x, 300.0)
	room.hero.velocity = Vector2.ZERO
	room.stream.warm(start_x)
	room.stream.step(start_x)
	if room.cam != null:
		room.cam.reset()


func _physics_process(_d: float) -> void:
	if room == null or not is_instance_valid(room) or room.hero == null:
		return
	_t += 1
	room.bot_tick(null)
	var p: Vector2 = room.hero.global_position
	if absf(p.x - _last_x) < 1.0:
		_still += 1
	else:
		_still = 0
		_last_x = p.x
	if _still == 180 and _reported < 4:
		_reported += 1
		var near: Array[String] = []
		for n: Node in get_tree().get_nodes_in_group(&"enemies"):
			var e: Node2D = n as Node2D
			if e != null and e.global_position.distance_to(p) < 200.0:
				near.append("%s@(%d,%d) state=%s" % [String(e.name), int(e.global_position.x), int(e.global_position.y), String(e.get(&"state"))])
		var col_txt: String = ""
		for ci: int in room.hero.get_slide_collision_count():
			var cc: KinematicCollision2D = room.hero.get_slide_collision(ci)
			col_txt += " %s:%s@%s" % [str(cc.get_collider().get_class()), String(cc.get_collider().name), str(cc.get_position().round())]
		print("FWP stuck at (%d, %d) t=%d state=%s hurt=%d on_floor=%s wall=%s near=%s col=%s" % [int(p.x), int(p.y), _t, String(room.hero.state), _hurt, str(room.hero.is_on_floor()), str(room.hero.is_on_wall()), str(near), col_txt])
	if _t % 600 == 0:
		print("FWP t=%d hero=(%d, %d) stream=%d hurt=%d" % [_t, int(p.x), int(p.y), room.stream.current if room.stream != null else -1, _hurt])
	if _t % 120 == 0:
		print("FWP .. t=%d x=%d y=%d" % [_t, int(p.x), int(p.y)])
	if float(_t) / 60.0 >= secs or room.left:
		print("FWP end x=%d t=%d left=%s" % [int(p.x), _t, str(room.left)])
		get_tree().quit(0)
