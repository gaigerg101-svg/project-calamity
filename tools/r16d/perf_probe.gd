extends Node
## Run 16 lane D: the frame time in the finale's three spaces with the rain, the glow and the arena layers on (F2 DESIRE > ARENA BLOCKOUT on).
## Vsync is turned off for the measurement, so a frame takes as long as it really costs; 400 frames a space after a 150-tick warm-up. Windowed:
##   python tools/godot_slot.py --timeout 300 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r16d/perf_probe.tscn
## Writes proofs/r16/d/perf/perf.json: per space the average, the 95th percentile and the worst frame (ms), and the frames a second that gives.
## This machine runs four builders and GG's editor at once: the numbers are a floor, not a clean bench.

const OUT: String = "res://proofs/r16/d/perf/"
const SPACES: Array[Array] = [["hall", 1], ["cloister", 2], ["fall", 3]]


func _ready() -> void:
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	HeroHud.card_seen = true
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var out: Array = []
	for mode: String in ["all_on", "blockout_off"]:  # session 4: the cap off (see _measure), and a still of him in each space with the arena layers on and off
		for sp: Array in SPACES:
			out.append(await _measure(String(sp[0]), int(sp[1]), mode))
	var f: FileAccess = FileAccess.open(ProjectSettings.globalize_path(OUT + "perf.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(out, " "))
	f.close()
	get_tree().quit(0)


func _measure(space: String, cp: int, mode: String) -> Dictionary:
	for c: Node in get_children():
		remove_child(c)
		c.queue_free()
	for i: int in 3:
		await get_tree().physics_frame
	Beats.reset_for_test()
	ArenaStack.register_f2()
	F2Tunables.set_value(ArenaStack.ROW, mode == "all_on")
	FallRain.register_f2()
	F2Tunables.set_value(FallRain.ROW, true)
	FinaleRoom.start_checkpoint = cp
	FinaleRoom.skip_beats = true
	var room: Node = (load("res://rooms/finale/finale.tscn") as PackedScene).instantiate()
	room.name = "World"
	add_child(room)
	for i2: int in 150:
		await get_tree().physics_frame
	# session 4: session 3's numbers were capped at 60 because every room's menu applies GG's settings when it loads, and VSYNC is ON in them:
	# the cap is taken off again here, after the room is up
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	for i4: int in 30:
		await get_tree().process_frame
	var times: PackedFloat32Array = PackedFloat32Array()
	var last: int = Time.get_ticks_usec()
	var t_begin: int = last
	for i3: int in 400:
		await get_tree().process_frame
		var now: int = Time.get_ticks_usec()
		times.append(float(now - last) / 1000.0)
		last = now
	var total_ms: float = float(last - t_begin) / 1000.0
	var sorted: Array = Array(times)
	sorted.sort()
	var sum: float = 0.0
	for v: float in times:
		sum += v
	var hero: Hero = room.get("hero") as Hero
	var e: EyeTrail = EyeTrail.of(hero)
	var sky: FallSky = room.get("sky") as FallSky
	var r: Dictionary = {"space": space, "mode": mode, "frames": times.size(), "avg_ms": snappedf(sum / float(times.size()), 0.01),
		"p95_ms": snappedf(float(sorted[int(float(sorted.size()) * 0.95)]), 0.01), "worst_ms": snappedf(float(sorted[-1]), 0.01),
		"fps_uncapped": snappedf(1000.0 * float(times.size()) / total_ms, 0.1),
		"process_ms": snappedf(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, 0.01),
		"physics_ms": snappedf(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, 0.01),
		"draw_calls": int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		"eye_trail_usec": e.step_usec if e != null else -1, "rain_drops_drawn": sky.rainfx.drawn if sky != null else -1,
		"rain_step_usec": sky.rainfx.step_usec if sky != null else -1, "rain_draw_usec": sky.rainfx.draw_usec if sky != null else -1,
		"glow_on": PostGrade.glow_on(), "blockout_on": F2Tunables.get_b(ArenaStack.ROW, false)}
	r["vsync_mode"] = int(DisplayServer.window_get_vsync_mode())
	r["headroom_x"] = snappedf(16.667 / maxf(float(r["avg_ms"]), 0.01), 0.1)
	if hero != null:
		await RenderingServer.frame_post_draw
		var img: Image = get_viewport().get_texture().get_image()
		if img.get_format() != Image.FORMAT_RGBA8 and img.get_format() != Image.FORMAT_RGB8:
			var fixed: Image = Image.create(img.get_width(), img.get_height(), false, Image.FORMAT_RGBA8)
			for y: int in img.get_height():
				for x: int in img.get_width():
					var c: Color = img.get_pixel(x, y).linear_to_srgb()
					c.a = 1.0
					fixed.set_pixel(x, y, c)
			img = fixed
		var file: String = "readable_%s_%s.png" % [space, "on" if mode == "all_on" else "off"]
		img.save_png(ProjectSettings.globalize_path(OUT + file))
		var at: Vector2 = hero.get_global_transform_with_canvas().origin
		r["still"] = file
		r["hero_x"] = at.x
		r["hero_y"] = at.y
		r["eye_len"] = e.length_px if e != null else -1.0
	print("[r16d-perf] %s" % r)
	FinaleRoom.start_checkpoint = 1
	FinaleRoom.skip_beats = false
	return r
