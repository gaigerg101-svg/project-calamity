extends GdUnitTestSuite
## Run 17 lane A: the Hall at the bar.
##   * its move list is 4 attacks (the Snatch, the Rake, the Grasp, the Volley) + the Last Snatch; nothing cut can be picked;
##   * every attack shows a crimson danger mark at the EXACT size of its hitbox at least 30 ticks before it is active, and the live hitbox
##     (or hazard) is inside the marked box on every active tick;
##   * the contract's tells are never under 30 and the mark never starts before tick 8 (the body reads first).

const ROOM: String = "res://rooms/finale/finale.tscn"
const HALL: Array[StringName] = [&"lunge", &"rake", &"grasp", &"volley"]

var _room: FinaleRoom
var _hero: Hero
var _d: DesireFinale


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.set_value(&"tall_form_r18", false)  # Run 18 A: this suite pins the pre-Run 18 phases (the R18 forms have their own suites)
	F2Tunables.set_value(&"crawl_r18", false)
	F2Tunables.set_value(&"sky_r18", false)
	HeroHud.enabled = false
	GameState.reset()
	Projectile.clear_pool()
	FinaleRoom.start_checkpoint = 1
	FinaleRoom.skip_beats = true


func after_test() -> void:
	if is_instance_valid(_room):
		_room.get_parent().remove_child(_room)
		_room.queue_free()
	FinaleRoom.skip_beats = false
	HeroHud.enabled = true
	GameState.reset()
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _load() -> void:
	if is_instance_valid(_room):
		_room.get_parent().remove_child(_room)
		_room.queue_free()
	_room = (load(ROOM) as PackedScene).instantiate() as FinaleRoom
	_room.name = "World"
	get_tree().root.add_child(_room)
	_hero = _room.hero
	_d = _room.desire
	await _wait(3)
	F2Tunables.set_value(&"desire_ai", false)


func test_hall_list() -> void:
	var hall: Dictionary = DesireMoves.moves_raw().get("hall_r17", {}) as Dictionary
	assert_array(hall.get("attacks", []) as Array).contains_exactly(["lunge", "rake", "grasp", "volley"])
	var table: Array = ((DesireMoves.brain_json().get("table", {}) as Dictionary).get("chamber", []) as Array)
	for e: Variant in table:
		assert_bool(HALL.has(StringName(String((e as Dictionary).get("id", ""))))).is_true()
	for c: Variant in (hall.get("cut", []) as Array):
		assert_bool(DesireMoves.built(StringName(String(c)))).override_failure_message("%s is cut from the Hall" % String(c)).is_false()
	assert_bool((DesireMoves.brain_json().get("setpiece", {}) as Dictionary).has("chamber")).is_false()
	# Run 17 (09:55): the Hall's one string is the Rake's two sweeps (Rake, Backhand) under one mark, nothing else
	var st: Dictionary = (DesireMoves.brain_json().get("strings", {}) as Dictionary).get("chamber", {}) as Dictionary
	var seq: Array = DesireMoves.move_json(StringName(String(st.get("id", "")))).get("sequence", []) as Array
	assert_int(seq.size()).is_equal(2)
	assert_str(String((seq[0] as Dictionary)["move"])).is_equal("rake")
	assert_str(String((seq[1] as Dictionary)["move"])).is_equal("rake_back")
	for id: StringName in HALL + [&"last_gift"]:
		var mv: Dictionary = DesireMoves.resolve(id)
		assert_int(int(mv["hit_on"])).override_failure_message("%s tell" % id).is_greater_equal(30)
		assert_int(int(mv["mark_from"])).override_failure_message("%s: the body reads first" % id).is_greater_equal(8)
		assert_int(int(mv["hit_on"]) - int(mv["mark_from"])).override_failure_message("%s: marked 30 ticks before" % id).is_greater_equal(30)


## Play each Hall attack at him and check its mark against what really hurts.
func test_marks_cover_every_blow() -> void:
	for id: StringName in HALL:
		for gap: float in [90.0, 180.0]:
			await _load()
			_hero.invulnerable = true
			_d._fx = clampf(_hero.global_position.x + gap, _d.bounds.x, _d.bounds.y)
			_d._snap()
			await _wait(2)
			_d.start_attack(id)
			var mv: Dictionary = _d.mv
			var from: int = int(mv["mark_from"])
			var on: int = int(mv["hit_on"])
			var off: int = int(mv["hit_off"])
			var first_seen: int = -1
			var outside: int = 0
			var checked: int = 0
			for f: int in range(1, off + 4):
				await _wait(1)
				var marks: Array[Node] = get_tree().get_nodes_in_group(&"desire_danger_mark")
				if first_seen < 0 and not marks.is_empty():
					first_seen = _d.runner.frame
				if _d.marks_shown.is_empty():
					continue
				var rs: Array = _d.marks_shown[-1]["rects"] as Array
				var live: Array[Rect2] = []
				if _d.hitbox.active:
					live.append(_d.hitbox.global_rect())
				for hz: Node in get_tree().get_nodes_in_group(DesireHazards.GROUP):
					if hz is DesireBurst and (hz as DesireBurst).standing():
						live.append((hz as DesireBurst).rect())
				for lr: Rect2 in live:
					checked += 1
					var inside: bool = false
					for r: Variant in rs:
						if (r as Rect2).grow(2.0).encloses(lr):
							inside = true
					if not inside:
						outside += 1
						print("[r17a hall] %s gap %d: live %s outside the marks %s" % [id, int(gap), str(lr), str(rs)])
			print("[r17a hall] %s gap %d: mark from tick %d, blow on %d (%d ticks of warning); %d live boxes checked, %d outside" % [id, int(gap), first_seen, on, on - first_seen, checked, outside])
			assert_int(first_seen).override_failure_message("%s: no mark" % id).is_greater(0)
			assert_int(on - first_seen).override_failure_message("%s: marked %d ticks before" % [id, on - first_seen]).is_greater_equal(29)
			assert_int(outside).override_failure_message("%s: the blow hurt outside its mark" % id).is_equal(0)
