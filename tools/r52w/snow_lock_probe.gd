extends Node
## Run 52 W: the Snow arena lock, per tick. The walkthrough is in god mode (the gates never hold), so this drives the trail's lock (x 9880-10500) itself with the hero NOT in god mode:
## it stands him 80 px before the trigger, walks him past it (the entry gate rises), then puts down whatever stands in the arena a short while after each wave comes in, until the lock opens. The room observer
## (tools/r52w/room_observer.gd) logs every spawn against the view (a drop must start above it), every camera step, every hitch, and writes a picture EVERY tick of the window after "close:", each "spawn:" and "open:".
##   python tools/godot_slot.py --timeout 200 -- --path . --resolution 640x360 --windowed --audio-driver Dummy --fixed-fps 60 res://tools/r52w/snow_lock_probe.tscn -- --audit_out=<abs>/audit.jsonl --audit_pics=<abs dir>

var _room: SnowRoom = null
var _t: int = 0
var _closed_t: int = -1
var _last_spawn_t: int = -1
var _seen_log: int = 0


func _ready() -> void:
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	SkillNodes.persist = false
	Beats.persist = false
	await get_tree().process_frame
	HeroHud.card_seen = true
	Kit.force_active = 0
	LockTrunk.register_f2()
	F2Tunables.set_value(&"r45w_locks", true)
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--f2."):
			var kv: PackedStringArray = a.substr(5).split("=")
			F2Tunables.set_value(StringName(kv[0]), kv[1] == "on")
	var o: Node = Node.new()
	o.set_script(load("res://tools/r52w/room_observer.gd"))
	o.name = "RoomObserver"
	get_tree().root.add_child(o)
	SnowRoom.entry = Vector2(9800.0, -45.0)
	_room = (load("res://rooms/snow/trail.tscn") as PackedScene).instantiate() as SnowRoom
	get_tree().root.add_child(_room)
	get_tree().current_scene = _room


func _physics_process(_d: float) -> void:
	if _room == null or not is_instance_valid(_room):
		return
	_t += 1
	_room.hero.invulnerable = true
	if _t == 90:
		_room.hero.global_position = Vector2(9945.0, -45.0)  # past trigger_x 9910: the entry gate rises behind him
		_room.hero.velocity = Vector2.ZERO
	var lk: SnowLock = _room.get_node_or_null(^"SnowLock") as SnowLock
	if lk == null:
		if _t > 200:
			print("SNOWLOCK no lock node: R45 ARENA LOCKS off or the layout has none")
			get_tree().quit(1)
		return
	while _seen_log < lk.log.size():
		var e: String = lk.log[_seen_log]
		_seen_log += 1
		print("SNOWLOCK t=%d %s" % [_t, e])
		if e.begins_with("close:"):
			_closed_t = _t
		if e.begins_with("spawn:"):
			_last_spawn_t = _t
		if e.begins_with("open:"):
			_closed_t = -2
			_last_spawn_t = _t
	var since: int = _t - (_last_spawn_t if _last_spawn_t >= 0 else _closed_t)
	if _closed_t >= 0 and since == 140:  # put down what stands in the arena (wave 0 on the first beat, then each wave)
		for n: Node in get_tree().get_nodes_in_group(&"enemies"):
			var en: IchorEnemy = n as IchorEnemy
			if en != null and not en.dead and en.has_method(&"die"):
				en.die()
	_room.hero.global_position.x = clampf(_room.hero.global_position.x, 9930.0, 10480.0) if _closed_t >= 0 else _room.hero.global_position.x
	if _closed_t == -2 and _t - _last_spawn_t > 180:
		get_tree().quit(0)
	if _t > 2400:
		print("SNOWLOCK timeout at t=%d (closed_t %d)" % [_t, _closed_t])
		get_tree().quit(2)
