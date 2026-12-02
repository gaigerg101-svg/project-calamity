extends "res://tools/r22/a_live_trials.gd"
## Run 23 lane A: LIVE stills of the ranged new looks: --weapon=arcanum|sagitta. Loadout.tier_moment(weapon, 3) fires, the Run 22 bot shoots
## (attack_a); a still every 2 ticks while a carried shot flies (TierCarry), then the first big hit of that weapon (hit_r23a_<w>_big) every tick.
##   python tools/godot_slot.py --timeout 200 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r23/a_live_ranged.tscn -- --out=<dir> --room=0 --weapon=arcanum --ticks=500

var wpn: StringName = &"arcanum"


func _fight() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--weapon="):
			wpn = StringName(a.substr(9))
	print("R23A LIVE ranged select ", wpn, " ", hero.combat.select_weapon(wpn))
	await _phys(5)
	Loadout.tier_moment.emit(wpn, 3)
	var shots: int = 0
	var n: int = HitVariety.picks.size()
	var big_left: int = 0
	for t: int in n_ticks:
		_bot(t)
		await _phys(1)
		var carried: bool = false
		for p: Projectile in Projectile.active_of(&"hero"):
			if p.tier_carry:
				carried = true
		if carried and t % 2 == 0 and shots < 24:
			await _shot("carry_%s_%03d" % [wpn, t])
			shots += 1
		if big_left == 0 and HitVariety.picks.size() != n and not HitVariety.picks.is_empty() and String(HitVariety.picks.back()) == "hit_r23a_%s_big" % wpn:
			big_left = 8
			print("R23A LIVE ranged big at ", t)
		if big_left > 0 and big_left != -1:
			await _shot("big_%s_%03d" % [wpn, t])
			big_left -= 1
			if big_left == 0:
				big_left = -1
		n = HitVariety.picks.size()
	print("R23A LIVE ranged carried ", TierCarry.carried_moves, " painted ", TierCarry.painted, " shots ", shots)
