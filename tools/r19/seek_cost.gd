extends Node
## Run 19 lane C: what a conductor section start costs on the main thread (lane B's shot_perf: 127-162 ms frames at each start).
##   python tools/godot_slot.py --timeout 120 -- --path . --resolution 640x360 --windowed res://tools/r19/seek_cost.tscn
## Times AudioStreamPlayer.play(at) for the MP3 and the conductor's OGG of each finale song at five positions; then the conductor itself
## (Music.play_section through the frame it starts) with the OGG on. Prints "R19C seek" lines.


func _ready() -> void:
	F2Tunables.persist = false
	await get_tree().process_frame
	for s: String in ["mus_finale_desire", "mus_finale_lullaby"]:
		for path: String in ["res://audio/mus/%s.mp3" % s, "res://audio/mus/conductor/%s.ogg" % s]:
			var st: AudioStream = load(path) as AudioStream
			var p: AudioStreamPlayer = AudioStreamPlayer.new()
			p.volume_db = -80.0
			add_child(p)
			p.stream = st
			var worst: int = 0
			var tot: int = 0
			for at: float in [30.0, 95.0, 160.0, 223.1, 229.2]:
				var t0: int = Time.get_ticks_usec()
				p.play(at)
				var dt: int = Time.get_ticks_usec() - t0
				worst = maxi(worst, dt)
				tot += dt
				await get_tree().process_frame
				p.stop()
			print("R19C seek %s: worst %.1f ms, mean %.1f ms" % [path.get_file(), worst / 1000.0, tot / 5000.0])
			p.queue_free()
	# the conductor: frame times around section starts (the OGG path)
	Music.virtual_clock = false
	var worst_f: float = 0.0
	for sec: StringName in [&"p1_early", &"ride", &"choice", &"impact", &"outro", &"p3"]:
		if not Music.has_section(sec):
			continue
		Music.play_section(sec, 0.15)
		var w: float = 0.0
		for i: int in 40:
			var t0: int = Time.get_ticks_usec()
			await get_tree().process_frame
			w = maxf(w, (Time.get_ticks_usec() - t0) / 1000.0)
		print("R19C seek conductor start %s: worst frame %.1f ms" % [sec, w])
		if sec != &"p1_early":
			worst_f = maxf(worst_f, w)
	print("R19C seek conductor: worst frame %.1f ms over the starts after the first (ogg %s)" % [worst_f, F2Tunables.get_b(&"r19c_cond_ogg", true)])
	Music.conductor_stop()
	get_tree().quit(0)
