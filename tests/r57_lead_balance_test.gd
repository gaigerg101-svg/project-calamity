extends GdUnitTestSuite
## Run 57 lead: the balance stage's reader and its counts, proven on the FAKE boss (tools/r57/fake_boss.gd) before lane W's boss lands.
## (1) the reader names each fake tell from the drawn pose + marks alone, and never on a tick with no mark of its shape on screen;
## (2) a hit with no live mark over his hurt rect is counted as unmarked; a live mark (rect or poly) is marked;
## (3) a death row carries the last tell the reader named.

const READER: String = "res://tools/r57/boss_reader.gd"
const STAGE: String = "res://tools/r57/boss_balance.gd"
const ARENA: String = "res://tools/r57/fake_arena.gd"
const WANT: Dictionary = {"mortar": "floor_rings", "ram": "ram_stripe", "leg_sweep": "low_kick", "belly_drop": "belly_hiss"}

var _arena: Node = null


func before_test() -> void:
	F2Tunables.persist = false
	CheatsPage.register_f2()
	F2Tunables.set_value(CheatsPage.GOD, false)


func after_test() -> void:
	if _arena != null and is_instance_valid(_arena):
		var h: Hero = _arena.get(&"hero") as Hero
		if h != null and is_instance_valid(h):
			MoveKit.drop(h)
		if _arena.get_parent() != null:
			_arena.get_parent().remove_child(_arena)
		_arena.free()
	_arena = null


func _reader() -> RefCounted:
	return (load(READER) as GDScript).new("") as RefCounted  # the built-in table: the test does not depend on W's json


func test_reader_names_each_tell_from_marks_only() -> void:
	_arena = (load(ARENA) as GDScript).call(&"build", get_tree(), 1, Vector2(800.0, 296.0)) as Node
	var hero: Hero = _arena.get(&"hero") as Hero
	var boss: Node2D = _arena.get(&"boss") as Node2D
	hero.max_hp = 999
	hero.hp = 999
	(boss.get(&"force_moves") as Array).assign([&"mortar", &"ram", &"leg_sweep", &"belly_drop"])
	var rd: RefCounted = _reader()
	var starts: Array[String] = []
	boss.connect(&"move_started", func(id: StringName) -> void: starts.append(String(id)))  # labels only: the test's answer key
	await get_tree().physics_frame
	boss.call(&"begin_fight")
	var named: Dictionary = {}  ## move (the key) -> the first tell named during it
	var bad_ticks: int = 0
	var view: Rect2 = Rect2(Vector2(232.0, 0.0), Vector2(1280.0, 360.0))
	for i: int in 1400:
		await get_tree().physics_frame
		var fresh: Array[String] = rd.call(&"read", boss, view) as Array[String]
		var ms: Array = boss.call(&"danger_marks") as Array
		for tn: String in fresh:
			var shape: String = String(((rd.get(&"tells") as Dictionary)[tn] as Dictionary)["shape"])
			var drawn: bool = false
			for v: Variant in ms:
				if String((v as Dictionary)["shape"]) == shape:
					drawn = true
			if not drawn:
				bad_ticks += 1
			if not starts.is_empty() and not named.has(starts[starts.size() - 1]):
				named[starts[starts.size() - 1]] = tn
		if named.size() >= 4:
			break
	assert_int(bad_ticks).is_equal(0)
	for mv: String in WANT.keys():
		assert_str(String(named.get(mv, ""))).is_equal(String(WANT[mv]))
	# blind: the same boss with its marks off his screen names nothing
	var rd2: RefCounted = _reader()
	(boss.get(&"force_moves") as Array).assign([&"mortar"])
	var far: Rect2 = Rect2(Vector2(-5000.0, 0.0), Vector2(640.0, 360.0))
	var any: int = 0
	for i: int in 200:
		await get_tree().physics_frame
		any += (rd2.call(&"read", boss, far) as Array).size()
	assert_int(any).is_equal(0)


