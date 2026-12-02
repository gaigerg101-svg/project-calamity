extends GdUnitTestSuite
## Run 18 lane A: phase 2, the monster in the Cloister (docs/design/DESIRE_FIGHT.md section 0.3).
##   - the Cloister runs the crawl (state crawl): it prowls the deck, leaps to the tower face and under the walkway, never hovers;
##   - every attack shows its danger >= 30 ticks before it hurts, in its shape;
##   - no hooks (no grapple ring over the Cloister);
##   - the breach sill is closed once he stands on the deck;
##   - the end: at 0 health the Last Lunge at the edge; parried, it hangs open; holding attack beside it drives the blade in (edge_struck);
##     unparried 3 times, it opens anyway.

const ROOM: String = "res://rooms/finale/finale.tscn"

var _room: FinaleRoom
var _hero: Hero
var _d: DesireFinale


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false
	GameState.reset()
	Projectile.clear_pool()
	FinaleRoom.start_checkpoint = 2
	FinaleRoom.skip_beats = true


func after_test() -> void:
	for a: StringName in [&"move_left", &"move_right", &"attack_a", &"parry"]:
		Input.action_release(a)
	if is_instance_valid(_room):
		_room.get_parent().remove_child(_room)
		_room.queue_free()
	FinaleRoom.start_checkpoint = 1
	FinaleRoom.skip_beats = false
	HeroHud.enabled = true
	GameState.reset()
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _load() -> void:
	_room = (load(ROOM) as PackedScene).instantiate() as FinaleRoom
	_room.name = "World"
	get_tree().root.add_child(_room)
	_hero = _room.hero
	_d = _room.desire
	await _wait(3)
	_hero.invulnerable = true
	_hero.global_position = Vector2(1900.0, float(FinaleRoom.LEDGE_Y) - 1.0)
	for i: int in 240:
		await _wait(1)
		if _d.state == &"crawl":
			break


func test_the_cloister_is_the_crawling_monster() -> void:
	await _load()
	assert_str(String(_d.state)).is_equal("crawl")
	var on_deck: int = 0
	var surfaces: Dictionary = {}
	for i: int in 900:
		await _wait(1)
		surfaces[String(_d.crawl.surface)] = true
		if _d.crawl.surface == &"deck" and _d.crawl.move == &"" and absf(_d.global_position.y - _d.floor_y) <= 1.0:
			on_deck += 1
	print("[r18a crawl] surfaces seen in 15 s: %s; on the deck %d ticks" % [str(surfaces.keys()), on_deck])
	assert_int(on_deck).override_failure_message("it crawls the deck (its node on the deck, never hovering)").is_greater(60)
	assert_bool(surfaces.has("wall") or surfaces.has("under") or surfaces.has("air")).override_failure_message("it leaps off the deck").is_true()


func test_every_attack_marks_its_danger_early() -> void:
	await _load()
	for id: StringName in [&"rake", &"grasp", &"stoop", &"scythe", &"spit", &"rain"]:
		_d.crawl.gap = 9999
		_d.crawl.relocate_in = 9999
		_d.marks_shown.clear()
		_d.crawl._start(id)
		var first: int = -1
		var tt: int = 0
		for i: int in 200:
			await _wait(1)
			tt += 1
			if first < 0 and (_d.crawl.strike_rect.has_area() or DesireShot.alive(get_tree()) > 0):
				first = tt
			if first < 0 and id == &"grasp":
				for n: Node in get_tree().get_nodes_in_group(DesireHazards.GROUP):
					if n is DesireBurst and (n as DesireBurst).erupted:
						first = tt
			if _d.crawl.move == &"":
				break
		assert_bool(_d.marks_shown.is_empty()).override_failure_message("%s showed a mark" % id).is_false()
		var m: Dictionary = _d.marks_shown[0]
		print("[r18a crawl] %s: mark %s from tick %d, first danger on %d" % [id, String(m.get("shape", "")), int(m["from"]), first])
		assert_int(first - int(m["from"])).override_failure_message("%s: %d ticks ahead" % [id, first - int(m["from"])]).is_greater_equal(30)
		DesireShot.clear_all(get_tree())
		DesireHazards.clear(get_tree())
		await _wait(20)


