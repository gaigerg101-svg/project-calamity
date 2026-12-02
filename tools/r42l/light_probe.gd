extends Node
## Run 42 lane L: the light stills. A direct launch of a place (the Wasteland, the Forest, a Snow scene), the hero put at each spot in turn, one 640x360 1x still each, a frame-time line per spot.
##   CALAMITY_RUN_DIR=r42 CALAMITY_GODOT_SLOT='Local\CalamityGodotR42L' python tools/godot_slot.py --timeout 300 -- --path . --resolution 640x360 --windowed --audio-driver Dummy \
##     res://tools/r42l/light_probe.tscn -- --out=<abs dir> --scene=res://rooms/wasteland/place41.tscn --at=x:y,x:y --tag=after [--off=1] [--variants=<json file>] [--f2=row:val,..] [--noenemies] [--face=-1] [--v=1]
## --off=1 turns F2 LIGHT > R42 PLACE LIGHTS off (the Run 37 look). --variants=<file>: a JSON list of {"tag", "off"?, "ov"? (merged into PlaceLights.override), "cfg"? (merged into data/config.json "r42l")}:
## the room is made again for each variant, every spot is shot for each. Prints "LP SPOT x y frames avg_ms max_ms lights on_screen rim" per spot and writes <out>/<tag>_<x>_<y>.png.

var out: String = ""
var scene_path: String = "res://rooms/wasteland/place41.tscn"
var tag: String = "still"
var spots: Array[Vector2] = []
var face: int = 1
var settle: int = 70
var verbose: bool = false
var vent_clock: int = -1  ## --ventclock=N: every hot vent reads this clock (a still in the TELL of a breathing vent)
var vent_clocks: Array[int] = []  ## --ventclocks=a,b,c: the clock of spot i is the i-th (Run 43 L: one still per act piece of the steam)
var live_clock: int = -1  ## --liveclock=N: every LiveSprite reads this tick (Run 43 L: a still of a loop at a chosen drawing)
var lit_all: bool = false  ## --lit=1: every brazier in the room is lit
var sparks: PackedStringArray = PackedStringArray()  ## --sparks=id,id,..: these hit effects played side by side at the hero, 6 and 3 ticks before the still
var spark_frame: int = 2
var hold: bool = true  ## --hold=0: the hero is put at the spot on the first frame only and falls to the floor (the still shows where he lands)
var _room: Node2D = null
var _spot_i: int = 0
var _spot_f: int = 0
var _times: Array[float] = []
var _first: Array[float] = []  ## frame times of the first 12 frames of a spot
var enter_ms: float = 0.0  ## the room's own instantiate + _ready
var _last_us: int = 0
var _kit: String = "weapon,parry,dash,double_jump,grapple"
var _variants: Array = []
var _vi: int = -1
var _cfg_saved: Dictionary = {}
var _no_enemies: bool = false
var _start_wait: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	SkillNodes.persist = false
	Beats.persist = false
	var off: bool = false
	var vf: String = ""
	var f2: String = ""
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--scene="):
			scene_path = a.substr(8)
		elif a.begins_with("--tag="):
			tag = a.substr(6)
		elif a.begins_with("--face="):
			face = int(a.substr(7))
		elif a.begins_with("--settle="):
			settle = int(a.substr(9))
		elif a == "--off=1":
			off = true
		elif a.begins_with("--variants="):
			vf = a.substr(11)
		elif a.begins_with("--f2="):
			f2 = a.substr(5)
		elif a.begins_with("--kit="):
			_kit = a.substr(6)
		elif a == "--noenemies":
			_no_enemies = true
		elif a.begins_with("--ventclock="):
			vent_clock = int(a.substr(12))
		elif a.begins_with("--ventclocks="):
			for vc: String in a.substr(13).split(",", false):
				vent_clocks.append(int(vc))
		elif a.begins_with("--liveclock="):
			live_clock = int(a.substr(12))
		elif a == "--lit=1":
			lit_all = true
		elif a.begins_with("--sparks="):
			sparks = a.substr(9).split(",", false)
		elif a == "--hold=0":
			hold = false
		elif a == "--v=1":
			verbose = true
		elif a.begins_with("--at="):
			for s: String in a.substr(5).split(",", false):
				var p: PackedStringArray = s.split(":")
				spots.append(Vector2(float(p[0]), float(p[1])))
	if out != "":
		DirAccess.make_dir_recursive_absolute(out)
	if vf != "" and FileAccess.file_exists(vf):
		var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(vf))
		if v is Array:
			_variants = v as Array
	if _variants.is_empty():
		_variants = [{"tag": tag, "off": off}]
	await get_tree().process_frame
	HeroHud.card_seen = true
	CombatConfig.section("r35m")["double_tap_ticks"] = 2
	Kit.force_active = 1
	Kit.reset_story()
	for k: String in _kit.split(",", false):
		Kit.unlock(StringName(k))
	PlaceLights.register_f2()
	for kv: String in f2.split(",", false):
		var p2: PackedStringArray = kv.split(":")
		var raw: String = p2[1]
		F2Tunables.set_value(StringName(p2[0]), (raw == "1" or raw == "true") if (raw in ["0", "1", "true", "false"]) else float(raw))
	_cfg_saved = CombatConfig.section(PlaceLights.SECTION).duplicate(true)
	WastelandRoom.scene_handler = func(p: String) -> void: print("LP LEFT ", p)
	SnowRoom.scene_handler = func(p: String) -> void: print("LP LEFT ", p)
	HotVent.ridden_once = true  # no teach rag in the stills
	_next_variant()


