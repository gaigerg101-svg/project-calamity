class_name R59ArtArena
extends Node2D
## Run 60 lane D: the last fight's hall PAINTED (X5). B's arena (R59Arena, rooms/boss/cairnspire_r59.tscn) calls `R59ArtArena.dress(arena)` by
## PATH at the end of its _ready when this file exists. With F2 DESIRE > ARENA ART off (ArenaStack.art_on()), or the data's "on" false (until the
## lead's yes beside the last room GG saw), it adds nothing at all: B's grey hall exactly.
## What it adds (CLAUDE.md "Arenas": one picture per depth band, PixelLab, style = our own kept art; tools/r60d/hall60.py writes the pictures and
## art/arenas/cairnspire_r59/hall.json): the far wall (scroll 0.30), the library set pieces (0.60), the play layer (the floor strip and the stone
## balconies over B's galleries, 1.0, behind the fighters), the foreground pillars (1.25, the top and bottom edges only); and it hides B's grey
## plates (meta r56_grey). A band at scroll f sits at x = cam_left * (1 - f), on whole pixels. No collider is added or moved.

const DATA_PATH: String = "res://art/arenas/cairnspire_r59/hall.json"

static var data_path: String = DATA_PATH
static var force: int = -1  ## -1 = the data's "on"; 0 = never; 1 = always (D's looks, films and tests)

var holders: Dictionary = {}  ## scroll (float) -> Node2D
var arena: Node = null


static func data() -> Dictionary:
	if not FileAccess.file_exists(data_path):
		return {}
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(data_path))
	return v as Dictionary if v is Dictionary else {}


static func on() -> bool:
	if not ArenaStack.art_on():
		return false
	if force >= 0:
		return force == 1
	if "--r60d_hall=1" in OS.get_cmdline_user_args():  # D's looks and films only (the game never passes it)
		return true
	return bool(data().get("on", false))


static func dress(a: Node) -> R59ArtArena:
	if a == null or not on():
		return null
	var n: R59ArtArena = R59ArtArena.new()
	n.name = "R60DHall"
	n.arena = a
	a.add_child(n)
	n.build(data())
	return n


func build(d: Dictionary) -> void:
	process_priority = 1000  # after the camera has moved this frame (no one-frame lag between the bands and the room)
	for bv: Variant in (d.get("bands", []) as Array):
		var bd: Dictionary = bv as Dictionary
		# R63H begin
		var r63m: Dictionary = d.get("r63_moves", {}) as Dictionary
		if R63Scope.boss_wh() and r63m.has(String(bd.get("id", ""))):
			bd = bd.duplicate()  # Run 63 H (B4 d, "parts of the arena look off and oddly placed"): a floor prop re-placed ON the floor (scroll 1.0), clear of the galleries
			bd.merge(r63m[String(bd.get("id", ""))] as Dictionary, true)
		# R63H end
		var path: String = String(bd.get("path", ""))
		if not ResourceLoader.exists(path):
			continue
		var f: float = float(bd.get("scroll", 1.0))
		var z: int = int(bd.get("z", -80))
		var key: String = "%s|%d" % [str(f), z]
		if not holders.has(key):
			var h: Node2D = Node2D.new()
			h.name = "Band_%s_%d" % [str(f).replace(".", "_"), z]
			h.z_index = z
			h.set_meta(&"scroll", f)
			add_child(h)
			holders[key] = h
		var s: Sprite2D = Sprite2D.new()
		s.name = String(bd.get("id", "piece"))
		s.texture = load(path) as Texture2D
		s.centered = false
		s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		s.position = Vector2(float(bd.get("x", 0.0)), float(bd.get("y", 0.0)))
		(holders[key] as Node2D).add_child(s)
	_hide_grey(arena)
	_dress_seals(d.get("seal", {}) as Dictionary)
	_watch_phase(d.get("far_p2", {}) as Dictionary)
	_dress_door(d.get("door", {}) as Dictionary)
	_place()


