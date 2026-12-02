extends GdUnitTestSuite
## Run 42 (the lead, Run 41 LEARNED 7): the `light_sources` group is duck-typed: LightRig reads light_color, light_energy and light_radius_px
## from every member each tick. A member without them raises a SCRIPT ERROR every frame (Run 41: the HeatLob gout). This suite reads every
## script under game/ and rooms/ that adds a node to the group and checks that the node's class (or a base class) declares all three fields.
## A receiver other than self must have a typed declaration in the same file (`var x: Type` or `x: Type =`), so the class can be found.

const FIELDS: Array[String] = ["light_color", "light_energy", "light_radius_px"]
const ROOTS: Array[String] = ["res://game", "res://rooms"]

var _class_paths: Dictionary = {}  # class_name -> script path


func _scripts(dir_path: String, out: Array[String]) -> void:
	var d: DirAccess = DirAccess.open(dir_path)
	if d == null:
		return
	d.list_dir_begin()
	var f: String = d.get_next()
	while f != "":
		var p: String = dir_path.path_join(f)
		if d.current_is_dir():
			if not f.begins_with("."):
				_scripts(p, out)
		elif f.ends_with(".gd"):
			out.append(p)
		f = d.get_next()
	d.list_dir_end()


func _declares(src: String, field: String) -> bool:
	var re: RegEx = RegEx.create_from_string("(?m)^\\s*(@export[^\\n]*\\s+)?(static\\s+)?(var|const)\\s+" + field + "\\b")
	return re.search(src) != null


## The source of a script and every script it extends (by path or by class_name); natives end the chain.
func _chain_sources(path: String) -> Array[String]:
	var out: Array[String] = []
	var p: String = path
	var guard: int = 0
	while p != "" and guard < 12:
		guard += 1
		var src: String = FileAccess.get_file_as_string(p)
		out.append(src)
		var m: RegExMatch = RegEx.create_from_string("(?m)^extends\\s+(\"[^\"]+\"|[A-Za-z_][A-Za-z0-9_]*)").search(src)
		if m == null:
			break
		var base: String = m.get_string(1)
		if base.begins_with("\""):
			p = base.trim_prefix("\"").trim_suffix("\"")
		else:
			p = String(_class_paths.get(base, ""))
	return out


## Every inner class declared in the file, keyed by name, with its body text (for receivers typed as an inner class).
func _inner_classes(src: String) -> Dictionary:
	var out: Dictionary = {}
	var re: RegEx = RegEx.create_from_string("(?m)^class\\s+([A-Za-z_][A-Za-z0-9_]*)[^\\n]*:\\s*$")
	for m: RegExMatch in re.search_all(src):
		var start: int = m.get_end()
		var next: RegExMatch = RegEx.create_from_string("(?m)^\\S").search(src, start + 1)
		out[m.get_string(1)] = src.substr(start, (next.get_start() if next != null else src.length()) - start)
	return out


func _has_all(sources: Array[String]) -> Array[String]:
	var missing: Array[String] = []
	for f: String in FIELDS:
		var ok: bool = false
		for s: String in sources:
			if _declares(s, f):
				ok = true
				break
		if not ok:
			missing.append(f)
	return missing


func test_every_light_source_carries_the_three_fields() -> void:
	_class_paths.clear()
	for c: Dictionary in ProjectSettings.get_global_class_list():
		_class_paths[String(c["class"])] = String(c["path"])
	var files: Array[String] = []
	for r: String in ROOTS:
		_scripts(r, files)
	var add_re: RegEx = RegEx.create_from_string("(?m)^[^#\\n]*?(?:([A-Za-z_][A-Za-z0-9_]*)\\.)?add_to_group\\(\\s*&?\"light_sources\"")
	var found: int = 0
	var bad: Array[String] = []
	for path: String in files:
		var src: String = FileAccess.get_file_as_string(path)
		if not src.contains("light_sources"):
			continue
		var inner: Dictionary = _inner_classes(src)
		for m: RegExMatch in add_re.search_all(src):
			found += 1
			var recv: String = m.get_string(1)
			var sources: Array[String] = []
			var label: String = path
			if recv == "" or recv == "self":
				sources = _chain_sources(path)
			else:
				var tm: RegExMatch = RegEx.create_from_string("\\b" + recv + "\\s*:\\s*([A-Za-z_][A-Za-z0-9_]*)").search(src)
				if tm == null:
					bad.append("%s: receiver '%s' has no typed declaration" % [path, recv])
					continue
				var t: String = tm.get_string(1)
				label = "%s (%s: %s)" % [path, recv, t]
				if inner.has(t):
					sources = [String(inner[t])]
				elif _class_paths.has(t):
					sources = _chain_sources(String(_class_paths[t]))
				else:
					bad.append("%s: type %s is neither an inner class nor a class_name" % [label, t])
					continue
			var missing: Array[String] = _has_all(sources)
			if not missing.is_empty():
				bad.append("%s: missing %s" % [label, ", ".join(missing)])
	assert_int(found).override_failure_message("found no light_sources adds: the scan is broken").is_greater_equal(8)
	assert_array(bad).override_failure_message("light_sources members without the contract fields:\n" + "\n".join(bad)).is_empty()
