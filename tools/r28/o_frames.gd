extends Node
## Run 27 lane W: the frames of the story spaces and stills, for the judge and the detectors (the Run 26 GG frames format).
## Each space IN GAME at the native 640x360 (windowed, lights as the space draws them), the hero standing, at four stops:
##   left / middle / right (the camera's ease: CamLeft, the midpoint, CamRight; the cliff eases DOWN: CamLeft -> CamDrop), door (Door; the
##   cliff: the Edge). A one-screen room keeps its camera and moves the hero (left = on the cot side, right = by the table).
## Stills (rooms/story/spaces/still_<id>.tscn): left (CamLeft: the drift's start) and right (CamRight: its end), no hero.
## Run it through tools/r27/w_frames.py; the raw call:
##   python tools/godot_slot.py --timeout 200 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r27/w_frames.tscn -- --out=<abs dir> [--spaces=home,street] [--stills=world]

const HERO: String = "res://game/actors/hero.tscn"
const SETTLE_F: int = 20

var out: String = ""
var spaces: Array[String] = ["home", "street", "cliff"]
var npcs: Array[String] = []  ## Run 28 O: "<npc id>@<marker>[:<clip>]" figures stood on their marker
var shadows: bool = false  ## Run 28 O: contact shadows (SCALE.md) under the hero and the figures
var stills: Array[String] = []
var index: Array[Dictionary] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	SkillNodes.persist = false
	Beats.persist = false
	HeroHud.card_seen = true
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--npcs="):
			npcs.assign(a.substr(7).split(",", false))
		elif a.begins_with("--shadows="):
			shadows = a.substr(10) == "1"
		elif a.begins_with("--spaces="):
			spaces.assign(a.substr(9).split(",", false))
		elif a.begins_with("--stills="):
			stills.assign(a.substr(9).split(",", false))
	if out == "":
		push_error("w_frames: --out=<dir> is required")
		get_tree().quit(2)
		return
	DirAccess.make_dir_recursive_absolute(out)
	await get_tree().process_frame
	for id: String in spaces:
		if ResourceLoader.exists("res://rooms/story/spaces/%s.tscn" % id):
			await _space(id)
	for id: String in stills:
		if ResourceLoader.exists("res://rooms/story/spaces/still_%s.tscn" % id):
			await _still(id)
	var f: FileAccess = FileAccess.open(out.path_join("frames.json"), FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"frames": index}, " "))
		f.close()
	print("R27 WFRAMES DONE %d" % index.size())
	get_tree().quit(0)


