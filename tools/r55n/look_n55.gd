extends Node
## Run 55 lane N: a COPY of tools/r54e/look_e54.gd with lane N's kinds ("cantor", "sapper") and --row55=1 (F2 WORLD > R55 NEW ENEMIES ON): res://tools/r55n/look_n55.tscn
## Run 54 lane E: a COPY of tools/r52e/look_e.gd with one more kind, "fencer" (the Rime Fencer, part 3; branch r54e-p3): res://tools/r54e/look_e54.tscn
## Run 52 lead (from tools/r45m/look.gd): + --every=1 (one 640x360 shot per tick, tick_NNNN.png, from the rest pose through --ticks=<n> ticks of the
## enemy's own AI: idle, tell, freeze, strike, recover; read with tools/r50/tick_strip.py --shots=<dir> --crop=...), --f2.<id>=on|off|true|false,
## seed(1) at start (the RNG was unseeded), --hurt=1 (the hero's sword hits it every 90 ticks while filming: the hurt pose and the knockback),
## --die=1 (one blow kills it at tick 60: the death per tick), and KINDS for every Forest enemy.
##   python tools/godot_slot.py --timeout 300 -- --path . --resolution 640x360 --windowed --fixed-fps 60 --audio-driver Dummy res://tools/r52/look.tscn -- --kind=pilgrim --every=1 --out=<abs dir> --f2.r52_snow_enemies=on [--ticks=300] [--hurt=1] [--die=1]
## Run 45 lane M: 1x stills and the 10-second strip of a redone enemy beside the hero on its real floor in its real room (native 640x360 window, lights ON, the game's own picture).
##   python tools/godot_slot.py --timeout 240 -- --path . --resolution 640x360 --windowed --fixed-fps 60 --audio-driver Dummy res://tools/r45m/look.tscn -- --kind=pilgrim --out=<abs dir> [--f2.r45m_attacks=true] [--strip=1]
## The hero is invulnerable and stands in the enemy's engage range; the enemy's own AI runs the tell, the strike and the recovery. Stills at tell 8 / 20 / last, strike 3 / 8, recover 20 / 50;
## --strip=1 then films ~10 s: every 10th tick a 192 x 96 crop around the hero and the enemy (strip_NNN.png; tools/r45m/strip.py tiles them).

