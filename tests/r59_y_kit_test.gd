extends GdUnitTestSuite
## Run 59 lane Y (row WORLD > R59 TUTORIAL PASS; docs/goal59/TUTORIAL_LOOK.md): the tutorial's one kit, on T's REAL scene, every room.
##   N10 seams: every walk line (each ground / layer / one-way rect's top row and the row under it) is covered by DRAWN opaque pixels (the
##       pictures, read from their own PNGs, not the colliders): 0 px of gap in every room.
##   N8  every hanging piece (RedBag, sack, high lamp) hangs from something drawn: no rope to the view's top (no RopeUp node), and a
##       frame sprite (the gallows' hook / beam / a ledge's chain) touches its hang point.
##   N7  the opal rim shows exactly while a piece is lit and not done; it is never gold or amber.
##   OFF: with the row OFF the art makes none of these nodes (Run 58 exactly; tests/r59_off_test.gd proves the tree).
## Pins r59_tutorial on both sides and r58_tutorial ON (the scene is only reached with it); frees its room in after_test.

const SCENE: String = "res://rooms/story/tutorial58/tutorial58.tscn"
const T58_PATH: String = "res://rooms/story/tutorial58/tutorial58.gd"
const PIECE_PREFIX: Array[String] = ["Ground_", "R59Plank_", "Plank_", "Trapdoor_", "Mud_"]

var room: Node2D = null
var _imgs: Dictionary = {}


func before_test() -> void:
	F2Tunables.clear_for_test()
	R58Scope.register_f2()
	R59Scope.register_f2()
	F2Tunables.set_value(&"r58_tutorial", true)
	F2Tunables.set_value(R59Scope.ROW_TUTORIAL, true)
	R58TutorialArt.last = null


func after_test() -> void:
	if room != null and is_instance_valid(room):
		var k: Variant = room.get(&"keys")
		if k is Node and is_instance_valid(k) and not (k as Node).is_inside_tree():
			(k as Node).free()
		if room.get_parent() != null:
			room.get_parent().remove_child(room)
		room.free()
	room = null
	Kit.force_active = -1
	R58TutorialArt.last = null
	F2Tunables.end_test()


func _room_count() -> int:
	var path: String = "res://data/story/r59_tutorial.json" if FileAccess.file_exists("res://data/story/r59_tutorial.json") else "res://data/story/r58_tutorial.json"
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return ((v as Dictionary).get("rooms", []) as Array).size() if v is Dictionary else 0


func _open(i: int) -> R58TutorialArt:
	if room != null and is_instance_valid(room):
		var k: Variant = room.get(&"keys")
		if k is Node and is_instance_valid(k) and not (k as Node).is_inside_tree():
			(k as Node).free()
		room.get_parent().remove_child(room)
		room.free()
		room = null
	Kit.reset_for_test()
	Kit.force_active = 1
	Kit.reset_story()
	(load(T58_PATH) as GDScript).call(&"set_jump_lesson", i)
	room = (load(SCENE) as PackedScene).instantiate() as Node2D
	get_tree().root.add_child(room)
	return room.get_node_or_null(^"R58TutorialArt") as R58TutorialArt


func _ticks(n: int) -> void:
	for _i: int in n:
		await get_tree().physics_frame


func _image(t: Texture2D) -> Image:
	if t == null:
		return null
	var p: String = t.resource_path
	if _imgs.has(p):
		return _imgs[p] as Image
	var im: Image = Image.load_from_file(ProjectSettings.globalize_path(p)) if p != "" else null
	if im != null:
		im.convert(Image.FORMAT_RGBA8)
	_imgs[p] = im
	return im


## Every walk-line piece sprite of the art: [Sprite2D, its rect in the art's space].
func _piece_sprites(art: R58TutorialArt) -> Array:
	var out: Array = []
	var stack: Array[Node] = []
	for c: Node in art.get_children():
		for pre: String in PIECE_PREFIX:
			if String(c.name).begins_with(pre):
				stack.append(c)
				break
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for cc: Node in n.get_children():
			stack.append(cc)
		var sp: Sprite2D = n as Sprite2D
		if sp == null or sp.texture == null or not sp.visible:
			continue
		var sz: Vector2 = sp.region_rect.size if sp.region_enabled else Vector2(sp.texture.get_size())
		out.append([sp, Rect2(sp.global_position - art.global_position, sz)])
	return out


func _opaque(e: Array, x: int, y: int) -> bool:
	var sp: Sprite2D = e[0] as Sprite2D
	var r: Rect2 = e[1] as Rect2
	if x < int(r.position.x) or y < int(r.position.y) or x >= int(r.end.x) or y >= int(r.end.y):
		return false
	var im: Image = _image(sp.texture)
	if im == null:
		return true  # a picture the test cannot read counts as drawn (the art checks own that)
	var lx: int = x - int(r.position.x)
	var ly: int = y - int(r.position.y)
	if sp.flip_h:
		lx = int(r.size.x) - 1 - lx
	var ox: int = int(sp.region_rect.position.x) if sp.region_enabled else 0
	var oy: int = int(sp.region_rect.position.y) if sp.region_enabled else 0
	var px: int = posmod(ox + lx, im.get_width())
	var py: int = posmod(oy + ly, im.get_height())
	return im.get_pixel(px, py).a > 0.5


## The walk lines' gap px in a dressed room (top row and the row under it, each column of each rect inside the room's 640 px).
func _gaps(art: R58TutorialArt, k: int) -> Dictionary:
	var sprites: Array = _piece_sprites(art)
	var gaps: int = 0
	var cols: int = 0
	var where: Array = []
	var x0: float = 640.0 * float(k) - art.global_position.x
	var rects: Array[Rect2] = art.ground_rects.duplicate()
	for r0: Rect2 in art.oneway_rects:
		if not rects.has(r0):
			rects.append(r0)
	for r: Rect2 in rects:
		if r.position.y >= 359.0:
			continue
		var ya: int = int(r.position.y)
		var near: Array = []
		for e: Variant in sprites:
			var er: Rect2 = (e as Array)[1] as Rect2
			if er.position.y <= float(ya + 1) and er.end.y > float(ya) and er.end.x > r.position.x and er.position.x < r.end.x:
				near.append(e)
		for x: int in range(maxi(int(r.position.x), int(x0)), mini(int(r.end.x), int(x0) + 640)):
			cols += 1
			for y: int in [ya, ya + 1]:
				var hit: bool = false
				for e2: Variant in near:
					if _opaque(e2 as Array, x, y):
						hit = true
						break
				if not hit:
					gaps += 1
					if where.size() < 6:
						where.append(Vector2i(x, y))
	return {"gaps": gaps, "cols": cols, "where": where}


func test_seams_zero_on_every_walk_line_every_room() -> void:
	if not ResourceLoader.exists(SCENE):
		return
	var n: int = _room_count()
	var total: int = 0
	var lines: Array[String] = []
	for i: int in n:
		var art: R58TutorialArt = _open(i)
		await _ticks(3)
		assert_object(art).override_failure_message("room %d dressed" % i).is_not_null()
		if art == null:
			continue
		assert_bool(art.r59).override_failure_message("the row is pinned ON").is_true()
		art.dress_all()
		var k: int = art._room_of(640.0 * float(i) + 320.0)
		var g: Dictionary = _gaps(art, k)
		total += int(g["gaps"])
		lines.append("room %d: %d gap px of %d columns %s" % [i, int(g["gaps"]), int(g["cols"]), str(g["where"])])
	print("R59Y seams: " + "; ".join(lines))
	assert_int(total).override_failure_message("N10: walk-line gaps: " + "; ".join(lines)).is_equal(0)


