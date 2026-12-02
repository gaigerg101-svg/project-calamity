extends "res://tools/r22/a_live_trials.gd"
## Run 24 lane A (leftover: the guard at full run): live stills of the sword parry pressed at full run in the Yard (windowed); a still every
## 3 ticks from the press for 36 ticks, with his screen position (tools/r24/a_guard_strip.py crops them).
##   python tools/godot_slot.py --timeout 200 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r24/a_live_guard.tscn -- --out=<dir> --room=0 --tag=after


func _fight() -> void:
	var tag: String = "x"
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--tag="):
			tag = a.substr(6)
	hero.combat.select_weapon(&"ferrum")
	for n: Node in get_tree().get_nodes_in_group(&"enemies"):
		n.queue_free()
	Input.action_press(&"move_right")
	await _phys(40)
	for t: int in 40:
		for n: Node in get_tree().get_nodes_in_group(&"enemies"):
			n.queue_free()  # an open floor: nothing blocks the run
		if t == 0:
			Input.action_press(&"parry")
		elif t == 3:
			Input.action_release(&"parry")
		if t % 3 == 0:
			var sp: Vector2 = get_viewport().get_canvas_transform() * hero.global_position
			print("R24A GUARD %s %d %d %d %s" % [tag, t, roundi(sp.x), roundi(sp.y), str(hero.visual.sprite.animation)])
			await _shot("guard_%s_%02d" % [tag, t])
		await _phys(1)
	Input.action_release(&"move_right")
