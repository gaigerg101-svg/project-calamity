extends Node
## Run 26 lane L (L2): the Processional -> Hall join's worst frame (516 ms in Run 25's final joins), split on the REAL path.
## Runs the joins probe's own driver (tools/r24/b_joins.gd, --join=processional>hall: the title's Preloader, the last room cleared, the hero
## running through its door, the real scene change) and beside it a tracer: every frame's wall time, and inside any frame over SPLIT_MS the
## time between its marks: the frame's start (the first process callback), every node entering the tree (node_added: its class, name, scene),
## the scene change, the frame's last process callback, and the rest (drawing, shader compiles, the old scene's free).
## Numbers only, no captures.
##   python tools/godot_slot.py --timeout 200 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r26/l_join_hitch.tscn -- --join=processional>hall --runs=2

const SPLIT_MS: float = 120.0
const TOP: int = 14

var _marks: Array = []  ## [usec, label] of this frame
var _frame_t0: int = 0
var _last_end: int = 0
var _scene: Node = null
var _late: Node = null
var _frames: int = 0
var _worst: Array = []  ## [ms, frame no, summary]


var tracer: bool = false  ## the copy under the root (the launcher is the current scene: the first scene change frees it)


func _ready() -> void:
	if not tracer:
		var t: Node = Node.new()
		t.set_script(load("res://tools/r26/l_join_hitch.gd"))
		t.set(&"tracer", true)
		t.name = "LJoinTracer"
		get_tree().root.add_child.call_deferred(t)
		return
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = -100000
	var d: Node = Node.new()
	d.set_script(load("res://tools/r24/b_joins.gd"))
	d.set(&"driver", true)
	d.name = "Joins"
	d.process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().root.add_child.call_deferred(d)
	_late = _Late.new()
	_late.name = "LateMark"
	(_late as _Late).owner_tracer = self
	add_child(_late)
	get_tree().node_added.connect(_on_added)
	if get_tree().has_signal(&"scene_changed"):
		get_tree().connect(&"scene_changed", func() -> void: _mark("SCENE_CHANGED -> " + str(get_tree().current_scene.name if get_tree().current_scene != null else "null")))
	get_tree().physics_frame.connect(func() -> void: _mark("physics_frame"))
	RenderingServer.frame_pre_draw.connect(func() -> void: _mark("render: pre_draw"))
	RenderingServer.frame_post_draw.connect(func() -> void: _mark("render: post_draw"))
	print("L JOIN HITCH tracer on")


func _mark(label: String) -> void:
	_marks.append([Time.get_ticks_usec(), label])


func _on_added(n: Node) -> void:
	if n is _PhysMark:
		return
	var sf: String = n.scene_file_path.get_file() if n.scene_file_path != "" else ""
	if n.get_parent() == get_tree().root and sf != "":
		n.ready.connect(func() -> void: _mark("READY done: " + sf), CONNECT_ONE_SHOT)
		if sf == "finale.tscn":
			n.ready.connect(_split_physics.bind(n), CONNECT_ONE_SHOT)
	if n.name == &"Hero" or n.name == &"RoomLights" or n.name == &"Lighting":
		n.ready.connect(func() -> void: _mark("ready done: " + str(n.name)), CONNECT_ONE_SHOT)
	_mark("+%s %s%s" % [n.get_class(), n.name, (" (" + sf + ")") if sf != "" else ""])


func _process(_d: float) -> void:
	var now: int = Time.get_ticks_usec()
	if _frame_t0 > 0:
		var ms: float = float(now - _frame_t0) / 1000.0
		_frames += 1
		if ms > SPLIT_MS:
			_dump(ms, now)
	_frame_t0 = now
	_marks.clear()
	_mark("frame start (tracer _process)")
	if get_tree().current_scene != _scene:
		_scene = get_tree().current_scene
		_mark("current_scene now " + (str(_scene.name) + " " + _scene.scene_file_path.get_file() if _scene != null else "null"))


func _dump(ms: float, now: int) -> void:
	var pts: Array = _marks.duplicate()
	pts.append([now, "next frame start"])
	var gaps: Array = []
	for i: int in range(1, pts.size()):
		gaps.append([float(int(pts[i][0]) - int(pts[i - 1][0])) / 1000.0, String(pts[i - 1][1]), String(pts[i][1])])
	gaps.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) > float(b[0]))
	print("L JOIN HITCH frame %d: %.1f ms, %d marks, scene=%s" % [_frames, ms, pts.size(), str(get_tree().current_scene.name) if get_tree().current_scene != null else "null"])
	for i: int in mini(TOP, gaps.size()):
		print("   %7.1f ms  after [%s]  before [%s]" % [float(gaps[i][0]), String(gaps[i][1]), String(gaps[i][2])])
	var t0: int = int(pts[0][0])
	var prev: int = t0
	var line: PackedStringArray = []
	for p: Array in pts:
		var lb: String = String(p[1])
		if lb.begins_with("+") and not lb.contains("("):
			continue
		line.append("%s @%.1f (+%.1f)" % [lb, float(int(p[0]) - t0) / 1000.0, float(int(p[0]) - prev) / 1000.0])
		prev = int(p[0])
	print("   TIMELINE: " + " | ".join(line))
	_worst.append([ms, _frames])


## The first physics ticks of the new scene, split by its top-level children (a marker after each: same priority, tree order).
func _split_physics(world: Node) -> void:
	var kids: Array[Node] = []
	for c: Node in world.get_children():
		kids.append(c)
	for c: Node in kids:
		var m: _PhysMark = _PhysMark.new()
		m.label = "phys after " + str(c.name)
		m.owner_tracer = self
		m.name = "PhysMark_" + str(c.name)
		world.add_child(m)
		world.move_child(m, c.get_index() + 1)
	var last: _PhysMark = _PhysMark.new()
	last.label = "phys: every node's _physics_process done (then the physics server step)"
	last.owner_tracer = self
	last.process_physics_priority = 1000000
	get_tree().root.add_child(last)
	for pr: int in [103, 106, 109, 110, 111, 112, 116, 121, 999, 1001]:
		var pm: _PhysMark = _PhysMark.new()
		pm.label = "phys before priority %d" % pr
		pm.owner_tracer = self
		pm.process_physics_priority = pr
		get_tree().root.add_child(pm)
	var rig_after: _PhysMark = _PhysMark.new()
	rig_after.label = "phys after priority 100 (the rig)"
	rig_after.owner_tracer = self
	rig_after.process_physics_priority = 101
	get_tree().root.add_child(rig_after)
	var first: _PhysMark = _PhysMark.new()
	first.label = "phys start of World"
	first.owner_tracer = self
	world.add_child(first)
	world.move_child(first, 0)


class _PhysMark extends Node:
	var owner_tracer: Node = null
	var label: String = ""
	var left: int = 6

	func _physics_process(_d: float) -> void:
		if left > 0:
			left -= 1
			owner_tracer.call(&"_mark", label)


## The frame's last process callback (priority last): what comes after it is drawing (+ the deferred calls and the old scene's free).
class _Late extends Node:
	var owner_tracer: Node = null

	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS
		process_priority = 100000

	func _process(_d: float) -> void:
		owner_tracer.call(&"_mark", "frame's last _process (then deferred calls + draw)")
