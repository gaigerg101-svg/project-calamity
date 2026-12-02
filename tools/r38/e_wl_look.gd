extends Node
## Run 41 lane E (item 4): stills of the Wasteland kinds' new moves at 1x on a lit floor, windowed. The Trooper's Rise Stab: a fake blowing column (a vent double with the heat drawn as plain amber strokes),
## the hero on a ledge 120 px up, stills at the tell's ticks 2 / 20 / 38, the rise (every 12 ticks) and the fall.
##   python tools/godot_slot.py --timeout 120 -- --path . res://tools/r38/e_wl_look.tscn -- --out=proofs/r41/e/wl_look

class FakeVent extends Node2D:
	var column: Rect2 = Rect2(-24.0, -300.0, 48.0, 300.0)

	func _ready() -> void:
		add_to_group(&"hot_vent")
		z_index = -8

	func state() -> int:
		return 2

	func _draw() -> void:
		for s: int in 5:
			var bx: int = -20 + s * 10
			for k: int in 200:
				if (k + s * 7 + int(Engine.get_physics_frames() / 2)) % 40 < 14:
					draw_rect(Rect2(float(bx + int(roundf(sin(float(k) / 7.0) * 2.0))), float(-k), 1.0, 1.0), Color("a58983"))

	func _physics_process(_d: float) -> void:
		queue_redraw()


func _ready() -> void:
	var out: String = "proofs/r41/e/wl_look"
	var what: String = "trooper"
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--what="):
			what = a.substr(7)
	await get_tree().process_frame
	HeroHud.card_seen = true
	HeroHud.enabled = false
	GameState.reset()
	F2Tunables.clear_for_test()
	F2Tunables.set_value(&"hero_body_new", true)
	var floor_y: float = MoveKit.FLOOR_Y
	if what == "grenadier":
		await _grenadier(out)
		return
	if what == "mule":
		await _mule(out)
		return
	var hero: Hero = MoveKit.arena(get_tree(), Vector2(60.0, floor_y - 120.0), "crisp", false)
	hero.invulnerable = true
	var world: Node2D = hero.get_parent() as Node2D
	MoveKit.box(world, Rect2(0.0, floor_y - 120.0, 160.0, 16.0))
	var vent: FakeVent = FakeVent.new()
	vent.position = Vector2(0.0, floor_y)
	world.add_child(vent)
	var t: WlTrooper = (load("res://game/enemies/wasteland/trooper.tscn") as PackedScene).instantiate() as WlTrooper
	t.position = Vector2(-70.0, floor_y)
	world.add_child(t)
	var cam: Camera2D = Camera2D.new()
	cam.position = Vector2(30.0, floor_y - 110.0)
	world.add_child(cam)
	cam.make_current()
	var dir_abs: String = ProjectSettings.globalize_path("res://" + out)
	DirAccess.make_dir_recursive_absolute(dir_abs)
	var n: int = 0
	var f: int = 0
	var rise_t: int = 0
	var last_shot: int = -99
	while f < 60 * 14 and n < 14:
		await get_tree().physics_frame
		f += 1
		var want: bool = false
		if t.state == &"tell" and t.atk_id == &"rise_stab":
			if t.state_f in [2, 20, 38]:
				want = true
		elif t.state == &"attack" and t.atk_id == &"rise_stab":
			rise_t += 1
			if rise_t % 14 == 6:
				want = true
		if want and f - last_shot > 3:
			last_shot = f
			await RenderingServer.frame_post_draw
			var img: Image = ColliderDump.to_srgb8(get_viewport().get_texture().get_image())
			img.get_region(Rect2i(120, 40, 400, 300)).save_png(dir_abs.path_join("rise_%02d_%s_%d.png" % [n, String(t.state), t.state_f]))
			n += 1
	print("R41E WLLOOK stills=%d rises=%d" % [n, t.rises])
	get_tree().quit(0)


