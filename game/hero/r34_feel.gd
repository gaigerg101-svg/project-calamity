class_name R34Feel
extends RefCounted
## Run 34 lane P (docs/goal34/FEEL_AUDIT.md; the class playtest of 18 Nov): the five F2 FEEL rows of this lane and the numbers behind them.
## The numbers live in data/config.json "r34p" (CombatConfig); the F2 row's description prints them. ON = new, OFF = v3-r33-final exactly.
##   R34 DASH CHARGES   two dashes, one comes back every `dash_recharge_s` on the ground; in the air one dash per jump, back on landing only
##                      (a hit, a kill or a wall no longer gives it back). Before: unlimited on the ground (a dash every 24 ticks).
## (the other rows are registered by their own items: FACE THE AIM, CALM WALK, HIT FEEL, SAPHEART TELLS)

const TAB: String = "FEEL"
const DASH_ROW: StringName = &"r34p_dash_charges"
const SECTION: String = "r34p"


static func num(key: String, fallback: float) -> float:
	return CombatConfig.get_f(SECTION, key, fallback)


## Registered from HeroCombat.register_f2 (setup), never lazily per frame.
static func register_f2() -> void:
	R35Move.register_f2()  # Run 35 M: FEEL > R35 DASH (the charge rules below follow it while it is ON)
	WingFlightFx.register_f2()  # Run 35 M: AIR > R35 WINGS (the held wing effect)
	R36Kit.register_f2()  # Run 36 K: AIR > R36 WINGS, FEEL > R36 AIR DASH RECHARGE
	if F2Tunables.has(DASH_ROW):
		return
	F2Tunables.add_toggle(TAB, DASH_ROW, "R34 DASH CHARGES",
		"ON (Run 34, class playtest 18 Nov: \"the dash can be spammed\"): you hold %d dashes, one comes back every %.1f s while you stand on the ground (the notches by the mana bar show them); in the air one dash per jump, back on landing only (a hit, a kill or a wall no longer gives it back). Numbers: data/config.json r34p dash_charges, dash_recharge_s, air_dashes_per_jump. OFF: Run 33 (a dash every 0.4 s without limit; the air dash comes back on a hit, a kill or a wall)"
			% [dash_charges_max(), dash_recharge_s()], true)


static func dash_charges_on() -> bool:
	return R35Move.dash_on() or F2Tunables.get_b(DASH_ROW, true)  # Run 35 M: R35 DASH carries the charge system itself


static func dash_charges_max() -> int:
	if R35Move.dash_on():
		return R35Move.charges_max()  # Run 35 M: one, two once the second charge is earned
	return maxi(1, roundi(num("dash_charges", 2.0)))


static func dash_recharge_s() -> float:
	if R35Move.dash_on():
		return R35Move.cooldown_s()  # Run 35 M (rule M1): one breath, about 1 s
	return maxf(0.1, num("dash_recharge_s", 1.0))


## Ticks (60 Hz) until one charge is back while he stands on the ground.
static func dash_recharge_ticks() -> int:
	return maxi(1, roundi(dash_recharge_s() * 60.0))


static func air_dashes_per_jump() -> int:
	return maxi(0, roundi(num("air_dashes_per_jump", 1.0)))
