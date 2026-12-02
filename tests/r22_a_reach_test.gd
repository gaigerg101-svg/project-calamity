extends GdUnitTestSuite
## Run 22 lane A (item 6, the hero in the Trials): can the hero reach every platform of lane C's three rooms (data/trials.json)? Measures his real jump in an arena (apex of a held jump,
## apex with the double jump, how far a running jump travels at the apex height of a ledge) and walks the rooms' surfaces: a platform is reachable from the floor or from a platform he can
## already stand on when it is at most one single jump up and the gap is within a running jump. Numbers first: prints the measured reach and each room's chain.

var _hero: Hero


func before_test() -> void:
	GameSettings.reset_store()
	F2Tunables.clear_for_test()
	Loadout.reset_to_defaults()
	Loadout.persist = false
	HeroHud.enabled = false
	Hero.body_new()
	F2Tunables.set_value(&"hero_body_new", true)


func after_test() -> void:
	for a: StringName in [&"move_right", &"jump"]:
		Input.action_release(a)
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	Loadout.reset_to_defaults()
	GameSettings.reset_store()
	HeroHud.enabled = true
	F2Tunables.end_test()


## The height (px above the floor) of a held jump (jump held 30 ticks) on each of 120 ticks, and the run speed.
func _measure() -> Array:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	for _i: int in 30:
		await get_tree().physics_frame
	var y0: float = _hero.global_position.y
	var hs: Array[float] = []
	Input.action_press(&"jump")
	for t: int in 120:
		await get_tree().physics_frame
		if t == 30:
			Input.action_release(&"jump")
		hs.append(y0 - _hero.global_position.y)
	Input.action_release(&"jump")
	MoveKit.drop(_hero)
	_hero = null
	return [hs, _hero_run_speed()]


## How far (px) a running jump carries him before it falls back below a ledge `rise` px above his feet (the last tick the jump is still above it, at the run speed).
static func reach(hs: Array, rise: float, speed: float) -> float:
	var last: int = -1
	for t: int in hs.size():
		if float(hs[t]) >= rise:
			last = t
	return float(last + 1) * speed / 60.0 if last >= 0 else 0.0


func _hero_run_speed() -> float:
	var h: Hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	var v: float = h.run_speed()
	MoveKit.drop(h)
	return v


func test_every_platform_of_the_three_rooms_is_a_running_jump_from_one_he_can_stand_on() -> void:
	var m: Array = await _measure()
	var hs: Array = m[0] as Array
	var speed: float = float(m[1])
	var apex: float = 0.0
	for h: Variant in hs:
		apex = maxf(apex, float(h))
	print("R22A reach: held jump apex %.0f px; carries %.0f px at a 48 px ledge, %.0f px at 60, %.0f px at 72 (run %.0f px/s)" % [apex, reach(hs, 48.0, speed), reach(hs, 60.0, speed), reach(hs, 72.0, speed), speed])
	assert_float(apex).override_failure_message("a held jump is only %.0f px" % apex).is_greater(60.0)
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/trials.json")) as Dictionary
	for r: Variant in data["rooms"] as Array:
		var room: Dictionary = r as Dictionary
		var floor_y: float = float(room["floor_y"])
		var surfaces: Array = [{"x0": -9999.0, "x1": 99999.0, "y": floor_y}]
		var todo: Array = []
		for p: Variant in room.get("platforms", []) as Array:
			var a: Array = p as Array
			todo.append({"x0": float(a[0]), "x1": float(a[0]) + float(a[2]), "y": float(a[1]), "name": str(a[3])})
		var progressed: bool = true
		while progressed and not todo.is_empty():
			progressed = false
			for t: Dictionary in todo.duplicate():
				for s: Dictionary in surfaces:
					var up: float = float(s["y"]) - float(t["y"])  # + = the platform is higher
					var gap: float = maxf(0.0, maxf(float(t["x0"]) - float(s["x1"]), float(s["x0"]) - float(t["x1"])))
					# the jump must clear the ledge's height and carry across the gap, leaving 10 px of landing (a pixel-perfect jump is not a platform)
					if up <= apex - 8.0 and gap <= reach(hs, maxf(up, 0.0) + 4.0, speed) - 10.0:
						surfaces.append(t)
						todo.erase(t)
						progressed = true
						break
			# Run 24 lead (RETIRE_LIST R24-L3): a chain-only room (BEGIN only, after the Yard's shrine gave the grapple) may hang a platform
			# under one of its hook rings: a ring within the grapple's reach (240 px) of a surface he stands on, the platform's top under
			# the ring and within 48 px of it sideways (he lets go and drops onto it). TRIALS' rooms are still checked by running jumps only.
			if bool(room.get("chain_only", false)):
				for t3: Dictionary in todo.duplicate():
					for hk: Variant in room.get("hooks", []) as Array:
						var ring: Vector2 = Vector2(float((hk as Array)[0]), float((hk as Array)[1]))
						var side: float = maxf(0.0, maxf(float(t3["x0"]) - ring.x, ring.x - float(t3["x1"])))
						if ring.y >= float(t3["y"]) or side > 48.0:
							continue
						for s3: Dictionary in surfaces:
							var near: Vector2 = Vector2(clampf(ring.x, float(s3["x0"]), float(s3["x1"])), float(s3["y"]) - 24.0)
							if near.distance_to(ring) <= 240.0:
								surfaces.append(t3)
								todo.erase(t3)
								progressed = true
								break
						if not todo.has(t3):
							break
		var names: Array[String] = []
		for t2: Dictionary in todo:
			names.append("%s at y %.0f (x %.0f..%.0f)" % [t2["name"], t2["y"], t2["x0"], t2["x1"]])
		print("R22A room %s: %d platforms, not reachable by running jumps: %s" % [room["id"], (room.get("platforms", []) as Array).size(), str(names)])
		assert_array(names).override_failure_message("%s: %s need a double jump, a dash or a different layout" % [room["id"], str(names)]).is_empty()
