class_name WeaponTiers
extends RefCounted
## Run 03 A4: weapon tiers. Each of the four weapons has 8 tiers (data/weapon_tiers.json, written by tools/make_weapon_tiers.py).
## Tiers 2, 3, 5, 6, 7 = a palette shift plus a small stat bump; tier 4 and 8 = the BIG weapon: a bigger sprite (the upper_wpn4 mask sheets,
## drawn by hero_rig_visual.gd), a new attack look (effect sheets named <id>_t4, swapped in by FxSpawner.configure), a wider reach. Where tiers
## are earned is decided later: for now F2 (tab TIERS) has one slider per weapon, and a tape's "playtest" header can set tier_<weapon>.
##   tier_of(weapon)   the tier on screen (forced > tape header > F2 slider > 1)
##   damage_mult / reach_mult / palette / fx_colours   what that tier changes
##   fx_id(id)         the big tier's attack look for an effect id (id + "_t4"), else the id
##   split_bolts()     the tier-4 magic: its bolts split in two at the end (HeroCombat / Projectile)
const PATH: String = "res://data/weapon_tiers.json"
const TAB: String = "TIERS"
const MAX_TIER: int = 8
const BIG_FROM: int = 4
const WEAPONS: Array[StringName] = [&"ferrum", &"arcanum", &"sagitta", &"umbra"]
const PREFIXES: Dictionary[String, StringName] = {"ferrum_": &"ferrum", "sagitta_": &"sagitta", "arcanum_": &"arcanum", "umbra_": &"umbra"}
const SWAP_SHADER: Shader = preload("res://game/combat/fx_tier_swap.gdshader")
const FX_META: StringName = &"tier_swap_mat"
## A test or a script sets a tier here (wins over the tape and F2); clear_forced() after.
static var forced: Dictionary[StringName, int] = {}
static var _data: Dictionary = {}
static var _mats: Dictionary[String, ShaderMaterial] = {}


static func _load() -> Dictionary:
	if _data.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if parsed is Dictionary:
			_data = parsed as Dictionary
	return _data


static func clear_forced() -> void:
	forced.clear()


## The tier on screen for a weapon (1..8).
static func tier_of(weapon: StringName) -> int:
	if forced.has(weapon):
		return clampi(forced[weapon], 1, MAX_TIER)
	# R63H begin
	if Kit.story():  # Run 63 H (the kit bug): past the card too
		return 1  # Run 35 C item 4 (GG 19 Nov: every weapon starts un-upgraded): BEGIN's story has no tier source yet, so the F2 tier sliders / a lab file never reach it
	# R63H end
	var id: StringName = StringName("tier_%s" % weapon)
	if Bridge.playing:
		# a reel tape: "tiers": {"ferrum": [[0, 1], [200, 4]]} = tier 1 from frame 0, tier 4 from frame 200 (a change in the middle of the run)
		var steps: Variant = (Bridge.tape.get("tiers", {}) as Dictionary).get(String(weapon))
		if steps is Array:
			var t: int = 1
			for st: Variant in (steps as Array):
				if Bridge.frame >= int((st as Array)[0]):
					t = int((st as Array)[1])
			return clampi(t, 1, MAX_TIER)
		if Bridge.tape.has("playtest"):
			var pt: Dictionary = Bridge.tape["playtest"] as Dictionary
			if pt.has(String(id)):
				return clampi(int(pt[String(id)]), 1, MAX_TIER)
	return clampi(roundi(F2Tunables.get_f(id, 1.0)), 1, MAX_TIER)


## Tier 4 and up with the BIG TIER LOOK switch on: the big sprite, the new attack sheets.
static func is_big(weapon: StringName) -> bool:
	return tier_of(weapon) >= BIG_FROM


## One tier's row {tier, name, damage, reach, big, glow, dps, palette: Array[hex], fx: Array[hex]}; {} for an unknown weapon.
static func row(weapon: StringName, tier: int) -> Dictionary:
	var w: Dictionary = (_load().get("weapons", {}) as Dictionary).get(String(weapon), {}) as Dictionary
	var tiers: Array = w.get("tiers", []) as Array
	var t: int = clampi(tier, 1, MAX_TIER)
	if t - 1 < tiers.size():
		return tiers[t - 1] as Dictionary
	return {}


static func tier_name(weapon: StringName, tier: int) -> String:
	return String(row(weapon, tier).get("name", ""))


## The damage factor of the weapon at its tier. Run 22 B (GG F4): the live factor (tier < 0) also carries the hero's
## level damage (Loadout.level_damage_mult: +4% a damage level, data/levels.json); a preview of a given tier does not.
static func damage_mult(weapon: StringName, tier: int = -1) -> float:
	return _tier_damage(weapon, tier) * (_level_mult() if tier < 0 else 1.0)


static func _level_mult() -> float:
	var ml: SceneTree = Engine.get_main_loop() as SceneTree
	var lo: Node = ml.root.get_node_or_null(^"Loadout") if ml != null else null
	return float(lo.call(&"level_damage_mult")) if lo != null else 1.0


static func _tier_damage(weapon: StringName, tier: int) -> float:
	var t: int = tier_of(weapon) if tier < 0 else tier
	var g: Dictionary = gear_tier(weapon, t)  # Run 09 A4: data/gear.json tiers[].damage_mult is the contract; weapon_tiers.json is the fallback
	if g.has("damage_mult"):
		return float(g["damage_mult"]) * WeaponForms.damage(weapon)  # Run 12 D: the form's own weight
	return float(row(weapon, t).get("damage", 1.0)) * WeaponForms.damage(weapon)


