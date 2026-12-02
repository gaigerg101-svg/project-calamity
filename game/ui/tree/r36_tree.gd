class_name R36Tree
extends RefCounted
## Run 36 lane K, item 3 (GG 19 Nov: "a unique icon for every node, movement, accessories and dashes too, a short explanation, the cost, a replay of the hero using it in the
## lab, scroll a little"; rules K4-K7; mock docs/goal36/ui/tree_v2_mock_a.png, fresh-eyes answers docs/goal36/ui/FRESH_EYES.md): the model of the skill tree v2.
## ONE canvas of rows, each a small tree of 7 nodes: a trunk of 3, then a fork of 2 + 2 (the end node biggest). A row per weapon he can take (sword, magic, bow: the 7 nodes of
## Run 35's R35Tree, unchanged data and prices) and a MOVEMENT row (jump, double jump, grapple; dash and dash twice; float and wings): those are earned in the world, so they read
## owned (a Kit key) or locked, never bought. Gear is Block B. The node key is "<row>.<id>" (ferrum.a4, move.dash). Every node has its own icon and clip (data/tree_v2.json,
## assets/ui/r36/icons, assets/ui/r36/clips, data/tree_clips.json). R38TreeFace draws it; this file has no drawing, so a test can press every node without a window.
## Run 45 W: Run 36's tree (its face, its F2 row and its switch) is retired; this file is the MODEL the one tree (R38) reads for the found powers, their icons and clips.

const JSON_PATH: String = "res://data/tree_v2.json"
const CLIPS_JSON: String = "res://data/tree_clips.json"
const ICON_DIR: String = "res://assets/ui/r36/icons/"
const CLIP_DIR: String = "res://assets/ui/r36/clips/"
## The 7 places of a row and what comes before each (R35Tree's shape).
const IDS: Array[StringName] = [&"t1", &"t2", &"t3", &"a4", &"a8", &"b4", &"b8"]
const PREV: Dictionary[StringName, StringName] = {&"t2": &"t1", &"t3": &"t2", &"a4": &"t3", &"b4": &"t3", &"a8": &"a4", &"b8": &"b4"}

static var _data: Dictionary = {}
static var _clips: Dictionary = {}


static func num(key: String, fallback: float) -> float:
	return CombatConfig.get_f("r36k", key, fallback)


# ------------------------------------------------------------------ the data
static func data() -> Dictionary:
	if _data.is_empty():
		var p: Variant = JSON.parse_string(FileAccess.get_file_as_string(JSON_PATH))
		_data = p as Dictionary if p is Dictionary else {"rows": []}
	return _data


static func clips() -> Dictionary:
	if _clips.is_empty() and FileAccess.file_exists(CLIPS_JSON):
		var p: Variant = JSON.parse_string(FileAccess.get_file_as_string(CLIPS_JSON))
		_clips = p as Dictionary if p is Dictionary else {}
	return _clips


static func reload() -> void:
	_data.clear()
	_clips.clear()


static func _row_def(row: StringName) -> Dictionary:
	for r: Variant in data().get("rows", []) as Array:
		if StringName(String((r as Dictionary).get("id", ""))) == row:
			return r as Dictionary
	return {}


## The rows shown now, top to bottom: a row per weapon he can take, then the movement row.
static func rows() -> Array[StringName]:
	var out: Array[StringName] = []
	for w: StringName in R35Tree.weapons():
		out.append(w)
	out.append(&"move")
	out.append(&"gear")
	return out


## Every row the data has (a test checks all of them, whatever he owns).
static func all_rows() -> Array[StringName]:
	var out: Array[StringName] = []
	for r: Variant in data().get("rows", []) as Array:
		out.append(StringName(String((r as Dictionary).get("id", ""))))
	return out


static func key_of(row: StringName, id: StringName) -> StringName:
	return StringName("%s.%s" % [row, id])


static func row_of(key: StringName) -> StringName:
	return StringName(String(key).get_slice(".", 0))


static func id_of(key: StringName) -> StringName:
	return StringName(String(key).get_slice(".", 1))


static func keys_of(row: StringName) -> Array[StringName]:
	var out: Array[StringName] = []
	for id: StringName in IDS:
		out.append(key_of(row, id))
	return out


static func all_keys() -> Array[StringName]:
	var out: Array[StringName] = []
	for r: StringName in all_rows():
		out.append_array(keys_of(r))
	return out


