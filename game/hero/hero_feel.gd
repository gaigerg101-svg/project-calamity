class_name HeroFeel
extends RefCounted
## Run 20 lane A (the hero's feel, docs/design/FEEL_AUDIT.md): every new feel feature is a switch on F2 > FEEL with its numbers in
## data/feel.json (the defaults; the F2 number rows override them live). OFF = exactly the Run 19 behaviour.
##   HURT I-FRAMES      after a blow lands he cannot be hit again for `ticks` (48 = 0.8 s); he flickers (drawn / hidden every
##                      `flicker_every` ticks, alpha stays 0/255) so the safe time reads. Before: none, a second blow 8 ticks later landed.
##   HURT FLASH         a blow that lands lights his 1 px outline for 3 ticks (rim only, never a white body), then the flicker.
##   HURT CONTROL       the stagger gives control back after `stagger_ticks` (14; was 20), and a jump, dash, attack or parry pressed
##                      during it fires the tick control returns (before: swallowed when pressed more than 6 ticks before the end).
##   CAMERA PIXEL CARRY the camera steps the same whole pixels as his drawn position and runs after him in the frame, so a fall at a
##                      fractional speed no longer wobbles him 1 px on screen (before: 19 wobbles in 70 ticks of a fall).
##   LANDING WEIGHT     a hard landing dips the view `px` whole pixels for 6 ticks (the hard-landing rule of the drawing: a fall of 36+ ticks or 600+ px/s; soft landings never).
##   KEEP DASH IN MOVES a dash pressed inside a move that may not be cancelled yet (a parry) goes off the tick it can (was lost).
##   SPARK FOLLOWS THE SWING the hit's impact and spark take the swing's aim (up, level, down), not the push's angle.
##   WARM HIT SPARK     the sword's hit spark: the same pixelfx hit-impact in a crimson-ember ramp with a 1 px ink outline (fx_picks r20a_spark).
##   PARRY INTO ATTACK, NO GAP an attack pressed during a parry starts on its end tick (the standing drawing popped in for 1 tick).
##   SWING SETTLE       a ground swing ending in a wide stance rises out of it (jump_land 3..5) instead of popping to standing.
##   DASH I-FRAME RIM   (default OFF: Run 19's dash ghost already shows them) the dash's untouchable ticks light his 1 px outline.
##   SWING FLOOR/AIR NOW a ground slash he jumps out of shows its air drawing on the take-off tick (before: one tick late).

const TAB: String = "FEEL"
const PATH: String = "res://data/feel.json"

static var _cfg: Dictionary = {}


static func cfg(section: String, key: String, fallback: Variant) -> Variant:
	if _cfg.is_empty():
		var f: FileAccess = FileAccess.open(PATH, FileAccess.READ)
		if f != null:
			var d: Variant = JSON.parse_string(f.get_as_text())
			if d is Dictionary:
				_cfg = d as Dictionary
		if _cfg.is_empty():
			_cfg = {"_": true}
	var s: Variant = _cfg.get(section, {})
	return (s as Dictionary).get(key, fallback) if s is Dictionary else fallback


