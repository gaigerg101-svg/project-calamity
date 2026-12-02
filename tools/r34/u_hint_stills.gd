extends Node
## Run 34 lane U: stills of the hint caps in a real room, at a person's eye (windowed, 640x360, one Godot through godot_slot):
##   python tools/godot_slot.py --timeout 200 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r34/u_hint_stills.tscn -- --out=<abs dir> [--scene=res://rooms/story/training.tscn] [--lessons=jump,combo,air_attack,hold_jump,move] [--off=1]
## Instantiates the scene, lets it settle, shows each lesson cap by hand (StoryKeyPrompt on the room's `keys`, else a new one), and saves one PNG per lesson.
var out: String = ""
var scene_path: String = "res://rooms/story/training.tscn"
var lessons: PackedStringArray = ["jump", "combo", "air_attack", "hold_jump", "move"]
var off: bool = false
var tab: String = ""  ## --tab=start,mid,late,full,off: the Tab at a kit (SimpleTab; off = the old Grimoire)
var esc: bool = false  ## --esc=1: the Esc pause menu (main page, then its CHEATS page)
var weaponcap: bool = false  ## --weaponcap=1: BEGIN's Forest with the weapon unlocked: the ATTACK cap on its first screen
var shot_only: int = 0  ## --wait=N: just wait N physics frames in the scene (it plays itself, no hero poking) and save one still, then --out/wait_N.png
var jump_id: String = ""  ## --jump=<beat>: JUMP TO that beat of BEGIN (kit, flags), wait, press Tab (the real action), save the Tab and a still before it
var walk_to_unlock: String = ""  ## --walk=<kit key>: with --jump, walk right until that key is earned
var lesson_spots: bool = false  ## --lesson_spots=1 (training): the hero at each lesson's station, its cap shown
var tp_x: float = -1.0  ## --tp=<world x> with --jump: put the hero there (no touch on the way), wait, one still
var card: bool = false  ## --card=1: the HUD's key card (a direct launch of a room with a hero shows it once)
var ends: bool = false  ## --ends=1: a still with him at the room's left end, one at its right end (the camera follows)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	Story.headless_on = true
	Story.name_path = "user://tests/u_stills.cfg"
	Chain.chain_path = "user://tests/u_stills_chain.cfg"
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--scene="):
			scene_path = a.substr(8)
		elif a.begins_with("--lessons="):
			lessons = a.substr(10).split(",", false)
		elif a.begins_with("--tab="):
			tab = a.substr(6)
		elif a.begins_with("--esc="):
			esc = a.substr(6) == "1"
		elif a.begins_with("--weaponcap="):
			weaponcap = a.substr(12) == "1"
		elif a.begins_with("--wait="):
			shot_only = int(a.substr(7))
		elif a.begins_with("--jump="):
			jump_id = a.substr(7)
		elif a.begins_with("--walk="):
			walk_to_unlock = a.substr(7)
		elif a.begins_with("--lesson_spots="):
			lesson_spots = a.substr(15) == "1"
		elif a.begins_with("--tp="):
			tp_x = float(a.substr(5))
		elif a.begins_with("--card="):
			card = a.substr(7) == "1"
		elif a.begins_with("--ends="):
			ends = a.substr(7) == "1"
		elif a.begins_with("--off="):
			off = a.substr(6) == "1"
	DirAccess.make_dir_recursive_absolute(out)
	await get_tree().process_frame  # the root is busy setting up its children in _ready
	Story.register_f2()
	if off:
		F2Tunables.set_value(HintTable.ROW, false)
	if jump_id != "":
		var holder: Node = Node.new()  # JumpTo changes the scene: that frees the current scene, so this tool must not be it
		get_tree().root.add_child(holder)
		get_tree().current_scene = holder
		JumpTo.go(get_tree(), jump_id)
		for i: int in 240:
			await get_tree().physics_frame
		get_viewport().get_texture().get_image().save_png("%s/jump_%s_play.png" % [out, jump_id])
		if tp_x >= 0.0:
			var th: Hero = get_tree().get_first_node_in_group(&"hero") as Hero
			th.global_position.x = tp_x
			th.velocity = Vector2.ZERO
			for i: int in 100:
				await get_tree().physics_frame
			get_viewport().get_texture().get_image().save_png("%s/jump_%s_tp.png" % [out, jump_id])
			print("U TP x=", th.global_position.x)
			get_tree().quit(0)
			return
		if walk_to_unlock != "":  # --walk=<kit key>: hold move_right until that key is earned, show the stop and the cap
			KitMoment.enabled = true
			UnlockBeat.enabled = true
			var hh: Hero = get_tree().get_first_node_in_group(&"hero") as Hero
			Input.action_press(&"move_right")
			var n: int = 0
			while not Kit.has(StringName(walk_to_unlock)) and n < 1500:
				await get_tree().physics_frame
				n += 1
			Input.action_release(&"move_right")
			for k: int in 3:
				for i: int in 12:
					await get_tree().physics_frame
				for kn: Node in get_tree().get_nodes_in_group(&"key_cap"):
					var kc: OpeningKeyPrompt = kn as OpeningKeyPrompt
					if kc == null or hh == null or not kc.visible:
						continue
					print("U CAP ", kc.lesson_id, " word=", kc.word, " _w=", kc._w, " wordw=", kc._word_w(), " capsw=", kc._caps_w())
					print("U GAP hero_origin_x=", hh.get_global_transform_with_canvas().origin.x, " plate=", kc.plate_rect(), " gap_px=", kc.plate_rect().position.x - (hh.get_global_transform_with_canvas().origin.x + HintTable.body_half()))
				print("U HOLD t+", (k + 1) * 12, " locked=", hh.input.is_locked(UnlockBeat.REASON) if hh != null else "?", " x=", hh.global_position.x if hh != null else 0.0)
				get_viewport().get_texture().get_image().save_png("%s/jump_%s_unlock_%d.png" % [out, jump_id, k])
			for i: int in 70:
				await get_tree().physics_frame
			print("U HOLD t+106 locked=", hh.input.is_locked(UnlockBeat.REASON) if hh != null else "?", " started=", UnlockBeat.started, " walked=", n)
			get_tree().quit(0)
			return
		Input.action_press(&"skills")
		for i: int in 4:
			await get_tree().process_frame
		Input.action_release(&"skills")
		for i: int in 20:
			await get_tree().process_frame
		var scr: SkillTreeScreen = null
		var hh2: Hero = get_tree().get_first_node_in_group(&"hero") as Hero
		for c: Node in hh2.get_children():
			if c is SkillTreeScreen:
				scr = c as SkillTreeScreen
		print("U TAB open=", scr.is_open if scr != null else "?", " simple=", scr.simple_on if scr != null else "?", " paused=", get_tree().paused)
		var ev: InputEventKey = InputEventKey.new()  # a REAL key event: Tab closes the simple Tab and does not reopen it
		ev.physical_keycode = KEY_TAB
		ev.keycode = KEY_TAB
		ev.pressed = true
		Input.parse_input_event(ev)
		for i: int in 20:
			await get_tree().process_frame
		var ev2: InputEventKey = ev.duplicate() as InputEventKey
		ev2.pressed = false
		Input.parse_input_event(ev2)
		for i: int in 20:
			await get_tree().process_frame
		print("U TAB after real Tab key: open=", scr.is_open if scr != null else "?", " paused=", get_tree().paused)
		get_viewport().get_texture().get_image().save_png("%s/jump_%s_tab.png" % [out, jump_id])
		print("U JUMP ", jump_id, " paused=", get_tree().paused, " kit=", Kit.log)
		get_tree().quit(0)
		return
	Story.scene_handler = func(_p: String) -> void: pass
	Chain.scene_handler = func(_p: String) -> void: pass
	HeroHud.card_seen = not card
	HeroHud.enabled = true
	if weaponcap:
		KitMoment.enabled = true
		Kit.force_active = 1
		Kit.unlock(&"weapon")
	var sc: Node = (load(scene_path) as PackedScene).instantiate()
	get_tree().root.add_child(sc)
	get_tree().current_scene = sc
	if shot_only > 0:
		for i: int in shot_only:
			await get_tree().physics_frame
			if i % 600 == 599:
				get_viewport().get_texture().get_image().save_png("%s/wait_%d.png" % [out, i + 1])
		get_viewport().get_texture().get_image().save_png("%s/wait_end.png" % out)
		print("U WAIT shot")
		get_tree().quit(0)
		return
	for i: int in 150:
		await get_tree().physics_frame
	var h: Hero = sc.get(&"hero") as Hero
	var kp: OpeningKeyPrompt = sc.get(&"keys") as OpeningKeyPrompt
	if kp == null or not kp.is_inside_tree():
		var layer: CanvasLayer = CanvasLayer.new()
		layer.layer = 50
		sc.add_child(layer)
		kp = StoryKeyPrompt.new()
		layer.add_child(kp)
	kp.avoid = h
	if h != null:
		h.invulnerable = true
	if weaponcap:
		for i: int in 200:
			await get_tree().physics_frame
		get_viewport().get_texture().get_image().save_png("%s/weapon_cap.png" % out)
		print("U WEAPONCAP shot")
		get_tree().quit(0)
		return
	if esc:
		var e: InputEventKey = InputEventKey.new()
		e.physical_keycode = KEY_ESCAPE
		e.keycode = KEY_ESCAPE
		e.pressed = true
		Input.parse_input_event(e)
		for i: int in 12:
			await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png("%s/esc_main%s.png" % [out, "_off" if off else ""])
		var d: InputEventKey = InputEventKey.new()
		d.physical_keycode = KEY_DOWN
		d.keycode = KEY_DOWN
		d.pressed = true
		for n: int in 3:
			Input.parse_input_event(d)
			for i: int in 6:
				await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png("%s/esc_cheats%s.png" % [out, "_off" if off else ""])
		print("U ESC shot")
		get_tree().quit(0)
		return
	if lesson_spots and h != null:
		var plan: Dictionary = sc.get(&"PLAN") if sc.get(&"PLAN") != null else {}
		var seren_n: Node2D = sc.get(&"seren") as Node2D
		for id2: String in ["move", "jump", "combo", "air_attack"]:
			var row: Array = plan.get(id2, []) as Array
			if row.is_empty():
				continue
			var at: Array = row[1] as Array
			var mx: float = float(sc.call(&"_marker_x", StringName(String(at[0])), 0.0))
			h.global_position.x = mx - 40.0
			h.velocity = Vector2.ZERO
			if seren_n != null:
				seren_n.global_position.x = mx + float(at[1])
			for i: int in 30:
				await get_tree().physics_frame
			kp.show_lesson(String(row[2]))
			for i: int in 8:
				await get_tree().physics_frame
			await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png("%s/lesson_%s.png" % [out, id2])
			print("U LESSON ", id2, " plant=", kp._plant, " rect=", kp.plate_rect())
		get_tree().quit(0)
		return
	if tab != "":
		Kit.force_active = 1
		var kits: Dictionary = {"start": [], "mid": [&"weapon", &"parry", &"ichor", &"tab", &"level"], "late": [&"weapon", &"parry", &"ichor", &"tab", &"level", &"dash", &"double_jump"],
			"full": [&"weapon", &"parry", &"ichor", &"tab", &"level", &"dash", &"double_jump", &"float", &"grapple"]}
		for c: String in tab.split(",", false):
			Kit.reset_for_test()
			Kit.force_active = 1
			for k: Variant in (kits.get(c.trim_suffix("_off"), []) as Array):
				Kit.unlock(StringName(k))
			Loadout.add_ichor(6)
			SimpleTab.headless_on = true
			if c.ends_with("_off"):
				F2Tunables.set_value(SimpleTab.ROW, false)
			var sc2: SkillTreeScreen = SkillTreeScreen.open_for(h)
			for i: int in 8:
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png("%s/tab_%s.png" % [out, c])
			print("U TAB ", c, " simple=", sc2.simple_on, " powers=", SimpleTab.powers(h).size())
			sc2.close()
			F2Tunables.set_value(SimpleTab.ROW, true)
		get_tree().quit(0)
		return
	if card:
		for i: int in 90:
			await get_tree().physics_frame
		await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png("%s/keys_card%s.png" % [out, "_off" if off else ""])
		print("U CARD shot")
		get_tree().quit(0)
		return
	if ends and h != null:
		var rw: float = float(sc.get(&"room_w"))
		for e: Array in [["left", 40.0], ["right", rw - 40.0], ["mid", rw * 0.5]]:
			h.global_position = Vector2(float(e[1]), h.global_position.y)
			for i: int in 70:
				await get_tree().physics_frame
			await get_tree().process_frame
			(get_viewport().get_texture().get_image()).save_png("%s/%s_%s%s.png" % [out, scene_path.get_file().get_basename(), e[0], "_off" if off else ""])
			print("U END ", e[0], " hero_x=", h.global_position.x, " cam_x=", (sc.get(&"cam") as Camera2D).global_position.x, " room_w=", rw)
		get_tree().quit(0)
		return
	for id: String in lessons:
		kp.show_lesson(id)
		for i: int in 6:
			await get_tree().physics_frame
		await get_tree().process_frame
		var img: Image = get_viewport().get_texture().get_image()
		img.save_png("%s/hint_%s%s.png" % [out, id, "_off" if off else ""])
		print("U STILL ", id, " plant=", kp._plant, " rect=", kp.plate_rect())
	get_tree().quit(0)
