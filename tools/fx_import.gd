extends SceneTree
## Godot half of the pixelfx importer (the Python half is tools/fx_import.py).
## For every entry of data/fx_catalog.json it
##   1. builds a SpriteFrames saved to assets/approved/fx/<id>/<id>.tres: one animation per angle
##      variant (a000, a045, a315 ...), animation speed 60 and per-frame duration 60 / fps, so every
##      frame lasts a whole number of 60 Hz ticks; no loop for one-shots;
##   2. for every data/attacks/*.tres whose fx_id matches, writes the act timing of the pixelfx sheet,
##      converted to 60 Hz frames, into fx_windup_f, fx_hit_f, fx_freeze_f and fx_recovery_f.
## Exits 1 on any error, so check scripts and hooks notice.
##
##   C:\Godot\Godot.exe --headless --path . --import                        (once: imports the new PNGs)
##   C:\Godot\Godot.exe --headless --path . --script res://tools/fx_import.gd
##   C:\Godot\Godot.exe --headless --path . --script res://tools/fx_import.gd -- --verify   (read only, prints animations)
##   add  --catalog=<path>  after the -- to read another catalog (used to test the error exit code)

const CATALOG_PATH: String = "res://data/fx_catalog.json"
const ATTACK_DIR: String = "res://data/attacks"
const TICK_HZ: float = 60.0

var _errors: int = 0


func _init() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var verify_only: bool = "--verify" in args
	var catalog_path: String = CATALOG_PATH
	for a: String in args:
		if a.begins_with("--catalog="):
			catalog_path = a.trim_prefix("--catalog=")
	var catalog: Dictionary = _read_json(catalog_path)
	if catalog.is_empty():
		_fail("catalog %s is missing or empty" % catalog_path)
		quit(1)
		return
	var ids: Array = catalog.keys()
	ids.sort()
	for id: String in ids:
		var entry: Dictionary = catalog[id]
		if verify_only:
			_verify_frames(id, entry)
		else:
			_build_frames(id, entry)
	if not verify_only:
		_write_attack_timing(catalog)
	print("fx_import: %d catalog entries, %d errors" % [ids.size(), _errors])
	quit(1 if _errors > 0 else 0)


func _fail(msg: String) -> void:
	_errors += 1
	push_error("fx_import: " + msg)
	printerr("ERROR fx_import: " + msg)


func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if parsed is Dictionary:
		return parsed
	return {}


func _build_frames(id: String, entry: Dictionary) -> void:
	var sheet_path: String = entry.get("sheet", "")
	var sheet: Texture2D = load(sheet_path) as Texture2D
	if sheet == null:
		_fail("%s: cannot load %s (run 'Godot --headless --path . --import' first)" % [id, sheet_path])
		return
	var sidecar: Dictionary = _read_json(entry.get("json", ""))
	if sidecar.is_empty() or not sidecar.has("frames") or not sidecar.has("meta"):
		_fail("%s: sheet json %s is missing or has no frames/meta" % [id, entry.get("json", "")])
		return
	var rects: Array = sidecar["frames"]
	var meta: Dictionary = sidecar["meta"]
	var tags: Array = meta.get("frameTags", [])
	var angles: Array = entry.get("angles", [0])
	if tags.size() != angles.size():
		_fail("%s: %d frame tags but %d angles in the catalog" % [id, tags.size(), angles.size()])
		return
	var fps: float = float(entry.get("fps", 30))
	if fps <= 0.0 or not is_zero_approx(fmod(TICK_HZ, fps)):
		_fail("%s: fps %s does not divide 60" % [id, fps])
		return
	var ticks_per_frame: float = TICK_HZ / fps
	var looping: bool = bool(entry.get("loop", false))
	var frames: SpriteFrames = SpriteFrames.new()
	frames.remove_animation(&"default")
	for tag_v: Variant in tags:
		var tag: Dictionary = tag_v
		var anim: StringName = StringName(String(tag["name"]))
		frames.add_animation(anim)
		frames.set_animation_speed(anim, TICK_HZ)
		frames.set_animation_loop(anim, looping)
		var first: int = int(tag["from"])
		var last: int = int(tag["to"])
		if last >= rects.size():
			_fail("%s: tag %s runs past the frame list" % [id, anim])
			return
		for i: int in range(first, last + 1):
			var r: Dictionary = rects[i]["frame"]
			var atlas: AtlasTexture = AtlasTexture.new()
			atlas.atlas = sheet
			atlas.region = Rect2(float(r["x"]), float(r["y"]), float(r["w"]), float(r["h"]))
			frames.add_frame(anim, atlas, ticks_per_frame)
	var out_path: String = entry.get("sprite_frames", "")
	var err: int = ResourceSaver.save(frames, out_path)
	if err != OK:
		_fail("%s: could not save %s (error %d)" % [id, out_path, err])
		return
	print("built %s: %d animations -> %s" % [id, frames.get_animation_names().size(), out_path])


