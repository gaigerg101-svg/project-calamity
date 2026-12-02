class_name BossDirector
extends RefCounted
## The attack director shared by the bosses (Run 03 B2; rules: docs/design/BOSS_RULES.md). A weighted table that reads the player:
##   distance (near / far), above or below, frames since the hero was last hit, the last 2 attacks, how long the hero has stood on one
##   spot. Hard rule: the same attack never comes 3 times in a row. Camping one spot raises the weight of the entries marked `camp`
##   (area attacks); moving around lets it fall again. Weights are F2 rows `<boss>_w_<attack>` (Advanced), read live; 0 = off.
##
## An entry is a Dictionary:
##   {"id": &"fan", "w": 3.0, "min": 70.0, "max": 9999.0, "phases": [1, 2],
##    "mods": {"camp": 1.5, "far": 1.4, "near": 0.7, "above": 1.0, "below": 1.0, "air": 0.5, "grounded": 1.2, "fresh": 0.5}}
## `min`/`max` are the horizontal distance band (px) the attack can start in. A mod multiplies the weight when its situation holds:
##   near (< NEAR_PX), far (> FAR_PX), above (the hero is higher than the boss's chest), below (lower), air (hero off the ground),
##   grounded, camp (camp_f >= camp limit), fresh (the hero was hit less than FRESH_F frames ago: a value < 1 gives him room).

const NEAR_PX: float = 130.0
const FAR_PX: float = 260.0
const FRESH_F: int = 90
const REPEAT_FACTOR: float = 0.35  ## the attack just used has its weight times this

var boss_id: StringName = &"desire"
var tab: String = "DESIRE"
var table: Array[Dictionary] = []
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var history: Array[StringName] = []  ## oldest first, the last 2 are enough
var camp_f: int = 0  ## frames the hero has stayed within CAMP_RADIUS of one spot
var camp_x: float = 0.0
var camp_limit_f: int = 150
var picks: Dictionary[StringName, int] = {}
var last_weights: Dictionary[StringName, float] = {}  ## the weights of the last pick (tests, tapes, F2 look)

const CAMP_RADIUS: float = 44.0


static func entry(id: StringName, w: float, lo: float, hi: float, phases: Array[int], mods: Dictionary = {}) -> Dictionary:
	return {"id": id, "w": w, "min": lo, "max": hi, "phases": phases, "mods": mods}


## Registers the F2 rows: the camp limit (a normal row) and one weight per table entry (Advanced).
func register_f2(for_tab: String, boss: StringName, entries: Array[Dictionary]) -> void:
	tab = for_tab
	boss_id = boss
	table = entries
	F2Tunables.add_number(tab, StringName("%s_camp_f" % String(boss)), "CAMP LIMIT (frames)", "standing on one spot this long makes the area attacks (pillars, columns, sunburst) more likely", 30.0, 600.0, 30.0, 150.0)
	F2Tunables.mark_advanced(StringName("%s_camp_f" % String(boss)))
	for e: Dictionary in entries:
		var id: StringName = StringName(String(e["id"]))
		var row: StringName = weight_row(boss, id)
		F2Tunables.add_number(tab, row, "DIRECTOR WEIGHT %s" % String(id).to_upper(), "how often the director picks %s (0 = never); situations multiply it" % String(id), 0.0, 10.0, 0.5, float(e["w"]))
		F2Tunables.mark_advanced(row)


static func weight_row(boss: StringName, id: StringName) -> StringName:
	return StringName("%s_w_%s" % [String(boss), String(id)])


## Call every tick the fight runs: how long has the hero stood on the same spot?
func observe(hero_x: float) -> void:
	if absf(hero_x - camp_x) <= CAMP_RADIUS:
		camp_f += 1
	else:
		camp_x = hero_x
		camp_f = 0


func is_camping() -> bool:
	return camp_f >= int(F2Tunables.get_f(StringName("%s_camp_f" % String(boss_id)), float(camp_limit_f)))


func forget() -> void:
	history.clear()
	camp_f = 0
	picks.clear()


## True when picking `id` now would be the third one in a row.
func would_repeat_thrice(id: StringName) -> bool:
	return history.size() >= 2 and history[history.size() - 1] == id and history[history.size() - 2] == id


## What the situation is worth for one entry (0 when it cannot start now).
func weight_of(e: Dictionary, phase: int, dist: float, dy: float, since_hit_f: int, grounded: bool) -> float:
	var id: StringName = StringName(String(e["id"]))
	if not (e.get("phases", [1, 2]) as Array).has(phase):
		return 0.0
	if dist < float(e.get("min", 0.0)) or dist > float(e.get("max", 9999.0)):
		return 0.0
	var w: float = F2Tunables.get_f(weight_row(boss_id, id), float(e.get("w", 1.0)))
	if w <= 0.0:
		return 0.0
	var m: Dictionary = e.get("mods", {})
	if dist < NEAR_PX:
		w *= float(m.get("near", 1.0))
	if dist > FAR_PX:
		w *= float(m.get("far", 1.0))
	if dy < -40.0:
		w *= float(m.get("above", 1.0))
	elif dy > 40.0:
		w *= float(m.get("below", 1.0))
	if grounded:
		w *= float(m.get("grounded", 1.0))
	else:
		w *= float(m.get("air", 1.0))
	if is_camping():
		w *= float(m.get("camp", 1.0))
	if since_hit_f < FRESH_F:
		w *= float(m.get("fresh", 1.0))
	if not history.is_empty() and history[history.size() - 1] == id:
		w *= REPEAT_FACTOR
	return w


## Picks the next attack and records it. `dy` is hero y minus boss chest y (negative: the hero is higher).
func pick(phase: int, dist: float, dy: float, since_hit_f: int, grounded: bool) -> StringName:
	last_weights.clear()
	var ids: Array[StringName] = []
	var ws: Array[float] = []
	var total: float = 0.0
	for e: Dictionary in table:
		var id: StringName = StringName(String(e["id"]))
		if would_repeat_thrice(id):
			continue
		var w: float = weight_of(e, phase, dist, dy, since_hit_f, grounded)
		if w <= 0.0:
			continue
		ids.append(id)
		ws.append(w)
		last_weights[id] = w
		total += w
	if ids.is_empty():
		# nothing fits the distance band: take any attack of the phase that is not a third repeat (never an empty answer)
		for e: Dictionary in table:
			var id2: StringName = StringName(String(e["id"]))
			if (e.get("phases", [1, 2]) as Array).has(phase) and not would_repeat_thrice(id2):
				ids.append(id2)
				ws.append(1.0)
				total += 1.0
	if ids.is_empty():
		return &""
	var r: float = rng.randf() * total
	var chosen: StringName = ids[ids.size() - 1]
	for i: int in ids.size():
		r -= ws[i]
		if r <= 0.0:
			chosen = ids[i]
			break
	record(chosen)
	return chosen


func record(id: StringName) -> void:
	history.append(id)
	if history.size() > 2:
		history.remove_at(0)
	picks[id] = int(picks.get(id, 0)) + 1
