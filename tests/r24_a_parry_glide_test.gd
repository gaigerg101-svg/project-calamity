extends GdUnitTestSuite
## Run 24 lane A, leftover (the playthrough's 2nd pass, fix 4): the sword parry pressed at full run (the probe: parry_ferrum_r11 drawing 2
## held 19 ticks at 240 px/s in the Loft). The parry keeps his momentum (GG's rule), and the guard has no upper-body cut, so the one standing
## guard drawing slid across the floor. Measured on the drawn body (every body sprite's on-screen x and drawing): the longest run of ticks
## in which the same drawing slides more than 1 px a tick.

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
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	Loadout.reset_to_defaults()
	GameSettings.reset_store()
	HeroHud.enabled = true
	F2Tunables.end_test()


## Runs right, parries at full speed on tick 40 (held 3 ticks), keeps running. Returns the longest same-drawing slide (ticks) and its px.
func _glide() -> Array[int]:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	await get_tree().physics_frame
	var tape: Dictionary = MoveKit.tape(80, {"move_right": [[0, 80]], "parry": [[40, 43]]}, {"preset": "crisp"})
	var bridge: Node = get_tree().root.get_node("Bridge")
	bridge.call("play", tape)
	var prev_sig: String = ""
	var prev_x: float = 0.0
	var run: int = 0
	var run_px: float = 0.0
	var best: int = 0
	var best_px: float = 0.0
	var log: Array[String] = []
	var jump_max: float = 0.0
	while bridge.get("playing"):
		await get_tree().physics_frame
		var sig: String = ""
		var x: float = 0.0
		var parts: Array[CanvasItem] = _hero.visual.call(&"body_sprites") as Array[CanvasItem]
		for ci: CanvasItem in parts:
			var s: AnimatedSprite2D = ci as AnimatedSprite2D
			if s != null and s.visible:
				sig += "%s#%d " % [String(s.animation), s.frame]
				x = s.global_position.x + s.offset.x  # the drawing on screen (the foot lock moves the offset)
		var dx: float = x - prev_x
		if sig == prev_sig and absf(dx) > 1.0:
			run += 1
			run_px += absf(dx)
			if run > best:
				best = run
				best_px = run_px
		elif sig != prev_sig:
			run = 0
			run_px = 0.0
		if String(_hero.state) == "attack":
			jump_max = maxf(jump_max, absf(dx))
		if String(_hero.state) == "attack" or (log.size() > 0 and log.size() < 44):
			log.append("%s %s dx%.0f" % [String(_hero.state), sig.strip_edges(), dx])
		prev_sig = sig
		prev_x = x
	print("R24A parry glide: longest same-drawing slide %d ticks, %.0f px; biggest one-tick move %.0f px; state %s; %s" % [best, best_px, jump_max, String(_hero.state), str(log)])
	return [best, roundi(best_px), roundi(jump_max)]


func test_a_parry_at_full_run_never_slides_one_drawing() -> void:
	var r: Array[int] = await _glide()
	assert_int(r[0]).override_failure_message("one guard drawing slid %d ticks (%d px)" % [r[0], r[1]]).is_less_equal(6)
	assert_int(r[2]).override_failure_message("a re-plant popped %d px in a tick" % r[2]).is_less_equal(12)


## He stops inside the guard (lets go of the run, or a body blocks him): the running legs stop with him, the standing guard shows.
func test_the_running_guard_stops_with_him() -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	await get_tree().physics_frame
	var tape: Dictionary = MoveKit.tape(70, {"move_right": [[0, 42]], "parry": [[40, 43]]}, {"preset": "crisp"})
	var bridge: Node = get_tree().root.get_node("Bridge")
	bridge.call("play", tape)
	var seen_run: int = 0
	var run_while_still: int = 0
	while bridge.get("playing"):
		await get_tree().physics_frame
		var a: String = String(_hero.visual.sprite.animation)
		if String(_hero.state) == "attack" and a == "parry_ferrum_r11_run":
			seen_run += 1
			if absf(_hero.velocity.x) < 1.0:
				run_while_still += 1
	print("R24A running guard: run drawings %d ticks, while standing still %d" % [seen_run, run_while_still])
	assert_int(seen_run).override_failure_message("the running guard never showed").is_greater(0)
	assert_int(run_while_still).is_less_equal(1)  # the visual reads the tick it is drawn on: one tick behind his stop at most
