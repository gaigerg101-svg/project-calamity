class_name SkillNumbers
extends RefCounted
## Run 11 lane D (brief: "Grimoire tooltips with numbers: damage, cost, range"). The lines the info box shows under a skill node, from
## data/skill_numbers.json; a special's mana cost is read live (F2 MANA > SPECIAL COST), so it never drifts from what the bar pays.

const PATH: String = "res://data/skill_numbers.json"

static var _rows: Dictionary = {}
static var _loaded: bool = false


static func _ensure() -> void:
	if _loaded:
		return
	_loaded = true
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH)) if FileAccess.file_exists(PATH) else null
	if v is Dictionary:
		_rows = ((v as Dictionary).get("nodes", {}) as Dictionary)


## The number lines of a skill node (its SkillNodes id), [] when it has none.
static func lines(sid: StringName) -> Array[String]:
	_ensure()
	var out: Array[String] = []
	var row: Dictionary = _rows.get(String(sid), {}) as Dictionary
	var special: bool = SkillNodes.node(sid).get("kind", &"") == &"special"
	var first: Array[String] = []  # one short line: "DMG 6  MANA 25" (the info box is ~137 px wide)
	if row.has("damage"):
		first.append("DMG " + String(row["damage"]).to_upper())
	if special:
		first.append("MANA %d" % roundi(F2Tunables.get_f(&"mana_special_cost", 25.0)))
	if not first.is_empty():
		out.append("  ".join(first))
	if row.has("range"):
		out.append("RANGE " + String(row["range"]).to_upper())
	if row.has("extra"):
		out.append(String(row["extra"]).to_upper())
	return out
