extends Node
## Run 58 T, check (d) (docs/goal58/TUTORIAL_DESIGN.md v3 section 5, finding 25): one still per lesson at tick 30 of its room (after the
## camera's slide; the plate and the lit thing on screen), at 1x, under NEUTRAL names (grid_NN.png in a shuffled order) in --out, plus a
## key file (key_r58t.json: grid -> lesson) that is NEVER given to a reader. The lead makes the reader set with tools/r56/reader_set.py.
## Windowed (it renders): `python tools/r58t/check.py d` runs it with a window.

const T58: GDScript = preload("res://rooms/story/tutorial58/tutorial58.gd")
const SCENE: String = "res://rooms/story/tutorial58/tutorial58.tscn"
const SHOT_F: int = 30

var out_dir: String = ""
var order: Array[int] = []
var k: int = -1
var room: Node2D = null
var f: int = 0
var key: Dictionary = {}


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.trim_prefix("--out=").get_base_dir().path_join("readers")
	if out_dir == "":
		out_dir = ProjectSettings.globalize_path("res://proofs/r58/t/readers")
	DirAccess.make_dir_recursive_absolute(out_dir)
	F2Tunables.persist = false
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN  # the pointer's cross is not part of a still
	RecordMode.launched = true  # the game's own aiming cross (game/ui/reticle.gd) hides only in a clean take: without these two lines it sat in all 17 stills (the lead's final reader set, 17:40)
	RecordMode.state = &"clean"
	var n: int = 15
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/story/r58_tutorial.json"))
	if data is Dictionary:
		n = ((data as Dictionary).get("rooms", []) as Array).size()
	for i: int in n:
		order.append(i)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 5803
	for i: int in range(order.size() - 1, 0, -1):  # a fixed shuffle: neutral names that do not follow the lesson order
		var j: int = rng.randi_range(0, i)
		var t: int = order[i]
		order[i] = order[j]
		order[j] = t
	var ring_room: int = -1
	if data is Dictionary:
		var rs: Array = (data as Dictionary).get("rooms", []) as Array
		for r_i: int in rs.size():
			if String((rs[r_i] as Dictionary).get("id", "")) == "spar":
				ring_room = r_i
	var ring: int = order.find(ring_room)
	if ring >= 0:  # the ring last: its greeting line (a story label) must not hang over the other stills
		order.remove_at(ring)
		order.append(ring_room)
	_next()


func _next() -> void:
	if room != null:
		room.queue_free()
		room = null
	k += 1
	if k >= order.size():
		var fa: FileAccess = FileAccess.open(out_dir.path_join("key_r58t.json"), FileAccess.WRITE)
		if fa != null:
			fa.store_string(JSON.stringify(key, "  "))
			fa.close()
		print("CHECK_D stills=%d dir=%s" % [order.size(), out_dir])
		Kit.force_active = -1
		get_tree().quit(0)
		return
	Kit.reset_for_test()
	Kit.force_active = 1
	Kit.reset_story()
	T58.set_jump_lesson(order[k])
	room = (load(SCENE) as PackedScene).instantiate() as Node2D
	add_child(room)
	f = 0


func _process(_d: float) -> void:
	if room == null:
		return
	f += 1
	if f == SHOT_F:
		var img: Image = get_viewport().get_texture().get_image()
		var name: String = "grid_%02d.png" % (k + 1)
		img.save_png(out_dir.path_join(name))
		key[name] = "%d %s" % [order[k] + 1, String(room.call(&"room_id", order[k]))]
		print("R58T still %s" % name)
	elif f > SHOT_F + 2:
		_next()
