class_name R36Kit
extends RefCounted
## Run 36 lane K (docs/goal36/KIT_RULES.md): the kit's F2 rows and numbers. hero.gd / paper_doll.gd keep one-line hooks into this file.
## The numbers live in data/config.json "r36k" (CombatConfig); every row's description prints them. ON = new, OFF = v3-r35-final exactly.
##   R36 WINGS              (rule K1, K2) the Seraph wings redrawn big: 10 flap drawings with a 130 degree stroke, wide glide, no wake, no shed feathers
##   R36 AIR DASH RECHARGE  (rule K3) the dash cooldown runs in the air; the one-air-dash-per-jump limit is gone
##   R36 SKILL TREE V2      (rules K4-K8) registered by the tree's own file (game/ui/tree/r36_tree.gd) so the screen owns its row

const SECTION: String = "r36k"
const WINGS_ROW: StringName = &"r36k_wings"
const AIR_DASH_ROW: StringName = &"r36k_air_dash"
const TAB_AIR: String = "AIR"
const TAB_FEEL: String = "FEEL"


static func num(key: String, fallback: float) -> float:
	return CombatConfig.get_f(SECTION, key, fallback)


## Registered from R34Feel.register_f2 (setup), never lazily per frame.
static func register_f2() -> void:
	if F2Tunables.has(WINGS_ROW):
		return
	F2Tunables.add_toggle(TAB_AIR, WINGS_ROW, "R36 WINGS",
		"ON (Run 36, GG 19 Nov: \"the wing animation needs to be redone: full big swoops, and the trail behind it looks really ugly\"): the Seraph wings are redrawn big: %d flap drawings sweep the wing from straight up to far down and back (a 130 degree stroke, the feather tips lag it), the body is pulled up %d px on each downstroke, a beat is %d ticks, the glide spreads both wings wide and flat; the ribbon wake behind the wing and the shed feathers are gone. Flight itself is unchanged (1 s, an accelerating rise, a free glide at 1/3 of the fall). Numbers: data/config.json r36k wing_beat_ticks, wing_body_pull_px. OFF: Run 35's wings (five drawings, the wake)" % [10, body_pull_px(), beat_ticks()], true)
	F2Tunables.add_toggle(TAB_FEEL, AIR_DASH_ROW, "R36 AIR DASH RECHARGE",
		"ON (Run 36, GG 19 Nov: \"your dash can also recharge in the air, like Terraria / Calamity\"): the dash's breath (1.0 s, R35 DASH) keeps running while you are in the air, and the one-air-dash-per-jump limit is gone: dash, wait the breath, dash again without landing. OFF: Run 35 (the breath waits for the ground, one dash per jump)", true)


## ON in the game (registered in setup, default ON); a suite that never registered the row runs Run 35's wings.
static func wings_on() -> bool:
	return F2Tunables.has(WINGS_ROW) and F2Tunables.get_b(WINGS_ROW, true)


## ON in the game; a suite that never registered the row runs Run 35's dash rules.
static func air_dash_on() -> bool:
	return F2Tunables.has(AIR_DASH_ROW) and F2Tunables.get_b(AIR_DASH_ROW, true)


## True when the dash is gated by its timer alone: R36 AIR DASH RECHARGE ON and the charge system running (R35 DASH or R34 DASH CHARGES). Then the breath
## runs in the air and the one-air-dash-per-jump limit does not apply. OFF (or no charge system): Run 35 exactly.
static func air_dash_free() -> bool:
	return air_dash_on() and R34Feel.dash_charges_on()


## Ticks per wing beat while R36 WINGS is ON (the 10 drawings' holds are scaled to it).
static func beat_ticks() -> int:
	return clampi(roundi(num("wing_beat_ticks", 16.0)), 8, 30)


## HDR lift of the wing while it climbs (x1 + this x the flight time left), and the dim in a glide: small, the drawing is already light on dark wood.
static func glow_gain() -> float:
	return maxf(0.0, num("wing_glow_gain", 0.25))


static func dim_glide() -> float:
	return clampf(num("wing_dim_glide", 0.9), 0.4, 1.0)


## Ticks one glide drawing is held before the pair breathes to the next.
static func glide_breath_ticks() -> int:
	return clampi(roundi(num("wing_glide_breath_ticks", 24.0)), 6, 90)


## Largest body lift in px on a downstroke (the json's `bob` row is scaled to it: 2 = the row as drawn).
static func body_pull_px() -> int:
	return clampi(roundi(num("wing_body_pull_px", 2.0)), 0, 4)


## The body's offset in whole px for flap drawing `cell` of a layer whose json has a `bob` row (R36 WINGS ON, flying), else 0.
static func bob_px(bob: Array, cell: int, flying: bool, pose: String) -> int:
	if not flying or pose != "flap" or bob.is_empty() or cell < 0 or cell >= bob.size():
		return 0
	var scale: float = float(body_pull_px()) / 2.0
	return roundi(float(bob[cell]) * scale)


## Which drawing of a flap beat is on screen `t` ticks into a beat of `period` ticks, from the json's `holds` (relative lengths).
static func beat_index_holds(t: int, period: int, holds: Array) -> int:
	var total: float = 0.0
	for h: Variant in holds:
		total += float(h)
	if total <= 0.0 or holds.is_empty():
		return 0
	var u: float = float(t) / float(maxi(1, period)) * total
	var acc: float = 0.0
	for i: int in holds.size():
		acc += float(holds[i])
		if u < acc:
			return i
	return holds.size() - 1
