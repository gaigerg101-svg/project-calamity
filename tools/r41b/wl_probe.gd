extends Node
## Run 37 W: a direct launch of a Snow piece (never the whole game): the room, a bot that walks it (WastelandBot), stills, a log line. The probe the
## length table and the person-pace looks use.
##   python tools/godot_slot.py --timeout 300 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://rooms/snow/_build/snow_probe.tscn -- \
##     --out=<abs dir> --scene=res://rooms/wasteland/place41.tscn --secs=60 --every=240 --x=200 --y=320 --god=1 --style=person|dash|none --at=x:y,x:y
## Prints "WL PROBE ..." lines. --at puts him at each spot in turn (settle 60 ticks, one still each) instead of walking.
## Run 44 D: --noise=<seed> (the first-timer model in WastelandBot), --rooms=<res path> (default: rooms44.json for place44, tools/r44d/rooms41.json for place41):
## one "WL ROOM" row per room (attempts, failed attempts = deaths + falls + failed steps, walk-back s, time s, assists apart). --secs defaults to 600; a run cut by
## --secs prints "WL PROBE TIMEOUT" (it never ends silently).

var out: String = ""
var scene_path: String = "res://rooms/wasteland/place41.tscn"
var every: int = 0
var secs: float = 600.0
var god: bool = true
var start: Vector2 = Vector2.INF
var style: String = "person"
var spots: Array[Vector2] = []
var f2_set: Array = []  ## [row, bool] pairs from --f2.<row>=on|off, applied once the room's rows are registered
var kit: String = "weapon,parry,dash,double_jump,grapple"
var noise: int = -1
var rooms_path: String = ""
var route_b: bool = false
var _t: int = 0
var _n: int = 0
var _room: WastelandRoom = null
var _bot: WastelandBot = null
var _spot_i: int = 0
var _spot_f: int = 0
var _deaths: int = 0
var _last_hp: int = -1
var _max_x: float = 0.0
var _log_cp: Array[String] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	SkillNodes.persist = false
	Beats.persist = false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--scene="):
			scene_path = a.substr(8)
		elif a.begins_with("--every="):
			every = int(a.substr(8))
		elif a.begins_with("--secs="):
			secs = float(a.substr(7))
		elif a.begins_with("--god="):
			god = a.substr(6) == "1"
		elif a.begins_with("--x="):
			start.x = float(a.substr(4))
		elif a.begins_with("--y="):
			start.y = float(a.substr(4))
		elif a.begins_with("--style="):
			style = a.substr(8)
		elif a == "--noenemies":
			WastelandChunk.spawn_on = false
		elif a.begins_with("--noise="):
			noise = int(a.substr(8))
		elif a.begins_with("--route="):
			route_b = a.substr(8) == "b"
		elif a.begins_with("--rooms="):
			rooms_path = a.substr(8)
		elif a.begins_with("--kit="):
			kit = a.substr(6)
		elif a.begins_with("--f2."):  # Run 42 A: --f2.<row>=on|off (a row set for this run only)
			var kv: PackedStringArray = a.substr(5).split("=")
			f2_set.append([kv[0], kv[1] == "on"])
		elif a.begins_with("--at="):
			for s: String in a.substr(5).split(",", false):
				var p: PackedStringArray = s.split(":")
				spots.append(Vector2(float(p[0]), float(p[1])))
	if out != "":
		DirAccess.make_dir_recursive_absolute(out)
	await get_tree().process_frame
	HeroHud.card_seen = true
	CombatConfig.section("r35m")["double_tap_ticks"] = 2  # the bot turns and presses a direction again within a few ticks: that is a double tap = a dash (it made planks into short hops)
	Kit.force_active = 1
	Kit.reset_story()
	for k: String in kit.split(",", false):
		Kit.unlock(StringName(k))
	WastelandRoom.scene_handler = func(p: String) -> void: print("WL PROBE LEFT ", p)
	HotVent.ridden_once = false
	if start != Vector2.INF:
		WastelandRoom.entry = start
	WastelandRoom.register_f2()
	for kv: Array in f2_set:
		F2Tunables.set_value(StringName(String(kv[0])), bool(kv[1]))
	var sc: Node = (load(scene_path) as PackedScene).instantiate()
	get_tree().root.add_child(sc)
	get_tree().current_scene = sc
	_room = sc as WastelandRoom
	if Kit.has(&"grapple") and _room.hero != null and _room.hero.relics.is_built(&"line") and not _room.hero.relics.has(&"line"):
		_room.hero.relics.set_on(&"line", true)  # Run 44 D: the hook is his from the Snow's shrine on; the place's live defaults left `line` off here, so every hook step in this probe failed into an ASSIST
		print("WL PROBE the hook (relic line) turned on")
	if style != "none" and spots.is_empty():
		_bot = WastelandBot.new()
		_bot.name = "WastelandBot"
		_bot.room = _room
		_bot.style = StringName(style)
		_bot.noise_seed = noise
		if route_b:
			_bot.route_key = "route_b"
		_bot.rooms = _load_rooms()
		add_child(_bot)


