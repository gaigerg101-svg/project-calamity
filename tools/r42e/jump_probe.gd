extends Node
## Run 42 lane E: how high does the hero get from a pile top (the Eye's gantry is 86 px over pile top 270)? Presses jump, then jump again after N ticks, reports the lowest y.

func _ready() -> void:
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	SkillNodes.persist = false
	Beats.persist = false
	HeroHud.card_seen = true
	HeroHud.enabled = false
	await get_tree().process_frame
	for delay: int in [6, 10, 14, 18, 22]:
		GameState.reset()
		F2Tunables.clear_for_test()
		Kit.force_active = 1
		Kit.reset_story()
		for k: StringName in [&"weapon", &"parry", &"ichor", &"tab", &"dash", &"double_jump", &"grapple"]:
			Kit.unlock(k)
		var st: Dictionary = EyeStage.build(get_tree(), 790.0)
		var hero: Hero = st["hero"] as Hero
		hero.global_position = Vector2(790.0, 266.0)
		for i: int in 30:
			await get_tree().physics_frame
		var y0: float = hero.global_position.y
		var best: float = y0
		Input.action_press(&"jump")
		for t: int in 90:
			await get_tree().physics_frame
			if t == delay - 2:
				Input.action_release(&"jump")  # a one-tick gap: a fresh press
			if t == delay:
				Input.action_press(&"jump")  # the second jump, then HELD to its top
			if t == delay + 26:
				Input.action_release(&"jump")
			best = minf(best, hero.global_position.y)
		print("R42E JUMP delay=%d from y=%d best y=%d rise=%d" % [delay, int(y0), int(best), int(y0 - best)])
		MoveKit.drop(hero)
		await get_tree().physics_frame
	get_tree().quit()
