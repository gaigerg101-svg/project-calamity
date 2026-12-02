extends Node
## Run 19 lane C: the worst frames, cold (nothing preloaded) or warm (the title's Preloader ran first):
##   python tools/godot_slot.py --timeout 300 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r19/hitch.tscn -- --mode=cold|warm
## Loads the finale at the Fall (checkpoint 3), plays 600 frames with Desire's health dropping through the Fall's stages (the bands, the dawn,
## the sky), then the freeze (the true form), timing every frame (wall clock between frames). Prints "R19C hitch" lines: the 5 worst frames
## with what was happening.

const FINALE: String = "res://rooms/finale/finale.tscn"
var mode: String = "cold"
var _last: int = 0
var worst: Array = []
var label: String = ""


func _ready() -> void:
	Loadout.persist = false
	Loadout.save_path = ""
	F2Tunables.persist = false
	SkillNodes.persist = false
	Beats.persist = false
	HeroHud.card_seen = true
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--mode="):
			mode = a.substr(7)
	await get_tree().process_frame
	F2Tunables.set_value(CheatsPage.GOD, true)
	if mode == "warm" or mode == "parts":
		var p: Preloader = Preloader.attach(self)
		while p != null and not p.done:
			await get_tree().process_frame
	label = "load"
	_last = Time.get_ticks_usec()
	FinaleRoom.start_checkpoint = 3
	FinaleRoom.skip_beats = true
	var t0: int = Time.get_ticks_usec()
	var room: FinaleRoom = (load(FINALE) as PackedScene).instantiate() as FinaleRoom
	room.name = "World"
	get_tree().root.add_child(room)
	get_tree().current_scene = room
	print("R19C hitch %s: room load+build %.1f ms" % [mode, float(Time.get_ticks_usec() - t0) / 1000.0])
	_last = Time.get_ticks_usec()
	label = "fall"
	for k: int in 6:
		room.desire.health.hp = maxi(1, int(float(room.desire.health.max_hp) * (1.0 - 0.18 * float(k))))
		label = "fall hp %d%%" % int(100.0 - 18.0 * float(k))
		for i: int in 100:
			await get_tree().process_frame
	label = "freeze (true form)"
	if mode == "parts":
		var t1: int = Time.get_ticks_usec()
		room.call(&"_ride_place")
		print("R19C hitch parts: _ride_place %.1f ms" % (float(Time.get_ticks_usec() - t1) / 1000.0))
		t1 = Time.get_ticks_usec()
		room.desire.visual.play(&"true_impact")
		print("R19C hitch parts: play true_impact %.1f ms" % (float(Time.get_ticks_usec() - t1) / 1000.0))
		t1 = Time.get_ticks_usec()
		Beats.play(&"finale_freeze", {})
		print("R19C hitch parts: Beats.play finale_freeze %.1f ms" % (float(Time.get_ticks_usec() - t1) / 1000.0))
	var tf: int = Time.get_ticks_usec()
	room.call(&"_begin_freeze")
	print("R19C hitch %s: _begin_freeze call itself %.1f ms" % [mode, float(Time.get_ticks_usec() - tf) / 1000.0])
	for i: int in 120:
		await get_tree().process_frame
	worst.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) > float(b[0]))
	for w: Array in worst.slice(0, 6):
		print("R19C hitch %s: %.1f ms  %s" % [mode, float(w[0]), String(w[1])])
	get_tree().quit(0)


var _f: int = 0


func _process(_delta: float) -> void:
	var now: int = Time.get_ticks_usec()
	_f += 1
	if _last > 0 and label != "":
		var ms: float = float(now - _last) / 1000.0
		worst.append([ms, "%s (frame %d, process %.1f ms, physics %.1f ms)" % [label, _f, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0]])
	_last = now