## The side door drawn (a carved frame and door with an opal rim): a child of B's "SideDoor" node, so it shows exactly when B shows the door,
## drawn BEHIND B's own drawing (its rect, rim pulse and ENTER prompt stay on top).
func _dress_door(dd: Dictionary) -> void:
	var path: String = String(dd.get("path", ""))
	if arena == null or path == "" or not ResourceLoader.exists(path):
		return
	var door: Node2D = arena.find_child("SideDoor", true, false) as Node2D
	if door == null:
		return
	var s: Sprite2D = Sprite2D.new()
	s.name = "R60DDoor"
	s.texture = load(path) as Texture2D
	s.centered = false
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.position = Vector2(float(dd.get("x", 2272.0)), float(dd.get("y", 214.0))) - door.position
	s.show_behind_parent = true
	door.add_child(s)


## Phase 2 (the boss's phase_changed(2): Desire's power let through): the far wall's windows turn crimson (one alternate far picture, its lit stone
## band behind the fighters left cool so the crimson marks still read). No hook in B's code: the boss is found by its group and its signal.
func _watch_phase(fd: Dictionary) -> void:
	var path: String = String(fd.get("path", ""))
	if arena == null or path == "" or not ResourceLoader.exists(path):
		return
	var tex: Texture2D = load(path) as Texture2D
	var target: String = String(fd.get("of", "far_0"))
	if not is_inside_tree():
		return
	for b: Node in get_tree().get_nodes_in_group(&"r59_boss"):
		if not arena.is_ancestor_of(b) or not b.has_signal(&"phase_changed"):
			continue
		b.connect(&"phase_changed", func(ph: int) -> void:
			if ph < 2:
				return
			for h: Node in get_children():
				var s: Sprite2D = h.get_node_or_null(NodePath(target)) as Sprite2D
				if s != null:
					s.texture = tex
		)


## The two seals drawn (an iron portcullis): a picture under each of B's seal bodies (it rises and sinks with it; B's grey "Art" is hidden by
## its r56_grey meta), behind the floor strip's front so a lowered seal never shows under the floor.
func _dress_seals(sd: Dictionary) -> void:
	var path: String = String(sd.get("path", ""))
	if arena == null or path == "" or not ResourceLoader.exists(path):
		return
	for nm: String in ["WestSeal", "EastSeal"]:
		var body: Node2D = arena.find_child(nm, true, false) as Node2D
		if body == null:
			continue
		var x0: float = 0.0
		var y0: float = 0.0
		for c: Node in body.get_children():
			if c is Polygon2D and (c as Polygon2D).polygon.size() > 0:
				x0 = (c as Polygon2D).polygon[0].x
				y0 = (c as Polygon2D).polygon[0].y
		var s: Sprite2D = Sprite2D.new()
		s.name = "R60DSeal"
		s.texture = load(path) as Texture2D
		s.centered = false
		s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		s.position = Vector2(x0, y0)
		s.z_index = int(sd.get("z", -7))
		body.add_child(s)


## B's grey box (polygons tagged r56_grey: the chunk plates, the gallery planks and posts, the lid) hidden; colliders untouched.
func _hide_grey(n: Node) -> void:
	if n == null:
		return
	for c: Node in n.get_children():
		if c == self:
			continue
		if c is CanvasItem and c.has_meta(&"r56_grey"):
			(c as CanvasItem).visible = false
		_hide_grey(c)


func _cam_left() -> float:
	var cam: Camera2D = get_viewport().get_camera_2d() if is_inside_tree() else null
	if cam == null:
		return 0.0
	return cam.get_screen_center_position().x - 320.0


func _place() -> void:
	var cl: float = _cam_left()
	for h: Variant in holders.values():
		var hn: Node2D = h as Node2D
		var f: float = float(hn.get_meta(&"scroll", 1.0))
		hn.position = Vector2(roundf(cl * (1.0 - f)), 0.0)


func _process(_d: float) -> void:
	_place()