func _next_variant() -> void:
	_vi += 1
	_spot_i = 0
	_spot_f = 0
	if _vi >= _variants.size():
		get_tree().quit(0)
		return
	var vd: Dictionary = _variants[_vi] as Dictionary
	tag = String(vd.get("tag", "v%d" % _vi))
	if vd.has("scene"):  # a variant can name its own scene and spots (a second room in the same process: the warm entry cost)
		scene_path = String(vd["scene"])
		spots.clear()
		for sp: Variant in (vd.get("at", []) as Array):
			var pp: PackedStringArray = String(sp).split(":")
			spots.append(Vector2(float(pp[0]), float(pp[1])))
	F2Tunables.set_value(PlaceLights.ROW, not bool(vd.get("off", false)))
	F2Tunables.set_value(PlaceLights.GLOW_ROW, not bool(vd.get("off", false)) and not bool(vd.get("glow_off", false)))
	PlaceLights.override = vd.get("ov", {}) as Dictionary
	F2Tunables.set_value(PlaceLights.NOTE_ROW, not bool(vd.get("note_off", false)))  # Run 43 L: "note_off": true = F2 LIGHT > R43 LIGHT NOTE off (Run 42's numbers)
	LivePlace.register_f2()
	F2Tunables.set_value(LivePlace.ROW, not bool(vd.get("live_off", false)))  # Run 43 L: "live_off": true = F2 LIFE > R43 LIVING PLACES off (Run 42's places)
	LivePlace.override = vd.get("live", {}) as Dictionary  # "live": merged over data/live_<place>.json (a candidate's strips, a placed row)
	LiveSprite.clock_override = int(vd.get("live_clock", live_clock))
	var sec: Dictionary = CombatConfig.section(PlaceLights.SECTION)
	sec.clear()
	sec.merge(_cfg_saved, true)
	for k2: Variant in (vd.get("cfg", {}) as Dictionary).keys():
		sec[k2] = (vd["cfg"] as Dictionary)[k2]
	if _no_enemies:
		WastelandChunk.spawn_on = false
		SnowRoom.spawn_on = false
	if not spots.is_empty():
		if scene_path.contains("wasteland"):
			WastelandRoom.entry = spots[0]
		elif scene_path.contains("/snow/"):
			SnowRoom.entry = spots[0]
	var te: int = Time.get_ticks_usec()
	var sc: Node = (load(scene_path) as PackedScene).instantiate()
	get_tree().root.add_child(sc)
	enter_ms = float(Time.get_ticks_usec() - te) / 1000.0
	get_tree().current_scene = sc
	_room = sc as Node2D
	_last_us = Time.get_ticks_usec()


func _end_variant() -> void:
	if _room != null and is_instance_valid(_room):
		_room.free()
	_room = null
	_start_wait = 3


