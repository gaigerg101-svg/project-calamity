extends Node
## Run 28 lane F, step 1 (MEASURING ONLY): the crunch before. One hit type per run (--type=light|finisher|heavy|kill|boss): the hero,
## standing still, lands the real blow through the real key path in the landing room on a real target (an Ichor Thrall, or the Ichor
## Ox-Carrier weighed as a boss for `boss`; the Golem is removed in Run 28). With --fixed-fps 60 one drawn frame = one tick: every frame from a few ticks before the measured contact to 34
## after is saved as a PNG, and every frame logs the hero's and the target's hit-stop, the target's drawn position, the flash shader,
## the camera shake, the effects alive under /World/Effects and the sounds asked for; the Impact / HitFeedback / KillStop / Juice logs
## are dumped at the end (log.json).
##   python tools/godot_slot.py --timeout 200 -- --path . --resolution 640x360 --windowed --fixed-fps 60 --audio-driver Dummy res://tools/r28/f_crunch_probe.tscn -- --type=light --out=<dir>

const LANDING: String = "res://rooms/showcase/landing.tscn"
const THRALL: String = "res://game/enemies/ichor_thrall/ichor_thrall.tscn"
const OX: String = "res://game/enemies/ox_carrier/ox_carrier.tscn"
var out: String = "user://f_crunch"
var kind: String = "light"
var hero: Hero
var target: Actor
var cam: PixelCamera
var room: Node
var rows: Array[Dictionary] = []
var capturing: bool = false
var cap_left: int = 0
var shot_n: int = 0
var hit_tick: int = -1
var hits: Array[Dictionary] = []
var want_hits: int = 1
var moving: bool = false  ## --moving=1: F2 FEEL > CRUNCH: YOU FREEZE MOVING ON (default OFF: GG's momentum locks)
var crunch: bool = false  ## --crunch=1: F2 FEEL > R28 CRUNCH ON (the after log); default OFF = the before log


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	SkillNodes.persist = false
	Beats.persist = false
	HeroHud.card_seen = true
	HeroHud.enabled = false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--type="):
			kind = a.substr(7)
		elif a.begins_with("--crunch="):
			crunch = a.substr(9) == "1"
		elif a.begins_with("--moving="):
			moving = a.substr(9) == "1"
	want_hits = 3 if kind in ["finisher", "kill", "bossbig"] else 1
	DirAccess.make_dir_recursive_absolute(out)
	await get_tree().process_frame
	Impact.register_f2()
	F2Tunables.set_value(Crunch.ROW, crunch)
	F2Tunables.set_value(Crunch.MOVING_ROW, moving)
	Loadout.test_mode = true
	room = (load(LANDING) as PackedScene).instantiate()
	room.name = "World"
	get_tree().root.add_child(room)
	get_tree().current_scene = room
	room.set(&"wave", 99)
	room.set(&"lancer_met", true)
	await _phys(2)
	hero = room.get(&"hero") as Hero
	hero.global_position = Vector2(300.0, 320.0)
	hero.invulnerable = true
	hero.combat.set_option(&"infinite_mana", true)
	cam = room.get(&"cam") as PixelCamera
	if cam != null:
		cam.reset()
	if kind in ["boss", "bossbig"]:  # Run 28 (GG: the Ichor Golem is removed): a big enemy, the Ox-Carrier, weighed as a boss (the air slash's box sits above a thrall's head)
		var o: Actor = (load(OX) as PackedScene).instantiate() as Actor
		o.position = Vector2(380.0, 320.0)
		room.add_child(o)
		if kind in ["boss", "bossbig"]:
			o.set(&"weight", &"boss")  # HitFeedback / Crunch read feedback_weight(): a boss row, never pushed
		target = o
	else:
		var t: Actor = (load(THRALL) as PackedScene).instantiate() as Actor
		t.position = Vector2(340.0, 320.0)
		room.add_child(t)
		target = t
	Events.hit_landed.connect(_on_hit)
	RenderingServer.frame_post_draw.connect(_post_draw)
	await _phys(40)
	hero.global_position = Vector2(target.global_position.x - (44.0 if kind in ["boss", "bossbig"] else 28.0), hero.global_position.y)
	hero.velocity = Vector2.ZERO
	hero.facing = 1
	hero.input.mouse_override = hero.global_position + Vector2(120.0, -10.0)
	hero.combat.set_slot(&"a", &"ferrum")
	if target is IchorEnemy:
		target.set(&"cooldown_f", 100000)  # it stays planted: every frame measures only the blow
	await _phys(10)
	hero.global_position.x = target.global_position.x - (34.0 if kind in ["boss", "bossbig"] else 28.0)
	print("R28F TARGET ", target.name, " state ", target.state, " at ", target.global_position, " hero at ", hero.global_position)
	match kind:
		"light", "boss":
			await _press(&"attack_a", 1)
		"run":  # a light hit while he runs at full speed into it (Run 27: the hero never froze running)
			hero.global_position.x = target.global_position.x - 120.0
			Input.action_press(&"move_right")
			while target.global_position.x - hero.global_position.x > 40.0:
				await _phys(1)
			await _press(&"attack_a", 1)
			Input.action_release(&"move_right")
		"air":  # a light hit in a jump (Run 27: never froze in the air)
			Input.action_press(&"jump")
			await _phys(4)
			Input.action_release(&"jump")
			var g: int = 0
			while not (hero.velocity.y > 0.0 and hero.global_position.y > 306.0) and g < 90:  # falling, the last 14 px: the air box (-70..-20 over his feet) reaches a thrall
				await _phys(1)
				g += 1
			await _press(&"attack_a", 1)
		"finisher", "kill", "bossbig":
			_set_hp(7 if kind == "kill" else 40)  # kill: hits 1 and 2 (3 each) leave 1, the finisher kills; finisher: it lives
			await _press(&"attack_a", 3)
		"heavy":
			Loadout._rmb["ferrum"] = "reaper"
			hero.combat.gain_mana(100.0)
			await _press(&"attack_b", 1)
	await _phys(60)
	_save()
	get_tree().quit()


