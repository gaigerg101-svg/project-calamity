extends "res://tools/r22/a_live_trials.gd"
## Run 24 lane A (A3 fix 3): the before/after strip of a pit respawn in the Cistern (windowed). He runs off the gap's edge into the water;
## --blink=0 is the old respawn (the jump back in plain sight), 1 the blink. A still every 5 ticks (12 fps) for 60 ticks from the edge.
##   python tools/godot_slot.py --timeout 200 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r24/a_live_pit.tscn -- --out=<dir> --room=2 --blink=1


func _ready() -> void:
	F2Tunables.persist = false
	F2Tunables.set_value(Trials.ROOM4_ROW, true)
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--blink="):
			DeathFall.blink_on = a.substr(8) == "1"
	super._ready()


func _fight() -> void:
	var gap: Array = (room.rd.get("gaps", [[624, 736]]) as Array)[0] as Array
	hero.global_position = Vector2(float(gap[0]) - 60.0, hero.global_position.y)
	hero.last_safe_pos = hero.global_position
	room.cam.reset()
	await _phys(20)
	Input.action_press(&"move_right")
	var start: int = -1
	for t: int in 200:
		await _phys(1)
		if start < 0 and hero.global_position.x >= float(gap[0]) - 4.0:
			start = t
		if start >= 0:
			var u: int = t - start
			if u % 5 == 0 and u <= 60:
				print("R24A PIT u%d state %s pos %s ink %d" % [u, String(hero.state), str(hero.global_position.round()), DeathFall.current.level if DeathFall.current != null and is_instance_valid(DeathFall.current) else 0])
				await _shot("pit_%s_%03d" % ["after" if DeathFall.blink_on else "before", u])
			if u == 18:
				Input.action_release(&"move_right")
			if u > 60:
				break