static func register_f2() -> void:
	if F2Tunables.has(&"r20a_hurt_iframes"):
		return
	F2Tunables.add_toggle(TAB, &"r20a_hurt_iframes", "R20 HURT I-FRAMES", "ON (Run 20): after a blow lands you cannot be hit again for the ticks below and you flicker while safe. OFF: no grace (Run 19: a second blow 8 ticks later landed)", bool(cfg("hurt_iframes", "on", true)))
	F2Tunables.add_number(TAB, &"r20a_hurt_iframes_f", "R20 HURT I-FRAMES (TICKS)", "how long you are safe after a hit (48 = 0.8 s)", 0.0, 120.0, 6.0, float(cfg("hurt_iframes", "ticks", 48)))
	F2Tunables.add_toggle(TAB, &"r20a_hurt_flash", "R20 HURT FLASH", "ON (Run 20): a blow that lands lights your 1 px outline for 3 ticks (never a white body), then the grace flicker. OFF: only the hurt drawing (Run 19)", bool(cfg("hurt_flash", "on", true)))
	F2Tunables.add_toggle(TAB, &"r20a_hurt_control", "R20 HURT CONTROL", "ON (Run 20): control comes back after the ticks below, and a jump, dash, attack or parry pressed while you reel fires the moment it does. OFF: 20 ticks, presses lost (Run 19)", bool(cfg("hurt_control", "on", true)))
	F2Tunables.add_number(TAB, &"r20a_stagger_f", "R20 HURT REEL (TICKS)", "ticks you reel after a hit before control comes back (Run 19: 20)", 6.0, 30.0, 1.0, float(cfg("hurt_control", "stagger_ticks", 14)))
	F2Tunables.add_toggle(TAB, &"r20a_cam_carry", "R20 CAMERA PIXEL CARRY", "ON (Run 20): the camera moves the same whole pixels as you, after you, so a fall never wobbles you 1 px on screen. OFF: Run 19 camera", bool(cfg("cam_carry", "on", true)))
	F2Tunables.add_toggle(TAB, &"r20a_land_dip", "R20 LANDING WEIGHT", "ON (Run 20): a hard landing (a long or fast fall) dips the view a few px and lets it come back (with the hard-landing drawing and dust). Soft landings never dip. OFF: none (Run 19)", bool(cfg("land_dip", "on", true)))
	F2Tunables.add_number(TAB, &"r20a_land_dip_px", "R20 LANDING DIP (PX)", "how far the view dips on a hard landing (+1 on a fast fall)", 0.0, 6.0, 1.0, float(cfg("land_dip", "px", 3)))
	F2Tunables.add_toggle(TAB, &"r20a_spark_aim", "R20 SPARK FOLLOWS THE SWING", "ON (Run 20): your hit's impact and spark point the way your sword swung (up, level, down). OFF: the way the blow pushes (Run 19: nearly always level)", bool(cfg("spark_aim", "on", true)))
	F2Tunables.add_toggle(TAB, &"r20a_warm_spark", "R20 WARM HIT SPARK", "ON (Run 20): your sword's hit spark is an ember star with a dark outline (reads on Desire's pale body). OFF: the Run 19 crimson-pink spark", bool(cfg("warm_spark", "on", true)))
	F2Tunables.add_toggle(TAB, &"r20a_swing_settle", "R20 SWING SETTLE", "ON (Run 20, GG: polish the basic attacks): a sword swing that ends in a wide stance rises out of it (2-3 drawings) instead of popping to standing; the down-air plays its landing drawings. OFF: Run 19", bool(cfg("swing_settle", "on", true)))
	F2Tunables.add_toggle(TAB, &"r20a_dash_rim", "R20 DASH I-FRAME RIM", "ON: while a dash makes you untouchable your outline lights 1 px (no fill, no glow). OFF (default): the Run 19 dash ghost (F2 FX > DASH I-FRAMES GHOST) shows them alone", bool(cfg("dash_rim", "on", false)))
	F2Tunables.add_toggle(TAB, &"r22a_veil_dash", "R22 DASH IS THE VEIL WARP", "ON (Run 22, GG_WANTS B2: some alternates replace the dash): every dash is the Veil's warp (unseen for 4 ticks, 112 px through enemies and shots, out at run speed), whatever boots or accessory you wear. OFF (default, GG to judge): the plain dash unless Veil of the Hollow is worn", bool(cfg("veil_dash", "on", false)))
	F2Tunables.add_toggle(TAB, &"r20a_swing_swap_now", "R20 SWING TO AIR AT ONCE", "ON (Run 20): jumping out of a ground slash shows its air drawing on the take-off tick. OFF: one tick later (Run 18)", bool(cfg("swing_swap_now", "on", true)))


static func on(id: StringName) -> bool:
	register_f2()
	return F2Tunables.get_b(id, true)


## Run 22 A (leftover, GG_WANTS B2): F2 FEEL > R22 DASH IS THE VEIL WARP (OFF by default).
static func veil_dash() -> bool:
	register_f2()
	return F2Tunables.get_b(&"r22a_veil_dash", false)


static func hurt_iframes_f() -> int:
	if not on(&"r20a_hurt_iframes"):
		return 0
	return roundi(F2Tunables.get_f(&"r20a_hurt_iframes_f", float(cfg("hurt_iframes", "ticks", 48))))


static func flicker_every() -> int:
	return maxi(1, int(cfg("hurt_iframes", "flicker_every", 3)))


## Ticks of stagger (no control) after a normal hit: the F2 number with HURT CONTROL on, else Run 19's 20.
static func stagger_f(old: int) -> int:
	if not on(&"r20a_hurt_control"):
		return old
	return roundi(F2Tunables.get_f(&"r20a_stagger_f", float(cfg("hurt_control", "stagger_ticks", 14))))


static func land_dip_px() -> int:
	return roundi(F2Tunables.get_f(&"r20a_land_dip_px", float(cfg("land_dip", "px", 3))))


static func keep_presses() -> bool:
	return on(&"r20a_hurt_control") and bool(cfg("hurt_control", "keep_presses", true))