func test_no_hooks_and_the_sill_closes() -> void:
	await _load()
	await _wait(30)
	for n: Node in get_tree().get_nodes_in_group(Grapple.RING_GROUP):
		if n is Node2D and (n as CanvasItem).is_visible_in_tree():
			assert_bool(_room.ledge_frame(400.0).has_point((n as Node2D).global_position)).override_failure_message("a hook in the Cloister: %s" % n.get_path()).is_false()
	assert_object(_room.sill_gate).is_not_null()
	assert_int(_room.sill_gate.process_mode).override_failure_message("the sill is shut once he is on the deck").is_equal(Node.PROCESS_MODE_INHERIT)
	# he walks back west: he stops at the foot of step B, never up on the sill
	_d.crawl.gap = 9999
	_d.crawl.relocate_in = 9999
	_hero.global_position = Vector2(1400.0, float(FinaleRoom.LEDGE_Y) - 1.0)
	Input.action_press(&"move_left")
	for i: int in 120:
		await _wait(1)
		if i % 20 == 0:
			Input.action_press(&"jump")
		elif i % 20 == 10:
			Input.action_release(&"jump")
	Input.action_release(&"move_left")
	Input.action_release(&"jump")
	print("[r18a crawl] walking back west he stopped at x %.0f y %.0f" % [_hero.global_position.x, _hero.global_position.y])
	assert_float(_hero.global_position.x).is_greater_equal(float(FinaleRoom.LEDGE_X0) - 8.0)


func test_the_edge_ending_parry_then_hold_attack() -> void:
	F2Tunables.set_value(&"r19_instant_end", false)  # Run 19 A: pins Run 18's ending behind its OFF switch (RETIRE_LIST R14)
	await _load()
	var struck: Array[bool] = [false]
	_d.edge_struck.connect(func() -> void: struck[0] = true)
	_d.health.hp = 0
	_d._check_end()
	assert_bool(_d.crawl.last_on).is_true()
	assert_str(String(_room.stage)).is_equal("offer")
	var pressed: bool = false
	for i: int in 900:
		await _wait(1)
		if struck[0]:
			break
		var ph: StringName = _d.crawl.mv.get("phase", &"") as StringName
		if ph == &"coil" and _d.crawl.t >= 38 and not pressed:
			# he stands in its way and parries the gold lunge
			pressed = true
			Input.action_press(&"parry")
			await _wait(2)
			Input.action_release(&"parry")
		if ph == &"open":
			_hero.global_position.x = _d.global_position.x - 40.0
			Input.action_press(&"attack_a")
	Input.action_release(&"attack_a")
	print("[r18a crawl] the end: struck %s after %d lunges" % [str(struck[0]), _d.crawl.lunges])
	assert_bool(struck[0]).is_true()


## God mode: he walks at it and swings for 20 s on the deck: never inside its drawn body over 2 ticks.
func test_never_inside_the_monster() -> void:
	await _load()
	var run: int = 0
	var worst: int = 0
	for i: int in 1200:
		await _wait(1)
		var dx: float = _d.global_position.x - _hero.global_position.x
		Input.action_release(&"move_left")
		Input.action_release(&"move_right")
		if absf(dx) > 16.0:
			Input.action_press(&"move_right" if dx > 0.0 else &"move_left")
		if i % 9 == 0:
			Input.action_press(&"attack_a")
		elif i % 9 == 2:
			Input.action_release(&"attack_a")
		run = run + 1 if _d.overlaps_hero() else 0
		worst = maxi(worst, run)
	for a: StringName in [&"move_left", &"move_right", &"attack_a"]:
		Input.action_release(a)
	print("[r18a crawl] walk-in for 20 s: at most %d ticks inside its body" % worst)
	assert_int(worst).is_less_equal(2)
