class_name HitVariety
extends RefCounted
## Run 21 lane C (GG's APPROVE item 4, GG_WANTS A11/F5: "hit effects need more polish and variety for sword, magic and bow").
## The hero's blow that lands picks its burst from a small pool per weapon instead of the same one every time, cycled so two hits in a row
## never show the same look; the combo's last hit and the charged / heavy shot show a bigger one. Every look is a pixelfx sheet recoloured to
## the weapon's ramp (tools/pixelfx/calamity-recipes-r21c.json -> data/fx_catalog_r21c.json; picks in data/fx_picks.json rows r21c_hits_*):
##   Ferrum (crimson-ember)  the warm spark (Run 20) | a streak star and spray (calamity/hit-spark)         big: calamity/crit-hit
##   Arcanum (violet)        the violet impact       | the streak star | a small widening rune ring (sigil-burst) big: crit-hit
##   Sagitta (teal)          the teal impact         | the streak star                                        big: crit-hit
## Never gold (gold = parry). All of them draw behind the hero (FxSpawner.BEHIND_HERO "hit_r21_"). F2 FX > R21 HIT VARIETY (OFF = Run 20).
## Run 22 lane A (F2 FX > R22 BIG + SPECIAL HIT LOOKS; OFF = Run 21; tools/r22/a_fx_build.py, data/fx_catalog_r22a.json, picks in data/fx_picks.json r22a_*):
##   the big burst for the combo's last hit and the charged shot is a ring-less starburst (calamity/big-hit, `hit_r22a_<weapon>_big`) in the weapon's ramp,
##   the bow has a third look (a puncture, impacts/bullet-impact: `hit_r22a_sagitta_c`), and every special shows its OWN hit look (SPECIALS below: ten sheets,
##   five shapes: a fan, a spark ray, claw rakes, a flurry of crescents, a rune ring, a wound crescent) instead of the weapon's cycling pool.

const ROW: StringName = &"r21c_hit_variety"
const R22_ROW: StringName = &"r22a_hit_looks"
## Run 23 A (item 2, the seam with lane C: IchorEnemy.on_hit sets info meta "guarded" when its guard stopped or cut the blow): the hero's hit
## look on a guarded front is a steel spark (pixelfx impacts/hit-spark in the steel ramp, picked by eye from 3: proofs/r23/a/fx_pick/block_steel.png,
## data/fx_picks.json r23a_blocked), no damage burst. F2 FX > R23 BLOCKED STEEL SPARK; OFF = Run 22 (the weapon's burst on a block too).
const R23_BLOCK_ROW: StringName = &"r23a_blocked_spark"
const BLOCK_FX: StringName = &"hit_r23a_block_steel"
const POOLS: Dictionary[StringName, Array] = {
	&"ferrum": [&"hit_r21_ferrum_b"],
	&"arcanum": [&"hit_r21_arcanum_b", &"hit_r21_arcanum_c"],
	&"sagitta": [&"hit_r21_sagitta_b"],
}
## Run 21 lead (21:30): the crit-hit "big" sheets' second frame (broken ring arcs round a cross) read as a crosshair, which Run 17 already
## cut; the combo's last hit and the charged shot land the streak star instead until a big burst without the ring is made (Run 22).
const BIG: Dictionary[StringName, StringName] = {
	&"ferrum": &"hit_r21_ferrum_b", &"arcanum": &"hit_r21_arcanum_b", &"sagitta": &"hit_r21_sagitta_b",
}
## The plain impacts a pool may replace (a move's own special impact, a crit, a skill's steel stays as it is).
const BASES: Dictionary[StringName, Array] = {
	&"ferrum": [&"hit_impact", &"hit_spark_warm"], &"arcanum": [&"hit_impact_arcanum"], &"sagitta": [&"hit_impact_sagitta"],
}
const BIG_TIERS: Array[StringName] = [&"finisher", &"heavy", &"special"]
## Run 22 A: the ring-less big burst and the sword's (a small cut mark) and the bow's (a puncture) third look (used while R22_ROW is ON)
const BIG_R22: Dictionary[StringName, StringName] = {&"ferrum": &"hit_r22a_ferrum_big", &"arcanum": &"hit_r22a_arcanum_big", &"sagitta": &"hit_r22a_sagitta_big"}
## Run 23 A (item 4, the critic: "the big hit is one starburst recoloured three ways"): each weapon's big hit its own SHAPE, picked by eye from 3
## (proofs/r23/a/fx_pick/big_<weapon>.png, data/fx_picks.json r23a_big_shapes): Ferrum a forward fan of rays (a cut going through), Arcanum a
## crackling zigzag knot, Sagitta a puncture with a back-spray cone. F2 FX > R23 BIG HIT SHAPES; OFF = Run 22 (the starburst for all three).
const R23_BIG_ROW: StringName = &"r23a_big_shapes"
## Run 24 A (item 4, Run 23's honest list: the bow's puncture was its 3rd look made bigger): Sagitta's big hit goes THROUGH: a solid shaft out
## the far side drawn forward to a point, a long flat star, the exit spray forward (calamity/pierce-through, picked by eye of 3 beside the
## puncture: proofs/r24/a/fx_pick/bowshape_sagitta.png; data/fx_picks.json r24a_bow_big). No ring, no ball, no dotted streak.
const BIG_R23: Dictionary[StringName, StringName] = {&"ferrum": &"hit_r23a_ferrum_big", &"arcanum": &"hit_r23a_arcanum_big", &"sagitta": &"hit_r24a_sagitta_big"}
const THIRD_R22: Dictionary[StringName, StringName] = {&"ferrum": &"hit_r22a_ferrum_c", &"sagitta": &"hit_r22a_sagitta_c"}
## Run 22 A: a special's own hit look, by its move id (without the `_pl` of the PixelLab body's twin)
const SPECIALS: Dictionary[StringName, StringName] = {
	&"ferrum_cleave_full": &"hit_r22a_ferrum_cleave_full", &"ferrum_cleave_tap": &"hit_r22a_ferrum_cleave_tap", &"ferrum_reaper": &"hit_r22a_ferrum_reaper",
	&"ferrum_spin_slash": &"hit_r22a_ferrum_spin_slash", &"ferrum_charged_cleave": &"hit_r22a_ferrum_charged_cleave",
	&"arcanum_rune_pillar": &"hit_r22a_arcanum_rune_pillar", &"arcanum_starfall": &"hit_r22a_arcanum_starfall", &"arcanum_void_orb": &"hit_r22a_arcanum_void_orb",
	&"sagitta_ice_lance": &"hit_r22a_sagitta_ice_lance", &"sagitta_spirit_arrows": &"hit_r22a_sagitta_spirit_arrows",
}

