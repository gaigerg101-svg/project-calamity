extends "res://tools/r22/a_live_trials.gd"
## Iteration 23 lane A (item 4): a 10 s live Trials fight on the hero side; every 2 ticks from --from for 180 ticks a still and one line
## (tick, hero position, on floor, the body clip on screen) so a clunk (a pop, a slide, a stuck drawing) can be found by eye and by number.
##   python tools/godot_slot.py --timeout 200 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r23/i23_live_hero.tscn -- --out=<dir> --room=0 --ticks=600 [--from=60]


var _air: bool = false  ## --air: a scripted cycle every 70 ticks: run right, jump (held), two air swings, an air dash, the landing


func _air_bot(t: int) -> void:
	var c: int = t % 70
	Input.action_press(&"move_right")
	for a: StringName in [&"jump", &"attack_a", &"dash"]:
		Input.action_release(a)
	hero.input.mouse_override = hero.global_position + Vector2(80.0, -20.0)
	if c < 14:
		Input.action_press(&"jump")
	if c in [12, 13, 24, 25]:
		Input.action_press(&"attack_a")
	if c in [36, 37]:
		Input.action_press(&"dash")


func _fight() -> void:
	var from_t: int = 60
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--from="):
			from_t = int(a.substr(7))
		elif a == "--air":
			_air = true
	for t: int in n_ticks:
		if _air:
			_air_bot(t)
		else:
			_bot(t)
		await _phys(1)
		var shoot: bool = t >= from_t and t < from_t + 180 and t % 2 == 0
		if shoot:
			await _shot("h_%03d" % t)
		if shoot or from_t < 0:  # --from=-1: numbers only, every tick
			var p: Vector2 = hero.global_position
			var sp: Vector2 = get_viewport().get_canvas_transform() * p
			print("I23H %d %d %d %s %s %d %d" % [t, roundi(p.x), roundi(p.y), str(hero.is_on_floor()), str(hero.visual.get(&"_shown_clip")), roundi(sp.x), roundi(sp.y)])