const KINDS: Dictionary = {
	"pilgrim": {"world": "snow", "scene": "res://rooms/snow/trail.tscn", "entry": Vector2(1300.0, 320.0), "id": "snow_pilgrim", "attack": "shove", "dx": -40.0},
	"warden": {"world": "snow", "scene": "res://rooms/snow/trail.tscn", "entry": Vector2(7840.0, -60.0), "id": "snow_warden", "attack": "beam", "dx": -130.0},
	"gold_bloom": {"world": "forest_spawn", "scene": "res://rooms/forest/forest.tscn", "x": 1800.0, "foe_scene": "res://game/enemies/forest/gold_bloom.tscn", "id": "forest_gold_bloom", "attack": "seed", "dx": -200.0, "crop_w": 288},
	"crow": {"world": "forest_spawn", "scene": "res://rooms/forest/forest.tscn", "x": 1800.0, "foe_scene": "res://game/enemies/forest/rot_crow.tscn", "id": "forest_rot_crow", "attack": "dive", "dx": 130.0, "crop_w": 288, "crop_h": 192},
	"mawroot_roots": {"world": "forest_spawn", "scene": "res://rooms/forest/forest.tscn", "x": 1800.0, "foe_scene": "res://game/enemies/forest/mawroot.tscn", "id": "forest_mawroot", "attack": "roots", "dx": -125.0, "crop_w": 288},
	"mawroot": {"world": "forest_spawn", "scene": "res://rooms/forest/forest.tscn", "x": 1800.0, "foe_scene": "res://game/enemies/forest/mawroot.tscn", "id": "forest_mawroot", "attack": "bite", "dx": -40.0},
	"snow_stump": {"world": "snow", "scene": "res://rooms/snow/trail.tscn", "entry": Vector2(1300.0, 320.0), "foe_scene": "res://game/enemies/snow/rime_stump.tscn", "id": "snow_stump", "attack": "bite", "dx": -45.0, "crop_w": 288},
	"wisp": {"world": "snow", "scene": "res://rooms/snow/trail.tscn", "entry": Vector2(1300.0, 320.0), "foe_scene": "res://game/enemies/snow/rime_wisp.tscn", "id": "snow_wisp", "attack": "needle", "dx": -110.0, "crop_w": 288},
	"ram": {"world": "snow", "scene": "res://rooms/snow/trail.tscn", "entry": Vector2(1300.0, 320.0), "foe_scene": "res://game/enemies/snow/votive_ram.tscn", "id": "snow_ram", "attack": "charge", "dx": -110.0, "crop_w": 288},
	"flare": {"world": "forest_spawn", "scene": "res://rooms/forest/forest.tscn", "x": 1800.0, "foe_scene": "", "id": "", "attack": "", "dx": 0.0, "flare": true},
	"cub": {"world": "snow", "scene": "res://rooms/snow/trail.tscn", "entry": Vector2(1300.0, 320.0), "foe_scene": "res://game/enemies/snow/ichor_cub.tscn", "id": "snow_cub", "attack": "pounce", "dx": -90.0, "crop_w": 288},
	"tortoise": {"world": "snow", "scene": "res://rooms/snow/trail.tscn", "entry": Vector2(1300.0, 320.0), "foe_scene": "res://game/enemies/snow/glacier_tortoise.tscn", "id": "snow_tortoise", "attack": "snap", "dx": -70.0, "crop_w": 288},
	"bell": {"world": "snow", "scene": "res://rooms/snow/falls.tscn", "entry": Vector2(420.0, -1030.0), "id": "snow_bell", "attack": "toll", "dx": -70.0},
	"logroller": {"world": "forest_spawn", "scene": "res://rooms/forest/forest.tscn", "x": 1800.0, "foe_scene": "res://game/enemies/forest/logroller.tscn", "id": "forest_logroller", "attack": "swat", "dx": -60.0, "crop_w": 288},
	"hanging_husk": {"world": "forest_spawn", "scene": "res://rooms/forest/forest.tscn", "x": 1800.0, "foe_scene": "res://game/enemies/forest/hanging_husk.tscn", "id": "forest_hanging_husk", "attack": "drop", "dx": -10.0, "crop_w": 288, "crop_h": 192},
	"lantern_bloom": {"world": "forest_spawn", "scene": "res://rooms/forest/forest.tscn", "x": 1800.0, "foe_scene": "res://game/enemies/forest/lantern_bloom.tscn", "id": "forest_lantern_bloom", "attack": "seed", "dx": -200.0, "crop_w": 288},
	"root_thrall": {"world": "forest_spawn", "scene": "res://rooms/forest/forest.tscn", "x": 1800.0, "foe_scene": "res://game/enemies/forest/root_thrall.tscn", "id": "forest_root_thrall", "attack": "lunge", "dx": -60.0, "crop_w": 288},
	"sap_lurker": {"world": "forest_spawn", "scene": "res://rooms/forest/forest.tscn", "x": 1800.0, "foe_scene": "res://game/enemies/forest/sap_lurker.tscn", "id": "forest_sap_lurker", "attack": "geyser", "dx": -90.0, "crop_w": 288},
	"burrow_maw": {"world": "forest_spawn", "scene": "res://rooms/forest/forest.tscn", "x": 1800.0, "foe_scene": "res://game/enemies/forest/burrow_maw.tscn", "id": "forest_burrow_maw", "attack": "spit", "dx": -140.0, "crop_w": 288},
	"fencer": {"world": "snow", "scene": "res://rooms/snow/trail.tscn", "entry": Vector2(1300.0, 320.0), "foe_scene": "res://game/enemies/r54/rime_fencer_r54.tscn", "id": "fencer_r54", "attack": "thrust1", "dx": -70.0, "crop_w": 288},
	"sapper44": {"world": "wl44", "scene": "res://rooms/wasteland/place44.tscn", "entry": Vector2(3260.0, 300.0), "id": "sapper_r55", "attack": "sweep", "dx": -150.0, "crop_w": 288, "calm": true},
	"hall_fencer": {"world": "hall", "id": "fencer_r54", "attack": "thrust1", "dx": -60.0, "crop_w": 288},
	"hall_cantor": {"world": "hall", "id": "cantor_r55", "attack": "mote", "dx": -160.0, "crop_w": 288},
	"hall_sapper": {"world": "hall", "id": "sapper_r55", "attack": "sweep", "dx": -50.0, "crop_w": 288},
	"cantor": {"world": "snow", "scene": "res://rooms/snow/trail.tscn", "entry": Vector2(1300.0, 320.0), "foe_scene": "res://game/enemies/r55/rime_cantor_r55.tscn", "id": "cantor_r55", "attack": "mote", "dx": -160.0, "crop_w": 288},
	"fencer_spot": {"world": "snow", "scene": "res://rooms/snow/trail.tscn", "entry": Vector2(7560.0, -60.0), "id": "fencer_r54", "attack": "thrust1", "dx": -170.0, "crop_w": 288},
	"sapper": {"world": "snow", "scene": "res://rooms/snow/trail.tscn", "entry": Vector2(1300.0, 320.0), "foe_scene": "res://game/enemies/r55/wire_sapper_r55.tscn", "id": "sapper_r55", "attack": "sweep", "dx": -60.0, "crop_w": 288},
	"sporemoth": {"world": "forest_spawn", "scene": "res://rooms/forest/forest.tscn", "x": 1800.0, "foe_scene": "res://game/enemies/forest/sporemoth.tscn", "id": "forest_sporemoth", "attack": "dart", "dx": -90.0, "crop_w": 288, "crop_h": 192},
}
var every: int = 0  ## Run 52: 1 = a full-frame shot every tick (tick_NNNN.png)
var ticks: int = 300
var hurt: bool = false
var die: bool = false
var parry_auto: bool = false  ## Run 55 N: --parry=1: F pressed into a gold blow (tell_f - 4) and as a gold mote reaches him (the parried clip per tick)
var _parry_hold: int = 0
var blow_from: String = "front"  ## Run 52 E (copy): front | above | behind: where the hero stands for the blow (a slab blocks the front)
var blow_ticks: Array[int] = [40, 170]
var die_t: int = 60
var dx_override: float = 0.0  ## Run 52 E: --dx=<px> puts the enemy this far from the hero (it then walks / flies in)
var clip_log: bool = true

