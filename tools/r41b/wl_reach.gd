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
	WastelandRoom.entry = Vector2(7480.0, 320.0)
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
		if absf(v.global_position.x - 7535.0) < 10.0:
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
	for mode: String in ["none", "dj", "dash", "dj+dash", "dash+dj"]:
		h.global_position = Vector2(cx, 320.0)
		h.velocity = Vector2.ZERO
		for i: int in 40:
			await get_tree().physics_frame
		Input.action_press(&"jump")
		var f: int = 0
		var fired: bool = false
		var apex: float = 999.0
		var x_at: float = -1.0
		var phase_f: int = 0
		while f < 400:
			await get_tree().physics_frame
			f += 1
			var p: Vector2 = h.global_position
			apex = minf(apex, p.y)
			if not fired and p.y < top + 8.0:
				fired = true
				phase_f = 0
				Input.action_press(&"move_right")
			if fired:
				phase_f += 1
				if mode == "dj" or mode == "dj+dash":
					if phase_f == 1:
						Input.action_release(&"jump")
					elif phase_f == 2:
						Input.action_press(&"jump")
				if mode == "dash" or mode == "dash+dj":
					if phase_f == 1:
						Input.action_press(&"dash")
					elif phase_f == 3:
						Input.action_release(&"dash")
				if mode == "dj+dash" and phase_f == 6:
					Input.action_press(&"dash")
				if mode == "dj+dash" and phase_f == 8:
					Input.action_release(&"dash")
				if mode == "dash+dj":
					if phase_f == 12:
						Input.action_release(&"jump")
					elif phase_f == 13:
						Input.action_press(&"jump")
				if phase_f > 20 and mode != "none":
					Input.action_release(&"jump")
				if phase_f > 6 and p.y > top + 15.0 and x_at < 0.0 and h.velocity.y > 0.0:
					x_at = p.x - edge
			if fired and h.is_on_floor():
				break
		Input.action_release(&"jump")
		Input.action_release(&"move_right")
		Input.action_release(&"dash")
		print("WL REACH %s: x past the edge at ledge height %d, apex y %d, top %d, floor landing x %d" % [mode, int(x_at), int(apex), int(top), int(h.global_position.x - edge)])
		for i: int in 30:
			await get_tree().physics_frame
