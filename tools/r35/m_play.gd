extends Node
## Run 35 lane M: the "play it like GG" stage for movement and the Forest. It starts a JUMP TO beat in the real game (kit, class, flags as a person
## arrives there), acts a named script through the same Input.action_press path as the keyboard, and writes 640x360 stills (+ a 3x HUD crop beside
## each one) and notes.txt (state per still) to --out=<dir>. Windowed through godot_slot (its own user://):
##   python tools/godot_slot.py --timeout 200 -- --path . --windowed --resolution 1280x720 --audio-driver Dummy res://tools/r35/m_play.tscn -- --jump=deep_canopy --script=dash --out=<abs dir>
var out_dir: String = ""
var jump_id: String = "deep_canopy"
var script_name: String = "dash"
var room_path: String = ""  ## --room=res://...: a plain room (the combat lab) instead of a JUMP TO beat
var frames_every: int = 5  ## --every=N: the wings script saves a frame every N ticks (a GIF's frames)
var tp_x: float = -1.0  ## --tp=<world x> (--tpy=<y>): put the hero there after the jump (the placer uses the floor's y)
var tp_y: float = 318.0
var allkit: bool = false  ## --allkit=1: Kit.unlock_rest() after the jump (every key owned)
var fight: bool = true  ## the walk fights what stands within reach ahead (a person does)
var hero: Hero = null
var shot_n: int = 0
var notes: Array[String] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	Story.headless_on = true
	Story.name_path = "user://tests/m_play.cfg"
	Chain.chain_path = "user://tests/m_play_chain.cfg"
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.trim_prefix("--out=")
		elif a.begins_with("--jump="):
			jump_id = a.trim_prefix("--jump=")
		elif a.begins_with("--script="):
			script_name = a.trim_prefix("--script=")
		elif a.begins_with("--allkit="):
			allkit = a.trim_prefix("--allkit=") == "1"
		elif a.begins_with("--room="):
			room_path = a.trim_prefix("--room=")
		elif a.begins_with("--every="):
			frames_every = int(a.trim_prefix("--every="))
		elif a.begins_with("--tp="):
			tp_x = float(a.trim_prefix("--tp="))
		elif a.begins_with("--tpy="):
			tp_y = float(a.trim_prefix("--tpy="))
	DirAccess.make_dir_recursive_absolute(out_dir)
	await get_tree().process_frame
	Story.register_f2()
	if room_path != "":
		Kit.force_active = 0
		var room: Node = (load(room_path) as PackedScene).instantiate()
		add_child(room)
		await wait(30)
		hero = room.get_node_or_null(^"Hero") as Hero
		if hero == null:
			hero = get_tree().get_first_node_in_group(&"hero") as Hero
		await _after_load()
		return
	var holder: Node = Node.new()  # JumpTo changes the scene: this tool must not be the current scene
	get_tree().root.add_child(holder)
	get_tree().current_scene = holder
	JumpTo.go(get_tree(), jump_id)
	await wait(240)
	var cs: Node = get_tree().current_scene
	print("M_PLAY scene=", cs.name if cs != null else "none", " placer=", get_tree().root.get_node_or_null(^"JumpPlacer") != null)
	hero = get_tree().get_first_node_in_group(&"hero") as Hero
	if allkit:
		Chain.active = false  # no chain gates: every key and every gear piece is his (TRIALS / the lab / test mode), the room is still the Forest
	var room: ForestRoom = cs as ForestRoom
	if room != null and tp_x >= 0.0:  # the placer puts him on the Deep's floor (y 320); the canopy's walk line is y 29
		var b: Dictionary = JumpTo.beat(jump_id).duplicate()
		b["x"] = tp_x
		JumpPlacer.place(room, b)
		hero.global_position = Vector2(tp_x, tp_y)
		hero.velocity = Vector2.ZERO
		await wait(60)
	if hero == null:
		print("M_PLAY no hero")
		get_tree().quit(1)
		return
	await _after_load()


func _after_load() -> void:
	match script_name:
		"dash":
			await _dash()
		"wings":
			await _wings()
		"climb":
			await _climb()
		"second_jump":
			await _second_jump()
		"death":
			await _death()
		_:
			notes.append("unknown script " + script_name)
	var f: FileAccess = FileAccess.open(out_dir + "/notes.txt", FileAccess.WRITE)
	if f != null:
		f.store_string("\n".join(notes) + "\n")
		f.close()
	print("M_PLAY_DONE\n", "\n".join(notes))
	get_tree().quit()


func wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func press(action: StringName, ticks: int = 1) -> void:
	Input.action_press(action)
	await wait(ticks)
	Input.action_release(action)


