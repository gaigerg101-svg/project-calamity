extends "res://tools/r22/a_live_trials.gd"
## Run 23 lane A (item 2): LIVE stills of the killing-blow freeze and the blocked steel spark in a real Trials room (windowed). The Run 22 bot
## fights the room's waves; stills are taken only around events: a kill (KillStop.log grows: every tick for 10 ticks) and a blocked blow
## (HitVariety.picks ends on the steel spark: every tick for 8 ticks), the first --n of each.
##   python tools/godot_slot.py --timeout 200 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r23/a_live_kill.tscn -- --out=<dir> --room=1 --ticks=900

var kills_seen: int = 0
var blocks_seen: int = 0
var n_each: int = 2


func _fight() -> void:
	var kl: int = KillStop.log.size()
	var picks_n: int = HitVariety.picks.size()
	var burst: int = 0
	var tag: String = ""
	var k: int = 0
	for t: int in n_ticks:
		_bot(t)
		await _phys(1)
		if burst > 0:
			await _shot("%s_%02d" % [tag, k])
			k += 1
			burst -= 1
			continue
		if KillStop.log.size() > kl and kills_seen < n_each:
			kills_seen += 1
			tag = "kill%d" % kills_seen
			print("R23A LIVE kill ", KillStop.log.back(), " hero hitstop ", hero.hitstop_f)
			burst = 10
			k = 0
			await _shot("%s_%02d" % [tag, k])
			k += 1
		elif HitVariety.picks.size() != picks_n and not HitVariety.picks.is_empty() and HitVariety.picks.back() == HitVariety.BLOCK_FX and blocks_seen < n_each:
			blocks_seen += 1
			tag = "block%d" % blocks_seen
			print("R23A LIVE block at tick ", t)
			burst = 8
			k = 0
			await _shot("%s_%02d" % [tag, k])
			k += 1
		kl = KillStop.log.size()
		picks_n = HitVariety.picks.size()
		if kills_seen >= n_each and blocks_seen >= n_each:
			break
	print("R23A LIVE totals kills ", KillStop.log.size(), " blocks seen ", blocks_seen)
