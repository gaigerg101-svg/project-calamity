extends Node
## Run 40 lane E item 4: one blow on a Snow enemy, frame by frame, in its REAL room (R38 trail): the Rime Stump (s1_stump), the Votive Ram (s2_ram) and, as the references,
## a Frozen Pilgrim (s1_a, medium like the stump) and a Cairn Warden (s2_a, heavy like the ram). The hero (unhurtable) stands beside it, faces it and swings once; every frame
## from 4 before the first contact to 30 after is saved at 1x (the hit-stop holds, the flash, the jitter, the knockback), plus "R40E HIT" lines: hitstop_f, flash, the enemy's x.
##   python tools/godot_slot.py --timeout 200 -- --path . --fixed-fps 60 res://tools/r38/e_hitsheet.tscn -- --kind=stump --out=<abs dir>
## Windowed (it reads the screen). The sheet: python tools/r38/e_sheet.py-style 3x crop, made by the caller.

const WHERE: Dictionary = {"stump": ["s1_stump", -46.0], "ram": ["s2_ram", -150.0], "pilgrim": ["s1_a", -60.0], "warden": ["s2_a", -60.0]}

var kind: String = "stump"
var out: String = ""
var _room: SnowRoom = null
var _ring: Array[Image] = []


func _ready() -> void:
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	SkillNodes.persist = false
	Beats.persist = false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--kind="):
			kind = a.substr(7)
		elif a.begins_with("--out="):
			out = a.substr(6)
	await get_tree().process_frame
	HeroHud.card_seen = true
	GameState.reset()
	F2Tunables.clear_for_test()
	F2Tunables.set_value(&"hero_body_new", DisplayServer.get_name() != "headless")  # GG's body in any window (Run 41 P0: "why is it old sprite")
	F2Tunables.set_value(VotiveRam.ROW, true)
	F2Tunables.set_value(RimeStump.ROW, true)
	if not F2Tunables.has(SnowRoom.WHOLE_ROW):
		SnowRoom.register_f2()
	SnowEnemies.busy_until = 0
	SnowRoom.killed.clear()
	Kit.force_active = 1
	Kit.reset_story()
	for k2: StringName in [&"weapon", &"parry", &"ichor", &"tab", &"dash", &"double_jump", &"grapple"]:
		Kit.unlock(k2)
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/snow/trail_r38.json")) as Dictionary
	var spot: Vector2 = Vector2.ZERO
	for it: Variant in (d.get("items", []) as Array):
		var item: Dictionary = it as Dictionary
		if String(item.get("id", "")) == String((WHERE[kind] as Array)[0]):
			spot = Vector2(float(item["x"]), float(item["y"]))
	SnowRoom.entry = spot + Vector2(float((WHERE[kind] as Array)[1]), -8.0)
	SnowRoom.scene_handler = func(_p: String) -> void: pass
	_room = (load("res://rooms/snow/trail.tscn") as PackedScene).instantiate() as SnowRoom
	get_tree().root.add_child(_room)
	get_tree().current_scene = _room
	var h: Hero = _room.hero
	h.invulnerable = true
	var e: IchorEnemy = null
	for _i: int in 90:  # it spawns, settles, wakes
		await get_tree().physics_frame
		h.invulnerable = true
		e = _target(spot)
	if e == null:
		print("R40E HIT no %s near %s" % [kind, str(spot)])
		get_tree().quit(1)
		return
	var hits0: int = e.hits_taken
	var after: int = -1
	var n: int = 0
	for f: int in 240:
		h.invulnerable = true
		if is_instance_valid(e):
			h.input.mouse_override = e.global_position + Vector2(0.0, -26.0)
			h.facing = 1 if e.global_position.x > h.global_position.x else -1
		if after < 0 and f % 24 == 0:
			Input.action_press(&"attack_a")
		elif f % 24 == 3:
			Input.action_release(&"attack_a")
		await get_tree().physics_frame
		await RenderingServer.frame_post_draw
		var img: Image = get_viewport().get_texture().get_image()
		ColliderDump.to_srgb8(img)
		if after < 0:
			_ring.append(img)
			if _ring.size() > 4:
				_ring.pop_front()
			if is_instance_valid(e) and e.hits_taken > hits0:
				after = 0
				for im: Image in _ring:
					im.save_png(out.path_join("%s_%02d.png" % [kind, n]))
					n += 1
		else:
			img.save_png(out.path_join("%s_%02d.png" % [kind, n]))
			print("R40E HIT %s frame=%d hitstop=%d enemy_x=%.1f state=%s hero_hitstop=%d" % [kind, n, e.hitstop_f if is_instance_valid(e) else -1, e.global_position.x if is_instance_valid(e) else 0.0, String(e.state) if is_instance_valid(e) else "-", h.hitstop_f])
			n += 1
			after += 1
			if after >= 30:
				break
	Input.action_release(&"attack_a")
	print("R40E HITS %s saved=%d contact=%s" % [kind, n, "yes" if after >= 0 else "no"])
	get_tree().quit(0)


func _target(spot: Vector2) -> IchorEnemy:
	var best: IchorEnemy = null
	var bd: float = 160.0
	for n: Node in get_tree().get_nodes_in_group(&"enemies"):
		var e: IchorEnemy = n as IchorEnemy
		if e == null or e.dead:
			continue
		var dd: float = e.global_position.distance_to(spot)
		if dd < bd:
			bd = dd
			best = e
	return best
