extends "res://tools/r46f/person_bot.gd"
## Run 63 lane B (B2): Run 50's PERSON bot BY PATH (tools/r46f/person_bot.gd -> precision_bot.gd: reaction 22-30 ticks new / 16-20 learned, 1 read in 3
## missed, nothing off his screen) + the answers a person gives to what B2 adds (Run 55 lesson 5; the critic's R5), written in docs/goal63/ITER_B.md
## before the first reading:
##  - the ICE SHARDS are read at their TELL (the roar and the mouth's crimson streaks: the read's clock starts at the tell's first tick on his screen),
##    not when a shard leaves the mouth; the answer is the precision bot's lance answer (over a flat one, out of a steep one, a dash through at the last
##    tick), keyed to that one read (one miss in 3 = the whole volley unanswered);
##  - the PIT: nothing new (the precision bot already crosses the den's crown on its hooks and never walks off a rim on purpose); its falls are counted.
## `--bot=r63b` (tools/r46f/r46f_fight.gd loads res://tools/r46f/<name>_bot.gd). FROZEN at the first reading's sha (ITER_B).


var _ph_ticks: Array[int] = [0, 0, 0, 0]  ## measurement only: ticks the fight spent in each phase (the claim: every phase >= 20 %)


func _physics_process(d: float) -> void:
	if alive():
		_ph_ticks[clampi(int(boss.phase), 1, 3)] += 1
		if String(boss.brain_state()) == "tell" and bool(boss.cur_row().get("shards", false)):
			_ready_for("shards")  # the volley's read starts at its tell
	super._physics_process(d)


func report() -> Dictionary:
	var d: Dictionary = super.report()
	var a: Node = boss.arena46 if boss != null and is_instance_valid(boss) else null
	var pl: Variant = a.get(&"r63_pit_log") if a != null and is_instance_valid(a) else null
	d["r63b"] = {"phase_ticks": [_ph_ticks[1], _ph_ticks[2], _ph_ticks[3]], "pit_falls": (pl as Array).size() if pl is Array else -1,
		"shards_thrown": R63BRime.shards_thrown, "shard_hits": R63BRime.shard_hits,
		"pit_deaths": (pl as Array).filter(func(e: Variant) -> bool: return bool((e as Dictionary).get("killed", false))).size() if pl is Array else -1}
	return d


func _ready_for(key: String) -> bool:
	if key.begins_with("lance"):
		var o: Object = instance_from_id(int(key.substr(5))) if key.length() > 5 else null
		if o != null and is_instance_valid(o) and String(o.get(&"kind")) == "shard" and _seen.has("shards"):
			return super._ready_for("shards")
	return super._ready_for(key)
