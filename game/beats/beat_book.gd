class_name BeatBook
extends RefCounted
## Run 13 lane C (docs/design/BEATS.md): the beats' data. One JSON per beat in data/beats/<id>.json:
##   {"id": "poise_break", "kind": "stinger" | "scene", "label": "POISE BREAK", "desc": "...", "cooldown": 300,
##    "later": "full" | "short" | "none",   a scene seen before: the same again, `short` (a shorter step list) or nothing
##    "short": [...steps...], "leads_into": ["boss_final_blow"], "ends_fight": false, "keep": ["letterbox"],
##    "steps": [{"op": "slow", "scale": 0.5, "f": 10}, {"op": "wait", "f": 4}, ...]}
## Steps fire in order on the same tick until a `wait`, which is the only step that holds the list back. A step with a length
## (freeze, slow, pan, flash, letterbox) runs on by itself; the beat is over once the list is done and those have run out. The tails (a
## dip, a card, an edge, a sound) carry on after the beat is over.

const DIR: String = "res://data/beats/"
const FREEZE_CAP: int = 12  ## BEATS.md: a freeze follows the moment's weight and has a cap of 12
const STINGER_MAX: int = 12  ## BEATS.md: a stinger is at most 12 ticks
const MIN_SLOW: float = 0.1  ## never 0
const COLOURS: Dictionary[String, Color] = {"white": Color("f8f2e0"), "ink": Color("0b0912"), "ivory": Color("e8dcc0"), "wine": Color("6a1f3a")}  # no gold (parry only), no red (dodge only)
const OPS: Array[String] = ["freeze", "slow", "letterbox", "pan", "smash", "unsmash", "shake", "flash", "aura", "dip", "cue", "panel", "card", "rings", "wait", "control", "sound", "edge", "fx", "silhouette", "mark", "weather", "follow", "trauma", "impact", "ring", "vignette", "cloud", "frame2", "cut", "snap", "hook", "closeup", "wait_song", "wait_beat"]  # Run 14 B: the camera kit; Run 18 B: closeup; Run 19 B: waits on the music
const LENGTH_OPS: Array[String] = ["freeze", "slow", "flash", "pan", "shake", "silhouette", "follow", "impact", "frame2"]  ## these count toward a stinger's length


## Run 14 B: other names for a beat (data/beat_aliases.json: alias -> id). The finale's storyboards (FINALE.md 15.3) call them fin_*; the Run 13 ids keep working.
static func load_aliases() -> Dictionary[StringName, StringName]:
	var out: Dictionary[StringName, StringName] = {}
	var d: Dictionary = read("res://data/beat_aliases.json") if FileAccess.file_exists("res://data/beat_aliases.json") else {}
	for k: Variant in d.keys():
		if not String(k).begins_with("_"):
			out[StringName(String(k))] = StringName(String(d[k]))
	return out


## id -> definition, every data/beats/*.json.
static func load_all() -> Dictionary[StringName, Dictionary]:
	var out: Dictionary[StringName, Dictionary] = {}
	for n: String in DirAccess.get_files_at(DIR):
		if not n.ends_with(".json"):
			continue
		var def: Dictionary = read(DIR + n)
		if not def.is_empty():
			out[StringName(n.get_basename())] = def
	return out


static func read(path: String) -> Dictionary:
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_warning("Beats: cannot open " + path)
		return {}
	var v: Variant = JSON.parse_string(f.get_as_text())
	if not (v is Dictionary):
		push_warning("Beats: not a JSON object: " + path)
		return {}
	return v as Dictionary


## The ticks a step list runs for: the waits, or a longer step still running after the last wait.
static func length_of(steps: Array) -> int:
	var at: int = 0
	var end: int = 0
	for v: Variant in steps:
		var s: Dictionary = v as Dictionary
		var op: String = String(s.get("op", ""))
		if op == "wait":
			at += int(s.get("f", 0))
			end = maxi(end, at)
		elif op in LENGTH_OPS:
			end = maxi(end, at + int(s.get("f", 0)))
		elif op == "letterbox":
			end = maxi(end, at + int(s.get("in_f", 0)))
	return end


## What is wrong with a definition (BEATS.md's rules, checked on the data). Empty = good.
static func problems(id: String, def: Dictionary) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var kind: String = String(def.get("kind", ""))
	if kind != "stinger" and kind != "scene":
		out.append("%s: kind must be stinger or scene" % id)
	if int(def.get("cooldown", 0)) <= 0:
		out.append("%s: every beat needs a cooldown (rule 2)" % id)
	if String(def.get("label", "")) == "":
		out.append("%s: needs a label for its F2 row (rule 9)" % id)
	if String(def.get("later", "full")) == "short" and not def.has("short"):
		out.append("%s: later = short with no short list" % id)
	out.append_array(_check_list(id, kind, def, def.get("steps", []) as Array))
	if def.has("short"):
		out.append_array(_check_list(id, kind, def, def["short"] as Array))
	return out


static func _check_list(id: String, kind: String, def: Dictionary, steps: Array) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var control_off: bool = false
	var keep: Array = def.get("keep", [])
	var smash_up: bool = false
	for v: Variant in steps:
		var s: Dictionary = v as Dictionary
		var op: String = String(s.get("op", ""))
		if not (op in OPS):
			out.append("%s: unknown step %s (a smooth zoom is never allowed)" % [id, op])
			continue
		if s.has("zoom") or s.has("factor"):
			out.append("%s: %s: the zoom is 1x or 2x, nothing else (rule 3)" % [id, op])
		match op:
			"freeze":
				if int(s.get("f", 0)) > FREEZE_CAP:
					out.append("%s: freeze %d is over the cap of %d" % [id, int(s.get("f", 0)), FREEZE_CAP])
			"slow":
				if float(s.get("scale", 0.0)) < MIN_SLOW or float(s.get("scale", 0.0)) >= 1.0:
					out.append("%s: slow scale must be in %.1f .. < 1 (rule 6)" % [id, MIN_SLOW])
			"flash":
				if int(s.get("f", 0)) > 3:
					out.append("%s: a flash covers him: 3 ticks at most, or use the silhouette frame" % id)
				if not COLOURS.has(String(s.get("colour", "white"))):
					out.append("%s: flash colour %s is not in the beat palette (gold = parry, red = dodge)" % [id, String(s.get("colour", ""))])
			"impact":
				if int(s.get("f", 0)) < 2 or int(s.get("f", 0)) > 4:
					out.append("%s: an impact frame is 2 to 4 ticks" % id)
			"trauma":
				if float(s.get("amount", 0.5)) > 1.0:
					out.append("%s: trauma is capped at 1" % id)
			"shake":
				if int(s.get("px", 0)) > 6:
					out.append("%s: shake over 6 px" % id)
			"control":
				control_off = not bool(s.get("on", true))
				if kind == "stinger" and control_off:
					out.append("%s: a stinger never takes control" % id)
			"smash":
				smash_up = true
			"unsmash":
				smash_up = false
	if control_off and not ("control" in keep):
		out.append("%s: control is still off at the end" % id)
	if smash_up and not ("smash" in keep):
		out.append("%s: still zoomed at the end" % id)
	if kind == "stinger" and length_of(steps) > STINGER_MAX:
		out.append("%s: a stinger runs at most %d ticks, this one %d" % [id, STINGER_MAX, length_of(steps)])
	return out
