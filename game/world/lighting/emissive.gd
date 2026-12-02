class_name Emissive
extends RefCounted
## Run 13 lane D (docs/design/GLOW.md): what counts as a light. A pixel glows when it is above 1.0 in the 2D buffer (PostGrade's TRUE GLOW gathers
## those). A canvas_item shader cannot write above its item's colour, so the marker is the item's own self_modulate or draw colour.
## Render only: nothing here changes how a shot, a beam or a weapon behaves. Never the sword, at any tier (GG, G15): no code path touches it.
## Colour law: parry is pale gold, Ichor is deep amber (the two sit side by side in proofs/r13/d), everything else its own ramp.

const SHOT_GAIN: Dictionary = {&"arcanum": 2.3, &"sagitta": 1.9}
const BEAM_GAIN: float = 1.4
const TIER_FROM: int = 6     ## weapon tiers 6, 7, 8 (bow and magic only) glow a step more each
const TIER_STEP: float = 0.3
const ICHOR_AMBER: Color = Color(3.4, 1.12, 0.07)  ## ichor_2 #e08a14 in linear, x 4.5: deep amber, its red well above its green
const ICHOR_POINT_ENERGY: float = 0.8
const BOW_EDGE_GAIN: float = 1.25   ## tier 6: the bow's lit rim passes the threshold; its dark wood never does
const HAND_GAIN: float = 2.0


## The gain of a shot of this school (tiers 6+ more).
static func shot_gain(school: StringName) -> float:
	if not SHOT_GAIN.has(school):
		return 1.0
	return float(SHOT_GAIN[school]) + TIER_STEP * float(maxi(0, WeaponTiers.tier_of(school) - TIER_FROM + 1))


static func gain_color(k: float) -> Color:
	return Color(k, k, k, 1.0)


## A hero shot in flight: its sprite above 1.0 where its ramp is bright.
static func mark_shot(p: Projectile, on: bool) -> void:
	if p._sprite == null or p.data == null or p.data.type == &"ferrum":
		return
	p._sprite.self_modulate = gain_color(shot_gain(p.data.type)) if on else Color.WHITE


## A drawn beam: the white core and the top of the ramp go above 1.0; its dithered rim stays under.
static func mark_beam(b: Beam, on: bool) -> void:
	if b.line != null:
		b.line.self_modulate = gain_color(BEAM_GAIN) if on else Color.WHITE


## An enemy's gold shot or a shot sent back by a parry: pale gold, drawn in code on the node.
static func mark_parry_shot(p: Projectile, on: bool) -> void:
	p.self_modulate = gain_color(1.8) if on else Color.WHITE


## The bow's tier look from tier 6, and the casting hand's rim (tier 4 up has one): both are the hero's weapons, and neither is the sword.
static func mark_weapons(visual: Node, on: bool) -> void:
	if visual == null:
		return
	var bl: Variant = visual.get(&"bow_layer")
	if bl is BowLayer and (bl as BowLayer).bow != null:
		var t: int = WeaponTiers.tier_of(&"sagitta")
		(bl as BowLayer).bow.self_modulate = gain_color(BOW_EDGE_GAIN + TIER_STEP * float(t - TIER_FROM)) if on and t >= TIER_FROM else Color.WHITE
	var hg: Variant = visual.get(&"_hand_glow")
	if hg is HandGlow and is_instance_valid(hg):
		(hg as HandGlow).self_modulate = gain_color(HAND_GAIN) if on else Color.WHITE
