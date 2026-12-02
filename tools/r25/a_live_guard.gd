extends "res://tools/r22/a_live_trials.gd"
## Run 25 lane A (A4): live stills of the magic and the bow guard pressed at full run in the Yard (windowed), a still every 3 ticks from the
## press for 36 ticks, with his screen position. --tag=before plays it with the running versions hidden (the standing guard slides: Run 24).
##   python tools/godot_slot.py --timeout 200 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r25/a_live_guard.tscn -- --out=<dir> --room=0


func _fight() -> void:
	for w: StringName in [&"arcanum", &"sagitta"]:
		hero.global_position.x = 420.0
		room.cam.reset()
		hero.combat.select_weapon(w)
		for n: Node in get_tree().get_nodes_in_group(&"enemies"):
			n.queue_free()
		Input.action_press(&"move_right")
		await _phys(40)
		for t: int in 37:
			for n: Node in get_tree().get_nodes_in_group(&"enemies"):
				n.queue_free()
			if t == 0:
				Input.action_press(&"parry")
			elif t == 3:
				Input.action_release(&"parry")
			if t % 3 == 0:
				var sp: Vector2 = get_viewport().get_canvas_transform() * hero.global_position
				print("R25A GUARD %s %d %d %d %s" % [w, t, roundi(sp.x), roundi(sp.y), str(hero.visual.sprite.animation)])
				await _shot("guard_%s_%02d" % [w, t])
			await _phys(1)
		Input.action_release(&"move_right")
		await _phys(40)
