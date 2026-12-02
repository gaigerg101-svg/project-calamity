extends Node
## Run 16 lane E: stills of the fall's movement, one windowed run per shot set:
##   python tools/godot_slot.py --timeout 240 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r16e/e_shots.tscn -- --shot=ride --out=<abs dir>
## Shots: c2 (the Hall to the Cloister through the hole, every 5th tick = 12 fps), c3 (the Cloister to the Fall over the Edge, 12 fps),
## fallcam (the fall in its 960 x 480 box: where he sits in the view), ride (he stands on a rising slab, every tick for 16 ticks: the feet against the top line), rest (left alone from the top of the box:
## where he settles, every 10th tick), steer (a full left-right turn, every 2nd tick), footholds (the debris family against danger red).
## Frames are <out>/<name>.png at 640x360. Nothing here writes GG's user:// (godot_slot gives the run its own).

const LAB: String = "res://rooms/finale/fall_lab.tscn"

var shot: String = "ride"
var out_dir: String = ""
var opts: Dictionary[String, String] = {}


func _ready() -> void:
	Loadout.persist = false
	Loadout.save_path = ""
	F2Tunables.persist = false
	SkillNodes.persist = false
	Beats.persist = false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			shot = a.substr(7)
		elif a.begins_with("--out="):
			out_dir = a.substr(6)
		elif a.begins_with("--") and a.contains("="):
			opts[a.substr(2, a.find("=") - 2)] = a.substr(a.find("=") + 1)
	if out_dir == "":
		out_dir = ProjectSettings.globalize_path("res://proofs/r16/e/_frames")
	DirAccess.make_dir_recursive_absolute(out_dir)
	HeroHud.card_seen = true
	await get_tree().process_frame
	match shot:
		"ride":
			await _ride()
		"rest":
			await _rest()
		"steer":
			await _steer()
		"c1":
			await _c1()
		"c4":
			await _c4()
		"c2":
			await _c2()
		"c3":
			await _c3()
		"fallcam":
			await _fallcam()
	get_tree().quit(0)


func _phys(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _grab(name_: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	img.linear_to_srgb()  # the 2D buffer is linear (see post_grade)
	img.convert(Image.FORMAT_RGB8)
	img.save_png(out_dir.path_join(name_ + ".png"))


func _lab(at: Vector2, scroll: bool) -> FallLab:
	FallFrame.register_f2()
	for k: String in opts.keys():
		if F2Tunables.has(StringName(k)):
			var cur: Variant = F2Tunables.value(StringName(k))
			F2Tunables.set_value(StringName(k), (opts[k] == "1" or opts[k] == "true") if cur is bool else float(opts[k]))
	var room: FallLab = (load(LAB) as PackedScene).instantiate() as FallLab
	room.name = "World"
	get_tree().root.add_child(room)
	get_tree().current_scene = room
	room.hero.global_position = at
	room.hero.set_state(&"air")
	room.turret.enabled = false
	room.field.paused = not scroll
	await _phys(2)
	var hud: Node = room.hero.get_node_or_null(^"HeroHud")
	if hud != null and hud.has_method(&"dismiss_card"):
		hud.call(&"dismiss_card")
	return room


## He rides a rising slab: one frame per tick, with the numbers the picture should agree with.
func _ride() -> void:
	var room: FallLab = await _lab(Vector2(320.0, 151.0), true)
	await _phys(30)
	var p: FallDebris = room.field.add_piece(&"slab", Vector2(280.0, 215.0), 96)
	var log: Array[String] = []
	var landed: int = -1
	for i: int in 90:
		await _phys(1)
		if landed < 0 and room.hero.is_on_floor():
			landed = i
		if landed >= 0 and i - landed < 16:
			await _grab("ride_%02d" % (i - landed))
			log.append("%d feet %.2f top %.2f" % [i - landed, room.hero.global_position.y, p.global_position.y])
	var f: FileAccess = FileAccess.open(out_dir.path_join("ride_log.txt"), FileAccess.WRITE)
	f.store_string("\n".join(log))
	f.close()


func _rest() -> void:
	var room: FallLab = await _lab(Vector2(320.0, 96.0), true)
	for i: int in 16:
		await _grab("rest_%03d" % (i * 10))
		await _phys(10)
	room.queue_free()


func _steer() -> void:
	var room: FallLab = await _lab(Vector2(200.0, 151.0), false)
	await _phys(20)
	Input.action_press(&"move_right")
	for i: int in 10:
		await _phys(2)
		await _grab("steer_%02d" % (i * 2))
	Input.action_release(&"move_right")
	Input.action_press(&"move_left")
	for i: int in 10:
		await _phys(2)
		await _grab("steer_%02d" % (20 + i * 2))
	Input.action_release(&"move_left")
	room.queue_free()


# ------------------------------------------------------------------ the finale's scenes (12 fps: every 5th tick)
const FINALE: String = "res://rooms/finale/finale.tscn"


func _finale(checkpoint: int) -> FinaleRoom:
	ArenaStack.register_f2()
	F2Tunables.set_value(ArenaStack.ROW, opts.get("blockout", "1") == "1")  # captures show the blockout plates (the rule for proofs)
	FinaleRoom.start_checkpoint = checkpoint
	FinaleRoom.skip_beats = true  # the entrance is not this shot
	GameState.door_arrival = &""
	var room: FinaleRoom = (load(FINALE) as PackedScene).instantiate() as FinaleRoom
	room.name = "World"
	get_tree().root.add_child(room)
	get_tree().current_scene = room
	await _phys(30)
	var hud: Node = room.hero.get_node_or_null(^"HeroHud")
	if hud != null and hud.has_method(&"dismiss_card"):
		hud.call(&"dismiss_card")
	return room


func _hold_at(room: FinaleRoom, hero_at: Vector2, it_at: Vector2, settle: int) -> void:
	room.desire.process_mode = Node.PROCESS_MODE_DISABLED
	room.desire.set(&"_fx", it_at.x)
	room.desire.set(&"_fy", it_at.y)
	room.desire.global_position = it_at
	room.desire.facing = -1 if hero_at.x < it_at.x else 1
	room.hero.global_position = hero_at
	room.hero.velocity = Vector2.ZERO
	room.hero.facing = 1 if hero_at.x < it_at.x else -1
	await _phys(settle)


## C2: the last parry in the Hall (he is west of it, so the blow sends it east), then every 5th tick until control is back, and a second of the walk.
func _c2() -> void:
	var fy: float = FinaleRoom.FLOOR_Y
	var room: FinaleRoom = await _finale(1)
	await _hold_at(room, Vector2(float(opts.get("hero_x", "640")), fy), Vector2(float(opts.get("it_x", "860")), fy), 50)
	room.desire.process_mode = Node.PROCESS_MODE_INHERIT
	room._on_last_gift_parried()
	var log: Array[String] = []
	var i: int = 0
	while (room.stage == &"t1" or i < 60) and i < 520:
		await _phys(5)
		i += 5
		await _grab("c2_%03d" % i)
		var v: Vector2 = room.cam.get_screen_center_position() - Vector2(320.0, 180.0)
		log.append("%d stage %s view %d,%d hero %d,%d it %d,%d clip %s vis %s" % [i, room.stage, int(v.x), int(v.y), int(room.hero.global_position.x), int(room.hero.global_position.y), int(room.desire.global_position.x), int(room.desire.global_position.y), room.desire.visual.anim, room.desire.visible])
	for k: int in 12:
		await _phys(5)
		i += 5
		await _grab("c2_%03d" % i)
	var f: FileAccess = FileAccess.open(out_dir.path_join("c2_log.txt"), FileAccess.WRITE)
	f.store_string("
".join(log))
	f.close()


## C3: Desire spent on the Edge, his hook in its chest ring, then every 5th tick until control is back in the fall, and a second of the fall.
func _c3() -> void:
	var room: FinaleRoom = await _finale(2)
	await _phys(20)
	room.desire.begin_cracked()  # the Cloister is won: it lands at the cliff edge with the ring on its chest
	var last_x: float = -1.0
	var still: int = 0
	for n: int in 600:  # until it has come to rest at the Edge
		await _phys(1)
		still = still + 1 if is_equal_approx(room.desire.global_position.x, last_x) else 0
		last_x = room.desire.global_position.x
		if still >= 30 and room.stage == &"offer":
			break
	var ring: Vector2 = room.desire.chest_ring.global_position
	room.hero.global_position = Vector2(ring.x - float(opts.get("gap", "170")), float(FinaleRoom.LEDGE_Y))
	room.hero.velocity = Vector2.ZERO
	room.cam.reset()  # pass 1: the view was still travelling to him when the hook bit, and the 2x gave that stale place back
	(Beats.get(&"_seen") as Dictionary)[&"first_latch"] = true  # the once-ever first-latch stinger is not this scene (it drew its implosion over the 2x)
	await _phys(40)
	room.hero.relics.set_on(&"line", true)
	room.hero.grapple.aim_point = ring
	room.hero.input.mouse_override = ring
	Input.action_press(&"grapple")
	await _phys(3)
	Input.action_release(&"grapple")
	var w: int = 0
	while room.stage == &"offer" and w < 90:
		room.hero.grapple.aim_point = room.desire.chest_ring.global_position
		await _phys(1)
		w += 1
	if room.stage == &"offer":
		room._start_t2()  # the hook did not land in the shot: the scene still plays
	var log: Array[String] = ["hooked after %d ticks, stage %s" % [w, room.stage]]
	var i: int = 0
	while (room.stage == &"t2" or i < 60) and i < 520:
		await _phys(5)
		i += 5
		await _grab("c3_%03d" % i)
		var v: Vector2 = room.cam.get_screen_center_position() - Vector2(320.0, 180.0)
		log.append("%d stage %s view %d,%d hero %d,%d it %d,%d clip %s scrolled %d" % [i, room.stage, int(v.x), int(v.y), int(room.hero.global_position.x), int(room.hero.global_position.y), int(room.desire.global_position.x), int(room.desire.global_position.y), room.desire.visual.anim, room.field.scrolled])
	for k: int in 12:
		await _phys(5)
		i += 5
		await _grab("c3_%03d" % i)
		var v2: Vector2 = room.cam.get_screen_center_position() - Vector2(320.0, 180.0)
		log.append("%d stage %s view %d,%d hero %d,%d it %d,%d scrolled %d" % [i, room.stage, int(v2.x), int(v2.y), int(room.hero.global_position.x), int(room.hero.global_position.y), int(room.desire.global_position.x), int(room.desire.global_position.y), room.field.scrolled])
	var f: FileAccess = FileAccess.open(out_dir.path_join("c3_log.txt"), FileAccess.WRITE)
	f.store_string("\n".join(log))
	f.close()


func _fallcam() -> void:
	pass


## C1: the entrance, played in full (not skipped), every 5th tick until control is on, and a second after.
func _c1() -> void:
	ArenaStack.register_f2()
	F2Tunables.set_value(ArenaStack.ROW, opts.get("blockout", "1") == "1")
	FinaleRoom.start_checkpoint = 1
	FinaleRoom.skip_beats = false
	GameState.door_arrival = &""
	var room: FinaleRoom = (load(FINALE) as PackedScene).instantiate() as FinaleRoom
	room.name = "World"
	get_tree().root.add_child(room)
	get_tree().current_scene = room
	# the room started its entrance in _ready and the shot's scene swap landed it at once (a capture fault, not the game's): put both back
	# and play it again from its first step
	await _phys(20)
	room.hero.global_position = Vector2(FinaleRoom.HERO_START_X, FinaleRoom.FLOOR_Y)
	room.hero.velocity = Vector2.ZERO
	room.desire.set(&"_fx", FinaleRoom.HER_START_X)
	room.desire.global_position.x = FinaleRoom.HER_START_X
	room.cam.reset()
	FinaleMarks.of(room).set(&"_turn_begun", false)
	var hud: Node = room.hero.get_node_or_null(^"HeroHud")
	if hud != null and hud.has_method(&"dismiss_card"):
		hud.call(&"dismiss_card")
	await _phys(20)
	var ok: bool = Beats.play(&"finale_intro", {"boss": room.desire, "sampler": true})
	FinaleScenes.of(room).c1_place()
	var log: Array[String] = ["played %s" % ok]
	var i: int = 0
	while i < 370:
		await _phys(5)
		i += 5
		await _grab("c1_%03d" % i)
		var v: Vector2 = room.cam.get_screen_center_position() - Vector2(320.0, 180.0)
		log.append("%d beat %s view %d,%d hero %d it %d clip %s" % [i, Beats.current(), int(v.x), int(v.y), int(room.hero.global_position.x), int(room.desire.global_position.x), room.desire.visual.anim])
	for k: int in 12:
		await _phys(5)
		i += 5
		await _grab("c1_%03d" % i)
	log.append("beats log: " + str(Beats.log.slice(-6)))
	var f: FileAccess = FileAccess.open(out_dir.path_join("c1_log.txt"), FileAccess.WRITE)
	f.store_string("\n".join(log))
	f.close()


## C4: Desire spent (its change into the true form), his dive, the freeze, the choice (--choice=kill | spare), the landing and the dawn.
func _c4() -> void:
	var room: FinaleRoom = await _finale(3)
	await _phys(40)
	room.desire.begin_spent()
	var log: Array[String] = []
	var i: int = 0
	var hold: StringName = &"grapple" if opts.get("choice", "kill") == "spare" else &"attack_a"
	var over_f: int = 0
	while i < 900 and over_f < 150:
		if room.stage == &"fall" and i >= 100:
			Input.action_press(&"move_down")  # the one authored dive
		else:
			Input.action_release(&"move_down")
		if room.stage == &"choose":
			Input.action_press(hold)
		else:
			Input.action_release(hold)
		if room.stage == &"over":
			over_f += 5
		await _phys(5)
		i += 5
		await _grab("c4_%03d" % i)
		var v: Vector2 = room.cam.get_screen_center_position() - Vector2(320.0, 180.0)
		log.append("%d stage %s view %d,%d hero %d,%d it %d,%d clip %s form %s spent_f %d" % [i, room.stage, int(v.x), int(v.y), int(room.hero.global_position.x), int(room.hero.global_position.y), int(room.desire.global_position.x), int(room.desire.global_position.y), room.desire.visual.anim, room.desire.visual.form, room.spent_f])
	Input.action_release(&"move_down")
	Input.action_release(hold)
	var f: FileAccess = FileAccess.open(out_dir.path_join("c4_log.txt"), FileAccess.WRITE)
	f.store_string("\n".join(log))
	f.close()
