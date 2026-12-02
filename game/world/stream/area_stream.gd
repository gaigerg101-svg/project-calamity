class_name AreaStream
extends Node
## Run 28 W: one connected place made of screen chunks, streamed (the P0 spike, docs/goal28/ITER_W.md: threaded chunks cost 0.3-0.6 ms to
## instance; the only cost over budget was a light texture built at _ready, so a chunk carries its light textures baked).
## `chunks` is the place's ordered list: [{path, x0, x1}] (world px). Every physics tick the screen under `focus` (the camera) and the one
## on each side are wanted: a wanted chunk not loaded is requested with ResourceLoader.load_threaded_request, polled once a tick, and
## instanced into `host` when it has arrived; a chunk more than `keep` chunks away is freed. `warm(x)` loads the chunks round x at once
## (the place's first frame, inside an authored beat: never mid-run).

signal chunk_in(i: int, node: Node2D)
signal chunk_out(i: int)

var chunks: Array[Dictionary] = []
var host: Node2D = null
var focus: Node2D = null
var ahead: int = 1  ## chunks wanted on each side of the current one
var keep: int = 2  ## a chunk farther than this from the current one is freed
var live: Dictionary[int, Node2D] = {}
var pending: Dictionary[int, String] = {}
var log: Array[String] = []  ## tests and the probe: "in 2", "out 0", "stall 3"
var stalls: int = 0  ## ticks the current chunk was wanted and not yet in
var current: int = -1


## The index of the chunk holding world x (the nearest end when outside).
func index_at(x: float) -> int:
	if chunks.is_empty():
		return -1
	for i: int in chunks.size():
		if x < float(chunks[i].get("x1", 0.0)):
			return i
	return chunks.size() - 1


## The chunks round x, loaded now (synchronous): the place's first frame.
func warm(x: float) -> void:
	var c: int = index_at(x)
	for i: int in range(c - ahead, c + ahead + 1):
		if i >= 0 and i < chunks.size() and not live.has(i):
			var ps: PackedScene = load(String(chunks[i]["path"])) as PackedScene
			_in(i, ps)
	current = c


func _physics_process(_d: float) -> void:
	if focus == null or host == null or chunks.is_empty():
		return
	step(focus.global_position.x)


## One tick of the window at world x (the probe and the tests call it directly).
func step(x: float) -> void:
	var c: int = index_at(x)
	current = c
	for i: int in range(c - ahead, c + ahead + 1):
		if i < 0 or i >= chunks.size() or live.has(i):
			continue
		var path: String = String(chunks[i]["path"])
		if not pending.has(i):
			if ResourceLoader.load_threaded_request(path, "PackedScene", false) == OK:
				pending[i] = path
			else:
				_in(i, load(path) as PackedScene)
				continue
		var st: int = ResourceLoader.load_threaded_get_status(path)
		if st == ResourceLoader.THREAD_LOAD_LOADED:
			pending.erase(i)
			_in(i, ResourceLoader.load_threaded_get(path) as PackedScene)
		elif st == ResourceLoader.THREAD_LOAD_FAILED or st == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			pending.erase(i)
			_in(i, load(path) as PackedScene)
		elif i == c:
			stalls += 1
			log.append("stall %d" % i)
	var gone: Array[int] = []
	for k: int in live:
		if absi(k - c) > keep:
			gone.append(k)
	for k: int in gone:
		var n: Node2D = live[k]
		live.erase(k)
		if is_instance_valid(n):
			n.queue_free()
		log.append("out %d" % k)
		chunk_out.emit(k)


func _in(i: int, ps: PackedScene) -> void:
	if ps == null or host == null:
		return
	var n: Node2D = ps.instantiate() as Node2D
	if n == null:
		return
	n.name = "Chunk%d" % i
	n.position = Vector2(float(chunks[i].get("x0", 0.0)), float(chunks[i].get("y0", 0.0)))
	host.add_child(n)
	live[i] = n
	log.append("in %d" % i)
	chunk_in.emit(i, n)
