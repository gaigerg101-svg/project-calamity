extends "res://tools/r22/a_live_trials.gd"
## Run 24 lane A (item 1): LIVE stills of the weapon moment candidates in a real Trials room (windowed). For each weapon (grapple, arcanum,
## sagitta) and each look (K = OFF: the plain card; A, B, C: WeaponMoment.style) the moment plays on the hero standing at the room's start;
## a still at ticks 4, 16, 30, 46, 62, 80 and one line with his screen position (tools/r24/a_moment_sheet.py crops and lays them out).
##   python tools/godot_slot.py --timeout 200 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r24/a_live_moment.tscn -- --out=<dir> --room=0

const AT: Array[int] = [4, 16, 30, 46, 62, 80]


func _fight() -> void:
	var wm: WeaponMoment = hero.get_node("WeaponMoment") as WeaponMoment
	for k: StringName in WeaponMoment.KEYS:
		for look: String in ["K", "A", "B", "C"]:
			F2Tunables.set_value(WeaponMoment.ROW, look != "K")
			if look != "K":
				WeaponMoment.style = StringName(look)
			if Loadout.moment != null:
				Loadout.moment.clear_card()
			await _phys(70)  # the last one's parts are gone
			wm._last_f.clear()
			wm.play(k)
			for t: int in AT[AT.size() - 1] + 1:
				if AT.has(t):
					var sp: Vector2 = get_viewport().get_canvas_transform() * hero.global_position
					print("R24A SHOT %s %s %d %d %d" % [k, look, t, roundi(sp.x), roundi(sp.y)])
					await _shot("m_%s_%s_%03d" % [k, look, t])
				await _phys(1)
	F2Tunables.set_value(WeaponMoment.ROW, true)
