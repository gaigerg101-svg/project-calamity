extends Node
## Run 56 lane P: 1x stills (640x360, the game's own picture, lights ON) of any JUMP TO beat at fixed hero spots, plus a dump of every drawn
## node in view (name path, class, texture, global rect, z) for the asset audit and for writing data/world_r56/polish/<area>/<id>.json.
##   python tools/godot_slot.py --timeout 240 -- --path . --resolution 640x360 --windowed --fixed-fps 60 --audio-driver Dummy res://tools/r56p/look_spot.tscn --
##     --jump=<beat id> --spots=x,y;x,y (world px; y -1 = keep his y) --out=<abs dir> --tag=on [--f2.r56_assets=on] [--dump=1] [--settle=90]
## The hero is invulnerable and held at each spot (the camera settles), then one still: <tag>_<i>.png (+ <tag>_<i>_nodes.txt with --dump=1).
## tools/r56p/look.py runs it ON and OFF and writes the ON-beside-OFF pictures.

var jump: String = ""
var out: String = ""
var tag: String = "shot"
var spots: Array[Vector2] = []
var pins: Dictionary = {}
var dump: bool = false
var settle: int = 90
var scene_path: String = ""  ## --scene=res://...: a bare scene (a story space) with a free camera instead of a JUMP TO beat
var kit: bool = false  ## --kit=1: a Kit56 node (R56Kit) added to the bare scene
var wait_hero: bool = true  ## --nohero=1: a card or a cutscene (no hero): stills by time


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	SkillNodes.persist = false
	Beats.persist = false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--jump="):
			jump = a.substr(7)
		elif a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--tag="):
			tag = a.substr(6)
		elif a.begins_with("--dump="):
			dump = a.substr(7) in ["1", "true", "on"]
		elif a.begins_with("--scene="):
			scene_path = a.substr(8)
		elif a.begins_with("--nohero="):
			wait_hero = not (a.substr(9) in ["1", "true", "on"])
		elif a.begins_with("--kit="):
			kit = a.substr(6) in ["1", "true", "on"]
		elif a.begins_with("--settle="):
			settle = int(a.substr(9))
		elif a.begins_with("--spots="):
			for s: String in a.substr(8).split(";"):
				var xy: PackedStringArray = s.split(",")
				if xy.size() == 2:
					spots.append(Vector2(float(xy[0]), float(xy[1])))
		elif a.begins_with("--f2."):
			var kv: PackedStringArray = a.substr(5).split("=")
			pins[StringName(kv[0])] = kv[1] in ["true", "on", "1"]
	DirAccess.make_dir_recursive_absolute(out)
	seed(1)
	await get_tree().process_frame
	Loadout.test_mode = true
	HeroHud.card_seen = true
	PlaceLights.register_f2()  # the light rows exist as on a played route (the Cairnspire card asks PlaceLights.on())
	for k: StringName in pins.keys():
		F2Tunables.set_value(k, bool(pins[k]))
	if scene_path != "":
		await _bare_scene()
		return
	var stand_in: Node = Node.new()  # the jump changes the scene: it frees this stand-in, never the tool
	stand_in.name = "StandIn"
	get_tree().root.add_child(stand_in)
	get_tree().current_scene = stand_in
	var before: Node = stand_in
	JumpTo.go(get_tree(), jump)
	for _i: int in 1500:  # a story beat may show a card first: wait for a scene with a hero
		await get_tree().physics_frame
		var cs: Node = get_tree().current_scene
		if cs != null and cs != before and is_instance_valid(cs) and (_hero(cs) != null or (not wait_hero and _i > 30)):
			break
	await _phys(40)
	for k: StringName in pins.keys():
		F2Tunables.set_value(k, bool(pins[k]))
	var room: Node = get_tree().current_scene
	var hero: Hero = _hero(room)
	if hero == null:  # a card or a cutscene: one still per spot after `settle` ticks each (the spots' values are ignored)
		print("R56P LOOK no hero in ", room, ": stills by time")
		for i: int in maxi(1, spots.size()):
			await _phys(settle)
			await RenderingServer.frame_post_draw
			ColliderDump.to_srgb8(get_viewport().get_texture().get_image()).save_png("%s/%s_%d.png" % [out, tag, i])
		get_tree().quit()
		return
	hero.invulnerable = true
	HeroHud.enabled = false
	print("R56P LOOK scene ", room.scene_file_path, " where ", R56Scope.where(), " assets ", R56Scope.assets(), " log ", R56Places.log)
	for i: int in spots.size():
		var at: Vector2 = spots[i]
		if absf(at.y + 1.0) < 0.01:  # -1: the first walkable top under the view's top at that x (the screens stream in first)
			for _t: int in 30:
				hero.global_position = Vector2(at.x, hero.global_position.y)
				hero.velocity = Vector2.ZERO
				await _phys(1)
			at.y = _ground_y(hero, at.x, hero.global_position.y - 700.0, hero.global_position.y + 700.0)
		for _t: int in settle:
			hero.global_position = at
			hero.velocity = Vector2.ZERO
			await _phys(1)
		await RenderingServer.frame_post_draw
		var img: Image = ColliderDump.to_srgb8(get_viewport().get_texture().get_image())
		img.save_png("%s/%s_%d.png" % [out, tag, i])
		var cam: Camera2D = get_viewport().get_camera_2d()
		var tl: Vector2 = cam.get_screen_center_position() - Vector2(320.0, 180.0) if cam != null else Vector2.ZERO
		print("R56P LOOK spot %d at %s cam_topleft %s" % [i, at, tl])
		if dump:
			_dump(room, Rect2(tl, Vector2(640.0, 360.0)), "%s/%s_%d_nodes.txt" % [out, tag, i])
	print("R56P LOOK ", jump, " ", spots.size(), " stills -> ", out)
	get_tree().quit()


