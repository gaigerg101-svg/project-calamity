class_name R60OWarm
extends Node
## Run 60 O (U10: hitches; STORY > R60 OPENING): Story.preload_step loads the next story scene and its space on the main thread inside one
## frame (the road's Forest: 330 ms in Run 59's walk; the home's town). This asks the SAME files of the loader on worker threads
## (load_threaded_request) and, when each is loaded, hands it to Story.preloaded exactly as preload_step would: Story.go then cuts to the
## packed scene as before. Headless (tests, the dummy renderer races threaded textures: R58Warm's note) it falls back to Story.preload_step.
## Use: R60OWarm.step(tree, &"town") instead of Story.preload_step(&"town") (only where the row acts).

static var _node: R60OWarm = null
static var pending: Array[String] = []
static var log: Array[String] = []  ## tests: "ask <path>", "got <path>"


static func step(tree: SceneTree, id: StringName) -> void:
	if tree == null or DisplayServer.get_name() == "headless":
		Story.preload_step(id)
		return
	var paths: Array[String] = []
	var p: String = Story.scene_path(id)
	if p != "":
		paths.append(p)
	var sid: String = Story.place_id("home28" if id == &"home" and Story.scale28() else String(id))
	paths.append(StoryScene.SPACES % sid)
	if id == &"forest":
		paths.append(Story.FOREST)
	for q: String in paths:
		if q == "" or Story.preloaded.has(q) or pending.has(q) or not ResourceLoader.exists(q):
			continue
		if ResourceLoader.load_threaded_request(q, "", false, ResourceLoader.CACHE_MODE_REUSE) == OK:
			pending.append(q)
			log.append("ask " + q)
	if not pending.is_empty() and (_node == null or not is_instance_valid(_node)):
		_node = R60OWarm.new()
		_node.name = "R60OWarm"
		tree.root.add_child.call_deferred(_node)


func _process(_d: float) -> void:
	for q: String in pending.duplicate():
		var st: ResourceLoader.ThreadLoadStatus = ResourceLoader.load_threaded_get_status(q)
		if st == ResourceLoader.THREAD_LOAD_LOADED:
			Story.preloaded[q] = ResourceLoader.load_threaded_get(q)
			pending.erase(q)
			log.append("got " + q)
		elif st == ResourceLoader.THREAD_LOAD_FAILED or st == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			pending.erase(q)
	if pending.is_empty():
		_node = null
		queue_free()
