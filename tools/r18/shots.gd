extends Node
## Run 18 lane C: stills for the lane's own looking (640x360, one windowed run per set):
##   python tools/godot_slot.py --timeout 300 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r18/shots.tscn -- --shot=<storm|joins|ground|opening|landing> --out=<abs dir>
##   storm    the Hall before and after the storm floods in (fin_storm_in): stills every 6 ticks, the lightning frames among them
##   joins    the camera crossing every join in docs/design/WORLD_JOINS.md: a still every 8 px of travel across each
##   ground   the Bottom at dawn where he lands
##   opening  the opening fall's sky at three depths; landing: the landing room
## Never writes GG's user:// (godot_slot gives the run its own).

const FINALE: String = "res://rooms/finale/finale.tscn"

var shot: String = "storm"
var out_dir: String = ""


func _ready() -> void:
	Loadout.persist = false
	Loadout.save_path = ""
	F2Tunables.persist = false
	SkillNodes.persist = false
	Beats.persist = false
	HeroHud.card_seen = true
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			shot = a.substr(7)
		elif a.begins_with("--out="):
			out_dir = a.substr(6)
	if out_dir == "":
		out_dir = ProjectSettings.globalize_path("res://proofs/r18/c/_shots")
	DirAccess.make_dir_recursive_absolute(out_dir)
	await get_tree().process_frame
	match shot:
		"storm":
			await _storm()
		"joins":
			await _joins()
		"ground":
			await _ground()
		"opening":
			await _scene("res://rooms/finale/opening.tscn", "opening", [30, 200, 400])
		"landing":
			await _scene("res://rooms/showcase/landing.tscn", "landing", [30, 60])
		"title":
			await _scene("res://rooms/showcase/title.tscn", "title", [60, 200, 400])
	get_tree().quit(0)


func _phys(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _grab(name_: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	img.linear_to_srgb()
	img.convert(Image.FORMAT_RGB8)
	img.save_png(out_dir.path_join(name_ + ".png"))


func _load(cp: int) -> FinaleRoom:
	ArenaStack.register_f2()
	FinaleRoom.start_checkpoint = cp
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
	room.get_parent().remove_child(room)
	room.queue_free()
	await _phys(6)


func _storm() -> void:
	var room: FinaleRoom = await _load(1)
	room.desire.process_mode = Node.PROCESS_MODE_DISABLED
	room.hero.global_position = Vector2(700.0, FinaleRoom.FLOOR_Y)
	room.desire.global_position = Vector2(900.0, FinaleRoom.FLOOR_Y - 110.0)
	await _phys(40)
	await _grab("storm_00_before")
	WorldTouches.storm_in(room)
	for i: int in 16:
		await _phys(3)
		await _grab("storm_%02d" % (i + 1))
	await _phys(120)
	await _grab("storm_steady")
	await _close(room)


## The camera crossing each join (WORLD_JOINS.md), free pans in whole px.
func _joins() -> void:
	var room: FinaleRoom = await _load(2)
	room.desire.process_mode = Node.PROCESS_MODE_DISABLED
	room.desire.visible = false
	var legs: Array = [
		["j1_hall_cloister", Vector2i(860, 180), Vector2i(1460, 300)],
		["j2_lip_deck", Vector2i(1300, 300), Vector2i(1660, 300)],
		["j3_deck_edge", Vector2i(2500, 300), Vector2i(2860, 300)],
		["j4_edge_fall", Vector2i(2720, 300), Vector2i(2960, 1140)],
		["j5_sky", Vector2i(1500, 120), Vector2i(2700, 120)],
	]
	# the room's own C3 tilt keeps both far skies on the screen while the view leaves the Cloister (FinaleRoom: free_far); a bare
	# camera pan has to ask for it too, or the Fall's far plate shows its top edge mid-tilt
	room.arena_ledge.free_far = true
	room.arena_fall.free_far = true
	for leg: Array in legs:
		var a: Vector2i = leg[1]
		var b: Vector2i = leg[2]
		for i: int in 6:
			var p: Vector2i = Vector2i(roundi(lerpf(float(a.x), float(b.x), float(i) / 5.0)), roundi(lerpf(float(a.y), float(b.y), float(i) / 5.0)))
			room.cam.beat_pan(p, 0, true)
			await _phys(3)
			await _grab("%s_%d" % [leg[0], i])
	await _close(room)


func _ground() -> void:
	var room: FinaleRoom = await _load(3)
	room.desire.process_mode = Node.PROCESS_MODE_DISABLED
	if room.has_method(&"_land"):
		room.call(&"_land")
	elif room.has_method(&"_build_ground"):
		room.call(&"_build_ground")
	await _phys(60)
	room.cam.beat_pan(Vector2i(3200, 1200), 0, true)
	await _phys(4)
	await _grab("ground_00")
	await _close(room)


func _scene(path: String, name_: String, at: Array) -> void:
	var r: Node = (load(path) as PackedScene).instantiate()
	r.name = "World"
	get_tree().root.add_child(r)
	get_tree().current_scene = r
	var t: int = 0
	for f: Variant in at:
		await _phys(int(f) - t)
		t = int(f)
		await _grab("%s_%03d" % [name_, t])
	r.get_parent().remove_child(r)
	r.queue_free()
	await _phys(4)