func _physics_process(_d: float) -> void:
	if is_instance_valid(target) and kind in ["boss", "bossbig"]:
		if hero != null and hit_tick < 0:
			target.global_position.x = hero.global_position.x + 34.0  # it backs off when he is close: pinned in reach until the blow lands


func _set_hp(n: int) -> void:
	var h: Variant = target.get(&"health")
	if h is Health:
		(h as Health).hp = n


## Presses `action` `n` times, each after the swing before has landed (the real buffered string, the way a player taps it).
func _press(action: StringName, n: int) -> void:
	for k: int in n:
		var before: int = hits.size()
		Input.action_press(action)
		await _phys(2)
		Input.action_release(action)
		var waited: int = 0
		while hits.size() == before and waited < 60:
			await _phys(1)
			waited += 1
		if k < n - 1:
			await _phys(1)
			if target is IchorEnemy:
				target.global_position.x = hero.global_position.x + 28.0  # the string's push moved it: put it back in reach for the next blow


func _on_hit(attacker: Node, victim: Node, pos: Vector2, dmg: int) -> void:
	if attacker != hero:
		return
	var r: Dictionary = {"tick": Engine.get_physics_frames(), "victim": String(victim.name) if victim != null else "", "dmg": dmg, "pos": [pos.x, pos.y],
		"hero_hs": hero.hitstop_f, "target_hs": target.hitstop_f if is_instance_valid(target) else -1,
		"move": String(hero.combat.runner.data.id) if hero.combat.runner.data != null else "", "self_hitstop": hero.combat.runner.self_hitstop,
		"vx": hero.velocity.x, "on_floor": hero.is_on_floor()}
	hits.append(r)
	print("R28F HIT ", JSON.stringify(r))
	if hits.size() == want_hits and hit_tick < 0:
		hit_tick = Engine.get_physics_frames()
		capturing = true
		cap_left = 36


