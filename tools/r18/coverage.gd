extends Node
## Run 18 lane C: the coverage pass of the art checks (tools/r18/art_checks.py coverage). For every space (the Hall, the Cloister, the Fall) at
## every stage, the view is put at camera positions sampled along the play path and the cutscene paths (C2 through the hole, C3 down the
## cliff), with a MAGENTA clear colour: any magenta in a still is a hole in the backdrop. At each still it also lists every painted layer
## whose own edge (a border row or column of the PNG with opaque pixels) is inside the view: a picture ending in the middle of the screen.
## With the fighters placed in view it renders three stills (all, fighters hidden, the hero alone) so art_checks can measure the contrast
## of each fighter against what is behind it (mask_hero_*, mask_desire_*, bg_*).
##   python tools/godot_slot.py --timeout 540 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r18/coverage.tscn -- --out=<abs dir> [--quick]
## Never writes GG's user:// (godot_slot gives the run its own).

const FINALE: String = "res://rooms/finale/finale.tscn"
const MAGENTA: Color = Color(1.0, 0.0, 1.0)

var out_dir: String = ""
var quick: bool = false
var only: String = ""
var meta: Dictionary = {"stills": [], "edges_in_view": []}


func _ready() -> void:
	Loadout.persist = false
	Loadout.save_path = ""
	F2Tunables.persist = false
	SkillNodes.persist = false
	Beats.persist = false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.substr(6)
		elif a == "--quick":
			quick = true
		elif a.begins_with("--only="):
			only = a.substr(7)  # Run 19 C: one space only (chamber, ledge, fall) for a quick look
	if out_dir == "":
		out_dir = ProjectSettings.globalize_path("res://proofs/r18/art_checks/coverage")
	DirAccess.make_dir_recursive_absolute(out_dir)
	HeroHud.card_seen = true
	HeroHud.enabled = false
	RenderingServer.set_default_clear_color(MAGENTA)
	await get_tree().process_frame
	if only == "" or only == "chamber":
		await _space(&"chamber", 1)
	if only == "" or only == "ledge":
		await _space(&"ledge", 2)
	if only == "" or only == "fall":
		await _space(&"fall", 3)
	if only == "":
		await _paths()
	var f: FileAccess = FileAccess.open(out_dir.path_join("coverage.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(meta, " "))
	f.close()
	print("COVER done: %d stills, %d layer edges in view" % [meta["stills"].size(), meta["edges_in_view"].size()])
	get_tree().quit(0)


func _phys(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _grab(name_: String) -> Image:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	img.linear_to_srgb()
	img.convert(Image.FORMAT_RGB8)
	img.save_png(out_dir.path_join(name_ + ".png"))
	return img


func _load(checkpoint: int) -> FinaleRoom:
	ArenaStack.register_f2()
	FinaleRoom.start_checkpoint = checkpoint
	FinaleRoom.skip_beats = true
	GameState.door_arrival = &""
	var room: FinaleRoom = (load(FINALE) as PackedScene).instantiate() as FinaleRoom
	room.name = "World"
	get_tree().root.add_child(room)
	get_tree().current_scene = room
	await _phys(30)
	return room


func _close(room: Node) -> void:
	Beats.clear()
	get_tree().paused = false
	room.get_parent().remove_child(room)
	room.queue_free()
	await _phys(6)


func _stack(room: FinaleRoom, space: StringName) -> ArenaStack:
	match space:
		&"chamber":
			return room.arena
		&"ledge":
			return room.arena_ledge
	return room.arena_fall


func _view_rect(space: StringName) -> Rect2:
	match space:
		&"chamber":
			return FinaleRoom.CHAMBER_VIEW
		&"ledge":
			return FinaleRoom.CLOISTER_VIEW
	return FinaleRoom.FALL_VIEW_TURNED  # the fight's view (Run 18 C: it starts at the cliff's plane)


## Camera centres along the play path: a row along the floor and one higher (the fighters' heights), across the whole space.
func _centres(space: StringName) -> Array[Vector2i]:
	var v: Rect2 = _view_rect(space)
	var x0: float = v.position.x + 320.0
	var x1: float = v.end.x - 320.0
	var ys: Array[float] = [v.end.y - 180.0, maxf(v.position.y + 180.0, v.end.y - 180.0 - 120.0)]
	if space == &"fall":
		ys = [v.position.y + 180.0, v.end.y - 180.0]
	elif space == &"ledge":
		ys.append(v.position.y + 180.0)  # Run 18 C: the Cloister's camera rises to the view's top when Desire climbs the tower face
	var n: int = 3 if quick else 5
	var out: Array[Vector2i] = []
	for y: float in ys:
		for i: int in n:
			out.append(Vector2i(roundi(lerpf(x0, x1, float(i) / float(n - 1))), roundi(y)))
	return out


func _space(space: StringName, checkpoint: int) -> void:
	var room: FinaleRoom = await _load(checkpoint)
	var stack: ArenaStack = _stack(room, space)
	room.desire.process_mode = Node.PROCESS_MODE_DISABLED
	for st: int in [0, 1, 2, 3]:
		if st > 0:
			if st < 3:
				Events.boss_stage_changed.emit(room.desire, space, st)
			if stack != null:
				stack.set_stage(st, true)
			await _phys(70)
		var cs: Array[Vector2i] = _centres(space)
		for i: int in cs.size():
			room.cam.beat_pan(cs[i], 0, true)
			await _phys(3)
			var name_: String = "%s_s%d_%02d" % [space, st, i]
			await _grab(name_)
			_edges(stack, cs[i], name_)
			meta["stills"].append(name_)
		# contrast: both fighters in view at the middle of the space, at s0 and s2
		if st in [0, 2]:  # three places across the space (one pose is luck: the lead asked for many)
			for k: int in 3:
				await _contrast(room, space, st, cs[clampi((k + 1) * cs.size() / 4, 0, cs.size() - 1)], "abc"[k])
	await _close(room)


## Three stills at one place: all, the fighters hidden, the hero alone. The tree is paused so the rain does not move between them.
func _contrast(room: FinaleRoom, space: StringName, st: int, c: Vector2i, tag: String = "a") -> void:
	var floor_y: float = FinaleRoom.FLOOR_Y if space == &"chamber" else float(FinaleRoom.LEDGE_Y)
	if space == &"fall":
		floor_y = float(c.y) + 60.0
	var hero_at: Vector2 = Vector2(float(c.x) - 110.0, floor_y)
	var her_at: Vector2 = Vector2(float(c.x) + 90.0, floor_y - 100.0)
	room.hero.global_position = hero_at
	room.hero.velocity = Vector2.ZERO
	room.hero.facing = 1
	room.desire.global_position = her_at
	room.desire.set(&"_fx", her_at.x)
	room.desire.set(&"_fy", her_at.y)
	room.desire.facing = -1
	room.cam.beat_pan(c, 0, true)
	await _phys(20)
	get_tree().paused = true
	var name_: String = "%s_s%d_fighters%s" % [space, st, tag]
	var full: Image = await _grab(name_)
	room.hero.visible = false
	room.desire.visible = false
	var bg: Image = await _grab("bg_" + name_)
	room.hero.visible = true
	var hero_only: Image = await _grab("tmp_hero_" + name_)
	room.desire.visible = true
	get_tree().paused = false
	var tl: Vector2 = Vector2(c) - Vector2(320.0, 180.0)
	_mask(hero_only, bg, "mask_hero_" + name_, Rect2(hero_at - tl - Vector2(40.0, 72.0), Vector2(80.0, 80.0)))
	_mask(full, hero_only, "mask_desire_" + name_, Rect2(her_at - tl - Vector2(90.0, 110.0), Vector2(180.0, 170.0)))
	DirAccess.remove_absolute(out_dir.path_join("tmp_hero_" + name_ + ".png"))


## A fighter's own pixels: where the render with it differs from the render without it, inside a box round it (its key light also
## lights the wall behind it a little: that is not the fighter), by more than a light's touch.
func _mask(a: Image, b: Image, name_: String, box: Rect2) -> void:
	var m: Image = Image.create(a.get_width(), a.get_height(), false, Image.FORMAT_L8)
	for y: int in a.get_height():
		for x: int in a.get_width():
			if not box.has_point(Vector2(float(x), float(y))):
				continue
			var d: Color = a.get_pixel(x, y) - b.get_pixel(x, y)
			if absf(d.r) + absf(d.g) + absf(d.b) > 0.12:
				m.set_pixel(x, y, Color.WHITE)
	m.save_png(out_dir.path_join(name_ + ".png"))


## Every painted layer whose own edge is inside the view, with opaque pixels on that edge.
func _edges(stack: ArenaStack, centre: Vector2i, still: String) -> void:
	if stack == null:
		return
	var view: Rect2 = Rect2(Vector2(centre) - Vector2(320.0, 180.0), Vector2(640.0, 360.0))
	for id: StringName in ArenaStack.LAYERS:
		var l: ArenaStack.Layer = stack.layers.get(id) as ArenaStack.Layer
		if l == null or not l.showing or not l.painted or not l.cur.visible or l.cur.tex == null or l.shared:
			continue
		var img: Image = l.cur.tex.get_image()
		if img == null:
			continue
		if img.is_compressed():
			img.decompress()
		var tl: Vector2 = l.cur.get_global_transform() * Vector2.ZERO
		var r: Rect2 = Rect2(tl, Vector2(img.get_size()))
		var sides: Dictionary = {"left": r.position.x > view.position.x + 0.5, "right": r.end.x < view.end.x - 0.5,
				"top": r.position.y > view.position.y + 0.5, "bottom": r.end.y < view.end.y - 0.5}
		for side: String in sides:
			if not bool(sides[side]):
				continue
			if _border_opaque(img, side, r, view) > 0:
				meta["edges_in_view"].append({"still": still, "layer": String(id), "side": side, "rect": [r.position.x, r.position.y, r.size.x, r.size.y]})


func _border_opaque(img: Image, side: String, r: Rect2, view: Rect2) -> int:
	var n: int = 0
	var w: int = img.get_width()
	var h: int = img.get_height()
	if side == "left" or side == "right":
		var x: int = 0 if side == "left" else w - 1
		for y: int in h:
			var wy: float = r.position.y + float(y)
			if wy >= view.position.y and wy < view.end.y and img.get_pixel(x, y).a > 0.5:
				n += 1
	else:
		var y2: int = 0 if side == "top" else h - 1
		for x2: int in w:
			var wx: float = r.position.x + float(x2)
			if wx >= view.position.x and wx < view.end.x and img.get_pixel(x2, y2).a > 0.5:
				n += 1
	return n


## The cutscene paths: C2 from the Hall through the hole to the Cloister's held wide, C3 from the deck down the cliff into the Fall.
func _paths() -> void:
	var room: FinaleRoom = await _load(2)
	room.desire.process_mode = Node.PROCESS_MODE_DISABLED
	var legs: Array = [[Vector2i(900, 160), Vector2i(1328, 300), "c2"], [Vector2i(2720, 300), Vector2i(2960, 1140), "c3"]]
	# the room's own C3 tilt keeps both far skies on the screen while the view leaves the Cloister (FinaleRoom: free_far); a bare
	# camera pan has to ask for it too, or the Fall's far plate shows its top edge mid-tilt
	room.arena_ledge.free_far = true
	room.arena_fall.free_far = true
	for leg: Array in legs:
		var a: Vector2i = leg[0]
		var b: Vector2i = leg[1]
		var n: int = 4 if quick else 7
		for i: int in n:
			var p: Vector2i = Vector2i(roundi(lerpf(float(a.x), float(b.x), float(i) / float(n - 1))), roundi(lerpf(float(a.y), float(b.y), float(i) / float(n - 1))))
			room.cam.beat_pan(p, 0, true)
			await _phys(3)
			var name_: String = "path_%s_%02d" % [leg[2], i]
			await _grab(name_)
			meta["stills"].append(name_)
	await _close(room)
