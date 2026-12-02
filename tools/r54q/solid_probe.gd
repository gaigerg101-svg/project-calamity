extends Node
## Run 54 lane Q: what solid is at a point. Loads a SnowRoom / WastelandRoom scene (spawns off), puts the hero at --at=x,y, waits for the
## stream, runs the room observer's own query (the hero's body shrunk 2 px against Actor.L_WORLD) and lists every L_WORLD body whose shapes'
## bounds come within 64 px: its path, layer, shape kind and world bounds, and the parent's script. With --fix=on, R54 FIXES is ON.
##   python tools/godot_slot.py --timeout 120 -- --headless --fixed-fps 60 --path . res://tools/r54q/solid_probe.tscn -- --room=res://rooms/snow/ridge.tscn --at=3957,271 [--fix=on]
## Prints "R54Q SOLID room=<id> at=<x,y> fix=<on|off> hits=<n> [<paths>]" (hits = 0: the hero's body is free there).


func _arg(k: String, d: String) -> String:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % k):
			return a.split("=", true, 1)[1]
	return d


func _ready() -> void:
	F2Tunables.persist = false
	Loadout.persist = false
	F2Tunables.register_r54()
	var fix: bool = _arg("fix", "off") == "on"
	F2Tunables.set_value(F2Tunables.R54_FIXES, fix)
	SnowRoom.spawn_on = false
	var path: String = _arg("room", "res://rooms/snow/ridge.tscn")
	var at_s: PackedStringArray = _arg("at", "3957,271").split(",")
	var at: Vector2 = Vector2(float(at_s[0]), float(at_s[1]))
	var room: Node2D = (load(path) as PackedScene).instantiate() as Node2D
	get_tree().root.add_child.call_deferred(room)
	for i: int in 10:
		await get_tree().physics_frame
	var hero: Node2D = room.get_node_or_null(^"Hero") as Node2D
	if hero == null:
		print("R54Q SOLID FAIL no hero in ", path)
		get_tree().quit(1)
		return
	var st: AreaStream = room.get(&"stream") as AreaStream
	if st != null:
		st.warm(at.x)
		st.focus = hero
	hero.global_position = at
	(hero as CharacterBody2D).velocity = Vector2.ZERO
	hero.set_physics_process(false)
	for i: int in 30:
		hero.global_position = at
		await get_tree().physics_frame
	if _arg("from", "") != "":
		await _walk(room, hero, fix)
		return
	if _arg("shot", "") != "":
		for i: int in 40:
			hero.global_position = at
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img: Image = get_viewport().get_texture().get_image()
		img.save_png(_arg("shot", ""))
		var big: Image = img.duplicate() as Image
		big.resize(img.get_width() * 3, img.get_height() * 3, Image.INTERPOLATE_NEAREST)
		big.save_png(_arg("shot", "").replace(".png", "_x3.png"))
		print("R54Q SHOT ", _arg("shot", ""))
	var chunks: Node = room.get_node_or_null(^"Chunks")
	print("R54Q CHUNKS ", [] if chunks == null else chunks.get_children().map(func(c: Node) -> String: return "%s@%s" % [c.name, str((c as Node2D).position)]))
	var cs: CollisionShape2D = hero.get_node(^"Body") as CollisionShape2D
	var shape: RectangleShape2D = (cs.shape as RectangleShape2D).duplicate() as RectangleShape2D
	shape.size -= Vector2(4.0, 4.0)
	var q: PhysicsShapeQueryParameters2D = PhysicsShapeQueryParameters2D.new()
	q.shape = shape
	q.transform = cs.global_transform
	q.collision_mask = Actor.L_WORLD
	var hits: Array[Dictionary] = hero.get_world_2d().direct_space_state.intersect_shape(q, 8)
	var paths: Array[String] = []
	for h: Dictionary in hits:
		var co: Object = h.get("collider") as Object
		if co is Node:
			paths.append(String((co as Node).get_path()))
	# every L_WORLD body near the point
	for n: Node in room.find_children("*", "CollisionObject2D", true, false):
		var b: CollisionObject2D = n as CollisionObject2D
		if (b.collision_layer & Actor.L_WORLD) == 0 or b == hero:
			continue
		for c: Node in b.get_children():
			var r: Rect2 = _bounds(c)
			if r.size == Vector2.ZERO:
				continue
			if r.grow(64.0).has_point(at):
				var ps: Script = b.get_parent().get_script() as Script
				print("R54Q NEAR %s layer=%d %s bounds=%s parent_script=%s disabled=%s" % [b.get_path(), b.collision_layer, c.get_class(), str(r), ps.resource_path if ps != null else "-", str(c.get(&"disabled"))])
	print("R54Q SOLID room=%s at=%d,%d fix=%s hits=%d %s" % [path.get_file().get_basename(), roundi(at.x), roundi(at.y), "on" if fix else "off", hits.size(), str(paths)])
	get_tree().quit(0)


