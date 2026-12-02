extends Node
## Run 52 W: is a spot the observer logged as "hero inside a world collider" part of the level itself? Loads a Snow room, streams the screens round x, puts the hero there with its physics off,
## and prints every world collider the hero's body (shrunk 2 px) overlaps, with the collider's own shape and its chunk.
##   python tools/godot_slot.py --timeout 120 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r52w/solid_probe.tscn -- --scene=res://rooms/snow/ridge.tscn --at=4076:286

func _ready() -> void:
	F2Tunables.persist = false
	Loadout.persist = false
	var scene: String = "res://rooms/snow/ridge.tscn"
	var at: Vector2 = Vector2(4076.0, 286.0)
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--scene="):
			scene = a.substr(8)
		elif a.begins_with("--at="):
			var p: PackedStringArray = a.substr(5).split(":")
			at = Vector2(float(p[0]), float(p[1]))
	SnowRoom.entry = at
	var room: SnowRoom = (load(scene) as PackedScene).instantiate() as SnowRoom
	add_child(room)
	for i: int in 6:
		await get_tree().physics_frame
	room.hero.set_physics_process(false)
	room.hero.global_position = at
	room.hero.velocity = Vector2.ZERO
	await get_tree().physics_frame
	var cs: CollisionShape2D = room.hero.get_node("Body") as CollisionShape2D
	print("SOLIDPROBE hero shape ", cs.shape, " size ", (cs.shape as RectangleShape2D).size if cs.shape is RectangleShape2D else "n/a", " at ", room.hero.global_position)
	for shrink: float in [0.0, 2.0, 4.0]:
		var shape: Shape2D = cs.shape.duplicate() as Shape2D
		if shape is RectangleShape2D:
			(shape as RectangleShape2D).size = (shape as RectangleShape2D).size - Vector2(shrink * 2.0, shrink * 2.0)
		var q: PhysicsShapeQueryParameters2D = PhysicsShapeQueryParameters2D.new()
		q.shape = shape
		q.transform = cs.global_transform
		q.collision_mask = Actor.L_WORLD
		var hits: Array[Dictionary] = room.hero.get_world_2d().direct_space_state.intersect_shape(q, 8)
		print("SOLIDPROBE shrink %.0f: %d colliders" % [shrink, hits.size()])
		for h: Dictionary in hits:
			var co: Node = h.get("collider") as Node
			var desc: String = String(co.get_path()) if co != null else "?"
			var shapes: PackedStringArray = []
			if co != null:
				for ch: Node in co.get_children():
					var c2: CollisionShape2D = ch as CollisionShape2D
					if c2 != null and c2.shape is RectangleShape2D:
						shapes.append("rect %s at %s" % [(c2.shape as RectangleShape2D).size, c2.global_position])
					elif ch is CollisionPolygon2D:
						var cp: CollisionPolygon2D = ch as CollisionPolygon2D
						var lo: Vector2 = cp.polygon[0] + cp.global_position
						var hi: Vector2 = lo
						for v: Vector2 in cp.polygon:
							lo = Vector2(minf(lo.x, v.x + cp.global_position.x), minf(lo.y, v.y + cp.global_position.y))
							hi = Vector2(maxf(hi.x, v.x + cp.global_position.x), maxf(hi.y, v.y + cp.global_position.y))
						shapes.append("poly %d pts box %s..%s" % [cp.polygon.size(), lo, hi])
			print("SOLIDPROBE   ", desc, " groups ", co.get_groups() if co != null else [], " ", ", ".join(shapes))
	get_tree().quit()