func shot(label: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	var base: String = "%s/%02d_%s" % [out_dir, shot_n, label]
	shot_n += 1
	img.save_png(base + ".png")
	var crop: Image = img.get_region(Rect2i(0, 0, 200, 48))
	crop.resize(600, 144, Image.INTERPOLATE_NEAREST)
	crop.save_png(base + "_hud3x.png")
	_hero_crop(img, base + "_hero4x.png")
	notes.append("%s tick=%d state=%s charges=%d/%d air_dashes=%d x=%.0f y=%.0f kit_dash2=%s" % [label, hero.tick, String(hero.state), hero.dash_charges, R34Feel.dash_charges_max(), hero.air_dashes_left, hero.global_position.x, hero.global_position.y, str(Kit.has(&"dash2"))])


## Runs right along a platform to `x_stop` at a person's pace; jumps at a lip when `jump_at` says so, dashes in the air when `dash_air` is set.
func _run_to(x_stop: float, lips: Array, max_ticks: int = 900) -> void:
	Input.action_press(&"move_right")
	var n: int = 0
	var cool: int = 0
	while hero.global_position.x < x_stop and n < max_ticks:
		if fight:  # a person fights what stands in the way: hold attack while an enemy is within 110 px ahead
			var near: bool = false
			for e: Node in get_tree().get_nodes_in_group(&"enemies"):
				var en: Node2D = e as Node2D
				if en != null and en.global_position.x > hero.global_position.x - 20.0 and en.global_position.x < hero.global_position.x + 110.0 and absf(en.global_position.y - hero.global_position.y) < 70.0:
					near = true
			if near:
				Input.action_press(&"attack_a")
			else:
				Input.action_release(&"attack_a")
		await get_tree().physics_frame
		n += 1
		cool -= 1
		if n % 90 == 0:
			notes.append("  run t=%d x=%.0f y=%.0f vx=%.0f state=%s hp=%d" % [n, hero.global_position.x, hero.global_position.y, hero.velocity.x, String(hero.state), hero.hp])
		for l: Variant in lips:
			var lp: Dictionary = l as Dictionary
			if cool <= 0 and hero.is_on_floor() and absf(hero.global_position.x - float(lp["x"])) < 4.0:
				cool = 40
				Input.action_press(&"jump")
				await wait(2)
				Input.action_release(&"jump")
				if bool(lp.get("dash", false)):
					await wait(8)
					await press(&"dash")
	Input.action_release(&"move_right")
	Input.action_release(&"attack_a")


## The canopy walk: one dash in hand, the 116 px gap crossed with a jump and a dash, the 50 px gap with a jump; the burl at the far end gives the second charge.
func _dash() -> void:
	await shot("start_one_notch")
	if tp_x < 3500.0:
		await _run_to(3150.0, [])
		await shot("gap_lip")
		await _run_to(3700.0, [{"x": 3172.0, "dash": true}, {"x": 3578.0}])
	await shot("before_the_burl")
	await _run_to(3790.0, [])
	await wait(2)
	await shot("burl_taken_a")
	await wait(5)
	await shot("burl_taken_b")
	await wait(40)
	await shot("two_notches")
	Input.action_press(&"move_right")
	await press(&"dash")
	await wait(3)
	await shot("first_dash")
	await wait(23)
	await press(&"dash")
	await wait(3)
	await shot("second_dash")
	await wait(23)
	await press(&"dash")
	await shot("third_refused")
	Input.action_release(&"move_right")
	await wait(70)
	await shot("one_back")
	# a double-tap of D on the ground
	await press(&"move_right", 4)
	await wait(5)
	Input.action_press(&"move_right")
	await wait(3)
	await shot("double_tap_dash")
	Input.action_release(&"move_right")


## Wings: stand, jump, hold Jump through the whole flight into the glide, land. A frame every `frames_every` ticks (the GIF), notes per frame.
func _wings() -> void:
	Loadout.test_mode = true
	Inventory.buy(&"seraph_wings")
	Inventory.equip(&"seraph_wings")
	await wait(20)
	await shot("0_standing_wings_folded")
	Input.action_press(&"jump")
	await wait(2)
	var n: int = 0
	var landed_after: bool = false
	while n < 330:
		await wait(1)
		n += 1
		if n % frames_every == 0:
			await frame("f%03d" % n)
		if n == 6 or n == 30 or n == 70 or n == 100 or n == 140 or n == 200:
			await shot("t%03d" % n)
		if n > 150 and hero.is_on_floor():
			landed_after = true
			break
	Input.action_release(&"jump")
	await wait(10)
	await shot("landed_refilled")
	notes.append("landed=%s flight_left=%.2f flight_ticks=%d" % [str(landed_after), hero.flight_left, hero.flight_ticks])


## A 4x look at the hero and his wings: a 160 x 120 px window centred on his chest, nearest.
func _hero_crop(img: Image, path: String) -> void:
	var c: Vector2 = hero.get_global_transform_with_canvas().origin + Vector2(0.0, -24.0)
	var x: int = clampi(roundi(c.x) - 80, 0, 640 - 160)
	var y: int = clampi(roundi(c.y) - 60, 0, 360 - 120)
	var cr: Image = img.get_region(Rect2i(x, y, 160, 120))
	cr.resize(640, 480, Image.INTERPOLATE_NEAREST)
	cr.save_png(path)


func frame(label: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	img.save_png("%s/frames/%s.png" % [out_dir, label])
	_hero_crop(img, "%s/frames/%s_hero4x.png" % [out_dir, label])
	notes.append("  %s state=%s flying=%s gliding=%s left=%.2f y=%.0f vy=%.0f" % [label, String(hero.state), str(hero.flying), str(hero.gliding), hero.flight_left, hero.global_position.y, hero.velocity.y])


## The climb at a bot's pace: the room's own bot_tick climbs the ledges; a 1x still every `frames_every` x 15 ticks; notes say if he stood still (x, y unchanged) for > 10 s.
func _climb() -> void:
	var room: ForestRoom = get_tree().current_scene as ForestRoom
	if room == null:
		notes.append("no ForestRoom")
		return
	var still_f: int = 0
	var worst_still: int = 0
	var last: Vector2 = hero.global_position
	var ichor0: int = Loadout.ichor if "ichor" in Loadout else 0
	await shot("start")
	for n: int in 1800:
		room.bot_tick()
		await get_tree().physics_frame
		if hero.global_position.distance_to(last) < 1.0:
			still_f += 1
		else:
			still_f = 0
			last = hero.global_position
		worst_still = maxi(worst_still, still_f)
		if n % 90 == 89:
			await shot("t%04d" % (n + 1))
		if room.left:
			break
	notes.append("climb: worst stand-still %d ticks (%.1f s), ended x=%.0f y=%.0f left=%s" % [worst_still, float(worst_still) / 60.0, hero.global_position.x, hero.global_position.y, str(room.left)])


## Under the root shelf on the climb out's right trunk: a jump and a second jump to land on it and take the burl.
func _second_jump() -> void:
	hero.global_position = Vector2(440.0, 318.0)
	hero.velocity = Vector2.ZERO
	await wait(40)
	notes.append("has_double_jump=%s air_jumps=%d" % [str(hero.has_double_jump), hero.air_jump_max()])
	await shot("under_the_shelf")
	Input.action_press(&"jump")  # a held jump (80 px) ...
	await wait(18)
	Input.action_release(&"jump")
	await wait(1)
	Input.action_press(&"jump")  # ... and a second, held (up to 143 px)
	await wait(8)
	await shot("second_jump_rising")
	await wait(26)
	Input.action_release(&"jump")
	await wait(30)
	await shot("on_the_shelf")
	notes.append("hero y=%.0f (shelf surface 216)" % hero.global_position.y)


## Item 7: the time from the death blow to the moment he is back in control (the hero stands, state idle/run/air, no input lock, no death look). Ticks and wall ms.
## `Engine.get_physics_frames()` is the clock (a scene reload keeps it); the new hero is looked up again each tick.
func _death() -> void:
	await wait(60)
	var h0: Hero = get_tree().get_first_node_in_group(&"hero") as Hero
	var died_at: int = Engine.get_physics_frames()
	var t0: int = Time.get_ticks_msec()
	var x0: float = h0.global_position.x
	var y0: float = h0.global_position.y
	h0.hp = 1
	h0.take_hit(99, h0.global_position + Vector2(-20.0, 0.0))
	await shot("death_blow")
	var back_at: int = -1
	var scene_changed: bool = false
	var first_scene: int = get_tree().current_scene.get_instance_id() if get_tree().current_scene != null else 0
	var lines: Array[String] = []
	var reloaded_f: int = 0
	for i: int in 1200:
		await get_tree().physics_frame
		var cs: Node = get_tree().current_scene
		if cs != null and cs.get_instance_id() != first_scene:
			scene_changed = true
		var h: Hero = get_tree().get_first_node_in_group(&"hero") as Hero
		if h == null or not is_instance_valid(h) or not h.is_inside_tree():
			continue
		var dead_look: bool = DeathFall.current != null and is_instance_valid(DeathFall.current)
		var ok: bool = h.state != &"hurt" and not h.input.is_locked() and not dead_look and not h.death_hold and not get_tree().paused
		if i % 30 == 0:
			lines.append("  t+%d state=%s locked=%s deathfall=%s hold=%s x=%.0f y=%.0f hp=%d" % [i, String(h.state), str(h.input.is_locked()), str(dead_look), str(h.death_hold), h.global_position.x, h.global_position.y, h.hp])
		if jump_id == "sapheart":
			if not scene_changed:
				ok = false  # the Sapheart's death restarts the fight: control counts from the NEW room
			else:
				reloaded_f += 1
				ok = ok and reloaded_f > 20  # the approach locks him a few ticks after the room is built: control must still stand 20 ticks later
		if ok and i > 2:
			back_at = Engine.get_physics_frames() - (20 if jump_id == "sapheart" else 0)
			break
	notes.append_array(lines)
	var ticks: int = back_at - died_at if back_at >= 0 else -1
	await wait(10)
	var h2: Hero = get_tree().get_first_node_in_group(&"hero") as Hero
	await shot("back_in_control")
	notes.append("DEATH-TO-CONTROL %s: %d ticks = %.2f s (wall %.2f s), scene reloaded=%s, died at x=%.0f y=%.0f, back at x=%.0f y=%.0f" % [jump_id, ticks, float(ticks) / 60.0, float(Time.get_ticks_msec() - t0) / 1000.0, str(scene_changed), x0, y0, h2.global_position.x if h2 != null else -1.0, h2.global_position.y if h2 != null else -1.0])
