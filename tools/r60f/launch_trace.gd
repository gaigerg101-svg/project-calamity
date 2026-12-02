extends Node
## Run 60 F (M1): which title-time step freezes the eye intro? Opens the real title (the scene GG's launch opens) and logs every frame's
## wall time with the title's card tick and the Preloader's state (queue, pending, shader warm, room warm, the true form), so a long frame
## is named by the step that ran in it. Writes user://r60f_launch.json (the slot's own user folder) and prints the frames over 50 ms.
##   python tools/godot_slot.py --timeout 90 -- --path . res://tools/r60f/launch_trace.tscn -- --secs=25
## Add --f2.r60_frame=on to read the row ON.

var _secs: float = 25.0
var _rows: Array = []
var _last_us: int = 0
var _start_ms: int = 0
var _title: Node = null


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--secs="):
			_secs = float(a.trim_prefix("--secs="))
	_start_ms = Time.get_ticks_msec()
	print("TRACE engine_ms_at_probe_ready=%d" % _start_ms)
	process_priority = 1000
	var me: Node = self
	get_parent().remove_child.call_deferred(me)
	get_tree().root.add_child.call_deferred(me)
	get_tree().change_scene_to_file.call_deferred("res://rooms/showcase/title.tscn")
	_last_us = Time.get_ticks_usec()


func _process(_delta: float) -> void:
	var now: int = Time.get_ticks_usec()
	var dt_ms: float = float(now - _last_us) / 1000.0
	_last_us = now
	var sc: Node = get_tree().current_scene
	if sc != null and sc.scene_file_path == "res://rooms/showcase/title.tscn":
		_title = sc
	var card_f: int = -1
	var pre: String = "-"
	if _title != null and is_instance_valid(_title):
		card_f = int(_title.get(&"card_f"))
		var p: Node = _title.get_node_or_null(^"Preloader")
		if p != null:
			pre = "q%d p%d sh%d room%d true%d done%d" % [(p.get(&"queue") as Array).size(), (p.get(&"pending") as Array).size(), int(p.get(&"_shader_f")), int(p.get(&"_room_warm")), int(p.get(&"_true_step")), int(p.get(&"done"))]
		else:
			pre = "gone"
	var t_s: float = float(Time.get_ticks_msec()) / 1000.0
	_rows.append([snappedf(t_s, 0.001), snappedf(dt_ms, 0.1), card_f, pre])
	if float(Time.get_ticks_msec() - _start_ms) / 1000.0 > _secs:
		_finish()


func _finish() -> void:
	set_process(false)
	var long: Array = []
	var first_title_f: float = -1.0
	var drawn: float = -1.0
	var worst_intro: float = 0.0
	for r: Array in _rows:
		if first_title_f < 0.0 and int(r[2]) >= 1:
			first_title_f = float(r[0])
		if drawn < 0.0 and int(r[2]) >= 150:
			drawn = float(r[0])
		if int(r[2]) >= 1 and int(r[2]) < 150:
			worst_intro = maxf(worst_intro, float(r[1]))
		if float(r[1]) > 50.0:
			long.append(r)
	for r: Array in long:
		print("TRACE long frame t=%.3f s dt=%.1f ms card_f=%d pre=%s" % [float(r[0]), float(r[1]), int(r[2]), String(r[3])])
	print("TRACE title first tick at %.2f s, intro done (card_f 150) at %.2f s, worst intro frame %.1f ms, frames > 50 ms: %d, > 100 ms: %d" % [
		first_title_f, drawn, worst_intro, long.size(), long.filter(func(r: Array) -> bool: return float(r[1]) > 100.0).size()])
	var f: FileAccess = FileAccess.open("user://r60f_launch.json", FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(_rows))
		f.close()
	get_tree().quit()
