class_name JumpPlacer
extends Node
## Run 34 lane T: the second half of a JUMP TO into the Forest or the Deep Forest. The scene always starts as it does for a player (its landing,
## its streamed screens); once its hero stands, this node puts him at the beat's x, puts down every enemy of the screens behind him (and keeps
## them down: ForestRoom.killed), sets the flags the Forest's beats keep (the dash found, the secret taken), snaps the camera and warms the
## screen's stream, then frees itself. A beat at x = 0 (the Forest's edge) is the game's own landing: nothing moves.
##   JumpPlacer.arm(tree, beat)           waits for the new scene (never the one it replaces)
##   JumpPlacer.place(room, beat)         does the work on a built ForestRoom (the tests call it directly)

const WAIT_F: int = 900  ## a scene that never comes: give up after 15 s

var beat: Dictionary = {}
var old_scene_id: int = 0
var f: int = 0


static func arm(tree: SceneTree, b: Dictionary) -> void:
	if tree == null:
		return
	var p: JumpPlacer = JumpPlacer.new()
	p.name = "JumpPlacer"
	p.beat = b
	p.old_scene_id = tree.current_scene.get_instance_id() if tree.current_scene != null else 0
	p.process_mode = Node.PROCESS_MODE_ALWAYS
	tree.root.add_child.call_deferred(p)


func _physics_process(_d: float) -> void:
	f += 1
	var cs: Node = get_tree().current_scene
	if f > WAIT_F:
		queue_free()
		return
	if cs == null or cs.get_instance_id() == old_scene_id or not (cs is ForestRoom):
		return
	var room: ForestRoom = cs as ForestRoom
	if room.hero == null or room.stream == null or room.ticks < 1:
		return
	if (String(beat.get("kind", "")) == "deep") != (room.data_path == DeepForest.DATA_PATH):
		return  # the wrong place (a Forest still standing while the Deep loads)
	place(room, beat)
	queue_free()


static func chunk_index_at(room: ForestRoom, x: float) -> int:
	var cs: Array = room.rd.get("chunks", []) as Array
	for i: int in cs.size():
		var c: Dictionary = cs[i] as Dictionary
		if x >= float(c.get("x0", 0.0)) and x < float(c.get("x1", 0.0)):
			return i
	return maxi(0, cs.size() - 1)


static func place(room: ForestRoom, b: Dictionary) -> void:
	var x: float = float(b.get("x", 0.0))
	var deep: bool = room.data_path == DeepForest.DATA_PATH
	var edge: bool = x <= 0.0 and not deep  # the game's own landing
	var ci: int = chunk_index_at(room, x)
	if not deep:
		for c: int in mini(int(b.get("clear_chunks", 0)), ci + 1):
			for k: int in 24:
				ForestRoom.killed["Chunk%d:%d" % [c, k]] = true
		for key: Variant in (b.get("killed", []) as Array):
			ForestRoom.killed[String(key)] = true
		for e: Node in room.get_tree().get_nodes_in_group(&"enemies"):
			if e.has_meta(&"forest_key") and ForestRoom.killed.has(String(e.get_meta(&"forest_key"))):
				e.queue_free()
	var lv: ForestLevel = room.level
	if lv != null:
		var fl: Dictionary = b.get("flags", {}) as Dictionary
		if bool(fl.get("dash_taken", false)):
			lv.dash_taken = true
		if bool(fl.get("secret_taken", false)):
			lv.secret_taken = true
		if not edge:
			lv.set(&"_landed_f", 100000)  # his arrival lines belong to the real landing at the edge ("Stay by the river" and his thought)
			if x > ForestLevel.SHRINE_X - 200.0 or int(b.get("clear_chunks", 0)) > 1:
				lv.set(&"_seeped", true)
	if edge:
		return
	var floor_y: float = float(room.rd.get("floor_y", 320.0))
	room.hero.global_position = Vector2(x, floor_y - 2.0)
	room.hero.velocity = Vector2.ZERO
	room.hero.facing = 1
	if room.cam != null:
		room.cam.reset()
	room.stream.warm(x)
	room.stream.step(x)
	if deep and room.encounters != null:
		_deep_behind(room, ci)
		room.encounters.place_now()


## The Deep's arenas and standing enemies on the screens behind him are done: their gates stand open.
static func _deep_behind(room: ForestRoom, ci: int) -> void:
	var enc: DeepEncounters = room.encounters
	for e: Dictionary in enc.encs:
		var idx: int = int(enc._chunk_index.get(String(e.get("chunk", "")), -1))
		if idx >= 0 and idx < ci:
			e["done"] = true
			e["wave"] = 99
			if enc.gated(e):
				(e["gate"] as RootGate).open()
				(e["entry"] as RootGate).open()
			for n: Variant in (e["placed"] as Array):
				if is_instance_valid(n):
					(n as Node).queue_free()
			(e["placed"] as Array).clear()