func _flash_state(ci: CanvasItem) -> String:
	var s: String = "mod=%s" % ci.modulate.to_html(false)
	var m: ShaderMaterial = ci.material as ShaderMaterial
	if m != null and m.shader != null:
		for u: Dictionary in m.shader.get_shader_uniform_list():
			var nm: String = String(u["name"])
			var v: Variant = m.get_shader_parameter(nm)
			if typeof(v) in [TYPE_FLOAT, TYPE_INT, TYPE_BOOL]:
				s += " %s=%s" % [nm, str(v)]
	s += " scale=%s" % str(ci.get(&"scale"))
	return s


func _row() -> Dictionary:
	var fx_names: Array[String] = []
	var eff: Node = room.get_node_or_null(^"Effects")
	if eff != null:
		for c: Node in eff.get_children():
			fx_names.append(String(c.name))
	var tpos: Array = [0, 0]
	var vpos: Array = [0, 0]
	var ths: int = -1
	var tflash: String = ""
	var tdead: bool = false
	if is_instance_valid(target):
		tpos = [roundi(target.global_position.x), roundi(target.global_position.y)]
		ths = target.hitstop_f
		tdead = bool(target.get(&"dead")) if target.get(&"dead") != null else false
		if target.has_method(&"feedback_flash_target"):
			var ft: Variant = target.call(&"feedback_flash_target")
			if ft is CanvasItem:
				tflash = _flash_state(ft as CanvasItem)
		if target.has_method(&"feedback_jitter_target"):
			var jt: Variant = target.call(&"feedback_jitter_target")
			if jt is Node2D:
				vpos = [roundi((jt as Node2D).global_position.x), roundi((jt as Node2D).global_position.y)]
	var shake: Array = [0, 0]
	var cam_c: Array = [0, 0]
	if cam != null:
		shake = [int(cam.get(&"_shake_px")), int(cam.get(&"_shake_f"))]
		var c: Vector2 = cam.get_screen_center_position()
		cam_c = [roundi(c.x), roundi(c.y), cam.offset.x, cam.offset.y]
	return {"tick": Engine.get_physics_frames(), "rel": Engine.get_physics_frames() - hit_tick if hit_tick >= 0 else -999,
		"hero_hs": hero.hitstop_f, "hero_state": String(hero.state), "hero_rf": hero.combat.runner.frame, "hero_x": roundi(hero.global_position.x),
		"target_hs": ths, "target_pos": tpos, "visual_pos": vpos, "target_dead": tdead, "flash": tflash,
		"cam": cam_c, "shake": shake, "fx": fx_names, "sounds": SoundCues.log.size(),
		"sound_tail": String(SoundCues.log[-1]) if not SoundCues.log.is_empty() else ""}


func _post_draw() -> void:
	if room == null or hero == null:
		return
	var pre: bool = hit_tick < 0 and hits.size() == want_hits - 1
	if not (pre or capturing):
		return
	rows.append(_row())
	var img: Image = get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	if pre:
		img.save_png("%s/pre_%05d.png" % [out, Engine.get_physics_frames()])
		return
	img.save_png("%s/f_%03d.png" % [out, shot_n])
	shot_n += 1
	cap_left -= 1
	if cap_left <= 0:
		capturing = false


func _save() -> void:
	var f: FileAccess = FileAccess.open("%s/log.json" % out, FileAccess.WRITE)
	f.store_string(JSON.stringify({"type": kind, "hit_tick": hit_tick, "hits": hits, "rows": rows,
		"impact": Impact.log.slice(-6), "feedback": HitFeedback.log.slice(-6), "kill_stop": KillStop.log.slice(-4), "juice": Juice.log.slice(-10),
		"cam_refused": int(cam.get(&"shake_refused")) if cam != null else -1, "cam_shake_log": str(cam.get(&"shake_log")) if cam != null else "",
		"sounds": SoundCues.log.slice(-12), "sound_ids": SoundCues.id_log.slice(-12)}, " "))
	f.close()
	print("R28F CRUNCH ", kind, " hits ", hits.size(), " frames ", shot_n, " -> ", out)


func _phys(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame
