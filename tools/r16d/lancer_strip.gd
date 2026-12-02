extends Node
## Run 16 lane D, session 4: the Thrall Lancer in the landing room as a 12 fps strip (every 5th tick). Pass "hit": the hero stands still (the walk
## in, the coil, the lunge, the open recovery). Pass "jump": he jumps late in the coil and the lunge passes under him. Windowed:
##   python tools/godot_slot.py --timeout 300 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r16d/lancer_strip.tscn
## Writes proofs/r16/d/lancer/raw/<pass>_<tick>.png (640x360) and index.json; tools/r16d/lancer_sheet.py builds the sheet.

const OUT: String = "res://proofs/r16/d/lancer/raw/"
const EVERY: int = 5

var _index: Array = []
var _room: Node = null


func _ready() -> void:
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	HeroHud.card_seen = true
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var result: Dictionary = {}
	for pass_name: String in ["hit", "jump"]:
		result[pass_name] = await _pass(pass_name)
	var f: FileAccess = FileAccess.open(ProjectSettings.globalize_path(OUT + "index.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify({"frames": _index, "result": result}, " "))
	f.close()
	print("[r16d-lancer] %s" % result)
	get_tree().quit(0)


func _pass(pass_name: String) -> Dictionary:
	if _room != null:
		remove_child(_room)
		_room.queue_free()
		await get_tree().physics_frame
	Beats.reset_for_test()
	_room = (load("res://rooms/showcase/landing.tscn") as PackedScene).instantiate()
	_room.name = "World"
	add_child(_room)
	for i: int in 30:
		await get_tree().physics_frame
	F2Tunables.set_value(&"r16d_lancer", true)
	_room.set("wave", 1)  # the first Thrall's wave is over: the Lancer walks in
	var hero: Hero = _room.get("hero") as Hero
	var hp0: int = hero.hp
	var l: ThrallLancer = null
	for i2: int in 20:
		await get_tree().physics_frame
		l = _room.get("lancer") as ThrallLancer
		if l != null:
			break
	var out: Dictionary = {"spawned": l != null}
	if l == null:
		return out
	out["spawn_dx"] = l.global_position.x - hero.global_position.x
	var t: int = 0
	var started: int = -1
	var jumped: bool = false
	var tell_ticks: int = 0
	var recover_ticks: int = 0
	while t < 600:
		await get_tree().physics_frame
		t += 1
		if started < 0 and l.hero_dist() <= 118.0:
			started = t
		if l.state == &"tell":
			tell_ticks += 1
			if pass_name == "jump" and not jumped and l.state_f >= 30:
				Input.action_press(&"jump")
				jumped = true
		if l.state == &"recover":
			recover_ticks += 1
		if started >= 0 and (t - started) % EVERY == 0:
			await _save(pass_name, t - started, hero, l)
		if l.lunges >= 1 and l.state in [&"idle", &"move"] and l.cooldown_f < 60:
			break
	Input.action_release(&"jump")
	out["tell_ticks"] = tell_ticks
	out["recover_ticks"] = recover_ticks
	out["lunge_px"] = absf(l.global_position.x - l.lunge_from_x)
	out["hero_hp_lost"] = hp0 - hero.hp
	out["parried"] = l.parried_count
	return out


func _to_srgb(src: Image) -> Image:
	var out: Image = Image.create(src.get_width(), src.get_height(), false, Image.FORMAT_RGBA8)
	for y: int in src.get_height():
		for x: int in src.get_width():
			var c: Color = src.get_pixel(x, y).linear_to_srgb()
			c.a = 1.0
			out.set_pixel(x, y, c)
	return out


func _save(pass_name: String, t: int, hero: Hero, l: ThrallLancer) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	if img.get_format() != Image.FORMAT_RGBA8 and img.get_format() != Image.FORMAT_RGB8:
		img = _to_srgb(img)
	var file: String = "%s_%03d.png" % [pass_name, t]
	img.save_png(ProjectSettings.globalize_path(OUT + file))
	var h: Vector2 = hero.get_global_transform_with_canvas().origin
	var e: Vector2 = l.get_global_transform_with_canvas().origin
	_index.append({"file": file, "pass": pass_name, "tick": t, "hx": h.x, "hy": h.y, "ex": e.x, "ey": e.y, "state": String(l.state), "state_f": l.state_f,
		"clip": String(l.clip), "frame": l._frame_index(), "hero_hp": hero.hp})
