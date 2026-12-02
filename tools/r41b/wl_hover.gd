extends Node
## Run 41 B: how far a vent-lifted hero gets sideways from the top of a column (the numbers the Bellows is drawn to): rise to the top holding Jump, then 4 modes: nothing, double jump, dash, both.
## Prints "WL REACH mode: x past the column's right edge when he is back down to the column top + 15 px (a ledge that high), apex y".
##   python tools/godot_slot.py --timeout 200 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r41b/wl_reach.tscn

var _room: WastelandRoom = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	SkillNodes.persist = false
	Beats.persist = false
	await get_tree().process_frame
	HeroHud.card_seen = true
	CombatConfig.section("r35m")["double_tap_ticks"] = 2
	Kit.force_active = 1
	Kit.reset_story()
	for k: String in "weapon,parry,dash,double_jump,grapple".split(",", false):
		Kit.unlock(StringName(k))
	WastelandChunk.spawn_on = false
	WastelandRoom.entry = Vector2(7060.0, 320.0)
	WastelandRoom.scene_handler = func(_p: String) -> void: pass
	var sc: Node = (load("res://rooms/wasteland/place41.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(sc)
	get_tree().current_scene = sc
	_room = sc as WastelandRoom
	await _run()
	get_tree().quit(0)


func _vent() -> HotVent:
	for n: Node in get_tree().get_nodes_in_group(&"hot_vent"):
		var v: HotVent = n as HotVent
		if absf(v.global_position.x - 7101.0) < 10.0:
			return v
	return null


func _run() -> void:
	var h: Hero = _room.hero
	h.invulnerable = true
	for i: int in 60:
		await get_tree().physics_frame
	var v: HotVent = _vent()
	if v == null:
		print("WL REACH no vent")
		return
	var top: float = v.global_position.y
	var cx: float = v.global_position.x + 32.0
	var edge: float = v.global_position.x + 64.0
	var foot: float = v.global_position.y + v.column.size.y
	h.global_position = Vector2(cx, foot)
	h.velocity = Vector2.ZERO
	for i: int in 40:
		await get_tree().physics_frame
	Input.action_press(&"jump")
	var f: int = 0
	var released: bool = false
	while f < 300:
		await get_tree().physics_frame
		f += 1
		var p: Vector2 = h.global_position
		if not released and p.y < top + 8.0:
			released = true
			Input.action_release(&"jump")
			print("WL HOVER released at f=%d pos=(%.1f,%.1f) v=(%.0f,%.0f) state=%s" % [f, p.x, p.y, h.velocity.x, h.velocity.y, String(h.state)])
		if released and f % 5 == 0:
			print("WL HOVER f=%d pos=(%.1f,%.1f) v=(%.0f,%.0f) state=%s floor=%s" % [f, p.x, p.y, h.velocity.x, h.velocity.y, String(h.state), str(h.is_on_floor())])
		if released and h.is_on_floor():
			print("WL HOVER landed at (%.1f,%.1f)" % [p.x, p.y])
			break