## A bare scene (a story space) under a free camera: each spot is the camera's CENTRE (world px).
func _bare_scene() -> void:
	var room: Node = (load(scene_path) as PackedScene).instantiate()
	if kit and ResourceLoader.exists("res://game/world/r56/r56_kit.gd"):
		var k: Node2D = Node2D.new()
		k.name = "Kit56"
		R56Kit.force_on = true
		k.set_script(load("res://game/world/r56/r56_kit.gd"))
		room.add_child(k)
	get_tree().root.add_child(room)
	get_tree().current_scene = room
	var cam: Camera2D = Camera2D.new()
	cam.anchor_mode = Camera2D.ANCHOR_MODE_DRAG_CENTER
	room.add_child(cam)
	cam.make_current()
	for i: int in spots.size():
		cam.global_position = spots[i]
		for _t: int in 6:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img: Image = ColliderDump.to_srgb8(get_viewport().get_texture().get_image())
		img.save_png("%s/%s_%d.png" % [out, tag, i])
		print("R56P LOOK bare spot %d centre %s" % [i, spots[i]])
	print("R56P LOOK bare ", scene_path, " kit ", kit, " ", spots.size(), " stills -> ", out)
	get_tree().quit()


func _ground_y(hero: Hero, x: float, y0: float, y1: float) -> float:
	var q: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(Vector2(x, y0), Vector2(x, y1), Actor.L_WORLD | Actor.L_ONEWAY)
	q.exclude = [hero.get_rid()]
	var hit: Dictionary = hero.get_world_2d().direct_space_state.intersect_ray(q)
	return float((hit["position"] as Vector2).y) - 1.0 if not hit.is_empty() else hero.global_position.y


func _hero(room: Node) -> Hero:
	if room == null:
		return null
	var h: Variant = room.get("hero")
	if h is Hero:
		return h as Hero
	for n: Node in get_tree().get_nodes_in_group(&"hero"):
		if n is Hero:
			return n as Hero
	return room.find_child("Hero", true, false) as Hero


## Every drawn node whose global rect meets the view: one line each (tab separated).
func _dump(room: Node, view: Rect2, path: String) -> void:
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return
	f.store_line("path\tclass\ttexture\tx\ty\tw\th\tz\tvisible")
	var stack: Array[Node] = [room]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c: Node in n.get_children():
			stack.append(c)
		if not (n is CanvasItem):
			continue
		var r: Rect2 = _grect(n as CanvasItem)
		if r.size == Vector2.ZERO or not r.intersects(view):
			continue
		var tex: String = ""
		if n is Sprite2D and (n as Sprite2D).texture != null:
			tex = (n as Sprite2D).texture.resource_path
		elif n is AnimatedSprite2D and (n as AnimatedSprite2D).sprite_frames != null:
			tex = "frames:" + (n as AnimatedSprite2D).sprite_frames.resource_path
		elif n is Polygon2D:
			tex = "poly:" + (n as Polygon2D).color.to_html(false)
		elif n is TextureRect and (n as TextureRect).texture != null:
			tex = (n as TextureRect).texture.resource_path
		var ci: CanvasItem = n as CanvasItem
		f.store_line("%s\t%s\t%s\t%d\t%d\t%d\t%d\t%d\t%s" % [str(room.get_path_to(n)), n.get_class(), tex, int(r.position.x), int(r.position.y), int(r.size.x), int(r.size.y), _z(ci), str(ci.is_visible_in_tree())])
	f.close()


func _z(ci: CanvasItem) -> int:
	var z: int = 0
	var n: Node = ci
	while n is CanvasItem:
		z += (n as CanvasItem).z_index
		if not (n as CanvasItem).z_as_relative:
			break
		n = n.get_parent()
	return z


func _grect(ci: CanvasItem) -> Rect2:
	var lr: Rect2 = Rect2()
	if ci is Sprite2D:
		lr = (ci as Sprite2D).get_rect()
	elif ci is Polygon2D:
		var pg: PackedVector2Array = (ci as Polygon2D).polygon
		if pg.is_empty():
			return Rect2()
		lr = Rect2(pg[0], Vector2.ZERO)
		for v: Vector2 in pg:
			lr = lr.expand(v)
	elif ci is AnimatedSprite2D:
		var sf: SpriteFrames = (ci as AnimatedSprite2D).sprite_frames
		var an: StringName = (ci as AnimatedSprite2D).animation
		if sf == null or not sf.has_animation(an) or sf.get_frame_count(an) == 0:
			return Rect2()
		var t: Texture2D = sf.get_frame_texture(an, 0)
		var sz: Vector2 = t.get_size() if t != null else Vector2.ZERO
		lr = Rect2(-sz * 0.5 if (ci as AnimatedSprite2D).centered else Vector2.ZERO, sz)
	else:
		return Rect2()
	var xf: Transform2D = (ci as Node2D).global_transform
	return xf * lr


func _phys(n: int) -> void:
	for _i: int in n:
		await get_tree().physics_frame