## The Grenadier's HEAT LOB: stills of the tell (ticks 3, 16, 30) and of the gout in flight with its ring (every 10 ticks).
func _grenadier(out: String) -> void:
	var floor_y: float = MoveKit.FLOOR_Y
	var hero: Hero = MoveKit.arena(get_tree(), Vector2(60.0, floor_y), "crisp", false)
	hero.invulnerable = true
	var world: Node2D = hero.get_parent() as Node2D
	var vent: FakeVent = FakeVent.new()
	vent.position = Vector2(-30.0, floor_y)
	world.add_child(vent)
	var g: WlGrenadier = (load("res://game/enemies/wasteland/grenadier.tscn") as PackedScene).instantiate() as WlGrenadier
	g.position = Vector2(-120.0, floor_y)
	world.add_child(g)
	var cam: Camera2D = Camera2D.new()
	cam.position = Vector2(40.0, floor_y - 60.0)
	world.add_child(cam)
	cam.make_current()
	var dir_abs: String = ProjectSettings.globalize_path("res://" + out)
	DirAccess.make_dir_recursive_absolute(dir_abs)
	var n: int = 0
	var f: int = 0
	var flight: int = 0
	var last_shot: int = -99
	while f < 60 * 14 and n < 12:
		await get_tree().physics_frame
		f += 1
		var want: bool = false
		var tag: String = ""
		if g.state == &"tell" and g.atk_id == &"heat_lob" and g.state_f in [3, 16, 30]:
			want = true
			tag = "tell_%d" % g.state_f
		for nd: Node in get_tree().get_nodes_in_group(&"enemy_shots"):
			if nd is HeatLob:
				flight += 1
				if flight % 10 == 4:
					want = true
					tag = "flight_%d" % flight
		if want and f - last_shot > 2:
			last_shot = f
			await RenderingServer.frame_post_draw
			var img: Image = ColliderDump.to_srgb8(get_viewport().get_texture().get_image())
			img.get_region(Rect2i(120, 60, 400, 260)).save_png(dir_abs.path_join("lob_%02d_%s.png" % [n, tag]))
			n += 1
	print("R41E WLLOOK grenadier stills=%d lobs=%d" % [n, g.globs_spat])
	get_tree().quit(0)


## The Mule's SLAM VENT: stills of the rear with the cracks running (ticks 3, 14, 26), the slam and the vent standing after it.
func _mule(out: String) -> void:
	var floor_y: float = MoveKit.FLOOR_Y
	WlMule.vent_script_path = "res://tools/r38/e_wl_vent_stub.gd"
	var hero: Hero = MoveKit.arena(get_tree(), Vector2(70.0, floor_y), "crisp", false)
	hero.invulnerable = true
	var world: Node2D = hero.get_parent() as Node2D
	var m: WlMule = (load("res://game/enemies/wasteland/mule.tscn") as PackedScene).instantiate() as WlMule
	m.position = Vector2(0.0, floor_y)
	m.facing = 1
	world.add_child(m)
	var cam: Camera2D = Camera2D.new()
	cam.position = Vector2(40.0, floor_y - 70.0)
	world.add_child(cam)
	cam.make_current()
	var dir_abs: String = ProjectSettings.globalize_path("res://" + out)
	DirAccess.make_dir_recursive_absolute(dir_abs)
	var n: int = 0
	var f: int = 0
	var after: int = 0
	var last_shot: int = -99
	while f < 60 * 12 and n < 9:
		await get_tree().physics_frame
		f += 1
		var want: bool = false
		var tag: String = ""
		if m.state == &"tell" and m.atk_id == &"slam" and m.state_f in [3, 14, 26]:
			want = true
			tag = "tell_%d" % m.state_f
		elif m.state == &"attack" and m.atk_id == &"slam" and m.state_f in [4]:
			want = true
			tag = "slam_%d" % m.state_f
		elif m.state == &"recover" and m.atk_id == &"slam":
			after += 1
			if after in [10, 40, 80]:
				want = true
				tag = "after_%d" % after
		if want and f - last_shot > 2:
			last_shot = f
			await RenderingServer.frame_post_draw
			var img: Image = ColliderDump.to_srgb8(get_viewport().get_texture().get_image())
			img.get_region(Rect2i(120, 40, 400, 300)).save_png(dir_abs.path_join("mule_%02d_%s.png" % [n, tag]))
			n += 1
	print("R41E WLLOOK mule stills=%d slams=%d" % [n, m.slams])
	get_tree().quit(0)
