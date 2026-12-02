class_name Lore
extends Node
## Run 31 lane S (GG note 6: "things you can read while exploring"): the lore objects. Any node in the current scene named "LoreSpot_*"
## (lanes A and F place Marker2Ds at a drawn thing's foot) is read with Q: the interact cap over it (Talk's drawn cap, no word, no box), a
## press says its 1-3 found lines in order over it (data/story/lore.json "spots"; the lines merge into StoryLines). Markers named in
## "triggers" say one line as he passes them (W's "RiverIntoRoots"). One watcher under the root (Lore.watch at BEGIN) finds them in every
## room, so no room needs code. F2 STORY > R31 LORE (ON). OFF = Run 30 (no lore objects).

const DATA: String = "res://data/story/lore.json"
const F2_ROW: StringName = &"r31s_lore"
const SCAN_F: int = 20  ## ticks between scans for a new room
const PREFIX: String = "LoreSpot_"

static var _data: Dictionary = {}
static var read: Array[String] = []  ## tests, the walk: every lore line said
static var triggered: Array[String] = []
static var scene_override: Node = null  ## tests: the room to watch instead of the current scene

var _scene: Node = null
var _talk: Talk = null
var _spots: Array[Node2D] = []
var _triggers: Array[Node2D] = []
var _queue: Array[String] = []
var _queue_at: Node2D = null
var _f: int = 0


static func register_f2() -> void:
	if F2Tunables.has(F2_ROW):
		return
	F2Tunables.add_toggle("STORY", F2_ROW, "R31 LORE", "ON (Run 31, GG note 6): things to read in the world: the portrait, the yard's fence and notice, a child's drawing, the rot ledger, the bridge rail, a grave and a shrine in the Forest (Q by each, 1-3 found lines; data/story/lore.json). OFF: Run 30 (none)", true)


static func on() -> bool:
	return F2Tunables.get_b(F2_ROW, true)


static func data() -> Dictionary:
	if _data.is_empty():
		var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA)) if FileAccess.file_exists(DATA) else null
		_data = v as Dictionary if v is Dictionary else {}
	return _data


static func lines_for(spot_name: String) -> Array[String]:
	var out: Array[String] = []
	var spots: Dictionary = data().get("spots", {}) as Dictionary
	if spots.has(spot_name):
		out.assign(spots[spot_name] as Array)
	return out


static func trigger_line(marker_name: String) -> String:
	return str((data().get("triggers", {}) as Dictionary).get(marker_name, ""))


## The one watcher (idempotent): call at BEGIN.
static func watch(tree: SceneTree) -> void:
	if tree == null or tree.root.get_node_or_null(^"LoreWatch") != null:
		return
	var w: Lore = Lore.new()
	w.name = "LoreWatch"
	tree.root.add_child.call_deferred(w)


func _physics_process(_d: float) -> void:
	_f += 1
	var sc: Node = scene_override if scene_override != null and is_instance_valid(scene_override) else get_tree().current_scene
	if sc != _scene:
		_scene = sc
		_spots.clear()
		_triggers.clear()
		_talk = null
		_queue.clear()
		_f = 0
	if not on() or _scene == null:
		return
	if _f % SCAN_F == 1:
		_scan()
	_trigger_tick()
	_queue_tick()


func _hero() -> Hero:
	return get_tree().get_first_node_in_group(&"hero") as Hero


func _scan() -> void:
	var h: Hero = _hero()
	if h == null:
		return
	for n: Node in _scene.find_children(PREFIX + "*", "Node2D", true, false):
		var m: Node2D = n as Node2D
		if _spots.has(m):
			continue
		var ls: Array[String] = lines_for(String(m.name))
		if ls.is_empty() and m.has_meta(&"lore_id"):
			ls = lines_for(PREFIX + str(m.get_meta(&"lore_id")))
		if ls.is_empty():
			continue
		_spots.append(m)
		if _talk == null or not is_instance_valid(_talk):
			_talk = Talk.attach(_scene, h, func(id: String, at: Node2D) -> void: _read(id, at))
			_talk.name = "LoreTalk"
		_talk.add(m, [ls[0]])
		_talk.spots.back()["lore"] = ls
	for k: Variant in (data().get("triggers", {}) as Dictionary):
		var t: Node2D = _scene.find_child(str(k), true, false) as Node2D
		if t != null and not _triggers.has(t):
			_triggers.append(t)


## Q on a spot: its first line now, the rest one after another (the same spot again reads them again).
func _read(first: String, at: Node2D) -> void:
	_queue.clear()
	var ls: Array[String] = lines_for(String(at.name))
	if ls.is_empty() and at.has_meta(&"lore_id"):
		ls = lines_for(PREFIX + str(at.get_meta(&"lore_id")))
	if ls.is_empty():
		ls = [first]
	_queue.assign(ls)
	_queue_at = at
	_say_next()


func _say_next() -> void:
	if _queue.is_empty() or _queue_at == null or not is_instance_valid(_queue_at):
		return
	var id: String = _queue.pop_front()
	var who: String = StoryLines.who(id)
	var speaker: Node2D = _hero() if who == "mono" else _queue_at
	read.append(id)
	StoryLines.say(id, speaker)


func _queue_tick() -> void:
	# Run 32 S: a scene's line said over the reading now waits its turn (StoryLines queues), so the object's next line waits too, never dropped
	if not _queue.is_empty() and not StoryLines.busy():
		_say_next()


func _trigger_tick() -> void:
	var h: Hero = _hero()
	if h == null:
		return
	for t: Variant in _triggers:
		if not is_instance_valid(t) or triggered.has(String((t as Node2D).name)):
			continue
		var tn: Node2D = t as Node2D
		if absf(h.global_position.x - tn.global_position.x) <= 24.0 and not StoryLines.busy():
			var id: String = trigger_line(String(tn.name))
			if id != "" and StoryLines.text(id) != "":
				triggered.append(String(tn.name))
				StoryLines.say(id, h)


static func reset_for_test() -> void:
	scene_override = null
	read.clear()
	triggered.clear()
	_data = {}
