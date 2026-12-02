extends GdUnitTestSuite
## Run 25 lane A (item 4): the magic and bow guards pressed at full run (Run 24 drew the sword's running guard; its honest list: "the magic
## and bow guards still slide"). The guard keeps his momentum (GG's rule); measured on the drawn body like r24_a_parry_glide_test: the
## longest run of ticks in which the same drawing slides more than 1 px a tick.

var _hero: Hero


func before_test() -> void:
	GameSettings.reset_store()
	F2Tunables.clear_for_test()
	Loadout.reset_to_defaults()
	Loadout.persist = false
	Loadout.test_mode = true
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
func _glide(w: StringName) -> Array[int]:
	Loadout.set_value("weapon", w)
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	await get_tree().physics_frame
	var tape: Dictionary = MoveKit.tape(80, {"move_right": [[0, 80]], "parry": [[40, 43]]}, {"preset": "crisp"})
	var bridge: Node = get_tree().root.get_node("Bridge")
	bridge.call("play", tape)
	await get_tree().physics_frame
	_hero.combat.select_weapon(w)  # the tape starts him on the sword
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
	print("R25A guard glide %s: longest same-drawing slide %d ticks, %.0f px; biggest one-tick move %.0f px; %s" % [w, best, best_px, jump_max, str(log)])
	return [best, roundi(best_px), roundi(jump_max)]


func test_the_magic_guard_at_full_run_never_slides_one_drawing() -> void:
	var r: Array[int] = await _glide(&"arcanum")
	assert_int(r[0]).override_failure_message("the magic guard slid %d ticks (%d px)" % [r[0], r[1]]).is_less_equal(6)


func test_the_bow_guard_at_full_run_never_slides_one_drawing() -> void:
	var r: Array[int] = await _glide(&"sagitta")
	assert_int(r[0]).override_failure_message("the bow guard slid %d ticks (%d px)" % [r[0], r[1]]).is_less_equal(6)