## Run 09 A4: the weapon's tier row in data/gear.json (Inventory), or {}.
static func gear_tier(weapon: StringName, tier: int) -> Dictionary:
	var ml: SceneTree = Engine.get_main_loop() as SceneTree
	var inv: Node = ml.root.get_node_or_null(^"Inventory") if ml != null else null
	if inv == null:
		return {}
	return inv.call(&"tier_row", weapon, clampi(tier, 1, MAX_TIER)) as Dictionary


## The melee reach factor of the weapon at its tier.
static func reach_mult(weapon: StringName, tier: int = -1) -> float:
	return float(row(weapon, tier_of(weapon) if tier < 0 else tier).get("reach", 1.0)) * WeaponForms.reach(weapon)  # Run 12 D: the form's reach


## The HDR factor of the drawn weapon (0 = plain).
static func glow(weapon: StringName, tier: int = -1) -> float:
	return float(row(weapon, tier_of(weapon) if tier < 0 else tier).get("glow", 0.0))


## The held DPS of a tier: the tier-1 DPS of the school (docs/design/TYPES_BALANCE.md) times the tier's damage.
static func dps(weapon: StringName, tier: int) -> float:
	return float(row(weapon, tier).get("dps", 0.0))


## The 12 colours of the weapon drawing's classes at a tier (hi, a, b, d, gold, gold_d, grip, grip_d, gem, wood, ink, dark).
static func palette(weapon: StringName, tier: int) -> Array[Color]:
	var out: Array[Color] = []
	for hex: Variant in (row(weapon, tier).get("palette", []) as Array):
		out.append(Color(String(hex)))
	return out


static func fx_colours(weapon: StringName, tier: int) -> Array[Color]:
	var out: Array[Color] = []
	if weapon == &"arcanum":  # Run 09 A4: the magic bolt takes the tier look of data/weapon_looks.json
		for hex: Variant in (WeaponLook.look(weapon, tier).get("to", []) as Array):
			out.append(Color(String(hex)))
		if out.size() >= 4:
			return out
		out.clear()
	for hex: Variant in (row(weapon, tier).get("fx", []) as Array):
		out.append(Color(String(hex)))
	return out


static func fx_source(weapon: StringName) -> Array[Color]:
	var out: Array[Color] = []
	for hex: Variant in ((_load().get("fx_from", {}) as Dictionary).get(String(weapon), []) as Array):
		out.append(Color(String(hex)))
	return out


static func school_of_fx(id: StringName) -> StringName:
	var s: String = String(id)
	for p: String in PREFIXES:
		if s.begins_with(p):
			return PREFIXES[p]
	return &""


## The big tier's attack look: `id` + "_t4" when that weapon is at tier 4 or more and the sheet exists. Ids that already are twins stay.
static func fx_id(id: StringName) -> StringName:
	var weapon: StringName = school_of_fx(id)
	if weapon == &"" or String(id).ends_with("_t4") or not is_big(weapon):
		return id
	var twin: StringName = StringName(String(id) + "_t4")
	return twin if FxSpawner.has_fx(twin) else id


## Points `sprite` at the tier palette of effect `id` (a shared material per weapon and tier), or clears it when there is none to apply.
## Only touches a material this class set before (FX_META), so no other effect's material is lost.
static func apply_fx_palette(sprite: AnimatedSprite2D, id: StringName) -> void:
	var weapon: StringName = school_of_fx(id)
	var tier: int = tier_of(weapon) if weapon != &"" else 1
	# tier 4 is the big sheet as drawn (its own colours); 3 and 5-8 are palette swaps of the school's ramp
	var own_look: bool = tier == BIG_FROM and String(id).ends_with("_t4") and weapon != &"arcanum"  # Run 09 A4: the big bolt (tier 4+) takes the tier colours too
	var lowest: int = 1 if weapon == &"arcanum" else 2
	if weapon == &"" or tier <= lowest or own_look:
		if sprite.material != null and sprite.has_meta(FX_META):
			sprite.material = null
			sprite.remove_meta(FX_META)
		return
	var key: String = "%s%d" % [weapon, tier]
	var mat: ShaderMaterial = _mats.get(key)
	if mat == null:
		var from: Array[Color] = fx_source(weapon)
		var to: Array[Color] = fx_colours(weapon, tier)
		if from.size() < 4 or to.size() < 4:
			return
		mat = ShaderMaterial.new()
		mat.shader = SWAP_SHADER
		for i: int in 4:
			mat.set_shader_parameter(StringName("from_%d" % i), from[i])
			mat.set_shader_parameter(StringName("to_%d" % i), to[i])
		_mats[key] = mat
	sprite.material = mat
	sprite.set_meta(FX_META, true)


## The tier-4 magic: its bolts split in two where they end (range or a hit).
static func split_bolts() -> bool:
	return is_big(&"arcanum")


static func register_f2() -> void:
	for w: StringName in WEAPONS:
		F2Tunables.add_number(TAB, StringName("tier_%s" % w), "%s TIER" % String(w).to_upper(),
			"the %s tier 1-8: 2, 3, 5, 6, 7 are a new palette and a small bump; 4 is the big weapon (bigger sprite, new attack look, wider reach); 8 is full Ichor gold" % w,
			1.0, float(MAX_TIER), 1.0, 1.0)
