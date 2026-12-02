class_name TierPreview
extends RefCounted
## Run 22 lane B (GG G8 / B1: "weapons that change colour and deal more damage", "upgrades you can see"): what a weapon tier is BEFORE you buy it.
## The Grimoire's info box shows, for a tier node and for the gear panel's upgrade button, the damage and reach now and at the tier ("DAMAGE x1.08 > x1.16")
## and a row of colour chips with the tier's own colours (the ones the blade, the bow or the bolt wears: data/weapon_looks.json), with GLOW and SPARKS
## written when that tier has a rim (tier 4+) or sparks (tier 6+). Reads data only; changes nothing.
##   info(weapon, tier) -> Dictionary   {name, dmg, reach, dmg_now, reach_now, owned, colours: Array[Color], glow: bool, sparks: bool}
##   lines(weapon, tier) -> Array[Array] [[text, colour]] for the info box
##   draw_chips(ci, at, weapon, tier) -> int   the chips + tags, returns the width drawn
##   chip_colours(weapon, tier) -> Array[Color]     the colours the weapon wears at that tier (gold and brown only when nothing else is left: tier 8), at most 5
##   usable_colours(weapon, tier) -> Array[Color]   the same without gold and brown: the colours an EFFECT of the tier may use (gold means parry only)

const CHIP: Vector2 = Vector2(7.0, 6.0)
const ROW: StringName = &"r22b_tier_preview"


## F2 SKILLS > R22 TIER PREVIEW (default ON, registered by Loadout at setup). OFF = Run 21: the tier's own words only.
static func on() -> bool:
	return F2Tunables.get_b(ROW, true)


static func chip_colours(weapon: StringName, tier: int) -> Array[Color]:
	var main: Array[Color] = usable_colours(weapon, tier)  # the blade's / bow's / bolt's colour, not its brown grip or gold hilt
	if main.size() >= 2:
		return _spread(main)
	var lk: Dictionary = WeaponLook.look(weapon, tier)
	var hexes: Array = (lk.get("to", []) as Array).duplicate()
	var glow: String = String(lk.get("glow", ""))
	if glow != "":
		hexes.append(glow)
	var out: Array[Color] = []
	for h: Variant in hexes:
		var c: Color = Color(String(h))
		if c.v < 0.25:
			continue
		var dup: bool = false
		for o: Color in out:
			if o.is_equal_approx(c):
				dup = true
		if not dup:
			out.append(c)
	out.sort_custom(func(a: Color, b: Color) -> bool: return a.get_luminance() < b.get_luminance())
	return _spread(out)


## At most 5 chips: the ends kept, the middle thinned.
static func _spread(cols: Array[Color]) -> Array[Color]:
	var out: Array[Color] = cols.duplicate()
	while out.size() > 5:
		out.remove_at(1 + (out.size() - 2) / 2)
	return out


static func usable_colours(weapon: StringName, tier: int) -> Array[Color]:
	var lk: Dictionary = WeaponLook.look(weapon, tier)
	var out: Array[Color] = []
	var hexes: Array = (lk.get("to", []) as Array).duplicate()
	var glow: String = String(lk.get("glow", ""))
	if glow != "":
		hexes.append(glow)
	for h: Variant in hexes:
		var c: Color = Color(String(h))
		if c.v < 0.3 or (c.s > 0.3 and c.h > 0.05 and c.h < 0.17):  # near-black ink, brown leather and gold are not the tier's colour
			continue
		var dup: bool = false
		for o: Color in out:
			if o.is_equal_approx(c):
				dup = true
		if not dup:
			out.append(c)
	out.sort_custom(func(a: Color, b: Color) -> bool: return a.get_luminance() < b.get_luminance())
	return out


static func info(weapon: StringName, tier: int) -> Dictionary:
	var cur: int = WeaponTiers.tier_of(weapon)
	var lk: Dictionary = WeaponLook.look(weapon, tier)
	return {
		"name": WeaponTiers.tier_name(weapon, tier), "tier": tier, "owned": tier <= cur,
		"dmg": WeaponTiers.damage_mult(weapon, tier), "dmg_now": WeaponTiers.damage_mult(weapon, cur),
		"reach": WeaponTiers.reach_mult(weapon, tier), "reach_now": WeaponTiers.reach_mult(weapon, cur),
		"colours": chip_colours(weapon, tier), "glow": String(lk.get("glow", "")) != "", "sparks": bool(lk.get("particle", false)),
	}


static func lines(weapon: StringName, tier: int) -> Array[Array]:
	var i: Dictionary = info(weapon, tier)
	var out: Array[Array] = []
	if bool(i["owned"]):
		out.append(["Damage x%.2f, reach x%.2f" % [float(i["dmg"]), float(i["reach"])], TreeLook.GOOD])
	else:
		out.append(["Damage x%.2f > x%.2f" % [float(i["dmg_now"]), float(i["dmg"])], TreeLook.GOOD])
		if not is_equal_approx(float(i["reach"]), float(i["reach_now"])):
			out.append(["Reach x%.2f > x%.2f" % [float(i["reach_now"]), float(i["reach"])], TreeLook.GOOD])
	return out


## The chips (ink rim, the tier's colours dark to light, at most 5) and the tags GLOW / SPARKS. Returns the width used.
static func draw_chips(ci: CanvasItem, at: Vector2, weapon: StringName, tier: int) -> int:
	var i: Dictionary = info(weapon, tier)
	var cols: Array = i["colours"] as Array
	var x: float = at.x
	UiStyle.text(ci, Vector2(x, at.y - 1.0), "COLOUR", UiStyle.DIM, false)
	x += float(UiStyle.width("COLOUR")) + 4.0
	for k: int in mini(cols.size(), 5):
		ci.draw_rect(Rect2(x, at.y, CHIP.x + 2.0, CHIP.y + 2.0), UiStyle.INK)
		ci.draw_rect(Rect2(x + 1.0, at.y + 1.0, CHIP.x, CHIP.y), cols[k] as Color)
		x += CHIP.x + 3.0
	x += 2.0
	for tag: String in (["GLOW"] if bool(i["glow"]) else []) + (["SPARKS"] if bool(i["sparks"]) else []):
		UiStyle.text(ci, Vector2(x, at.y - 1.0), tag, UiStyle.SOFT, false)
		x += float(UiStyle.width(tag)) + 4.0
	return int(x - at.x)
