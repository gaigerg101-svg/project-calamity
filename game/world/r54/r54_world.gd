class_name R54World
extends RefCounted
## Run 54 lane Q: the world's bug fixes for one room (called by R54Overlay.apply only while R54Scope.fixes()). data = data/fix_r54/<area>/<id>.json
## ({} when missing). Row OFF = this is never called: Run 53 exactly.
##
## "plugs_r38" (the Snow's shaped layout, R38 SNOW WHOLE ON) / "plugs" (otherwise): [[x0, y0, x1, y1], ...] world-px rects of plain world solid (no picture), one StaticBody2D "R54Plugs" under the room.
##   Q1 (BUGS.md): Run 38's leaning pit faces left a crack between a cliff's face and the pit floor's own polygon at most pit edges in the Snow;
##   the hero (12 px wide) slips down it past the kill plane (kill_y = bottom + 48): a hurt and a respawn where the pit was meant to be a safe
##   drop with stair planks. A plug closes each crack 28 px under the pit floor's line (a shallow notch he jumps out of, never below the screen).
##   Found and checked by tools/r54q/void_scan.tscn (holes to the kill plane: before N, after 0).

const PLUG_NAME: StringName = &"R54Plugs"

static var log: Array[String] = []  ## tests: "plugs:<id>:<n>"


static func apply(room: Node2D, area: String, id: String, data: Dictionary) -> void:
	if room == null or data.is_empty():
		return
	var plugs: Array = data.get("plugs_r38" if area == "snow" and SnowRoom.whole_on() else "plugs", []) as Array  # the Snow: the shaped layout (R38 SNOW WHOLE, ON) has its own cracks
	if not plugs.is_empty() and room.get_node_or_null(NodePath(String(PLUG_NAME))) == null:
		_plugs(room, plugs)
		log.append("plugs:%s:%d" % [id, plugs.size()])


static func _plugs(room: Node2D, plugs: Array) -> void:
	var body: StaticBody2D = StaticBody2D.new()
	body.name = PLUG_NAME
	body.collision_layer = Actor.L_WORLD
	body.collision_mask = 0
	for pv: Variant in plugs:
		var p: Array = pv as Array
		if p.size() < 4:
			continue
		var r: Rect2 = Rect2(Vector2(float(p[0]), float(p[1])), Vector2(float(p[2]) - float(p[0]), float(p[3]) - float(p[1])))
		var cs: CollisionShape2D = CollisionShape2D.new()
		var sh: RectangleShape2D = RectangleShape2D.new()
		sh.size = r.size
		cs.shape = sh
		cs.position = r.get_center()
		body.add_child(cs)
	room.add_child(body)