func _physics_process(_d: float) -> void:
	if _start_wait > 0:
		_start_wait -= 1
		if _start_wait == 0:
			_next_variant()
		return
	if _room == null or not is_instance_valid(_room):
		return
	var h: Hero = _room.get(&"hero") as Hero
	if h == null:
		return
	h.invulnerable = true
	if lit_all:
		for bn: Node in get_tree().get_nodes_in_group(&"brazier"):
			bn.set(&"lit", true)
	var vclk: int = vent_clock
	if not vent_clocks.is_empty():
		vclk = vent_clocks[mini(_spot_i, vent_clocks.size() - 1)]
	if vclk >= 0:
		for vn: Node in get_tree().get_nodes_in_group(&"hot_vent"):
			(vn as HotVent).clock_override = vclk
	if spots.is_empty():
		return
	if _spot_i >= spots.size():
		_end_variant()
		return
	_spot_f += 1
	if hold or _spot_f == 1:
		h.global_position = spots[_spot_i]
		h.velocity = Vector2.ZERO
	h.facing = face
	if _spot_f == 1:
		_times.clear()
		_first.clear()
		var st: Variant = _room.get(&"stream")
		if st is AreaStream:
			var tw: int = Time.get_ticks_usec()
			(st as AreaStream).warm(spots[_spot_i].x)
			(st as AreaStream).step(spots[_spot_i].x)
			print("LP STREAM x=%d warm+step_ms=%.0f chunks=%d" % [int(spots[_spot_i].x), float(Time.get_ticks_usec() - tw) / 1000.0, (st as AreaStream).host.get_child_count()])
		var cm: Variant = _room.get(&"cam")
		if cm is PixelCamera:
			(cm as PixelCamera).reset()
	var dt_ms: float = float(Time.get_ticks_usec() - _last_us) / 1000.0
	if _spot_f <= 12:
		_first.append(dt_ms)  # the teleport's own frames: the chunk streaming in, first draws, shader compiles
	else:
		_times.append(dt_ms)
	_last_us = Time.get_ticks_usec()
	if not sparks.is_empty() and _spot_f == settle - 6:
		for si: int in sparks.size():
			var fx: AnimatedSprite2D = FxSpawner.spawn_in(get_tree(), StringName(sparks[si]), h.global_position + Vector2(-90.0 + float(si) * 60.0, -26.0), 1)
			if fx != null:  # every effect held on the same frame so the on / off stills compare
				fx.frame = mini(spark_frame, fx.sprite_frames.get_frame_count(fx.animation) - 1)
				fx.pause()
	if not sparks.is_empty() and _spot_f == settle - 3:
		_shot("%s_%d_%d_b" % [tag, int(spots[_spot_i].x), int(spots[_spot_i].y)])
	if _spot_f == settle:
		_shot("%s_%d_%d" % [tag, int(spots[_spot_i].x), int(spots[_spot_i].y)])
	elif _spot_f > settle + 4:
		_report(spots[_spot_i])
		_spot_f = 0
		_spot_i += 1


func _report(at: Vector2) -> void:
	var mx: float = 0.0
	var sum: float = 0.0
	for t: float in _times:
		mx = maxf(mx, t)
		sum += t
	var pl: PlaceLights = PlaceLights.of(get_tree())
	print("LP SPOT %s %d %d frames=%d avg_ms=%.1f max_ms=%.1f lights=%d on_screen=%d rim=%.2f %s" % [tag, int(at.x), int(at.y), _times.size(), sum / maxf(1.0, float(_times.size())), mx,
		pl.lights.size() if pl != null else -1, pl.on_screen if pl != null else -1, pl.rim_step if pl != null else -1.0, pl.rim_kind if pl != null else ""])
	var fm: float = 0.0
	var fw: int = 0
	for i: int in _first.size():
		if _first[i] > fm:
			fm = _first[i]
			fw = i + 1
	print("LP ENTER enter_ms=%.0f first12_max_ms=%.0f (frame %d) first12=%s" % [enter_ms, fm, fw, ",".join(PackedStringArray(_first.map(func(v: float) -> String: return "%.0f" % v)))])
	if pl != null:
		print("LP COST ready_ms=%.1f worst_tick_ms=%.1f last_tick_ms=%.2f" % [float(pl.ready_us) / 1000.0, float(pl.cost_max_us) / 1000.0, float(pl.cost_us) / 1000.0])
	var lp: LivePlace = LivePlace.of(get_tree())
	if lp != null:  # Run 43 L: the drawn loops of this place
		var bits: PackedStringArray = PackedStringArray()
		for sp: Node2D in lp.sprites:
			if is_instance_valid(sp):
				bits.append("%s@%s(%s)" % [sp.name, str(sp.global_position), (sp as LiveVent).shown if sp is LiveVent else str((sp as LiveSprite).frame_now)])
		print("LP LIVE sprites=%d cost_ms=%.2f worst_ms=%.2f %s" % [lp.sprites.size(), float(lp.cost_us) / 1000.0, float(lp.cost_max_us) / 1000.0, " ".join(bits)])
	if pl != null and verbose:
		print("LP DEBUG ", pl.debug_text())
	for g: StringName in [&"snow_lights", &"dark_glow"]:
		var gn: Node = get_tree().get_first_node_in_group(g)
		if gn != null:
			print("LP ", g, " lights=", (gn.get(&"lights") as Array).size(), " on_screen=", gn.get(&"on_screen"))


func _shot(name_: String) -> void:
	if out == "":
		return
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	ColliderDump.to_srgb8(img)
	img.save_png(out.path_join("%s.png" % name_))
