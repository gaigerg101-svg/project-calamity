extends "res://tools/r51/gait_log.gd"
## Run 51 lane R: tools/r51/gait_log.gd (the per-tick drawing log, every runner flag passed through) that also sets how often Rimefang has SEEN a
## move before the fight's first PLAN (--seen=<move id>:<n>, n 2 = the learned tempo), so a forced move (--force=<id>) plays at its middle or
## learned tempo: the tempo twins seen in game per tick.
##   python tools/godot_slot.py --timeout 300 -- --fixed-fps 60 --path . res://tools/r51r/tempo_probe.tscn -- --bot=none --arena=49 --max_s=5
##       --force=ground_slam --seen=ground_slam:2 --shots=<dir> --every=1 --log=<abs file> <rows>

var _seen_id: String = ""
var _seen_n: int = 0
var _seen_done: bool = false


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--seen="):
			var kv: PackedStringArray = a.substr(7).split(":")
			if kv.size() == 2:
				_seen_id = kv[0]
				_seen_n = int(kv[1])
	super._ready()


func _physics_process(d: float) -> void:
	super._physics_process(d)
	if not _seen_done and _boss != null and is_instance_valid(_boss) and _seen_id != "":
		RimefangR46.seen[_seen_id] = _seen_n
		if _boss.tick > 30:
			_seen_done = true