func _bounds(c: Node) -> Rect2:
	if c is CollisionPolygon2D:
		var cp: CollisionPolygon2D = c as CollisionPolygon2D
		var r: Rect2 = Rect2(cp.global_transform * cp.polygon[0], Vector2.ZERO)
		for v: Vector2 in cp.polygon:
			r = r.expand(cp.global_transform * v)
		return r
	if c is CollisionShape2D:
		var s: CollisionShape2D = c as CollisionShape2D
		if s.shape is RectangleShape2D:
			var sz: Vector2 = (s.shape as RectangleShape2D).size
			return Rect2(s.global_position - sz * 0.5, sz)
		if s.shape != null:
			var rr: Rect2 = s.shape.get_rect()
			return Rect2(s.global_position + rr.position, rr.size)
	return Rect2()


## --from=x,y --hold=right|left --jump=<tick,tick..> --ticks=N: the hero starts at from (physics on), the action held; each tick his shrunk
## body is tested against L_WORLD. Prints a line per tick in solid and "R54Q SOLIDWALK ... solid_ticks=<n> max_run=<n> end=<x,y>".
func _walk(room: Node2D, hero: Node2D, fix: bool) -> void:
	var fs: PackedStringArray = _arg("from", "0,0").split(",")
	var from: Vector2 = Vector2(float(fs[0]), float(fs[1]))
	var st: AreaStream = room.get(&"stream") as AreaStream
	if st != null:
		st.warm(from.x)
	hero.set_physics_process(true)
	hero.global_position = from
	(hero as CharacterBody2D).velocity = Vector2.ZERO
	var hold: String = _arg("hold", "right")
	var jumps: Array[int] = []
	for j: String in _arg("jump", "").split(",", false):
		jumps.append(int(j))
	var ticks: int = int(_arg("ticks", "120"))
	var act: String = "move_right" if hold == "right" else ("move_left" if hold == "left" else "")
	if act != "":
		Input.action_press(act)
	var cs: CollisionShape2D = hero.get_node(^"Body") as CollisionShape2D
	var shape: RectangleShape2D = (cs.shape as RectangleShape2D).duplicate() as RectangleShape2D
	shape.size -= Vector2(4.0, 4.0)
	var solid: int = 0
	var run: int = 0
	var max_run: int = 0
	var cb: CharacterBody2D = hero as CharacterBody2D
	for t: int in ticks:
		if jumps.has(t):
			Input.action_press("jump")
		elif jumps.has(t - 8):
			Input.action_release("jump")
		await get_tree().physics_frame
		var q: PhysicsShapeQueryParameters2D = PhysicsShapeQueryParameters2D.new()
		q.shape = shape
		q.transform = cs.global_transform
		q.collision_mask = Actor.L_WORLD
		var hits: Array[Dictionary] = hero.get_world_2d().direct_space_state.intersect_shape(q, 2)
		if _arg("trace", "0") == "1" or not hits.is_empty():
			print("R54Q T %d pos=%s vel=%s floor=%s wall=%s state=%s solid=%d" % [t, str(hero.global_position.round()), str(cb.velocity.round()), str(cb.is_on_floor()), str(cb.is_on_wall()), str(hero.get(&"state")), hits.size()])
		if hits.is_empty():
			run = 0
		else:
			solid += 1
			run += 1
			max_run = maxi(max_run, run)
	if act != "":
		Input.action_release(act)
	print("R54Q SOLIDWALK room=%s from=%d,%d hold=%s fix=%s solid_ticks=%d max_run=%d end=%d,%d" % [room.name, roundi(from.x), roundi(from.y), hold, "on" if fix else "off", solid, max_run, roundi(hero.global_position.x), roundi(hero.global_position.y)])
	get_tree().quit(0)