func _physics_process(_d: float) -> void:
	if _room == null or not is_instance_valid(_room) or _room.hero == null:
		return
	_t += 1
	var h: Hero = _room.hero
	if god:
		h.invulnerable = true
	if _last_hp > 0 and h.hp <= 0:
		_deaths += 1
	_last_hp = h.hp
	_max_x = maxf(_max_x, h.global_position.x)
	if not spots.is_empty():
		_stills(h)
		return
	if every > 0 and _t % every == 0:
		_shot("t%05d" % _t)
	if float(_t) / 60.0 >= secs or (_bot != null and _bot.done):
		_finish(h)


func _stills(h: Hero) -> void:
	if _spot_i >= spots.size():
		get_tree().quit(0)
		return
	_spot_f += 1
	h.global_position = spots[_spot_i]
	h.velocity = Vector2.ZERO
	if _spot_f == 1:  # the screens and the camera there at once (a person arrives by walking: this is the still, not the walk)
		_room.stream.warm(spots[_spot_i].x)
		_room.stream.step(spots[_spot_i].x)
		_room.cam.reset()
	if _spot_f == 70:
		_shot("at_%d_%d" % [int(spots[_spot_i].x), int(spots[_spot_i].y)])
	elif _spot_f > 74:
		_spot_f = 0
		_spot_i += 1


func _finish(h: Hero) -> void:
	var lines: PackedStringArray = PackedStringArray()
	lines.append("WL PROBE t=%.1fs x=%d y=%d max_x=%d deaths=%d stills=%d hp=%d/%d sub=%s cps=%s lifts=%d" % [float(_t) / 60.0, int(h.global_position.x), int(h.global_position.y),
		int(_max_x), _deaths, _n, h.hp, h.max_hp, _room.sub, ",".join(_room.cps_taken), _lifts()])
	if _bot != null:
		lines.append("WL BOT %s deaths=%d noise=%d" % [_bot.report(), _bot.deaths, noise])
		if not _bot.done:
			lines.append("WL PROBE TIMEOUT after %.0f s (the bot did not finish)" % secs)
		for rv: Variant in _bot.rooms:
			var r: Dictionary = rv as Dictionary
			var id: String = String(r.get("id", ""))
			var s: Dictionary = _bot.room_stats.get(id, {}) as Dictionary
			if s.is_empty():
				lines.append("WL ROOM %s x=%d-%d not entered" % [id, int(r.get("x0", 0)), int(r.get("x1", 0))])
				continue
			lines.append("WL ROOM %s x=%d-%d beat=%s attempts=%d fails=%d deaths=%d falls=%d steps=%d assists=%d walkback=%.1fs time=%.1fs" % [id, int(r.get("x0", 0)), int(r.get("x1", 0)),
				String(r.get("beat", "")), 1 + int(s["fails"]), int(s["fails"]), int(s["deaths"]), int(s["falls"]), int(s["steps"]), int(s["assists"]), float(s["walkback"]) / 60.0, float(s["ticks"]) / 60.0])
		for nl: String in _bot.noise_log:
			lines.append("  noise " + nl)
		for fl: String in _bot.fail_log:
			lines.append("  " + fl)
	for l: String in lines:
		print(l)
	if out != "":
		var fa: FileAccess = FileAccess.open(out.path_join("probe.txt"), FileAccess.WRITE)
		fa.store_string("\n".join(lines) + "\n")
		fa.close()
	get_tree().quit(0)


func _shot(tag: String) -> void:
	if out == "":
		return
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	ColliderDump.to_srgb8(img)
	img.save_png(out.path_join("%s.png" % tag))
	_n += 1


func _lifts() -> int:
	var n: int = 0
	for v: Node in get_tree().get_nodes_in_group(&"hot_vent"):
		n += int((v as HotVent).lift_ticks)
	return n


## Run 44 D: the room rows (rooms44.json is a list of {id, area, x0, x1, beat, band, slot, landmark}; a dict with "rooms" works too).
func _load_rooms() -> Array:
	var path: String = rooms_path
	if path == "":
		path = "res://data/wasteland/rooms44.json" if scene_path.contains("place44") else "res://tools/r44d/rooms41.json"
	if not FileAccess.file_exists(path):
		print("WL PROBE no rooms file ", path)
		return []
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if v is Dictionary:
		v = (v as Dictionary).get("rooms", [])
	return v as Array if v is Array else []
