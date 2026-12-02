extends Node
## Run 62 T (D2): the six BIG area titles IN GAME, one still each at 1x (sRGB), by the real flow: a JUMP TO into each area's first room with
## WORLD > R62 TITLES set (`--titles=1|0`), the still SHOT_F ticks after the title is shown (mid-hold), or "none" after WAIT_F.
##   godot --path . res://tools/r62t/title_stills.tscn -- --out=<abs dir> [--titles=1] [--ids=home,forest_edge,...]   (a window: it renders)
## Writes <out>/<area>_<jump>.png and prints "R62T STILL <jump> <area|none> <file>"; "R62T STILLS DONE <n shown> of <n>" at the end.

const IDS: Array[String] = ["home", "forest_edge", "deep_start", "snow_ribgate", "wasteland_w1", "cairnspire"]
const SHOT_F: int = 40  ## after the title is up: the wipe (16) done, mid-hold
const WAIT_F: int = 600
const AFTER_F: int = 170  ## after the title is up: it has gone (132 ticks) and the next thing stands


func _ready() -> void:
	var d: _Driver = _Driver.new()
	d.name = "R62TStills"
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			d.out_dir = a.trim_prefix("--out=")
		elif a.begins_with("--titles="):
			d.titles = a.trim_prefix("--titles=") == "1"
		elif a.begins_with("--ids="):
			d.ids.assign(a.trim_prefix("--ids=").split(",", false))
	if d.ids.is_empty():
		d.ids.assign(IDS)
	get_tree().root.add_child.call_deferred(d)


class _Driver extends Node:
	var out_dir: String = ""
	var titles: bool = true
	var ids: Array[String] = []
	var k: int = -1
	var f: int = 0
	var shown_n: int = 0
	var up_f: int = -1
	var hits: int = 0

	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS
		F2Tunables.persist = false
		F2Tunables.set_value(R62Scope.ROW_TITLES, titles)
		DirAccess.make_dir_recursive_absolute(out_dir)
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
		RecordMode.launched = true
		RecordMode.state = &"clean"
		print("R62T STILLS titles %s -> %s" % [R62Scope.titles(), out_dir])
		_next()

	func _next() -> void:
		k += 1
		if k >= ids.size():
			print("R62T STILLS DONE %d of %d" % [hits, ids.size()])
			get_tree().quit(0)
			return
		shown_n = R62Titles.shown.size()
		up_f = -1
		f = 0
		JumpTo.go(get_tree(), ids[k])

	func _physics_process(_d: float) -> void:
		if k < 0 or k >= ids.size():
			return
		f += 1
		if up_f < 0 and R62Titles.shown.size() > shown_n:
			up_f = f
		var area: String = R62Titles.shown[R62Titles.shown.size() - 1] if up_f >= 0 else "none"
		if up_f >= 0 and f - up_f == SHOT_F:
			_grab("%s_%s.png" % [area, ids[k]])
			hits += 1
		if up_f >= 0 and f - up_f == AFTER_F:
			_grab("%s_%s_after.png" % [area, ids[k]])  # the title gone: what stands after it (the goal plate, the moves given)
			_next()
		elif up_f < 0 and f >= WAIT_F:
			_grab("none_%s.png" % ids[k])
			_next()

	func _grab(name: String) -> void:
		var img: Image = get_viewport().get_texture().get_image()
		var file: String = out_dir.path_join(name)
		img.save_png(file)
		print("R62T STILL %s %s (title up at tick %d, now %d, R62Titles.up %s)" % [ids[k], file, up_f, f, R62Titles.up()])