func test_unmarked_hit_is_counted() -> void:
	var rd: RefCounted = _reader()
	var hurt: Rect2 = Rect2(Vector2(100.0, 248.0), Vector2(20.0, 48.0))
	var warn_only: Array = [{"rect": Rect2(90.0, 256.0, 60.0, 40.0), "kind": &"red", "stage": &"warn", "shape": &"rings"}]
	var live_far: Array = [{"rect": Rect2(400.0, 256.0, 60.0, 40.0), "kind": &"red", "stage": &"live", "shape": &"rings"}]
	var live_on: Array = [{"rect": Rect2(90.0, 256.0, 60.0, 40.0), "kind": &"red", "stage": &"live", "shape": &"rings"}]
	var cone_poly: Array = [{"rect": Rect2(0.0, 0.0, 400.0, 300.0), "kind": &"red", "stage": &"live", "shape": &"cone",
		"poly": PackedVector2Array([Vector2(300.0, 100.0), Vector2(0.0, 0.0), Vector2(0.0, 60.0)])}]  # its box covers him, its polygon does not
	assert_bool(bool(rd.call(&"live_mark_over", warn_only, hurt))).is_false()
	assert_bool(bool(rd.call(&"live_mark_over", live_far, hurt))).is_false()
	assert_bool(bool(rd.call(&"live_mark_over", live_on, hurt))).is_true()
	assert_bool(bool(rd.call(&"live_mark_over", cone_poly, hurt))).is_false()
	var st: GDScript = load(STAGE) as GDScript
	var hs: Array[Dictionary] = [{"tick": 10, "move": "mortar", "tell": "floor_rings", "ticks_tell_to_hit": 40, "marked": true},
		{"tick": 90, "move": "ram", "tell": "", "ticks_tell_to_hit": -1, "marked": false}]
	assert_int(int(st.call(&"count_unmarked", hs))).is_equal(1)


func test_death_row_carries_the_last_named_tell() -> void:
	_arena = (load(ARENA) as GDScript).call(&"build", get_tree(), 2, Vector2(860.0, 296.0))  # under the belly (the fake boss stands at 872) as Node
	var hero: Hero = _arena.get(&"hero") as Hero
	var boss: Node2D = _arena.get(&"boss") as Node2D
	hero.max_hp = 5
	hero.hp = 5
	(boss.get(&"force_moves") as Array).assign([&"belly_drop"])
	var stage: Node = (load(STAGE) as GDScript).new() as Node
	stage.set(&"autorun", false)
	_arena.add_child(stage)
	var rd: RefCounted = _reader()
	stage.set(&"reader", rd)
	stage.set(&"boss", boss)
	stage.set(&"hero", hero)
	stage.set(&"bot", RefCounted.new())
	var cb: Callable = Callable(stage, &"_on_hurt")
	Events.hero_hurt.connect(cb)
	var st_list: Array = stage.get(&"starts") as Array
	var nl: Array = stage.get(&"named_log") as Array
	var on_move: Callable = func(_b: Node, id: StringName) -> void: st_list.append({"move": String(id), "start": int(rd.get(&"tick")), "tell": "", "at": -1, "phase": 1})
	Events.boss_move_started.connect(on_move)
	await get_tree().physics_frame
	boss.call(&"begin_fight")
	var view: Rect2 = Rect2(Vector2(232.0, 0.0), Vector2(1280.0, 360.0))
	for i: int in 400:
		await get_tree().physics_frame
		for tn: String in (rd.call(&"read", boss, view) as Array[String]):
			nl.append({"tick": int(rd.get(&"tick")), "tell": tn})
		if not (stage.get(&"hits") as Array).is_empty():
			break
	Events.hero_hurt.disconnect(cb)
	Events.boss_move_started.disconnect(on_move)
	var hs: Array[Dictionary] = stage.get(&"hits") as Array[Dictionary]
	assert_int(hs.size()).is_greater(0)
	var row: Dictionary = (load(STAGE) as GDScript).call(&"death_row", hs) as Dictionary
	assert_str(String(row.get("tell_of_killing_move", ""))).is_equal("belly_hiss")
	assert_str(String(row.get("move", ""))).is_equal("belly_drop")
	assert_bool(bool(row.get("hit_had_live_mark", false))).is_true()
	assert_int(int(row.get("ticks_tell_to_hit", -1))).is_between(20, 30)  # the fake's mark shows on tick 8, the drop lands on 34