func _verify_frames(id: String, entry: Dictionary) -> void:
	var path: String = entry.get("sprite_frames", "")
	var frames: SpriteFrames = load(path) as SpriteFrames
	if frames == null:
		_fail("%s: cannot load SpriteFrames %s" % [id, path])
		return
	var expect: int = int(entry.get("frames", 0))
	var parts: PackedStringArray = PackedStringArray()
	for anim: StringName in frames.get_animation_names():
		var n: int = frames.get_frame_count(anim)
		parts.append("%s=%d" % [anim, n])
		if n != expect:
			_fail("%s: animation %s has %d frames, catalog says %d" % [id, anim, n, expect])
	var sample: StringName = frames.get_animation_names()[0]
	print("%s: %s | speed %s fps, frame0 duration %s ticks, loop %s | %s" % [
		id, ", ".join(parts), frames.get_animation_speed(sample), frames.get_frame_duration(sample, 0),
		frames.get_animation_loop(sample), path])


func _ticks(seconds: float) -> int:
	return int(roundf(seconds * TICK_HZ))


func _write_attack_timing(catalog: Dictionary) -> void:
	var files: PackedStringArray = DirAccess.get_files_at(ATTACK_DIR)
	for file: String in files:
		if not file.ends_with(".tres"):
			continue
		var path: String = ATTACK_DIR + "/" + file
		# loaded as a plain Resource and written with set(): works without the global class cache
		var attack: Resource = load(path)
		if attack == null or attack.get("fx_id") == null:
			continue
		var fx_id: String = String(attack.get("fx_id"))
		if fx_id.is_empty():
			continue
		if not catalog.has(fx_id):
			_fail("%s: fx_id '%s' is not in the catalog" % [file, fx_id])
			continue
		var act: Variant = (catalog[fx_id] as Dictionary).get("act")
		if not (act is Dictionary):
			print("%s: fx '%s' has no act timing; attack left as is" % [file, fx_id])
			continue
		var timing: Dictionary = act
		var hits: PackedInt32Array = PackedInt32Array()
		for h: Variant in timing.get("hits", []):
			hits.append(_ticks(float(h)))
		attack.set("fx_windup_f", _ticks(float(timing.get("windup", 0.0))))
		attack.set("fx_hit_f", hits)
		attack.set("fx_freeze_f", _ticks(float(timing.get("freeze", 0.0))))
		attack.set("fx_recovery_f", _ticks(float(timing.get("recovery", 0.0))))
		var err: int = ResourceSaver.save(attack, path)
		if err != OK:
			_fail("%s: could not save (error %d)" % [file, err])
			continue
		print("%s: fx_windup_f=%s fx_hit_f=%s fx_freeze_f=%s fx_recovery_f=%s (from '%s')" % [
			file, attack.get("fx_windup_f"), attack.get("fx_hit_f"), attack.get("fx_freeze_f"),
			attack.get("fx_recovery_f"), fx_id])
