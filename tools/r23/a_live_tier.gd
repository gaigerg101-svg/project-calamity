extends "res://tools/r22/a_live_trials.gd"
## Run 23 lane A (item 3): LIVE stills of the tier-up carry in a real Trials room (windowed): Loadout.tier_moment(ferrum, 3) fires (the Run 22
## tier-up look + the card), then the Run 22 bot swings; a still every 2 ticks while a carried move runs (TierCarry.current), the first 4 moves.
##   python tools/godot_slot.py --timeout 200 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r23/a_live_tier.tscn -- --out=<dir> --room=0 --ticks=400


func _fight() -> void:
	Loadout.tier_moment.emit(&"ferrum", 3)
	var shots: int = 0
	for t: int in n_ticks:
		_bot(t)
		await _phys(1)
		if hero.combat.runner.running and t % 2 == 0 and shots < 60:
			await _shot("tier_%03d_%s_%d" % [t, "carry" if TierCarry.carrying(&"ferrum") else "plain", TierCarry.carried_moves])
			shots += 1
	print("R23A LIVE tier carry: carried ", TierCarry.carried_moves, " painted ", TierCarry.painted, " shots ", shots)
