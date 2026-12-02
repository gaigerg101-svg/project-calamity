extends "res://tools/r22/a_live_trials.gd"
## Run 25 lane A (leftover 4; the Run 24 critic: "no picture of the final death or CONTINUE"): on today's build with the room lights.
## 1. A chain-room death (windowed, real blow after 4 s of play): a still every 4 ticks from the death until the room has reopened, every
##    tick's mean luminance (the black ticks: mean < 0.01), DeathFall's black / open ticks and the restart.
## 2. CONTINUE: a checkpoint at the Gallery, the title (a still: CONTINUE on the card), CONTINUE taken, the room it opens and the checkpoint
##    glint beside LV n (the HUD's top-left, stills every 4 ticks, cropped at 2x by tools/r25/a_death_sheet.py).
##   python tools/godot_slot.py --timeout 280 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r25/a_live_death.tscn -- --out=<dir> --room=0


func _fight() -> void:
	if OS.get_cmdline_user_args().has("--only=continue"):
		await _continue()
		return
	Trials.chain = true
	hero.invulnerable = false
	for t: int in 240:
		_bot(t)
		await _phys(1)
	for a: StringName in [&"move_left", &"move_right", &"attack_a", &"jump"]:
		Input.action_release(a)
	hero.hp = 1
	hero._hurt_safe_until = 0
	hero.hurt_iframes = false
	hero.take_hit(5, hero.global_position + Vector2(-20.0, -10.0))
	var black: int = 0
	var first_black: int = -1
	var last_black: int = -1
	for t: int in 150:
		await RenderingServer.frame_post_draw
		var img: Image = get_viewport().get_texture().get_image()
		img.convert(Image.FORMAT_RGBA8)
		img.linear_to_srgb()
		var m: float = _mean_lum(img)
		if m < 0.01:
			black += 1
			if first_black < 0:
				first_black = t
			last_black = t
		if t % 4 == 0:
			img.save_png("%s/death_%03d.png" % [out, t])
		print("R25A DEATH t%d lum %.4f level %d" % [t, m, DeathFall.current.level if DeathFall.current != null else -1])
		await _phys(1)
	print("R25A DEATH black frames %d (first %d, last %d: %.2f s) black_at %d opened_at %d restarts %d" % [black, first_black, last_black, float(maxi(0, last_black - first_black + 1)) / 60.0, DeathFall.black_at_f, DeathFall.opened_at_f, Chain.restarts])
	await _continue()


func _continue() -> void:
	Trials.chain = false
	Trials.active = false
	Chain.active = true
	Chain.save_checkpoint({"step": "room", "room": 1, "room_id": "gallery"})
	Chain.active = false
	print("R25A CONTINUE checkpoint %s" % str(Chain.has_checkpoint()))
	get_tree().change_scene_to_file(Showcase.TITLE_SCENE)
	for k: int in 4:
		await _phys(80)
		await _shot("continue_title_%d" % k)
	Chain.continue_run(get_tree())
	for t: int in 100:
		await _phys(1)
		if t % 4 == 0:
			await _shot("continue_room_%03d" % t)
	print("R25A CONTINUE where %s room %d log %s" % [String(Chain.where), Trials.room_index, str(Chain.log)])


func _mean_lum(img: Image) -> float:
	var s: float = 0.0
	var n: int = 0
	for y: int in range(0, img.get_height(), 4):
		for x: int in range(0, img.get_width(), 4):
			var c: Color = img.get_pixel(x, y)
			s += 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b
			n += 1
	return s / float(maxi(n, 1))
