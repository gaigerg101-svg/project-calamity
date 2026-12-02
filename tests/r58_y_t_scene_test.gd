extends GdUnitTestSuite
## Run 58 lane Y (the lead 12:27: a trial walk on Y1 + T logged 180,000 SCRIPT ERRORs from a TrainerArt whose setup had failed): lane T's REAL
## tutorial scene dressed by R58TutorialArt runs 120 physics ticks in several rooms with no engine error (gdUnit counts every error logged
## during the test), every TrainerArt that exists has its drawing, every gate has its arch, and every T trainer either has a drawing of
## mine or keeps T's own (never invisible). Loaded by path: on a branch without T's scene the cases pass with nothing to dress (main has it).
## Pins WORLD > R58 TUTORIAL ON (the scene is only reached with it) and restores it after.

const SCENE: String = "res://rooms/story/tutorial58/tutorial58.tscn"
const T58_PATH: String = "res://rooms/story/tutorial58/tutorial58.gd"
const ROOMS: Array[int] = [0, 3, 4, 7, 9, 10, 11, 14]

var room: Node2D = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	R58Scope.register_f2()
	F2Tunables.set_value(&"r58_tutorial", true)
	R58TutorialArt.last = null


func after_test() -> void:
	_free_stray_keys()
	if room != null and is_instance_valid(room):
		if room.get_parent() != null:
			room.get_parent().remove_child(room)
		room.free()
	room = null
	Kit.force_active = -1
	R58TutorialArt.last = null
	F2Tunables.end_test()


func _open(i: int) -> bool:
	if not ResourceLoader.exists(SCENE) or not ResourceLoader.exists(T58_PATH):
		return false
	Kit.reset_for_test()
	Kit.force_active = 1
	Kit.reset_story()
	var t58: GDScript = load(T58_PATH) as GDScript
	t58.call(&"set_jump_lesson", i)
	room = (load(SCENE) as PackedScene).instantiate() as Node2D
	get_tree().root.add_child(room)
	return true


## StorySpar (rooms/story/street.gd) builds `keys` (an OpeningKeyPrompt) at construction and the tutorial's path never adds it: free it
## with the room so the suite counts no orphan of T's (8 rooms = the 8 orphans this suite reported; not lane Y's art: the same with it off).
func _free_stray_keys() -> void:
	if room == null:
		return
	var k: Variant = room.get(&"keys")
	if k is Node and is_instance_valid(k) and not (k as Node).is_inside_tree():
		(k as Node).free()


func _ticks(n: int) -> void:
	for _i: int in n:
		await get_tree().physics_frame


func test_t_rooms_run_120_ticks_dressed_without_errors() -> void:
	for i: int in ROOMS:
		if not _open(i):
			return  # T's scene is not on this branch: nothing to dress
		await _ticks(120)
		var art: R58TutorialArt = room.get_node_or_null(^"R58TutorialArt") as R58TutorialArt
		assert_object(art).override_failure_message("room %d dressed" % i).is_not_null()
		art.dress_all()
		await _ticks(10)
		for c: Node in art.get_children():
			if c is R58TutorialArt.TrainerArt:
				assert_object((c as R58TutorialArt.TrainerArt).sp).override_failure_message("room %d: a TrainerArt without a drawing" % i).is_not_null()
			if c is R58TutorialArt.GateArt:
				assert_object((c as R58TutorialArt.GateArt).arch).override_failure_message("room %d: a gate without its arch" % i).is_not_null()
		for n: Node in room.get_tree().get_nodes_in_group(&"r58t_trainer"):
			if not room.is_ancestor_of(n):
				continue
			var drawn: bool = art._drawn.has(n.get_instance_id())
			var own: bool = (n as CanvasItem).self_modulate.a > 0.0
			assert_bool(drawn or own).override_failure_message("room %d: trainer %s is invisible (no drawing, its own hidden)" % [i, String(n.get_meta(&"kind", "?"))]).is_true()
		_free_stray_keys()
		room.get_parent().remove_child(room)
		room.free()
		room = null
		await _ticks(2)
