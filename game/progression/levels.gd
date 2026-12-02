class_name Levels
extends RefCounted
## Run 22 lane B (GG F4: "upgrades and progression you can see: an Ichor source, a level-up moment, tiers"): the level bar's numbers, as data
## (data/levels.json). Pure functions: the state (the Ichor earned) lives in Loadout, the moment in LevelUpMoment.
##   level_for_xp(xp) -> int       1 .. max_level
##   xp_at(level) -> int           the Ichor earned in total to reach it (level 1 = 0)
##   progress(xp) -> float         0..1 towards the next level (1.0 at the top)
##   reward(level) -> Dictionary   {level, xp, stat, amount} ({} for level 1)
##   stat_sum(level, stat, ring2) -> float  the sum of one stat over levels 2..level (ring2: also the second ring, crit_pct / move_speed_pct)
##   card(level, ring2) -> String  "LEVEL 3: +10 MANA" (one line, no story); with ring 2 on a level that has a second reward adds it: "LEVEL 5: +1 HEALTH +2% CRIT"
##   label(stat) -> String         "HEALTH", "MANA", "% DAMAGE"

const PATH: String = "res://data/levels.json"

static var _data: Dictionary = {}
static var _rows: Array[Dictionary] = []
static var _rows2: Array[Dictionary] = []


static func reload() -> void:
	_data = {}
	_rows.clear()
	_rows2.clear()
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH)) if FileAccess.file_exists(PATH) else null
	if v is Dictionary:
		_data = v as Dictionary
	for r: Variant in (_data.get("levels", []) as Array):
		if r is Dictionary:
			_rows.append(r as Dictionary)
	_rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.get("level", 0)) < int(b.get("level", 0)))
	for r2: Variant in (_data.get("ring2", []) as Array):
		if r2 is Dictionary:
			_rows2.append(r2 as Dictionary)


static func _ensure() -> void:
	if _data.is_empty():
		reload()


static func data() -> Dictionary:
	_ensure()
	return _data


static func rows() -> Array[Dictionary]:
	_ensure()
	return _rows


static func max_level() -> int:
	_ensure()
	return int(_data.get("max_level", 1 + _rows.size()))


static func reward(level: int) -> Dictionary:
	_ensure()
	for r: Dictionary in _rows:
		if int(r.get("level", 0)) == level:
			return r
	return {}


static func xp_at(level: int) -> int:
	if level <= 1:
		return 0
	return int(reward(mini(level, max_level())).get("xp", 0))


static func level_for_xp(xp: int) -> int:
	_ensure()
	var lv: int = 1
	for r: Dictionary in _rows:
		if xp >= int(r.get("xp", 1 << 30)) and int(r.get("level", 0)) <= max_level():
			lv = maxi(lv, int(r.get("level", 1)))
	return lv


## 0..1 of the way from this level's threshold to the next one's (1.0 at the top level).
static func progress(xp: int) -> float:
	var lv: int = level_for_xp(xp)
	if lv >= max_level():
		return 1.0
	var a: int = xp_at(lv)
	var b: int = xp_at(lv + 1)
	return clampf(float(xp - a) / float(maxi(1, b - a)), 0.0, 1.0)


static func rows2() -> Array[Dictionary]:
	_ensure()
	return _rows2


static func stat_sum(level: int, stat: StringName, ring2: bool = false) -> float:
	_ensure()
	var s: float = 0.0
	for r: Dictionary in _rows:
		if int(r.get("level", 0)) <= level and StringName(str(r.get("stat", ""))) == stat:
			s += float(r.get("amount", 0))
	if ring2:
		for r2: Dictionary in _rows2:
			if int(r2.get("level", 0)) <= level and StringName(str(r2.get("stat", ""))) == stat:
				s += float(r2.get("amount", 0))
	return s


static func label(stat: StringName) -> String:
	_ensure()
	return str((_data.get("labels", {}) as Dictionary).get(String(stat), String(stat).to_upper()))


## "+1 HEALTH", "+10 MANA", "+4% DAMAGE": the amount, then the label (a label that starts with % sticks to the number).
static func reward_text(level: int) -> String:
	var r: Dictionary = reward(level)
	if r.is_empty():
		return ""
	var lab: String = label(StringName(str(r.get("stat", ""))))
	var n: int = int(r.get("amount", 0))
	return "+%d%s" % [n, lab] if lab.begins_with("%") else "+%d %s" % [n, lab]


static func card(level: int, ring2: bool = false) -> String:
	var t: String = "LEVEL %d: %s" % [level, reward_text(level)]
	if ring2:
		for r2: Dictionary in _rows2:
			if int(r2.get("level", 0)) == level:
				var lab: String = label(StringName(str(r2.get("stat", ""))))
				var n: int = int(r2.get("amount", 0))
				t += (" +%d%s" % [n, lab]) if lab.begins_with("%") else (" +%d %s" % [n, lab])
	return t
