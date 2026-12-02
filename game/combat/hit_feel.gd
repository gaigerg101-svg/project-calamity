class_name HitFeel
extends RefCounted
## Run 03 A2 (GG, 8 Nov: "make the hits satisfying"): the numbers behind a hit's weight, all in F2 (tab HITS, section COMBAT).
##   hit-stop by weapon: the frames the base formula gives (TuningData.hitstop_frames) times the weapon's row, times the player's HIT-STOP setting
##   (GameSettings.hitstop_strength), rounded to whole frames. The victim always freezes; the hero freezes only where he already did
##   (the air stall), nothing here makes an attack stop or push him on the ground.
##   shake by hit size: 1 px for a light hit, more for a heavy one or a crit, times SHAKE BY HIT SIZE and the player's screen shake setting.
##   the dummy's reaction: flash length, a small slide away, a combo counter, damage numbers (each has an F2 switch, ON by default).

const TAB: String = "HITS"
const WEAPON_ROWS: Dictionary[StringName, StringName] = {
	&"ferrum": &"hs_ferrum", &"sagitta": &"hs_sagitta", &"umbra": &"hs_umbra", &"arcanum": &"hs_arcanum",
}
const WEAPON_DEFAULT: Dictionary[StringName, float] = {&"ferrum": 1.6, &"sagitta": 1.2, &"umbra": 1.0, &"arcanum": 1.2}
const HITSTOP_CAP: int = 30


## Reach: the hit rects of the sword and the daggers grow by these factors (forward only in x; height about the rect's middle). The drawn
## arcs were re-exported bigger by the same factors (tools/pixelfx/calamity-recipes.json "reach"), never scaled at runtime.
const REACH_TAB: String = "REACH"
const DEBUG_TAB: String = "DEBUG"  ## not in F2Tunables.section_of_tab, so it lands in the CHEATS section
const REACH_DEFAULT: Dictionary[StringName, Vector2] = {&"ferrum": Vector2(1.25, 1.20), &"umbra": Vector2(1.30, 1.10)}


static func register_reach_f2() -> void:
	F2Tunables.add_number(REACH_TAB, &"reach_ferrum_x", "SWORD REACH (X)", "how far forward the sword hits, times the old reach (1.25 = 25% more)", 0.5, 2.0, 0.05, REACH_DEFAULT[&"ferrum"].x)
	F2Tunables.add_number(REACH_TAB, &"reach_ferrum_y", "SWORD HEIGHT (X)", "how tall the sword's hit area is, times the old height", 0.5, 2.0, 0.05, REACH_DEFAULT[&"ferrum"].y)
	F2Tunables.add_number(REACH_TAB, &"reach_umbra_x", "DAGGER REACH (X)", "how far forward the daggers hit, times the old reach (1.3 = 30% more)", 0.5, 2.0, 0.05, REACH_DEFAULT[&"umbra"].x)
	F2Tunables.add_number(REACH_TAB, &"reach_umbra_y", "DAGGER HEIGHT (X)", "how tall the daggers' hit area is, times the old height", 0.5, 2.0, 0.05, REACH_DEFAULT[&"umbra"].y)
	# Run 04B B1 (GG: "remove the red rectangle hitbox"): a debug row on the CHEATS section's DEBUG page, default OFF, and TRANSIENT: never saved,
	# never read back from user://f2_tunables.cfg, so no capture or stray click can leave a red box on for good.
	F2Tunables.mark_transient(&"show_reach")
	F2Tunables.add_toggle(DEBUG_TAB, &"show_reach", "SHOW REACH (DEBUG)", "debug only: draw the hit area of every swing as a 1 px red outline. Off at every launch, never saved", false)
	F2Tunables.mark_advanced(&"reach_ferrum_y")
	F2Tunables.mark_advanced(&"reach_umbra_y")


## The (x, y) reach factors for a weapon type; (1, 1) for the bow and the magic, which hit with shots.
static func reach_of(type: StringName) -> Vector2:
	if not REACH_DEFAULT.has(type):
		return Vector2.ONE
	var d: Vector2 = REACH_DEFAULT[type]
	return Vector2(F2Tunables.get_f(StringName("reach_%s_x" % type), d.x), F2Tunables.get_f(StringName("reach_%s_y" % type), d.y))