static var _count: Dictionary = {}  ## school -> hits picked so far (the cycle)
static var picks: Array[StringName] = []  ## every pick (tests; the last 200)


static func register_f2() -> void:
	F2Tunables.add_toggle("FX", ROW, "R21 HIT VARIETY", "ON (Run 21, GG: hit effects need more polish and variety): each weapon's hits cycle through 2-3 bursts in its own colour (sword crimson, magic violet, bow teal) and the combo's last hit / the charged or heavy shot lands a bigger one (pixelfx, behind him, never gold). OFF: Run 20 (one burst per weapon)", true)
	ArcRide.register_f2()  # Run 22 A: F2 FX > R22 ARC RIDES WITH HIM
	TierUpFx.register_f2()  # Run 22 A: F2 FX > R22 TIER-UP LOOKS
	TierCarry.register_f2()  # Run 23 A: F2 FX > R23 TIER-UP CARRY
	F2Tunables.add_toggle("FX", R23_BIG_ROW, "R23 BIG HIT SHAPES", "ON (Run 23): the combo's last hit and the charged shot land a big hit in each weapon's own shape (the sword a forward fan of rays, magic a crackling knot, the bow a puncture with a back-spray). OFF: Run 22 (the same starburst in three colours)", true)
	F2Tunables.add_toggle("FX", R23_BLOCK_ROW, "R23 BLOCKED STEEL SPARK", "ON (Run 23): a blow on a guarded front (the Pilgrim's ward, the Acolyte's shield, the Warden's pavise, a Duelist or Ox guard) shows a steel-white spark where it struck instead of your weapon's hit burst, so a block reads as a block. OFF: Run 22 (the same hit burst as a clean hit)", true)
	F2Tunables.add_toggle("FX", R22_ROW, "R22 BIG + SPECIAL HIT LOOKS", "ON (Run 22, GG: hit effects for attacks AND upgrades): the combo's last hit and the charged shot land a ring-less starburst in the weapon's colour, the bow has a third hit look (a puncture), and every special (cleave, tap, reaper, spin, charged cleave, rune pillar, starfall, void orb, ice lance, spirit arrows) hits with its own look. OFF: Run 21 (the streak star, two bow looks, one look for all specials)", true)


static func on() -> bool:
	return F2Tunables.get_b(ROW, true)


static func blocked_on() -> bool:
	return F2Tunables.get_b(R23_BLOCK_ROW, true) and FxSpawner.has_fx(BLOCK_FX)


## True when the victim's guard stopped or cut this blow (lane C's meta, set in IchorEnemy.on_hit).
static func is_blocked(info: HitInfo) -> bool:
	return info != null and blocked_on() and info.has_meta(&"guarded") and bool(info.get_meta(&"guarded"))


## The hit look of a landed blow: the steel spark on a guarded front, else `fid` unchanged.
static func blocked_look(fid: StringName, info: HitInfo) -> StringName:
	if is_blocked(info):
		if picks_on() and FxSpawner.has_fx(R41_TINK):
			_note(R41_TINK)
			return R41_TINK  # Run 41 E: the steel cross flare
		_note(BLOCK_FX)
		return BLOCK_FX
	return fid


## The big hit of a weapon (R22 BIG + SPECIAL HIT LOOKS on): its own shape (R23 row on) or Run 22's starburst.
static func big_look(school: StringName) -> StringName:
	var r23: StringName = BIG_R23.get(school, &"") as StringName
	if F2Tunables.get_b(R23_BIG_ROW, true) and r23 != &"" and FxSpawner.has_fx(r23):
		return r23
	return BIG_R22.get(school, &"") as StringName


