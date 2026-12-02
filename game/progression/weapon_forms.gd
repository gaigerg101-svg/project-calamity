class_name WeaponForms
extends RefCounted
## Run 12 lane D (contract 6; GG: "different swords and bows: different sprites, same animations"): which form of a weapon he holds. A form is a
## gear.json row with `weapon` and its own hidden slot (form_ferrum, form_sagitta, form_arcanum); no form = the weapon as it always was.
##   sword_sheet() / bow_sheet(state, fallback)  the form's pre-rotated sheet (same cells and grip as the base; tools/r12d_weapons.py), or the base one
##   damage(w) / reach(w) / speed(w)              the form's numbers (1.0 with no form): WeaponTiers and HeroCombat multiply by them
## F2 WEAPONS > WEAPON FORMS (ON). OFF: every weapon is its base form and the numbers are 1.

const F2_ROW: StringName = &"r12d_weapon_forms"

static var _tex: Dictionary = {}  ## path -> Texture2D (or null: the file is missing)


static func register_f2() -> void:
	pass  # Run 22 (R22-L16): WEAPONS > WEAPON FORMS retired (always on, GG 13 Nov)


static func on() -> bool:
	return true


static func form_of(weapon: StringName) -> StringName:
	return Inventory.form_of(weapon) if on() else &""


static func damage(weapon: StringName) -> float:
	return _stat(weapon, "damage")


static func reach(weapon: StringName) -> float:
	return _stat(weapon, "reach")


static func speed(weapon: StringName) -> float:
	return _stat(weapon, "speed")


static func _stat(weapon: StringName, key: String) -> float:
	var id: StringName = form_of(weapon)
	if id == &"":
		return 1.0
	return float((Inventory.item(id).get("stats", {}) as Dictionary).get(key, 1.0))


static func _load(path: String) -> Texture2D:
	if not _tex.has(path):
		_tex[path] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	return _tex[path] as Texture2D


## The form's sword sheet, null for the base sword.
static func sword_sheet() -> Texture2D:
	var id: StringName = form_of(&"ferrum")
	if id == &"":
		return null
	return _load(str(Inventory.item(id).get("sprite", "")))


## The form's bow sheet for a draw state, or `fallback` for the base bow.
static func bow_sheet(state: String, fallback: Texture2D) -> Texture2D:
	var id: StringName = form_of(&"sagitta")
	if id == &"":
		return fallback
	var t: Texture2D = _load(str(Inventory.item(id).get("sprite", "")) + "bow_%s.png" % state)
	return t if t != null else fallback