## One hit rect (feet origin, facing right) with the reach applied: the front edge moves out by `k.x` (a rect that starts behind the feet
## keeps its back edge), the height grows by `k.y` about its middle.
static func reach_rect(r: Rect2, k: Vector2) -> Rect2:
	if not r.has_area():
		return r
	var x0: float = r.position.x * k.x if r.position.x > 0.0 else r.position.x
	var x1: float = (r.position.x + r.size.x) * k.x if r.position.x + r.size.x > 0.0 else r.position.x + r.size.x
	var mid: float = r.position.y + r.size.y * 0.5
	var h: float = r.size.y * k.y
	return Rect2(roundf(x0), roundf(mid - h * 0.5), roundf(x1) - roundf(x0), roundf(h))


static func register_f2() -> void:
	register_reach_f2()
	F2Tunables.add_number(TAB, &"hs_ferrum", "SWORD HIT-STOP (X)", "the freeze on a sword hit, times the base freeze (1 = the old one)", 0.0, 3.0, 0.1, WEAPON_DEFAULT[&"ferrum"])
	F2Tunables.add_number(TAB, &"hs_umbra", "DAGGER HIT-STOP (X)", "the freeze on a dagger hit, times the base freeze", 0.0, 3.0, 0.1, WEAPON_DEFAULT[&"umbra"])
	F2Tunables.add_number(TAB, &"hs_sagitta", "BOW HIT-STOP (X)", "the freeze on an arrow hit, times the base freeze", 0.0, 3.0, 0.1, WEAPON_DEFAULT[&"sagitta"])
	F2Tunables.add_number(TAB, &"hs_arcanum", "MAGIC HIT-STOP (X)", "the freeze on a bolt or beam hit, times the base freeze", 0.0, 3.0, 0.1, WEAPON_DEFAULT[&"arcanum"])
	F2Tunables.add_number(TAB, &"hit_shake", "SHAKE BY HIT SIZE (X)", "screen shake of a hit: 1 px light, 2 heavy, 3 crit or finisher, times this (0 = none)", 0.0, 3.0, 0.25, 1.0)
	F2Tunables.add_number(TAB, &"hit_knock", "DUMMY SLIDE (PX)", "how far the training dummy slides away from each hit (0 = it stays put)", 0.0, 16.0, 1.0, 4.0)
	F2Tunables.add_toggle(TAB, &"hit_numbers", "DAMAGE NUMBERS", "a rising number on every hit", true)
	F2Tunables.add_toggle(TAB, &"hit_combo", "COMBO COUNTER", "the training dummy counts your hits in a row", true)
	F2Tunables.add_number(TAB, &"dash_queue_f", "DASH QUEUE (F)", "a dash pressed this many frames before an attack can be dash-cancelled still goes off when it can", 0.0, 30.0, 1.0, 14.0)
	F2Tunables.mark_advanced(&"dash_queue_f")
	F2Tunables.mark_advanced(&"hit_shake")


## The freeze for a hit: `base` frames from the formula, scaled for the weapon `type` and the player's HIT-STOP setting. Whole frames, 0..30.
static func hitstop(base: int, type: StringName) -> int:
	var row: StringName = WEAPON_ROWS.get(type, &"")
	var k: float = F2Tunables.get_f(row, float(WEAPON_DEFAULT.get(type, 1.0))) if row != &"" else 1.0
	return clampi(roundi(float(base) * k * GameSettings.hitstop_strength()), 0, HITSTOP_CAP)


## Whole pixels of screen shake for a hit of `damage` (crit or a finisher count as one size bigger). 0 = none.
static func shake_px(damage: int, tier: int, crit: bool = false) -> int:
	var size: int = 1
	if damage >= 3 or tier >= 3:
		size = 2
	if crit or damage >= 5:
		size = 3
	return clampi(floori(float(size) * F2Tunables.get_f(&"hit_shake", 1.0) * GameSettings.shake_strength() + 0.001), 0, 6)


## Frames the target stays white AFTER its freeze ends (its own tick is paused during the freeze, so it is white for the whole freeze too):
## 2 for a light hit, 3 for a heavy one, 4 for a crit. 0 when the HIT FLASH switch is off.
static func flash_tail(damage: int, crit: bool) -> int:
	return 4 if crit else (3 if damage >= 3 else 2)


static func dash_queue_f() -> int:
	return roundi(F2Tunables.get_f(&"dash_queue_f", 14.0))