var kind: String = "pilgrim"
var out: String = ""
var strip: bool = false
var room: Node
var hero: Hero
var foe: IchorEnemy
var n: int = 0
var pins: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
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
		elif a.begins_with("--strip="):
			strip = a.substr(8) == "1"
		elif a.begins_with("--f2."):
			var kv: PackedStringArray = a.substr(5).split("=")
			pins[StringName(kv[0])] = kv[1] in ["true", "on", "1"]
		elif a.begins_with("--every="):
			every = int(a.substr(8))
		elif a.begins_with("--ticks="):
			ticks = int(a.substr(8))
		elif a == "--hurt=1":
			hurt = true
		elif a == "--parry=1":
			parry_auto = true
		elif a == "--die=1":
			die = true
		elif a.begins_with("--from="):
			blow_from = a.substr(7)
		elif a.begins_with("--blow_ticks="):
			blow_ticks.clear()
			for v: String in a.substr(13).split(","):
				blow_ticks.append(int(v))
		elif a.begins_with("--die_t="):
			die_t = int(a.substr(8))
		elif a.begins_with("--dx="):
			dx_override = float(a.substr(5))
	DirAccess.make_dir_recursive_absolute(out)
	seed(1)  # Run 52: the enemies' own randf/randi calls repeat run to run
	await get_tree().process_frame
	HeroHud.card_seen = true
	HeroHud.enabled = false
	GameState.reset()
	F2Tunables.set_value(&"hero_body_new", true)
	R45mAttacks.register_f2()
	F2Tunables.register_r52()
	for k0: StringName in pins.keys():
		F2Tunables.set_value(k0, bool(pins[k0]))
	Kit.force_active = 1
	Kit.reset_story()
	for k: StringName in [&"weapon", &"parry", &"ichor", &"tab", &"dash"]:
		Kit.unlock(k)
	WalkFirst.force = -1
	R35Move.approach_seen = true
	var spec: Dictionary = (KINDS[kind] as Dictionary).duplicate()
	if dx_override != 0.0:
		spec["dx"] = dx_override
	match String(spec["world"]):
		"hall":  # Run 55 N: the Enemy Hall itself (the lead, 03:31), the kind spawned by the Hall's own spawn_enemy with R55 NEW ENEMIES ON
			F2Tunables.register_r55()
			F2Tunables.set_value(F2Tunables.R55_NEW_ENEMIES, true)
			get_tree().root.add_child((load("res://rooms/enemies/enemy_hall.tscn") as PackedScene).instantiate())
			room = get_tree().root.get_child(get_tree().root.get_child_count() - 1)
			get_tree().current_scene = room
			await _phys(60)
			hero = room.get("hero") as Hero
			room.call("spawn_enemy", StringName(String(spec["id"])), hero.global_position.x - float(spec["dx"]))
			await _phys(30)
		"wl44":  # Run 55 N: the Sapper at its own spot in place44 (the lead, 03:31: brown on the brown trench?), placed by R55Spawn with the row ON
			F2Tunables.register_r55()
			F2Tunables.set_value(F2Tunables.R55_NEW_ENEMIES, true)
			WastelandRoom.killed.clear()
			WastelandRoom.entry = spec["entry"] as Vector2
			get_tree().root.add_child((load(String(spec["scene"])) as PackedScene).instantiate())
			room = get_tree().root.get_child(get_tree().root.get_child_count() - 1)
			get_tree().current_scene = room
			await _phys(150)
			hero = room.get("hero") as Hero
		"snow":
			SnowEnemies.busy_until = 0
			SnowRoom.register_f2()
			Rimefang.register_f2()
			SnowRoom.killed.clear()
			SnowRoom.entry = spec["entry"] as Vector2
			get_tree().root.add_child((load(String(spec["scene"])) as PackedScene).instantiate())
			room = get_tree().root.get_child(get_tree().root.get_child_count() - 1)
			get_tree().current_scene = room
			await _phys(120)
			hero = (room as SnowRoom).hero
			if spec.has("foe_scene"):  # a kind the room does not hold at this place: put it beside the hero on his floor
				var sf: IchorEnemy = (load(String(spec["foe_scene"])) as PackedScene).instantiate() as IchorEnemy
				sf.position = hero.global_position + Vector2(-float(spec["dx"]), 0.0)
				room.add_child(sf)
				await _phys(30)
	if String(spec["world"]) == "forest_spawn":
		ForestRoom.register_f2()
		ForestRoom.killed.clear()
		get_tree().root.add_child((load(String(spec["scene"])) as PackedScene).instantiate())
		room = get_tree().root.get_child(get_tree().root.get_child_count() - 1)
		get_tree().current_scene = room
		await _phys(120)
		hero = (room as ForestRoom).hero
		JumpPlacer.place(room as ForestRoom, {"x": float(spec["x"]), "clear_chunks": 3})
		await _phys(40)
		if spec.has("flare"):  # the Flare Kite's falling flare beside the hero, 10 stills from the drop to the burning patch
			hero.invulnerable = true
			var fl: KiteFlare = KiteFlare.spawn(get_tree(), null, hero.global_position + Vector2(36.0, -150.0), 3.4)
			for i: int in 12:
				await _phys(9)
				await RenderingServer.frame_post_draw
				var fimg: Image = get_viewport().get_texture().get_image()
				fimg.convert(Image.FORMAT_RGBA8)
				var tr0: Transform2D = get_viewport().get_canvas_transform()
				var c0: Vector2 = tr0 * (hero.global_position + Vector2(20.0, -60.0))
				fimg.get_region(Rect2i(clampi(int(c0.x) - 80, 0, fimg.get_width() - 160), clampi(int(c0.y) - 90, 0, fimg.get_height() - 180), 160, 180)).save_png("%s/flare_%02d.png" % [out, i])
			print("R45M LOOK flare done ", is_instance_valid(fl))
			get_tree().quit()
			return
		var fe: IchorEnemy = (load(String(spec["foe_scene"])) as PackedScene).instantiate() as IchorEnemy
		fe.position = Vector2(hero.global_position.x - float(spec["dx"]), 318.0)
		room.add_child(fe)
		await _phys(30)
	hero.invulnerable = true
	foe = _find(String(spec["id"]))
	if foe == null:
		print("R45M LOOK no ", spec["id"], " in the room")
		get_tree().quit()
		return
	_only(foe)
	foe.wake_px = 100.0 if bool(spec.get("calm", false)) else 0.0  # calm: asleep as a person meets it (he is outside its wake)
	if foe is Mawroot:
		(foe as Mawroot).sniff_f = 99
		(foe as Mawroot).bites = 2 if kind.ends_with("roots") else 0
	foe.cooldown_f = 100000
	hero.global_position = Vector2(foe.global_position.x + float(spec["dx"]), foe.global_position.y - 2.0)
	hero.facing = 1
	await _phys(30)
	if every > 0:  # Run 52: per tick from the rest pose through the enemy's own idle, tell, strike and recovery
		await _per_tick()
		print("R52 LOOK ", kind, " ", n, " ticks r45_on=", foe.r45_on if is_instance_valid(foe) else false, " rows=", F2Tunables.r52_enemy_rows(), " -> ", out)
		get_tree().quit()
		return
	await _shot("rest")
	foe.cooldown_f = 0
	await _states(foe, String(spec["attack"]))
	if strip:
		await _film(String(spec["attack"]))
	print("R45M LOOK ", kind, " ", n, " r45_on=", foe.r45_on, " -> ", out)
	get_tree().quit()