## A row of powers and things that are FOUND, not bought here (movement, gear): owned or locked, no price.
static func is_move(row: StringName) -> bool:
	var fam: String = String(_row_def(row).get("family", ""))
	return fam == "movement" or fam == "gear"


## The row's own node ids in the 7 places (the move row names its own).
static func _move_nodes(row: StringName) -> Array:
	return _row_def(row).get("nodes", []) as Array


static func _move_def(key: StringName) -> Dictionary:
	var at: int = IDS.find(id_of(key))
	var ns: Array = _move_nodes(row_of(key))
	return ns[at] as Dictionary if at >= 0 and at < ns.size() else {}


## {key, row, id, name, line, icon, clip, end, prev (a key or &""), move (bool)}.
static func node(key: StringName) -> Dictionary:
	var row: StringName = row_of(key)
	var id: StringName = id_of(key)
	var move: bool = is_move(row)
	var out: Dictionary = {"key": key, "row": row, "id": id, "end": id == &"a8" or id == &"b8", "move": move,
		"prev": key_of(row, PREV[id]) if PREV.has(id) else &""}
	if move:
		var d: Dictionary = _move_def(key)
		out["name"] = String(d.get("name", ""))
		out["line"] = String(d.get("line", ""))
		out["icon"] = String(d.get("id", ""))
		out["kit"] = StringName(String(d.get("key", "")))
		out["gear"] = StringName(String(d.get("gear", "")))
	else:
		out["name"] = R35Tree.node_name(row, id)
		out["line"] = String((_row_def(row).get("lines", {}) as Dictionary).get(String(id), ""))
		out["icon"] = "%s_%s" % [row, id]
	out["clip"] = out["icon"]
	return out


static func icon_path(key: StringName) -> String:
	return ICON_DIR + String(node(key)["icon"]) + ".png"


static func clip_path(key: StringName) -> String:
	return CLIP_DIR + String(node(key)["clip"]) + ".png"


## The clip's strip data {frames, fps, w, h}, or {} when none is recorded.
static func clip_info(key: StringName) -> Dictionary:
	return clips().get(String(node(key)["clip"]), {}) as Dictionary


# ------------------------------------------------------------------ state, cost, taking
## owned | buyable | short | locked | closed. A weapon node is R35Tree's; a movement node is owned when its Kit key is (jump always), else locked.
static func state(key: StringName) -> StringName:
	var n: Dictionary = node(key)
	if bool(n["move"]):
		var gear: StringName = n.get("gear", &"") as StringName
		if gear != &"":  # gear: in his bag (everything in test mode)
			return &"owned" if (Loadout.test_mode or Inventory.owns(gear)) else &"locked"
		var kit: StringName = n.get("kit", &"") as StringName
		return &"owned" if (kit == &"" or Kit.has(kit)) else &"locked"
	return R35Tree.state(n["row"] as StringName, n["id"] as StringName)


static func cost(key: StringName) -> int:
	var n: Dictionary = node(key)
	if bool(n["move"]):
		return 0
	return R35Tree.cost(n["row"] as StringName, n["id"] as StringName)


## Takes a weapon node (R35Tree.activate); a movement node cannot be taken here (&"none").
static func activate(key: StringName) -> StringName:
	var n: Dictionary = node(key)
	if bool(n["move"]):
		return &"none"
	return R35Tree.activate(n["row"] as StringName, n["id"] as StringName)


## The first node worth looking at in `row`: the one he can take now, else the last one he owns.
static func first_wanted(row: StringName) -> StringName:
	var last_owned: StringName = key_of(row, &"t1")
	for k: StringName in keys_of(row):
		var st: StringName = state(k)
		if st == &"buyable" or st == &"short":
			return k
		if st == &"owned":
			last_owned = k
	return last_owned


## Words the panel may show: a name (<= 2 words), one line (<= 10), the cost digit; the rest of the screen <= max_words().
static func max_words() -> int:
	return CombatConfig.get_i("r35u", "tree_max_words", 12)


static func line_max_words() -> int:
	return 10


static func count_words(s: String) -> int:
	var n: int = 0
	for tok: String in s.replace("\n", " ").split(" ", false):
		for ch: String in tok:
			if ch.to_upper() != ch.to_lower() or ch.is_valid_int():
				n += 1
				break
	return n
