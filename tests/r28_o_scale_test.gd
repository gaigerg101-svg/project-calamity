extends GdUnitTestSuite
## Run 28 lane O (docs/goal28/SCALE.md): with F2 STORY > R28 SCALE ON, every standing figure in a story scene stands on the scene's one
## floor line (within 1 px: its drawing's lowest opaque row at its origin, its origin on the floor line) and has a ContactShadow child;
## Corvin's new drawing is the hero's size (standing 48-52 px, seated 34-40 px); the home's furniture (props.json "rule": "furniture") is
## inside SCALE.md's ranges. Each scene is freed in after_test, even after a failed assert.

const SCENES: Array[String] = ["res://rooms/story/home28.tscn", "res://rooms/story/evening.tscn"]
const RANGES: Dictionary = {  # SCALE.md, the play layer: [h_lo, h_hi] (+-2 px)
	"door": [56, 62], "window": [18, 26], "chair": [12, 28], "stool": [10, 14], "table": [20, 22], "table_lamp": [27, 34], "cot": [12, 15], "barrel": [24, 26],
	"crate": [14, 22], "lamp": [9, 12], "hearth": [24, 32], "cupboard": [40, 70], "shelf": [6, 40], "portrait": [10, 30], "sword": [6, 40],
}

var _room: Node = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	Story.headless_on = true
	Story.reset_for_test()
	Story.register_f2()
	F2Tunables.set_value(Story.F2_SCALE, true)
	F2Tunables.set_value(Story.F2_CORVIN, true)
	Story.active = true
	Story.scene_handler = func(_p: String) -> void: pass


func after_test() -> void:
	if is_instance_valid(_room):
		_room.free()
	_room = null
	Story.scene_handler = Callable()
	Story.reset_for_test()
	Story.headless_on = false
	F2Tunables.end_test()


## The drawing's lowest opaque row, relative to its anchor (0 = the row the origin stands on).
func _feet_off(n: Node2D) -> int:
	var id: StringName = n.get(&"npc_id") as StringName
	var art: EnemyArt = NpcArt.get_for(id)
	if art == null:
		return 0
	var clip: StringName = n.get(&"clip") as StringName
	if not art.has_clip(clip):
		clip = &"idle"
	var tex: Texture2D = art.tex(clip, 0)
	if tex == null:
		return 0
	var img: Image = tex.get_image()
	var low: int = -1
	for y: int in img.get_height():
		for x: int in img.get_width():
			if img.get_pixel(x, y).a > 0.5:
				low = y
				break
	return low - art.anchor.y


func test_figures_stand_on_the_floor_with_a_shadow() -> void:
	for path: String in SCENES:
		_room = (load(path) as PackedScene).instantiate()
		add_child(_room)
		for i: int in 8:
			await get_tree().physics_frame
		var fy: float = float(_room.get(&"floor_y"))
		var figs: Array[Node2D] = []
		var h: Node2D = _room.get(&"hero") as Node2D
		if h != null:
			figs.append(h)
		for k: StringName in [&"corvin", &"seren"]:
			var n: Node2D = _room.get(k) as Node2D if k in _room else null
			if n != null and is_instance_valid(n):
				figs.append(n)
		assert_int(figs.size()).override_failure_message("%s: no figures" % path).is_greater(0)
		for n: Node2D in figs:
			var seated_on_step: bool = n.get(&"clip") == &"sit" and path.ends_with("evening.tscn")  # Seren sits on the 3 px doorstep
			assert_float(absf(n.global_position.y - fy)).override_failure_message("%s: %s's feet %.1f vs the floor %.1f" % [path, n.name, n.global_position.y, fy]).is_less_equal(4.0 if seated_on_step else 1.0)
			assert_object(n.get_node_or_null(^"ContactShadow")).override_failure_message("%s: %s has no contact shadow" % [path, n.name]).is_not_null()
			if n.get(&"npc_id") != null:
				assert_int(absi(_feet_off(n))).override_failure_message("%s: %s's drawing floats %d px" % [path, n.name, _feet_off(n)]).is_less_equal(1)
		_room.free()
		_room = null


func test_corvin_is_the_heros_size() -> void:
	var art: EnemyArt = NpcArt.get_for(&"corvin28")
	assert_object(art).is_not_null()
	var img: Image = (load("res://assets/npc/corvin28/corvin28.png") as Texture2D).get_image()
	var heights: Array[int] = []
	for row: int in 2:  # sit, idle
		var top: int = -1
		var bot: int = -1
		for y: int in 64:
			for x: int in 64:
				if img.get_pixel(x, row * 64 + y).a > 0.5:
					if top < 0:
						top = y
					bot = y
		heights.append(bot - top + 1)
	assert_int(heights[0]).override_failure_message("seated %d px" % heights[0]).is_between(34, 40)
	assert_int(heights[1]).override_failure_message("standing %d px" % heights[1]).is_between(48, 52)


func test_the_homes_furniture_is_sized() -> void:
	var p: String = "res://art/arenas/home28/props.json"
	if not FileAccess.file_exists(p):
		return  # the home28 art is not in yet (Run 27's home is the R28 home meanwhile)
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(p)) as Dictionary
	var n: int = 0
	for it: Variant in d.get("items", []) as Array:
		var r: Dictionary = it as Dictionary
		if str(r.get("rule", "")) != "furniture":
			continue
		var kind: String = str(r.get("kind", ""))
		if not RANGES.has(kind):
			continue
		var rg: Array = RANGES[kind] as Array
		var hh: int = int((r.get("rect", [0, 0, 0, 0]) as Array)[3])
		assert_int(hh).override_failure_message("%s (%s) is %d px tall" % [r.get("id", "?"), kind, hh]).is_between(int(rg[0]) - 2, int(rg[1]) + 2)
		n += 1
	assert_int(n).is_greater(0)
