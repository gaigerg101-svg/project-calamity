extends Node
## Run 59 F (N12): the screen's brightness every tick across a cut. A scene probe (windowed: it reads the drawn frame).
## python tools/godot_slot.py --timeout 120 -- --path . res://tools/r59f/fade_probe.tscn -- --cut=<retry|story|death> --out=<abs .json> [--f2.r59_fades=on]
##   retry = the Forest boss's arena, the hero's death event: the retry's reload (R58 FLOW: tick 60)
##   story = the town, then Story.go to the yard (a story step's cut)
##   death = a chain room (the Forest's first), Chain.room_died: DeathFall's fall and open
## Writes {"cut", "fades", "lum": [per tick], "max_drop": the largest one-tick fall as a fraction of the brightness before the cut,
## "to_dark_f", "back_f"} and prints "R59F FADE <cut> fades=<on> max_drop=<x> to_dark=<n> back=<n>".

var cut: String = "retry"
var out: String = ""
var frames: int = 0
var lum: Array[float] = []
var shots: String = ""  ## --shots=<abs dir>: a png per tick from 2 before the cut to 24 after (the lead's per-tick look)
const AT_F: int = 150
const AFTER_F: int = 200


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--cut="):
			cut = a.substr(6)
		elif a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--shots="):
			shots = a.substr(8)
	process_mode = Node.PROCESS_MODE_ALWAYS
	var scene: String = {"retry": "res://rooms/boss/forest_boss.tscn", "story": "res://rooms/story/street.tscn", "death": "res://rooms/forest/forest.tscn"}.get(cut, "res://rooms/story/street.tscn")
	var root: Window = get_tree().root
	(func() -> void:
		get_parent().remove_child(self)
		root.add_child(self)
		get_tree().change_scene_to_file(scene)).call_deferred()


## The mean luminance on a stride-3 grid (3 is coprime with the 4 x 4 dither: every Bayer cell is sampled evenly, never aliased).
func _mean() -> float:
	var img: Image = get_viewport().get_texture().get_image()
	var s: float = 0.0
	var n: int = 0
	for y: int in range(1, img.get_height(), 3):
		for x: int in range(1, img.get_width(), 3):
			var c: Color = img.get_pixel(x, y)
			s += 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b
			n += 1
	return s / float(maxi(n, 1))


func _physics_process(_d: float) -> void:
	frames += 1
	if frames >= AT_F - 10:
		lum.append(_mean())
	if shots != "" and frames >= AT_F - 2 and frames <= AT_F + 24:
		DirAccess.make_dir_recursive_absolute(shots)
		get_viewport().get_texture().get_image().save_png("%s/%s_%03d.png" % [shots, cut, frames - AT_F + 2])
	if frames == AT_F:
		match cut:
			"retry":
				Events.hero_died.emit(Vector2.ZERO)
			"story":
				Story.go(get_tree(), &"training")
			"death":
				Chain.room_died(0)
	if frames == AT_F + AFTER_F:
		_finish()


func _finish() -> void:
	var before: float = 0.0
	for i: int in 10:
		before += lum[i]
	before /= 10.0
	var max_drop: float = 0.0
	var dark_i: int = 10
	for i: int in range(1, lum.size()):
		max_drop = maxf(max_drop, (lum[i - 1] - lum[i]) / maxf(before, 0.001))
		if lum[i] < lum[dark_i]:
			dark_i = i
	var back_i: int = dark_i
	while back_i < lum.size() - 1 and lum[back_i] < lum[dark_i] + 0.9 * (before - lum[dark_i]) * 0.5:
		back_i += 1
	var start_i: int = 10
	while start_i < dark_i and lum[start_i] > before * 0.97:
		start_i += 1
	var d: Dictionary = {"cut": cut, "fades": R59Scope.fades(), "lum": lum, "before": before, "max_drop": max_drop, "to_dark_f": dark_i - start_i, "back_f": back_i - dark_i}
	if out != "":
		var f: FileAccess = FileAccess.open(out, FileAccess.WRITE)
		if f != null:
			f.store_string(JSON.stringify(d))
	print("R59F FADE %s fades=%s max_drop=%.2f to_dark=%d back_half=%d" % [cut, R59Scope.fades(), max_drop, dark_i - start_i, back_i - dark_i])
	get_tree().quit(0)
