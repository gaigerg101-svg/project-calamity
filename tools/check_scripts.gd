extends SceneTree
## Loads every GDScript under game/, rooms/, tests/ and tools/ so parse errors
## (including untyped declarations, which this project treats as errors) fail
## the check. Run: godot --headless --path . --script res://tools/check_scripts.gd

const DIRS: Array[String] = ["res://game", "res://rooms", "res://tests", "res://tools"]


func _initialize() -> void:
	# autoload names (Events, Bridge) resolve only once the tree is up
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _run() -> void:
	var files: Array[String] = []
	for d: String in DIRS:
		_collect(d, files)
	var bad: int = 0
	for path: String in files:
		if path == "res://tools/check_scripts.gd":
			continue
		var s: GDScript = ResourceLoader.load(path, "GDScript", ResourceLoader.CACHE_MODE_IGNORE) as GDScript
		if s == null or not s.can_instantiate():
			print("SCRIPT FAIL %s" % path)
			bad += 1
	print("check_scripts: %d scripts, %d failed" % [files.size(), bad])
	quit(1 if bad > 0 else 0)


func _collect(dir: String, out: Array[String]) -> void:
	var da: DirAccess = DirAccess.open(dir)
	if da == null:
		return
	for f: String in da.get_files():
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))
	for sub: String in da.get_directories():
		if sub.begins_with(".") or sub == "node_modules" or sub == "pixelfx":
			continue
		_collect(dir.path_join(sub), out)
