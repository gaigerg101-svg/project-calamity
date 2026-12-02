extends Node
## Run 33 S: stills of the chapter cards and every place name (windowed, through godot_slot: run tools/r33s/stills.tscn). Args after `--`: out=<dir> [only=<id,id>]
## The scene moves its driver node to the root (it outlives the scene changes).
## Each job changes the scene, waits, and saves the root's picture (sRGB) as <out>/<name>.png.

var jobs: Array[Dictionary] = []
var i: int = -1
var f: int = 0
var out: String = "res://proofs/r33/s/stills"


func _ready() -> void:
	if get_parent() != get_tree().root or get_tree().current_scene == self:
		var d: Node = (load("res://tools/r33s/stills.gd") as GDScript).new()
		d.name = "R33SStills"
		d.set_meta(&"driver", true)
		get_tree().root.add_child.call_deferred(d)
		return
	if not has_meta(&"driver"):
		return
	_setup()


func _setup() -> void:
	var only: PackedStringArray = PackedStringArray()
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
		elif a.begins_with("only="):
			only = a.substr(5).split(",")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	jobs.append({"name": "card_chapter_1", "card": "CHAPTER 1", "wait": 40})
	jobs.append({"name": "card_end_of_chapter_1", "card": "END OF CHAPTER 1", "wait": 40})
	for p: Variant in PlaceNames.places():
		var d: Dictionary = p as Dictionary
		jobs.append({"name": "place_" + String(d["id"]), "scene": String((d["scenes"] as Array)[0]), "wait": PlaceNames.DELAY_F + 75})
	if not only.is_empty():
		jobs = jobs.filter(func(j: Dictionary) -> bool: return String(j["name"]) in only)
	PlaceNames.seen_path = "user://tests/r33s_stills_seen.cfg"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://tests"))
	PlaceNames.watch_always = true


func _process(_d: float) -> void:
	if not has_meta(&"driver"):
		return
	f += 1
	if i >= 0 and i < jobs.size() and f == int(jobs[i]["wait"]) - 10:
		get_viewport().warp_mouse(Vector2(420.0, 200.0))  # the reticle in the still
	if i >= 0 and i < jobs.size() and f == int(jobs[i]["wait"]):
		var img: Image = get_tree().root.get_texture().get_image()
		img.convert(Image.FORMAT_RGBA8)
		img.linear_to_srgb()
		var p: String = ProjectSettings.globalize_path(out.path_join(String(jobs[i]["name"]) + ".png"))
		img.save_png(p)
		print("STILL ", p, " ", img.get_size())
	if i < 0 or f >= int(jobs[i]["wait"]) + 2:
		i += 1
		f = 0
		if i >= jobs.size():
			print("STILLS DONE")
			get_tree().quit()
			return
		var j: Dictionary = jobs[i]
		if j.has("card"):
			ChapterCard.open(get_tree(), String(j["card"]), Callable(), 100000)
		else:
			PlaceNames.reset_for_test()
			PlaceNames.watch_always = true
			PlaceNames.begin(get_tree())
			get_tree().change_scene_to_file(String(j["scene"]))
