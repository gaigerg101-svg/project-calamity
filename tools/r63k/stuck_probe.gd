extends RefCounted
## Run 63 K (the lead's walk-1 defect: snow:ridge:s5 stuck at (4076, 264) with R63 COMBAT ON): a read-only walk probe. When his position has not changed
## for 60 ticks it prints, once per spot, every enemy within 120 px (kind, position, hp / max, state, dead) and his state, as walk notes "R63K STUCK ...".
##   python tools/bots/walkthrough.py ... --probe=res://tools/r63k/stuck_probe.gd

var walk: Node = null
var _last: Vector2 = Vector2.INF
var _still: int = 0
var _said: Dictionary = {}


func attach(w: Node) -> void:
	walk = w


func tick(scene: Node) -> void:
	if scene == null:
		return
	var h: Hero = scene.get_tree().get_first_node_in_group(&"hero") as Hero
	if h == null:
		return
	if h.global_position.distance_to(_last) < 0.5:
		_still += 1
	else:
		_still = 0
	_last = h.global_position
	if _still != 60:
		return
	var key: String = "%d,%d" % [int(h.global_position.x), int(h.global_position.y)]
	if _said.has(key):
		return
	_said[key] = true
	var parts: PackedStringArray = PackedStringArray()
	for n: Node in scene.get_tree().get_nodes_in_group(&"enemies"):
		var e: Node2D = n as Node2D
		if e == null or e.global_position.distance_to(h.global_position) > 120.0:
			continue
		var ie: IchorEnemy = e as IchorEnemy
		if ie != null:
			parts.append("%s@(%d,%d) hp=%d/%d state=%s dead=%s" % [String(ie.enemy_id), int(ie.global_position.x), int(ie.global_position.y), ie.health.hp, ie.health.max_hp, String(ie.state), str(ie.dead)])
		else:
			parts.append("%s@(%d,%d)" % [e.name, int(e.global_position.x), int(e.global_position.y)])
	var cols: PackedStringArray = PackedStringArray()
	for ci: int in h.get_slide_collision_count():
		var kc: KinematicCollision2D = h.get_slide_collision(ci)
		var co: Object = kc.get_collider()
		var cn: String = (co as Node).get_path().get_concatenated_names().right(60) if co is Node else str(co)
		cols.append("%s %s n=(%.2f,%.2f) at=(%d,%d)" % [co.get_class() if co != null else "null", cn, kc.get_normal().x, kc.get_normal().y, int(kc.get_position().x), int(kc.get_position().y)])
	parts.append("COLLIDES " + " | ".join(cols))
	var s: String = "R63K STUCK at=(%s) state=%s move=%s floor=%s hitstop=%d tick=%d v=(%d,%d) phys=%s pmode=%d locked=%s paused=%s near=[%s]" % [key, String(h.state), String(h.move_state), str(h.is_on_floor()),
		h.hitstop_f, h.tick, int(h.velocity.x), int(h.velocity.y), str(h.is_physics_processing()), h.process_mode, str(h.input.is_locked()), str(h.get_tree().paused), ", ".join(parts)]
	print(s)
	if walk != null and walk.has_method(&"_note"):
		walk.call(&"_note", s)
