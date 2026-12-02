class_name R64KDash
extends RefCounted
## Run 64 K (P6, GG 2 Dec 07:56: "to do a shift dash it should also work if you double press a or d like terraria calamity shift works too"):
## with FEEL > R64 POLISH ON and the player's SETTINGS > DOUBLE-TAP DASH ON (default ON, saved in settings.cfg) a double press of A or D dashes
## again, TIGHTER than Run 35's (the brief's reading 1, DEFAULT):
##   * two FRESH presses of the SAME direction within WINDOW (10) ticks (Run 35: 16);
##   * a press that turns him around never starts a pair (Run 35's data had it count: `double_tap_turn_counts` true);
##   * no dash when a jump was pressed in the last JUMP_GUARD (6) ticks before the second press (a hop's correction);
##   * the dash itself is the dash key's (same charge, same cooldown, same distance). Left Shift / L / the pad's button are unchanged.
## OFF (the row or the setting): FEEL > R62 DASH KEY ONLY decides as in Run 63 (the dash on its key only).
## The detector lives in R35Move (hero.r35) inside # R64K hunks; this file holds the rule's numbers and switches.

const SETTING: StringName = &"double_tap_dash"  ## GameSettings key (settings.cfg, section Accessibility), default true
const LABEL: String = "DOUBLE-TAP DASH"
const DESC: String = "press A or D twice quickly to dash"
const WINDOW: int = 10
const JUMP_GUARD: int = 6

## Probes and tests: the numbers (a probe reads the brief's default and its neighbours). -1 = the constant.
static var window_override: int = -1
static var jump_guard_override: int = -1
static var force_setting: int = -1  ## tests: 1 / 0 stands in for the player's saved setting (-1 = GameSettings)


## The double-tap dashes now: the row ON, R35 DASH's machinery ON (the dash charges), the player's setting ON.
static func on() -> bool:
	return R64Scope.polish() and R35Move.dash_on() and setting()


static func setting() -> bool:
	if force_setting >= 0:
		return force_setting == 1
	return bool(GameSettings.value(SETTING))


static func window() -> int:
	return window_override if window_override >= 0 else WINDOW


static func jump_guard() -> int:
	return jump_guard_override if jump_guard_override >= 0 else JUMP_GUARD


## The settings page shows the row only with R64 POLISH ON (OFF: the page as in Run 63).
static func shown() -> bool:
	return R64Scope.polish()
