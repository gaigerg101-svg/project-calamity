extends Node
## Run 52 W: what each JoinInk.warm request costs the main thread (a threaded load request must not stall the frame it is made in).
##   python tools/godot_slot.py --timeout 120 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r52w/warm_cost.tscn

const PATHS: Array[String] = ["res://rooms/forest/deep.tscn", "res://rooms/boss/forest_boss.tscn", "res://rooms/forest/join_hall.tscn", "res://rooms/snow/trail.tscn", "res://rooms/snow/falls.tscn",
	"res://rooms/snow/ridge.tscn", "res://rooms/snow/mountain.tscn", "res://rooms/snow/boss49/arena49.tscn", "res://rooms/wasteland/place44.tscn"]


func _ready() -> void:
	F2Tunables.persist = false  # this probe flips R52 FOREST ROOMS: it must never write the user dir's f2_tunables.cfg (it did: the Run 52 'leak' the rules test found)
	Loadout.persist = false
	await get_tree().process_frame
	await get_tree().process_frame
	print("WARMCOST mem before: static %.0f MB, texture %.0f MB" % [float(Performance.get_monitor(Performance.MEMORY_STATIC)) / 1048576.0, float(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)) / 1048576.0])
	JoinInk.warm("res://rooms/snow/boss49/arena49.tscn")
	await get_tree().create_timer(4.0).timeout
	JoinInk.collect()
	print("WARMCOST mem after the den's sheets (4 s, collected): static %.0f MB, texture %.0f MB, kept %d" % [float(Performance.get_monitor(Performance.MEMORY_STATIC)) / 1048576.0, float(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)) / 1048576.0, JoinInk._kept.size()])
	JoinInk.forget()
	for p: String in PATHS:
		var t0: int = Time.get_ticks_usec()
		var d: Array[String] = JoinInk.deps(p)
		var t1: int = Time.get_ticks_usec()
		JoinInk.warm(p)
		var t2: int = Time.get_ticks_usec()
		print("WARMCOST %s deps %d (%.1f ms to list) warm %.1f ms" % [p.get_file(), d.size(), float(t1 - t0) / 1000.0, float(t2 - t1) / 1000.0])
		await get_tree().process_frame
	await get_tree().create_timer(3.0).timeout
	var t3: int = Time.get_ticks_usec()
	JoinInk.collect()
	print("WARMCOST collect %.1f ms, kept %d" % [float(Time.get_ticks_usec() - t3) / 1000.0, JoinInk._kept.size()])
	# the Hall's pictures: one step a call, rows OFF then ON (J-08), every call timed
	for on: bool in [false, true]:
		F2Tunables.register_r52()
		F2Tunables.set_value(F2Tunables.R52_FOREST_ROOMS, on)
		Chain._shafts_warmed.clear()
		Chain._shafts_async = false
		SkyShaft._tex_cache.clear()
		var worst: float = 0.0
		var n: int = 0
		var line: String = ""
		while n < 60:
			var t4: int = Time.get_ticks_usec()
			var more: bool = Chain.warm_finale_step()
			var ms: float = float(Time.get_ticks_usec() - t4) / 1000.0
			worst = maxf(worst, ms)
			line += "%.0f " % ms
			n += 1
			if not more:
				break
			for k: int in 4:
				await get_tree().physics_frame
		print("WARMCOST finale steps row %s: %d calls, worst %.1f ms: %s" % [on, n, worst, line])
	get_tree().quit()
