class_name UpgradePaths
extends RefCounted
## Run 05 contract (main, 8 Nov), filled by lane C (C3, data/upgrade_paths.json). Lane C owns this file and the data; lane B only CALLS it.
## Tiers stay 8 (WeaponTiers): tiers 1-3 = base, at tier 4 the player picks path "a" or "b" for that weapon, tiers 5-7 grow it, tier 8 = the Ichor
## version. The arc keeps the owner colour; the path owns the finisher and the status (V3_RUN_05.md C3).
## Every call returns the BASE answer while PATHS is off, the weapon is under tier 4, or the path's art is not drawn yet, so lane B's finishers and hits
## work unchanged until a path really applies.
##   path_of(weapon)             "" (tiers 1-3, or PATHS off), "a" or "b"
##   finisher(weapon, base_fx)   the path's finisher fx id for the tier (a gold one at tier 8), else base_fx; skipped when the id has no sheet yet
##   finisher_extras(weapon)     extra fx ids fired with the finisher (tier 8: path_smite = holy/smite)
##   status_on_hit(weapon, i)    the status the 1-based combo hit i applies at this tier, else ""
##   finisher_grow(weapon)       the finisher's size / damage factor at this tier (1.0 at tier 4 up to 1.6 at tier 8; 1.0 with no path)
##   projectile_kind(weapon)     what the weapon's shots become: "chain" / "missile" / "homing" / "" (the magic paths use it through ProjectileMotion)
## The pick: F2 PATHS rows (default: path A) or pick(weapon, path) from the menu that offers it at tier 4 (later: saved by GameState).
const PATH: String = "res://data/upgrade_paths.json"
const TAB: String = "PATHS"
const WEAPONS: Array[StringName] = [&"ferrum", &"arcanum", &"sagitta", &"umbra"]
static var _data: Dictionary = {}
static var picks: Dictionary[StringName, StringName] = {}  ## weapon -> "a" | "b" (the player's choice; wins over the F2 row)


static func register_f2() -> void:
	for w: StringName in WEAPONS:
		var label: String = String(row_of(w).get("label", String(w)))
		var a: String = String((row_of(w).get("a", {}) as Dictionary).get("name", "A"))
		var b: String = String((row_of(w).get("b", {}) as Dictionary).get("name", "B"))
		F2Tunables.add_number(TAB, StringName("r5c_path_%s" % w), "%s PATH" % label.to_upper(), "0 = none, 1 = %s, 2 = %s (the pick at tier 4; a menu pick wins over this row)" % [a, b], 0.0, 2.0, 1.0, 1.0)


static func _load() -> Dictionary:
	if _data.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if parsed is Dictionary:
			_data = parsed as Dictionary
	return _data


static func row_of(weapon: StringName) -> Dictionary:
	return (_load().get("weapons", {}) as Dictionary).get(String(weapon), {}) as Dictionary


static func enabled() -> bool:
	return true


static func pick(weapon: StringName, path: StringName) -> void:
	if path == &"a" or path == &"b":
		picks[weapon] = path
	else:
		picks.erase(weapon)


static func clear_picks() -> void:
	picks.clear()


static func tier(weapon: StringName) -> int:
	return WeaponTiers.tier_of(weapon)


## The chosen path's data row ({} when none applies).
static func _path_row(weapon: StringName) -> Dictionary:
	var p: StringName = path_of(weapon)
	if p == &"":
		return {}
	return row_of(weapon).get(String(p), {}) as Dictionary


static func path_of(weapon: StringName) -> StringName:
	if not enabled() or tier(weapon) < int(_load().get("pick_tier", 4)):
		return &""
	if picks.has(weapon):
		return picks[weapon]
	match roundi(F2Tunables.get_f(StringName("r5c_path_%s" % weapon), 1.0)):
		1:
			return &"a"
		2:
			return &"b"
	return &""


## The table value for the weapon's tier: the entry with the biggest tier key not above it (tables list the tiers where something changes).
static func _by_tier(tbl: Dictionary, t: int) -> Variant:
	var best: int = -1
	for k: Variant in tbl.keys():
		var kt: int = int(String(k))
		if kt <= t and kt > best:
			best = kt
	return tbl.get(str(best)) if best >= 0 else null


## The finisher fx id for `weapon` (lane B passes the attack's own finisher_fx as `base_fx`).
static func finisher(weapon: StringName, base_fx: StringName) -> StringName:
	var r: Dictionary = _path_row(weapon)
	if r.is_empty():
		return base_fx
	var id: Variant = _by_tier(r.get("finisher", {}) as Dictionary, tier(weapon))
	if id == null or not FxSpawner.has_fx(StringName(String(id))):
		return base_fx  # the path's art is not drawn yet: the base finisher plays
	return StringName(String(id))


## Extra fx ids fired with the finisher (tier 8: holy/smite). Empty = none.
static func finisher_extras(weapon: StringName) -> Array[StringName]:
	var out: Array[StringName] = []
	if path_of(weapon) == &"" or tier(weapon) < int(_load().get("ichor_tier", 8)):
		return out
	var id: StringName = StringName(String(_load().get("ichor_extra", "")))
	if id == &"path_ichor_sigil" and not F2Tunables.get_b(&"r12d_ichor_sigil", true):
		id = &"path_smite"  # Run 12 D: F2 FX > ICHOR SIGIL OFF brings back the Run 05 gold column (row registered in AccessoryFx)
	if id != &"" and FxSpawner.has_fx(id):
		out.append(id)
	return out


## The status a hit applies (bleeding, burning, cursed, poisoned, frozen ...) for combo hit `hit_index` (1-based), or &"" for none.
static func status_on_hit(weapon: StringName, hit_index: int) -> StringName:
	var r: Dictionary = _path_row(weapon)
	if r.is_empty() or String(r.get("status", "")) == "":
		return &""
	var hits: Variant = _by_tier(r.get("status_hits", {}) as Dictionary, tier(weapon))
	if hits is Array:
		for h: Variant in (hits as Array):
			if int(h) == hit_index:
				return StringName(String(r["status"]))
	return &""


static func finisher_grow(weapon: StringName) -> float:
	var r: Dictionary = _path_row(weapon)
	if r.is_empty():
		return 1.0
	var g: Variant = _by_tier(r.get("grow", {}) as Dictionary, tier(weapon))
	return float(g) if g != null else 1.0


## What the weapon's shots become on its path: "chain", "missile", "homing" or "" (the magic paths: Storm = chain, Starfall = missiles).
static func projectile_kind(weapon: StringName) -> StringName:
	var r: Dictionary = _path_row(weapon)
	if r.is_empty():
		return &""
	return StringName(String(r.get("projectile", "")))


## A number of the path that grows with the tier ("chain_jumps", "missile_count"), else `fallback`.
static func tier_number(weapon: StringName, key: String, fallback: int) -> int:
	var r: Dictionary = _path_row(weapon)
	if r.is_empty():
		return fallback
	var v: Variant = _by_tier(r.get(key, {}) as Dictionary, tier(weapon))
	return int(v) if v != null else fallback