## Run 52: one full 640x360 shot per tick (every-th tick), states logged in states.txt (tick state state_f clip frame).
func _per_tick() -> void:
	var log: PackedStringArray = []
	foe.cooldown_f = 60  # one second of idle first, then its own AI attacks
	var calm: bool = bool((KINDS[kind] as Dictionary).get("calm", false))
	for t: int in ticks:
		if calm:  # Run 55 N: its rest only (the hero kept out of its reach, no attack)
			foe.cooldown_f = 100000
			foe.wake_px = 100.0
			hero.global_position.x = foe.global_position.x + float((KINDS[kind] as Dictionary)["dx"])
		await _phys(1)
		if foe == null or not is_instance_valid(foe):
			break
		if not (foe is RotCrow):
			hero.global_position.y = minf(hero.global_position.y, foe.global_position.y - 2.0)
		if die and t == die_t:
			var keep0: Vector2 = _stand()
			var kill: HitInfo = _blow()
			kill.damage = 9999
			foe.on_hit(kill)
			hero.global_position = keep0
		elif hurt and t in blow_ticks and not foe.dead:
			var keep1: Vector2 = _stand()
			foe.on_hit(_blow())
			hero.global_position = keep1
		if parry_auto:
			hero.invulnerable = false
			hero.hp = hero.max_hp
			var want: bool = foe.state == &"tell" and String(foe.tell_kind_now()) == "gold" and foe.state_f == int(foe.atk.get("tell_f", 30)) - 4
			for nn: Node in get_tree().get_nodes_in_group(GoldSeed.GROUP):
				var gs: GoldSeed = nn as GoldSeed
				if gs != null and not gs.parried and gs.global_position.distance_to(hero.global_position + Vector2(0.0, -16.0)) < 14.0:
					want = true
			if want and _parry_hold <= 0:
				Input.action_press(&"parry")
				_parry_hold = 4
			elif _parry_hold > 0:
				_parry_hold -= 1
				if _parry_hold == 0:
					Input.action_release(&"parry")
		log.append("%d %s %d %s %d" % [t, foe.state, foe.state_f, foe.clip, foe._frame_index()])
		if t % every == 0:
			_only(foe)
			await RenderingServer.frame_post_draw
			var img: Image = ColliderDump.to_srgb8(get_viewport().get_texture().get_image())
			img.save_png("%s/tick_%04d.png" % [out, t])
			n += 1
	var f: FileAccess = FileAccess.open(out.path_join("states.txt"), FileAccess.WRITE)
	if f != null:
		f.store_string("
".join(log) + "
")


## Moves the hero to where the blow comes from (returns where he was).
func _stand() -> Vector2:
	var keep: Vector2 = hero.global_position
	match blow_from:
		"above":
			hero.global_position = Vector2(keep.x, foe.global_position.y - 60.0)
		"behind":
			hero.global_position = Vector2(foe.global_position.x - float(foe.facing) * 40.0, keep.y)
	return keep


## A sword blow from the hero's side (the hurt pose must show where it came from).
func _blow() -> HitInfo:
	var h: HitInfo = HitInfo.new()
	h.attacker = hero
	h.damage = 1
	h.team = &"hero"
	h.source_pos = hero.global_position
	h.contact = foe.global_position + Vector2(signf(hero.global_position.x - foe.global_position.x) * 8.0, -20.0)
	h.knockback = Vector2(signf(foe.global_position.x - hero.global_position.x) * 160.0, -60.0)
	h.hitstop_f = 4
	return h


func _only(keep: IchorEnemy) -> void:
	for e: Node in get_tree().get_nodes_in_group(&"enemies"):
		if e != keep and is_instance_valid(e):
			e.queue_free()
	for g: StringName in [&"enemy_shots"]:
		for s: Node in get_tree().get_nodes_in_group(g):
			s.queue_free()


func _find(id: String) -> IchorEnemy:
	for e: Node in get_tree().get_nodes_in_group(&"enemies"):
		var ie: IchorEnemy = e as IchorEnemy
		if ie != null and String(ie.enemy_id) == id and not ie.dead:
			return ie
	return null


## Runs the enemy's own attack and stills it at tell 8, 20, the last tick, the strike and the recovery.
func _states(e: IchorEnemy, attack: String) -> void:
	var tell_f: int = int(e.attack_data(StringName(attack)).get("tell_f", 36))
	var g: int = 0
	var want: Array = [["tell", 8, "tell_08"], ["tell", 20, "tell_20"], ["tell", tell_f - 1, "tell_last"], ["attack", 1, "strike_1"], ["attack", 4, "strike_4"], ["attack", 7, "strike_7"], ["recover", 14, "recover_14"], ["recover", 30, "recover_30"], ["recover", 42, "recover_42"]]
	var wi: int = 0
	while wi < want.size() and g < 900:
		await _phys(1)
		g += 1
		if not (e is RotCrow):
			hero.global_position.y = minf(hero.global_position.y, e.global_position.y - 2.0)
		var w: Array = want[wi] as Array
		if e.state == StringName(String(w[0])) and e.state_f >= int(w[1]):
			await _shot(String(w[2]))
			wi += 1


## ~10 s: the enemy keeps attacking (the hero is invulnerable and does not move); every 10th tick a crop around both.
func _film(_attack: String) -> void:
	var k: int = 0
	for t: int in 600:
		await _phys(1)
		if foe == null or not is_instance_valid(foe):
			break
		if t % 10 == 0:
			var tr: Transform2D = get_viewport().get_canvas_transform()
			var c: Vector2 = tr * ((hero.global_position + foe.global_position) * 0.5 + Vector2(0.0, -30.0))
			await RenderingServer.frame_post_draw
			var img: Image = get_viewport().get_texture().get_image()
			img.convert(Image.FORMAT_RGBA8)
			var cw: int = int((KINDS[kind] as Dictionary).get("crop_w", 192))
			var ch: int = int((KINDS[kind] as Dictionary).get("crop_h", 96))
			var x0: int = clampi(int(c.x) - cw / 2, 0, img.get_width() - cw)
			var y0: int = clampi(int(c.y) - ch / 2, 0, img.get_height() - ch)
			img.get_region(Rect2i(x0, y0, cw, ch)).save_png("%s/strip_%03d.png" % [out, k])
			k += 1


func _shot(stop: String) -> void:
	_only(foe)
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	var spec: Dictionary = KINDS[kind] as Dictionary
	if spec.has("crop_h") and foe != null and is_instance_valid(foe) and hero != null:  # a flier: crop round both of them
		var tr: Transform2D = get_viewport().get_canvas_transform()
		var c: Vector2 = tr * ((hero.global_position + foe.global_position) * 0.5 + Vector2(0.0, -30.0))
		var cw: int = int(spec.get("crop_w", 192))
		var ch: int = int(spec.get("crop_h", 96))
		img = img.get_region(Rect2i(clampi(int(c.x) - cw / 2, 0, img.get_width() - cw), clampi(int(c.y) - ch / 2, 0, img.get_height() - ch), cw, ch))
	img.save_png("%s/%s_%02d_%s.png" % [out, kind, n, stop])
	n += 1


func _phys(k: int) -> void:
	for i: int in k:
		await get_tree().physics_frame
