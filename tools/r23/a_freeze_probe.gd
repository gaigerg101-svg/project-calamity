extends "res://tools/r22/a_live_trials.gd"
## Run 23 lane A (lead's (c)): does the killing-blow hit-stop stack into a stall? In a Trials room (--room=1: the Gallery) three enemies are
## spawned close to the hero and the Run 22 bot fights for --ticks; per tick: is the hero frozen (hitstop_f > 0)? Prints the longest run of
## frozen ticks, the frozen share, the kills, and each KillStop entry. Numbers only (no stills).
##   python tools/godot_slot.py --timeout 200 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r23/a_freeze_probe.tscn -- --room=1 --ticks=600

const TRIO: Array[StringName] = [&"ichor_thrall", &"gilt_duelist", &"thrall_lancer"]


func _fight() -> void:
	KillStop.log.clear()
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--dmg="):
			F2Tunables.set_value(CheatsPage.DAMAGE_X, float(a.substr(6)))  # DAMAGE x10: many kills in 10 s (the stacking case)
	print("R23A FREEZE damage x", CheatsPage.damage_x(), " room ", Trials.room_index)
	var x: float = hero.global_position.x
	var offs: Array[float] = [40.0, -44.0, 70.0]
	for i: int in TRIO.size():
		room.spawn(TRIO[i], x + offs[i])
	var run: int = 0
	var longest: int = 0
	var frozen: int = 0
	var runs: Array[int] = []
	for t: int in n_ticks:
		_bot(t)
		await _phys(1)
		if hero.hitstop_f > 0:
			run += 1
			frozen += 1
		elif run > 0:
			runs.append(run)
			longest = maxi(longest, run)
			run = 0
	longest = maxi(longest, run)
	runs.sort()
	runs.reverse()
	print("R23A FREEZE PROBE room ", room_i, " ticks ", n_ticks, " frozen ", frozen, " (", snappedf(100.0 * float(frozen) / float(n_ticks), 0.1), "%) longest run ", longest, " top runs ", runs.slice(0, 8), " kills ", KillStop.log.size())
	for e: Dictionary in KillStop.log:
		print("R23A FREEZE kill ", e)
