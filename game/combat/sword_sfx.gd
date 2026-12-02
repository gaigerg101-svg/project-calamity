class_name SwordSfx
extends RefCounted
## Run 11 A5 (GG 10 Nov: "the sword doesn't feel threatening or powerful"): the sword's attack sounds play a new set. data/sword_sfx.json maps
## every sword sound id (whooshes, hits, the three specials, sfx_map hit_light / hit_heavy / hit_crit) to a job ("kind"); the set (b / c) picks
## the event `r11_sword_<kind>_<set>` in data/sfx_map.json (files built by tools/sound/r11_sword_build.py, loudness-matched to the old set).
## Louder with the sword's tier (+TIER_DB per tier above 1). F2 SOUND > SWORD SOUND NEW OFF = the old set (A); SWORD SOUND SET picks B or C.
## The pick page: proofs/sfx_pick_sword/index.html (A = the old set, B, C). Every other sound is locked (data/gg_locks.json).

const PATH: String = "res://data/sword_sfx.json"
const TAB: String = "SOUND"
const TIER_DB: float = 0.4
const TIER_DB_MAX: float = 2.8
static var _map: Dictionary = {}
static var _default_set: String = "b"
static var remapped: Array[StringName] = []  ## the last remaps (tests)


static func register_f2() -> void:
	F2Tunables.add_number(TAB, &"r11a_sword_sfx_set", "SWORD SOUND SET", "1 = B (steel and weight), 2 = C (brutal). A = the old set: switch SWORD SOUND NEW off", 1.0, 2.0, 1.0, 1.0 if _default() == "b" else 2.0)


static func _load() -> void:
	if not _map.is_empty() or not FileAccess.file_exists(PATH):
		return
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if v is Dictionary:
		_map = (v as Dictionary).get("ids", {}) as Dictionary
		_default_set = String((v as Dictionary).get("default_set", "b"))


static func _default() -> String:
	_load()
	return _default_set


static func on() -> bool:
	return true


static func set_id() -> String:
	var n: int = roundi(F2Tunables.get_f(&"r11a_sword_sfx_set", 1.0 if _default() == "b" else 2.0))
	return "c" if n == 2 else "b"


## The event that plays for sound id `id` (unchanged when it is not a sword sound, or the row is off).
static func event_for(id: StringName) -> StringName:
	if not on():
		return id
	_load()
	var kind: Variant = _map.get(String(id), null)
	if kind == null:
		return id
	var out: StringName = StringName("r11_sword_%s_%s" % [String(kind), set_id()])
	remapped.append(out)
	if remapped.size() > 32:
		remapped.pop_front()
	return out


static func is_sword(id: StringName) -> bool:
	_load()
	return _map.has(String(id))


## Extra dB for the sword's tier (a tier 8 blade hits louder).
static func tier_db() -> float:
	return minf(TIER_DB_MAX, TIER_DB * float(maxi(0, WeaponTiers.tier_of(&"ferrum") - 1)))


## Plays sword sound `id` (remapped, louder with the tier). Returns false when `id` is not a sword sound (the caller plays it as before).
static func play(tree: SceneTree, id: StringName, extra_db: float = 0.0) -> bool:
	if not on() or not is_sword(id):
		return false
	SoundCues.log.append(id)  # the old id is still logged (the suites that listen for it), then the event that really plays
	SoundCues.play_id(tree, event_for(id), extra_db + tier_db())
	return true
