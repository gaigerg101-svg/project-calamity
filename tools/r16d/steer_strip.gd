extends Node
## Run 16 lane D: the eye trail while he steers left and right in the finale's FALL (lane E's steer sheet showed a white bar along his torso,
## taken before the trail went behind his body). Every 2nd tick for 60 ticks: right, left, right, a dive. Windowed:
##   python tools/godot_slot.py --timeout 300 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r16d/steer_strip.tscn
## Writes proofs/r16/d/steer/raw/<n>.png and index.json (tools/r16d/eye_sheet.py --dir proofs/r16/d/steer builds the 3x sheet).
## Per frame it records how many trail pixels are in front of his body: only the 4 of his lit eye may be.

const OUT: String = "res://proofs/r16/d/steer/raw/"

var _index: Array = []


func _ready() -> void:
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	HeroHud.card_seen = true
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	Beats.reset_for_test()
	FinaleRoom.start_checkpoint = 3
	FinaleRoom.skip_beats = true
	var room: Node = (load("res://rooms/finale/finale.tscn") as PackedScene).instantiate()
	room.name = "World"
	add_child(room)
	for i: int in 140:
		await get_tree().physics_frame
	var hero: Hero = room.get("hero") as Hero
	var worst_front: int = 0
	for t: int in range(0, 64):
		var act: String = "right" if t < 14 else ("left" if t < 30 else ("right_2" if t < 44 else "dive"))
		Input.action_release(&"move_left")
		Input.action_release(&"move_right")
		Input.action_release(&"move_down")
		if act.begins_with("right"):
			Input.action_press(&"move_right")
		elif act == "left":
			Input.action_press(&"move_left")
		else:
			Input.action_press(&"move_down")
		await get_tree().physics_frame
		var e: EyeTrail = EyeTrail.of(hero)
		if e != null:
			worst_front = maxi(worst_front, e.front_px)
		if t % 2 == 0:
			await _save(hero, e, act, t)
	for a: StringName in [&"move_left", &"move_right", &"move_down"]:
		Input.action_release(a)
	var f: FileAccess = FileAccess.open(ProjectSettings.globalize_path(OUT + "index.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(_index, " "))
	f.close()
	print("[r16d-steer] %d frames; the most trail pixels in front of his body in any tick: %d (his lit eye is 4)" % [_index.size(), worst_front])
	FinaleRoom.start_checkpoint = 1
	FinaleRoom.skip_beats = false
	get_tree().quit(0)


func _to_srgb(src: Image) -> Image:
	var out: Image = Image.create(src.get_width(), src.get_height(), false, Image.FORMAT_RGBA8)
	for y: int in src.get_height():
		for x: int in src.get_width():
			var c: Color = src.get_pixel(x, y).linear_to_srgb()
			c.a = 1.0
			out.set_pixel(x, y, c)
	return out


func _save(hero: Hero, e: EyeTrail, act: String, t: int) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	if img.get_format() != Image.FORMAT_RGBA8 and img.get_format() != Image.FORMAT_RGB8:
		img = _to_srgb(img)
	var file: String = "steer_%02d.png" % t
	img.save_png(ProjectSettings.globalize_path(OUT + file))
	var at: Vector2 = hero.get_global_transform_with_canvas().origin
	_index.append({"file": file, "room": "steer", "act": act, "x": at.x, "y": at.y, "len": e.length_px if e != null else -1.0,
		"front_px": e.front_px if e != null else -1, "behind_px": e.behind_px if e != null else -1, "curve_px": e.curve_px() if e != null else -1.0,
		"anim": String(hero.visual.sprite.animation) if hero.visual.sprite != null else "", "vx": hero.velocity.x, "vy": hero.velocity.y})
