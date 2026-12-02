extends Node
## Run 28 lane F (the lead's bisect of the Trials -> Hall frame): runs the walkthrough (tools/bots/walkthrough.tscn, the same args) beside a
## monitor that, on every scene change, prints the scene, the node / orphan / object counts and the root's children (what a route leaves
## alive), and times the frame the change lands in.
##   python tools/godot_slot.py -- --path . ... res://tools/r28/f_walk_nodes.tscn -- <the walkthrough's args>

var monitor: bool = false
var _scene: Node = null
var _last_us: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if monitor:
		return
	var m: Node = Node.new()  # the monitor outlives every scene change (a sibling of the scenes, like the walk's driver)
	m.set_script(load("res://tools/r28/f_walk_nodes.gd"))
	m.set(&"monitor", true)
	m.name = "WalkNodes"
	get_tree().root.add_child.call_deferred(m)
	var w: Node = (load("res://tools/bots/walkthrough.tscn") as PackedScene).instantiate()
	get_tree().root.add_child.call_deferred(w)
	set_process(false)


var _bakes: int = 0
var _res: int = 0
var _added: Dictionary[String, int] = {}  ## what entered the tree since the last frame: class or scene -> count (printed with a spike)


func _enter_tree() -> void:
	if monitor:
		get_tree().node_added.connect(func(n: Node) -> void:
			var k: String = n.scene_file_path.get_file() if n.scene_file_path != "" else (n.get_script().resource_path.get_file() if n.get_script() != null else n.get_class())
			_added[k] = int(_added.get(k, 0)) + 1)


func _process(_d: float) -> void:
	var bakes: int = PaperDoll._bake_cache.size()
	var res: int = int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT))
	var d_bakes: int = bakes - _bakes
	var d_res: int = res - _res
	_bakes = bakes
	_res = res
	var now: int = Time.get_ticks_usec()
	var dt_ms: float = float(now - _last_us) / 1000.0 if _last_us > 0 else 0.0
	_last_us = now
	call_deferred(&"_clear_added")
	var cs: Node = get_tree().current_scene
	if cs != _scene:
		_scene = cs
		var names: Array[String] = []
		for c: Node in get_tree().root.get_children():
			names.append(String(c.name))
		print("R28F NODES scene=%s frame_ms=%.1f nodes=%d orphans=%d objects=%d root=%s" % [cs.scene_file_path if cs != null else "null", dt_ms,
			int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),
			int(Performance.get_monitor(Performance.OBJECT_COUNT)), ",".join(names)])
	elif dt_ms > 150.0:
		print("R28F SPIKE scene=%s frame_ms=%.1f nodes=%d new_bakes=%d new_resources=%d where=%s shafts=%d drawn=%s prebaked=%d" % [cs.scene_file_path if cs != null else "null", dt_ms,
			int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), d_bakes, d_res, Chain.where, Chain._shafts_warmed.size(), Chain._drawn_warmed, PaperDoll.prebaked])
		var top: Array = _added.keys()
		top.sort_custom(func(x: Variant, y: Variant) -> bool: return int(_added[x]) > int(_added[y]))
		var parts: Array[String] = []
		for k: Variant in top.slice(0, 14):
			parts.append("%s x%d" % [k, int(_added[k])])
		print("R28F ADDED ", ", ".join(parts))


func _clear_added() -> void:
	_added.clear()
