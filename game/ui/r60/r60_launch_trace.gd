class_name R60LaunchTrace
extends Node
## Run 60 F (M1): the launch traced INSIDE a build (the exe too). Only with the user argument `--r60-trace` (never in a player's launch):
## the title adds this node; it logs every frame's wall time with the title's card tick and the Preloader's state, and after SECS writes
## user://r60f_launch.json (in the exe that is the temp profile the launch probe points APPDATA at) and prints the long frames.
##   python tools/r60f/launch_probe.py --exe <exe> --trace   (reads the file back)

const ARG: String = "--r60-trace"
const SECS: float = 30.0
const FILE: String = "user://r60f_launch.json"

var _rows: Array = []
var _last_us: int = 0
var _title: Node = null


static func wanted() -> bool:
	return OS.get_cmdline_user_args().has(ARG)


static func attach(title: Node) -> void:
	var tree: SceneTree = title.get_tree()
	if tree == null or tree.root.get_node_or_null(^"R60LaunchTrace") != null:
		return
	var t: R60LaunchTrace = R60LaunchTrace.new()
	t.name = "R60LaunchTrace"
	t._title = title
	t.process_priority = 1000  # runs last: a row holds this frame's work and this frame's length
	tree.root.add_child.call_deferred(t)


func _ready() -> void:
	_last_us = Time.get_ticks_usec()
	print("R60TRACE engine_ms_at_title=%d" % Time.get_ticks_msec())


func _process(_delta: float) -> void:
	var now: int = Time.get_ticks_usec()
	var dt_ms: float = float(now - _last_us) / 1000.0
	_last_us = now
	var card_f: int = -1
	var card: String = "-"
	var pre: String = "-"
	if _title != null and is_instance_valid(_title):
		card_f = int(_title.get(&"card_f"))
		card = String(_title.get(&"card"))
		var p: Node = _title.get_node_or_null(^"Preloader")
		if p != null:
			pre = "q%d p%d sh%d room%d true%d done%d" % [(p.get(&"queue") as Array).size(), (p.get(&"pending") as Array).size(), int(p.get(&"_shader_f")), int(p.get(&"_room_warm")), int(p.get(&"_true_step")), int(p.get(&"done"))]
	_rows.append([snappedf(float(Time.get_ticks_msec()) / 1000.0, 0.001), snappedf(dt_ms, 0.1), card_f, card, pre])
	if float(Time.get_ticks_msec()) / 1000.0 > SECS:
		_finish()


func _finish() -> void:
	set_process(false)
	var n100: int = 0
	var worst_intro: float = 0.0
	var first_f: float = -1.0
	var drawn: float = -1.0
	for r: Array in _rows:
		if first_f < 0.0 and int(r[2]) >= 1:
			first_f = float(r[0])
		if drawn < 0.0 and int(r[2]) >= 150:
			drawn = float(r[0])
		if String(r[3]) == "title" and int(r[2]) >= 1 and int(r[2]) < 150:
			worst_intro = maxf(worst_intro, float(r[1]))
		if float(r[1]) > 100.0:
			n100 += 1
			print("R60TRACE long frame t=%.3f dt=%.1f ms card=%s card_f=%d pre=%s" % [float(r[0]), float(r[1]), String(r[3]), int(r[2]), String(r[4])])
	print("R60TRACE title tick 1 at %.2f s, intro done at %.2f s, worst intro frame %.1f ms, frames > 100 ms: %d" % [first_f, drawn, worst_intro, n100])
	var f: FileAccess = FileAccess.open(FILE, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"first_tick_s": first_f, "intro_done_s": drawn, "worst_intro_ms": worst_intro, "over_100": n100, "rows": _rows}))
		f.close()
