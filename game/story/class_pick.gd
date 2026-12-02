class_name ClassPick
extends RefCounted
## Run 27 lane S: the class pick (docs/goal27/STORY_SLICE.md). After the spar the hero picks the form Desire's power takes: sword, magic or
## bow. The pick is his starting weapon in BEGIN's chain (it replaces "ferrum" in data/chain.json start); the shrines give the other two
## (data/story/classes.json grants replace chain.json grants for those rooms). The chain (rooms/showcase/chain.gd, lane T) reads it here; the
## chain's checkpoint stores it (to_checkpoint / from_checkpoint) so CONTINUE restores it. THE HALL, TRIALS and FREE MODE never read it.

const DATA_PATH: String = "res://data/story/classes.json"
const WEAPONS: Array[StringName] = [&"ferrum", &"arcanum", &"sagitta"]  ## the three forms: gated inside the chain (Progression)

static var picked: StringName = &""  ## &"sword" | &"magic" | &"bow"; &"" = no pick (plays as the default)
static var _data: Dictionary = {}


static func data() -> Dictionary:
	if _data.is_empty():
		var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH)) if FileAccess.file_exists(DATA_PATH) else null
		_data = v as Dictionary if v is Dictionary else {}
	return _data


## The class keys left to right (the silhouettes, keys 1/2/3).
static func order() -> Array[StringName]:
	var out: Array[StringName] = []
	for k: Variant in (data().get("order", ["sword", "magic", "bow"]) as Array):
		out.append(StringName(String(k)))
	return out


static func has_class(key: StringName) -> bool:
	return (data().get("classes", {}) as Dictionary).has(String(key))


## The class in effect: the pick, else the data's default (sword).
static func current() -> StringName:
	if picked != &"" and has_class(picked):
		return picked
	return StringName(String(data().get("default", "sword")))


static func spec(key: StringName) -> Dictionary:
	return (data().get("classes", {}) as Dictionary).get(String(key), {}) as Dictionary


static func weapon_of(key: StringName) -> StringName:
	return StringName(String(spec(key).get("weapon", "ferrum")))


static func label_of(key: StringName) -> String:
	return String(spec(key).get("label", String(key).to_upper()))


## The chain's start set with the sword swapped for the picked weapon (a copy; the base is chain.json "start").
static func start_set(base: Array) -> Array:
	var out: Array = []
	var w: String = String(weapon_of(current()))
	for k: Variant in base:
		var s: String = String(k)
		if WEAPONS.has(StringName(s)):
			continue
		out.append(s)
	out.insert(0, w)
	return out


## The step room `room_id`'s shrine gives: the class's own grant for that room, else chain.json's.
static func grant_of(room_id: String, base: Dictionary) -> String:
	var g: Dictionary = spec(current()).get("grants", {}) as Dictionary
	if g.has(room_id):
		return String(g[room_id])
	return String(base.get(room_id, ""))


## True for a weapon key while BEGIN's chain decides what is owned (the pick can leave the sword un-owned until a shrine gives it).
static func gated_in_chain(key: StringName) -> bool:
	return WEAPONS.has(key)


## Makes `key` the pick and puts its weapon in his hand (Loadout). False for an unknown key.
static func pick(key: StringName) -> bool:
	if not has_class(key):
		return false
	picked = key
	Loadout.set_value("weapon", weapon_of(key))
	return true


static func reset() -> void:
	picked = &""
	# R63K begin
	R63Weapons.reset()  # lane K (C3): a new chain: nothing taken at the stage yet (the rule itself is the row's)
	# R63K end


static func to_checkpoint() -> Dictionary:
	return {"class": String(picked)}


static func from_checkpoint(cp: Dictionary) -> void:
	var k: StringName = StringName(String(cp.get("class", "")))
	picked = k if has_class(k) else &""
