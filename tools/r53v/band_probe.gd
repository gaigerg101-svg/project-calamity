extends Node
## Run 53 lane V: the band stills (the look audit, docs/goal53/LOOK_AUDIT.md). A direct launch of a room (a Snow piece, the Forest, the Deep, a Wasteland place), the hero held at
## each spot, a 640x360 1x still of the whole frame and (--solo=1) one still per depth band alone over the room's air (sky, far, mid, near), all bands without the play
## layer (bg) and the air alone, so tools/r53v/look_score.py can measure each band's value, saturation and hue and the calm band behind the fighters.
##   CALAMITY_RUN_DIR=r53 CALAMITY_USER_TAG=calamity-demo-3-r53v CALAMITY_GODOT_SLOT='Local\CalamityGodotR53V' python tools/godot_slot.py --timeout 300 -- --path . \
##     --resolution 640x360 --windowed --audio-driver Dummy res://tools/r53v/band_probe.tscn -- --out=<abs dir> --scene=res://rooms/snow/trail.tscn \
##     --at=x:y,x:y --tag=off [--f2=r53_look:1,...] [--solo=1] [--glowtest=1] [--noenemies] [--settle=70]
## Prints "BP SPOT tag x y frames avg_ms max_ms snow_lights place_lights hazed graded" per spot; writes <out>/<tag>_<x>_<y>_<state>.png (state full | air | sky | far | mid | near | bg).

const STATES: Array[String] = ["air", "sky", "far", "mid", "near", "bg"]

var out: String = ""
var scene_path: String = "res://rooms/snow/trail.tscn"
var tag: String = "still"
var spots: Array[Vector2] = []
var settle: int = 70
var solo: bool = false
var glowtest: bool = false
var spark_id: String = ""
var spark_off: Vector2 = Vector2(40.0, -26.0)
var _room: Node2D = null
var _spot_i: int = 0
var _spot_f: int = 0
var _times: Array[float] = []
var _last_us: int = 0
var _vis: Dictionary = {}  ## node -> was visible
var _glow_nodes: Array[Node] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_physics_priority = 1000  # after the hero's own tick: his visibility in the solo stills is ours
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	SkillNodes.persist = false
	Beats.persist = false
	var f2: String = ""
	var no_enemies: bool = false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--scene="):
			scene_path = a.substr(8)
		elif a.begins_with("--tag="):
			tag = a.substr(6)
		elif a.begins_with("--settle="):
			settle = int(a.substr(9))
		elif a == "--solo=1":
			solo = true
		elif a == "--glowtest=1":
			glowtest = true
		elif a.begins_with("--spark="):  # --spark=<fx id>@dx:dy: an effect beside him, held on its 3rd drawing (the parry flash next to a seep)
			var sp: PackedStringArray = a.substr(8).split("@")
			spark_id = sp[0]
			if sp.size() > 1:
				var o: PackedStringArray = sp[1].split(":")
				spark_off = Vector2(float(o[0]), float(o[1]))
		elif a == "--noenemies":
			no_enemies = true
		elif a.begins_with("--scope="):  # R53Scope.force (2 = the BEGIN route: a direct launch sets current_scene after the room's _ready)
			R53Scope.force = int(a.substr(8))
		elif a.begins_with("--f2="):
			f2 = a.substr(5)
		elif a.begins_with("--at="):
			for s: String in a.substr(5).split(",", false):
				var p: PackedStringArray = s.split(":")
				spots.append(Vector2(float(p[0]), float(p[1])))
	if out != "":
		DirAccess.make_dir_recursive_absolute(out)
	await get_tree().process_frame
	HeroHud.card_seen = true
	Kit.force_active = 1
	Kit.reset_story()
	for k: String in "weapon,parry,dash,double_jump,grapple".split(",", false):
		Kit.unlock(StringName(k))
	F2Tunables.register_r53()
	for kv: String in f2.split(",", false):
		var p2: PackedStringArray = kv.split(":")
		var raw: String = p2[1]
		F2Tunables.set_value(StringName(p2[0]), (raw == "1" or raw == "true") if (raw in ["0", "1", "true", "false"]) else float(raw))
	WastelandRoom.scene_handler = func(p: String) -> void: print("BP LEFT ", p)
	SnowRoom.scene_handler = func(p: String) -> void: print("BP LEFT ", p)
	if no_enemies:
		WastelandChunk.spawn_on = false
		SnowRoom.spawn_on = false
	if not spots.is_empty():
		if scene_path.contains("wasteland"):
			WastelandRoom.entry = spots[0]
		elif scene_path.contains("/snow/"):
			SnowRoom.entry = spots[0]
	var sc: Node = (load(scene_path) as PackedScene).instantiate()
	get_tree().root.add_child(sc)
	get_tree().current_scene = sc
	_room = sc as Node2D
	_last_us = Time.get_ticks_usec()