func _space(id: String) -> void:
	var world: Node2D = Node2D.new()
	world.name = "World"
	get_tree().root.add_child(world)
	get_tree().current_scene = world
	var sp: StorySpace = (load("res://rooms/story/spaces/%s.tscn" % id) as PackedScene).instantiate() as StorySpace
	world.add_child(sp)
	var fx: Node2D = Node2D.new()
	fx.name = "Effects"
	fx.add_to_group(&"fx_layer")
	world.add_child(fx)
	var hero: Hero = (load(HERO) as PackedScene).instantiate() as Hero
	world.add_child(hero)
	hero.invulnerable = true
	var cam: Camera2D = Camera2D.new()
	cam.name = "Camera"
	world.add_child(cam)
	cam.make_current()
	for spec: String in npcs:  # Run 28 O: the story's figures on their markers (SCALE.md: feet on the floor line, a contact shadow)
		var who: String = spec.get_slice("@", 0)
		var rest: String = spec.get_slice("@", 1)
		var mk: String = rest.get_slice(":", 0)
		var clip: String = rest.get_slice(":", 1) if rest.contains(":") else "idle"
		if not sp.has_node(NodePath(mk)):
			continue
		var n: Node2D = (load("res://game/npc/story_npc.gd") as Script).new() as Node2D
		n.set(&"npc_id", StringName(who))
		world.add_child(n)
		n.global_position = Vector2(sp.spot(StringName(mk)).x, float(sp.floor_y))
		if n.has_method(&"face"):
			n.call(&"face", 1)
		if n.has_method(&"play"):
			n.call(&"play", StringName(clip))
		if shadows:
			ContactShadow.attach(n, 22 if who.begins_with("corvin") else 16)
	if shadows:
		ContactShadow.attach(hero, 16)
	if sp.fixed_sky:  # as T's cliff scene: the far rain behind the world (canvas layer -80)
		var rl: CanvasLayer = CanvasLayer.new()
		rl.layer = -80
		world.add_child(rl)
		var fs: FallSky = FallSky.new()
		fs.bands_on = false
		fs.ground_mode = true
		fs.tilt = sp.rain_tilt
		rl.add_child(fs)
	var cl: Vector2 = sp.spot(&"CamLeft")
	var cr: Vector2 = sp.spot(&"CamRight")
	var hs: Vector2 = sp.spot(&"HeroSpot")
	var stops: Array[Array] = []  # [stop, camera centre, hero x]
	if sp.has_node(^"Edge"):
		var cd: Vector2 = sp.spot(&"CamDrop")
		var ex: float = sp.spot(&"Edge").x
		var low: Vector2 = Vector2(cl.x, minf(cd.y, cl.y + 240.0))  # the ease's judged end: CamDrop itself is the fall's join (open sky), not a stop
		stops = [["left", cl, hs.x], ["middle", (cl + low) * 0.5, hs.x + 60.0], ["right", low, ex - 30.0], ["door", cl, ex - 8.0]]
	elif sp.room_w <= 640:
		var dx: float = sp.spot(&"Door").x
		stops = [["left", cl, hs.x], ["middle", cl, 320.0], ["right", cl, sp.spot(&"CorvinSpot").x - 30.0], ["door", cl, dx - 24.0]]
	else:
		var dw: Vector2 = Vector2(clampf(sp.spot(&"Door").x, 320.0, float(sp.room_w) - 320.0), cl.y)
		stops = [["left", cl, cl.x - 80.0], ["middle", (cl + cr) * 0.5, (cl.x + cr.x) * 0.5 + 70.0],  # (Run 28: off the seam post between the two rooms)
				 ["right", cr, cr.x + 60.0], ["door", dw, sp.spot(&"Door").x + 30.0]]
	await _phys(4)
	for s: Array in stops:
		hero.global_position = Vector2(float(s[2]), float(sp.floor_y))
		hero.velocity = Vector2.ZERO
		cam.global_position = (s[1] as Vector2).round()
		cam.reset_smoothing()
		await _phys(SETTLE_F)
		await _shot(id, String(s[0]), sp.floor_y, sp.room_w, hero)
	print("R28 OFRAMES SPACE ", id)
	world.get_parent().remove_child(world)
	world.free()
	await _phys(2)


func _still(id: String) -> void:
	var world: Node2D = Node2D.new()
	world.name = "World"
	get_tree().root.add_child(world)
	get_tree().current_scene = world
	var st: Node2D = (load("res://rooms/story/spaces/still_%s.tscn" % id) as PackedScene).instantiate() as Node2D
	world.add_child(st)
	var cam: Camera2D = Camera2D.new()
	world.add_child(cam)
	cam.make_current()
	for s: Array in [["left", &"CamLeft"], ["right", &"CamRight"]]:
		var m: Node2D = st.get_node_or_null(NodePath(String(s[1]))) as Node2D
		cam.global_position = (m.global_position if m != null else Vector2(320.0, 180.0)).round()
		cam.reset_smoothing()
		await _phys(6)
		await _shot(id, String(s[0]), 360, 640, null)
	world.get_parent().remove_child(world)
	world.free()
	await _phys(2)


func _shot(id: String, stop: String, floor_y: int, room_w: int, hero: Node2D) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	img.linear_to_srgb()
	var name: String = "%s_%s.png" % [id, stop]
	img.save_png(out.path_join(name))
	var ct: Transform2D = get_viewport().get_canvas_transform()
	var tl: Vector2 = ct.affine_inverse() * Vector2.ZERO
	var e: Dictionary = {"file": name, "room": id, "stop": stop, "cam_left": roundi(tl.x), "cam_top": roundi(tl.y), "room_w": room_w,
		"floor_y": floor_y}
	if hero != null:
		var hs: Vector2 = ct * hero.global_position
		e["hero_screen"] = [roundi(hs.x), roundi(hs.y)]
	index.append(e)


func _phys(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame
