extends SceneTree
## Run 51 R: what one clip lookup costs (Q's frame-time table: 80-125 ms frames with R51 TRANSITIONS ON). Run headless:
##   python tools/godot_slot.py --timeout 120 -- --headless --path . -s res://tools/r51r/bench_clip.gd


func _time(label: String, n: int, f: Callable) -> void:
	var t0: int = Time.get_ticks_usec()
	for i: int in n:
		f.call()
	print("BENCH %s: %.1f us a call" % [label, float(Time.get_ticks_usec() - t0) / float(n)])


func _init() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.register_r49()
	F2Tunables.register_r50()
	F2Tunables.register_r51()
	F2Tunables.set_value(F2Tunables.R50_FRAMES, true)
	F2Tunables.set_value(F2Tunables.R50_NEW_ATTACKS, true)
	for on: bool in [false, true]:
		F2Tunables.set_value(F2Tunables.R51_TRANSITIONS, on)
		RimefangClips.clear_cache()
		RimefangClips.clip(&"roar")
		RimefangClips.clip(&"n_tail")
		var look: R46Look = R46Look.new()
		look.r51_tempo = 2
		_time("row %s clip(roar)" % on, 300, func() -> void: RimefangClips.clip(&"roar"))
		_time("row %s clip(n_tail)" % on, 300, func() -> void: RimefangClips.clip(&"n_tail"))
		_time("row %s _dir_for(roar)" % on, 300, func() -> void: RimefangClips._dir_for("roar"))
		_time("row %s a_clip(roar) t2" % on, 300, func() -> void: look.a_clip("roar"))
		_time("row %s resolve(roar,2,idle)" % on, 300, func() -> void: RimefangClips.resolve("roar", 2, "idle"))
		_time("row %s pick(roar,tell)" % on, 300, func() -> void: look.pick("roar", &"tell", 0.5))
	F2Tunables.end_test()
	quit()
