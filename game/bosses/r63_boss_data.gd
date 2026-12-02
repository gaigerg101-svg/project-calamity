class_name R63BossData
extends RefCounted
## Run 63 H: a boss's "r63" block laid over its own data (BOSSES > R63 WAR + HALL BOSS): a top-level key replaces Run 62's; "moves" merges by
## move (a move's keys replace its keys; a move the block names that the base lacks is added; "phases": [] retires a move). Used by the
## Headmaster (data/bosses/r59_boss.json) and the Iron Procession (data/bosses/r57_boss.json). The base dictionary is never changed.

static func merged(base: Dictionary, over: Dictionary) -> Dictionary:
	var out: Dictionary = base.duplicate(true)
	for k: Variant in over.keys():
		var key: String = String(k)
		if key.begins_with("_"):
			continue  # notes
		if key == "moves" and out.get("moves") is Dictionary and over[k] is Dictionary:
			var mv: Dictionary = out["moves"] as Dictionary
			for m: Variant in (over[k] as Dictionary).keys():
				var add: Dictionary = (over[k] as Dictionary)[m] as Dictionary
				if mv.has(m) and mv[m] is Dictionary:
					var cur: Dictionary = mv[m] as Dictionary
					for mk: Variant in add.keys():
						cur[mk] = add[mk]
				else:
					mv[m] = add.duplicate(true)
			continue
		out[k] = over[k]
	return out