func _physics_process(_d: float) -> void:
	if _room == null or not is_instance_valid(_room):
		return
	var h: Hero = _room.get(&"hero") as Hero
	if h == null:
		h = get_tree().get_first_node_in_group(&"hero") as Hero
	if h == null:
		return
	h.invulnerable = true
	if _spot_i >= spots.size():
		get_tree().quit(0)
		set_physics_process(false)
		return
	_spot_f += 1
	h.global_position = spots[_spot_i]
	h.velocity = Vector2.ZERO
	h.facing = 1
	if _spot_f == 1:
		_times.clear()
		var st: Variant = _room.get(&"stream")
		if st is AreaStream:
			(st as AreaStream).warm(spots[_spot_i].x)
			(st as AreaStream).step(spots[_spot_i].x)
		var cm: Variant = _room.get(&"cam")
		if cm is PixelCamera:
			(cm as PixelCamera).reset()
		if glowtest:
			_add_glow_test(h.global_position)
	var dt_ms: float = float(Time.get_ticks_usec() - _last_us) / 1000.0
	_last_us = Time.get_ticks_usec()
	if _spot_f > 12 and _spot_f < settle:
		_times.append(dt_ms)
	var nm: String = "%s_%d_%d" % [tag, int(spots[_spot_i].x), int(spots[_spot_i].y)]
	if spark_id != "" and _spot_f == settle - 6:
		var fx: AnimatedSprite2D = FxSpawner.spawn_in(get_tree(), StringName(spark_id), h.global_position + spark_off, 1)
		if fx != null:
			fx.frame = mini(2, fx.sprite_frames.get_frame_count(fx.animation) - 1)
			fx.pause()
			_glow_nodes.append(fx)
	if _spot_f == settle:
		_report(spots[_spot_i])
		_shot(nm + "_full")
	if solo:  # a state is set, held 6 ticks (the viewport's read-back lags the draw by a few frames), then shot; the next 4 ticks later
		var in_solo: bool = _spot_f >= settle + 3 and _spot_f <= settle + 3 + STATES.size() * 10
		h.visible = not in_solo
		for i: int in STATES.size():
			if _spot_f == settle + 3 + i * 10:
				_set_state(STATES[i])
			elif _spot_f == settle + 3 + i * 10 + 6:
				_shot("%s_%s" % [nm, STATES[i]])
		if _spot_f == settle + 4 + STATES.size() * 10:
			_restore()
			h.visible = true
	var end_f: int = settle + (6 + STATES.size() * 10 if solo else 4)
	if _spot_f >= end_f:
		_spot_f = 0
		_spot_i += 1
		for g: Node in _glow_nodes:
			if is_instance_valid(g):
				g.queue_free()
		_glow_nodes.clear()


## Three 6x6 white squares 40 px over him: self_modulate 1.0 (no glow), 1.4 and 2.0 (the true glow pass should bloom only the last two): the HDR 2D glow test on 4.7.2.
func _add_glow_test(at: Vector2) -> void:
	var img: Image = Image.create(6, 6, false, Image.FORMAT_RGBA8)
	img.fill(Color(1, 1, 1, 1))
	var tex: ImageTexture = ImageTexture.create_from_image(img)
	var levels: Array[float] = [1.0, 1.4, 2.0]
	for i: int in levels.size():
		var sp: Sprite2D = Sprite2D.new()
		sp.texture = tex
		sp.centered = false
		sp.z_index = 60
		sp.self_modulate = Color(levels[i], levels[i], levels[i], 1.0)
		sp.position = (at + Vector2(-60.0 + 60.0 * float(i), -90.0)).round()
		_room.add_child(sp)
		_glow_nodes.append(sp)


## Which nodes draw in a state: the air always, the PostGrade always (the grade is part of the look), the bands of the state's kinds, nothing else.
func _set_state(state: String) -> void:
	for c: Node in _room.get_children():
		var keep: bool = false
		var nm: String = String(c.name)
		if nm == "Air" or c is PostGrade:
			keep = true
		elif nm.begins_with("Band_"):
			var kind: String = nm.get_slice("_", 1)
			keep = state == "bg" or state == kind
		elif nm.contains("Aurora"):
			keep = state == "sky" or state == "bg"
		if c is CanvasItem:
			if not _vis.has(c):
				_vis[c] = (c as CanvasItem).visible
			(c as CanvasItem).visible = keep and bool(_vis[c])  # a band the room hides (R53 LOOK "hide") stays hidden
		elif c is CanvasLayer:
			if not _vis.has(c):
				_vis[c] = (c as CanvasLayer).visible
			(c as CanvasLayer).visible = keep


func _restore() -> void:
	for c: Variant in _vis.keys():
		if is_instance_valid(c):
			if c is CanvasItem:
				(c as CanvasItem).visible = bool(_vis[c])
			elif c is CanvasLayer:
				(c as CanvasLayer).visible = bool(_vis[c])
	_vis.clear()


func _report(at: Vector2) -> void:
	var mx: float = 0.0
	var sum: float = 0.0
	for t: float in _times:
		mx = maxf(mx, t)
		sum += t
	var sl: Node = get_tree().get_first_node_in_group(&"snow_lights")
	var pl: PlaceLights = PlaceLights.of(get_tree())
	var rl: R53Look = null
	for n: Node in get_tree().get_nodes_in_group(&"r53_look"):
		rl = n as R53Look
	print("BP SPOT %s %d %d frames=%d avg_ms=%.2f max_ms=%.1f snow_lights=%s place_lights=%s hazed=%s graded=%s" % [tag, int(at.x), int(at.y), _times.size(),
		sum / maxf(1.0, float(_times.size())), mx, str(sl.get(&"on_screen")) if sl != null else "-", str(pl.on_screen) if pl != null else "-",
		str(rl.hazed) if rl != null else "-", str(rl.graded) if rl != null else "-"])
	if rl != null:
		print("BP COST r53look_tick_us=%d max_us=%d flakes=%d hearths=%d ready_ms=%.1f rimmed=%d" % [rl.cost_us, rl.cost_max_us, rl.flakes_drawn, rl.hearths.size(), float(rl.ready_us) / 1000.0, rl.rimmed])


func _shot(name_: String) -> void:
	if out == "":
		return
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	ColliderDump.to_srgb8(img)
	img.save_png(out.path_join("%s.png" % name_))
