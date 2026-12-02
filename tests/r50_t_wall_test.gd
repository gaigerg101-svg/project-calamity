extends GdUnitTestSuite
## Run 50 lane T (the lead, 19:25: a forced wall launch clung on the east wall 950 px from the hero, off his screen for the whole tell, and crossed 1216 px to the
## west wall): with R50 TELEGRAPHS both faces of the launch are on the hero's screen (his x +- 320, the cling's body inside it), LAUNCH_MIN_PX..launch_max_px
## apart, the clung one within a run of where he stands or lands; the launch flies to that far face (never Run 49's farthest wall); with the row OFF, Run 49's picks.

var boss: RimefangR46 = null
var arena: Node2D = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.register_r49()
	F2Tunables.register_r50()
	F2Tunables.set_value(&"r49_den", false)
	F2Tunables.set_value(F2Tunables.R50_TELEGRAPHS, true)
	RimefangR46._r50_cached_key = -1
	RimefangR46.seen.clear()


func after_test() -> void:
	for n: Node in [boss, arena]:
		if n != null and is_instance_valid(n):
			n.free()
	boss = null
	arena = null
	RimefangR46._den_active = false
	RimefangR46._r50_cached_key = -1
	RimefangR46.seen.clear()
	F2Tunables.end_test()


func _den() -> RimefangR46:
	arena = StubDen.new()
	add_child(arena)
	boss = RimefangR46.make_for(arena) as RimefangR46
	add_child(boss)
	return boss


func _on_screen(f: Dictionary, hx: float) -> bool:
	var x: float = (f["pos"] as Vector2).x
	var body_in: bool = x + 96.0 <= hx + 320.0 if f.get("kind", &"wall_l") == &"wall_l" else x - 96.0 >= hx - 320.0
	return x >= hx - 312.0 and x <= hx + 312.0 and body_in


func test_a_launch_is_real_or_none() -> void:
	var b: RimefangR46 = _den()
	b.geo.launch_max_px = 520.0
	# the den's yard (32 / 144-208 pillar / 1248): every Run 49 launch there crossed the pillar or ran 1000+ px: with R50 there is no pair at all
	for hx: float in [100.0, 300.0, 640.0, 1000.0]:
		for bx: float in [300.0, 640.0, 1100.0]:
			b._pos = Vector2(bx, 1000.0)
			b.mv.clear()
			var pair: Dictionary = b.r50_wall_pair_for(Vector2(hx, 1000.0))
			if pair.is_empty():
				continue
			var fa: Dictionary = pair["from"] as Dictionary
			var fb: Dictionary = pair["far"] as Dictionary
			var ax: float = (fa["pos"] as Vector2).x
			var bx2: float = (fb["pos"] as Vector2).x
			assert_bool(_on_screen(fa, hx)).override_failure_message("hero %d: the clung face %s off his screen" % [hx, str(fa["pos"])]).is_true()
			assert_float(absf(bx2 - ax)).is_between(R46Geo.LAUNCH_MIN_PX, 520.0)
			assert_bool((bx2 > ax) == (fa.get("kind", &"wall_l") == &"wall_l")).override_failure_message("launched INTO its own face %s -> %s" % [str(fa["pos"]), str(fb["pos"])]).is_true()
			for pl: Dictionary in b.geo.pillars:
				assert_bool(float(pl.get("x1", 0.0)) > minf(ax, bx2) + 1.0 and float(pl.get("x0", 0.0)) < maxf(ax, bx2) - 1.0).override_failure_message("%s -> %s crosses a pillar" % [str(fa["pos"]), str(fb["pos"])]).is_false()
	assert_bool(b.r50_wall_pair_for(Vector2(300.0, 1000.0)).is_empty()).override_failure_message("the yard has no real launch").is_true()


func test_a_wide_room_has_its_pair_on_screen() -> void:
	var b: RimefangR46 = _den()
	b.geo.launch_max_px = 520.0
	(arena as StubDen).wide = true
	b.geo.load_phase(1)
	b._apply_geo()
	b._pos = Vector2(1100.0, 1000.0)
	var pair: Dictionary = b.r50_wall_pair_for(Vector2(700.0, 1000.0))
	assert_bool(pair.is_empty()).override_failure_message("a face at 432 (pillar east side) and one at 848 (pillar west side), 416 apart, open floor between: a real launch").is_false()
	if not pair.is_empty():
		assert_bool(_on_screen(pair["from"] as Dictionary, 700.0)).is_true()


class StubDen:
	extends Node2D
	signal collapsed(id: StringName)
	var cam: Camera2D = null

	func _ready() -> void:
		cam = Camera2D.new()
		cam.position = Vector2(640, 900)
		add_child(cam)

	func is_den() -> bool:
		return true

	func set_phase(_n: int) -> void:
		pass

	func collapse(_id: String) -> void:
		pass

	func segment_rect(_n: int) -> Rect2:
		return Rect2(0, 0, 1280, 1080)

	func boss_spawn(_n: int) -> Vector2:
		return Vector2(1100, 1000)

	func anchors_for_phase(_n: int) -> Array:
		return []

	var wide: bool = false

	func perches(_n: int) -> Array:
		var out: Array = [{"pos": [336, 1000], "kind": "floor", "x0": 32, "x1": 1248}, {"pos": [32, 512], "kind": "wall_l", "y0": 24, "y1": 1000},
			{"pos": [1248, 512], "kind": "wall_r", "y0": 24, "y1": 1000},
			{"pos": [176, 780], "kind": "pillar", "id": "pillar_w", "x0": 144, "x1": 208, "y0": 560, "y1": 1000}]
		if wide:
			out = [{"pos": [336, 1000], "kind": "floor", "x0": 32, "x1": 1248}, {"pos": [32, 512], "kind": "wall_l", "y0": 24, "y1": 1000},
				{"pos": [1248, 512], "kind": "wall_r", "y0": 24, "y1": 1000},
				{"pos": [400, 780], "kind": "pillar", "id": "pillar_a", "x0": 368, "x1": 432, "y0": 560, "y1": 1000},
				{"pos": [880, 780], "kind": "pillar", "id": "pillar_b", "x0": 848, "x1": 912, "y0": 560, "y1": 1000}]
		return out