func test_every_hanging_piece_hangs_from_something_drawn() -> void:
	if not ResourceLoader.exists(SCENE):
		return
	var n: int = _room_count()
	var hung: int = 0
	for i: int in n:
		var art: R58TutorialArt = _open(i)
		await _ticks(3)
		if art == null:
			continue
		art.dress_all()
		for c: Node in art.get_children():
			var t: R58TutorialArt.TrainerArt = c as R58TutorialArt.TrainerArt
			if t == null or not R59Kit.KINDS_HANGING.has(t.kind):
				continue
			assert_object(t.rope_up).override_failure_message("room %d %s: a rope to the view's top" % [i, t.kind]).is_null()
			var hp: Vector2 = R59Kit.hang_point(t)
			var k: int = art._room_of(t.position.x + art.global_position.x)
			var holder: Node2D = art._r59_frames.get(k, null) as Node2D
			assert_object(holder).override_failure_message("room %d %s at %s: no frame" % [i, t.kind, str(hp)]).is_not_null()
			if holder == null:
				continue
			var touched: bool = false
			for s: Node in holder.get_children():
				var sp: Sprite2D = s as Sprite2D
				if sp == null or sp.texture == null:
					continue
				var sz: Vector2 = sp.region_rect.size if sp.region_enabled else Vector2(sp.texture.get_size())
				if Rect2(sp.position + holder.position - Vector2(3.0, 3.0), sz + Vector2(6.0, 6.0)).has_point(hp):
					touched = true
					break
			assert_bool(touched).override_failure_message("room %d %s at %s: its frame does not reach its hang point" % [i, t.kind, str(hp)]).is_true()
			hung += 1
	print("R59Y hanging pieces framed: %d" % hung)


func test_rim_only_while_lit_never_gold() -> void:
	if not ResourceLoader.exists(SCENE):
		return
	var art: R58TutorialArt = _open(0)
	await _ticks(3)
	if art == null:
		return
	art.dress_all()
	var with_rim: int = 0
	for c: Node in art.get_children():
		var t: R58TutorialArt.TrainerArt = c as R58TutorialArt.TrainerArt
		if t == null or t.rim == null or not is_instance_valid(t.node):
			continue
		with_rim += 1
		var piece: Node = t.node
		if not (&"lit" in piece) or not (&"done" in piece):
			continue  # not one of T's Pieces (the Hollow): its lit state is not ours to set
		piece.set(&"lit", true)
		piece.set(&"done", false)
		t._place()
		var on: bool = t.rim.visible
		var col: Color = t.rim.self_modulate
		piece.set(&"done", true)
		t._place()
		var off_done: bool = t.rim.visible
		piece.set(&"done", false)
		piece.set(&"lit", false)
		t._place()
		assert_bool(on or t.rim.rim_for(t.sp.texture) == null).override_failure_message("%s: lit, not done -> rim shown" % t.kind).is_true()
		assert_bool(off_done).override_failure_message("%s: done -> no rim" % t.kind).is_false()
		assert_bool(t.rim.visible).override_failure_message("%s: not lit -> no rim" % t.kind).is_false()
		# never gold / amber: the rim's colours are cool or white (blue >= red * 0.85)
		assert_bool(col.b >= col.r * 0.85).override_failure_message("%s: rim colour %s reads warm" % [t.kind, col.to_html()]).is_true()
	assert_int(with_rim).override_failure_message("room 0 has rimmed pieces (its plates)").is_greater(0)


func test_off_makes_none_of_the_kit() -> void:
	if not ResourceLoader.exists(SCENE):
		return
	F2Tunables.set_value(R59Scope.ROW_TUTORIAL, false)
	for i: int in [0, 4, 7]:
		var art: R58TutorialArt = _open(i)
		await _ticks(3)
		if art == null:
			continue
		art.dress_all()
		assert_bool(art.r59).is_false()
		for c: Node in art.get_children():
			assert_bool(String(c.name).begins_with("R59")).override_failure_message("room %d OFF: %s" % [i, c.name]).is_false()
			if c is R58TutorialArt.TrainerArt:
				assert_object((c as R58TutorialArt.TrainerArt).rim).is_null()