static func r22_on() -> bool:
	return F2Tunables.get_b(R22_ROW, true)


## The special's own hit look for this move, or &"" (the move is not a special, or the row is OFF, or the sheet is missing).
static func special_look(data: AttackData) -> StringName:
	if data == null or not r22_on():
		return &""
	var id: StringName = StringName(String(data.id).trim_suffix("_pl"))
	var look: StringName = SPECIALS.get(id, &"") as StringName
	return look if look != &"" and FxSpawner.has_fx(look) else &""


## True for the blows that get the big burst: the combo's last hit (finisher), a heavy or a charged (special) move, a heavy shot.
static func is_big(data: AttackData) -> bool:
	if data == null:
		return false
	if BIG_TIERS.has(data.impact_tier):
		return true
	var id: String = String(data.id)
	return id.contains("heavy") or id.contains("charge")


## Run 41 lane E (reserve 1, the lead's picks by eye from proofs/fx_pick/r41_hits.html, data/config.json r41e "hit_picks"; false = Run 40 exactly): ONE shape per hit kind instead of a cycling pool:
## the sword's light blow = calamity/hit-impact (the small diamond and streaks: `hit_impact`, crisp, short, never covers the enemy on a 3-hit string), its finisher/heavy = calamity/big-hit (the compact
## starburst `hit_r22a_ferrum_big`), the bow's blow = calamity/pierce-through (`hit_r24a_sagitta_big`: the only one that says direction), a blow on a guard = the steel cross flare (`hit_impact_steel`, never a ring: a
## ring reads as a shield bubble). Magic is unchanged. Rejected by the lead: the full-screen impact-frame, the dust-puff blunt hit.
const R41_LIGHT_FERRUM: StringName = &"hit_impact"
const R41_BIG_FERRUM: StringName = &"hit_r22a_ferrum_big"
const R41_BOW: StringName = &"hit_r24a_sagitta_big"
const R41_TINK: StringName = &"hit_impact_steel"


static var force_old_for_test: bool = false  ## the suites that pin Run 21-23's looks (the cycling pool, the R23 fan, the steel ring) run with the picks OFF: that side stays tested


static func picks_on() -> bool:
	return not force_old_for_test and CombatConfig.get_b("r41e", "hit_picks", true)


## The picked look of this blow, or &"" (not a picked kind: the older logic decides).
static func r41_look(base: StringName, data: AttackData) -> StringName:
	if not picks_on() or data == null:
		return &""
	if data.type == &"ferrum":
		if is_big(data) and FxSpawner.has_fx(R41_BIG_FERRUM):
			return R41_BIG_FERRUM
		if (BASES[&"ferrum"] as Array).has(base) and FxSpawner.has_fx(R41_LIGHT_FERRUM):
			return R41_LIGHT_FERRUM
	elif data.type == &"sagitta":
		if FxSpawner.has_fx(R41_BOW):
			return R41_BOW
	return &""


## The burst this hit shows: `base` (what Run 20 would spawn) or one of the weapon's variants.
static func pick(base: StringName, data: AttackData) -> StringName:
	var sp: StringName = special_look(data)
	if sp != &"":
		_note(sp)
		return sp
	var p41: StringName = r41_look(base, data)
	if p41 != &"":
		_note(p41)
		return p41
	# Run 22 A (found in the live capture): the PixelLab body's hit 3 is a crit BY DATA (ferrum_slash_3_pl.tres crit = true), so its base is the crit star (Impact.crit_fx_for), which is in no pool:
	# the combo's last hit never got the big burst. A big move that lands as a crit now shows the ring-less burst in the crit star's place (R22 row ON); a plain crit keeps the star.
	if r22_on() and data != null and POOLS.has(data.type) and base == Impact.crit_fx_for(data.type) and is_big(data) and FxSpawner.has_fx(BIG_R22.get(data.type, &"") as StringName):
		var crit_big: StringName = big_look(data.type)
		_note(crit_big)
		return crit_big
	if not on() or data == null or not POOLS.has(data.type):
		return base
	var school: StringName = data.type
	if not (BASES[school] as Array).has(base):
		return base
	var out: StringName = base
	var big: StringName = big_look(school) if r22_on() and FxSpawner.has_fx(BIG_R22.get(school, &"") as StringName) else BIG[school]
	if is_big(data) and FxSpawner.has_fx(big):
		out = big
	else:
		var pool: Array = [base]
		for v: Variant in (POOLS[school] as Array):
			if FxSpawner.has_fx(v as StringName):
				pool.append(v)
		var third: StringName = THIRD_R22.get(school, &"") as StringName
		if third != &"" and r22_on() and FxSpawner.has_fx(third):
			pool.append(third)
		var n: int = int(_count.get(school, 0))
		_count[school] = n + 1
		out = pool[n % pool.size()] as StringName
	_note(out)
	return out


static func _note(id: StringName) -> void:
	picks.append(id)
	if picks.size() > 200:
		picks.pop_front()


static func reset_for_test() -> void:
	_count.clear()
	picks.clear()
