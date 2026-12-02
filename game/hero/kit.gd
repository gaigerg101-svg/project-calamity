class_name Kit
extends RefCounted
## Run 30 lane S (GG decision 1, docs/goal30/PLAN.md "the one shared API"): start with nothing, earn everything.
## Inside a BEGIN story run on the R28/R30 route the hero starts with the STARTING kit only: walk, one jump, the empty-handed combo
## (punch, punch, kick) and the air kick. Every key below is earned at its beat:
##   weapon + mana + glow   the awakening (Story.pick: the class weapon, the mana bar, the eye's light and his rim)
##   parry                  the Forest's first enemy (lane F: the Mawroot)
##   ichor                  the first Ichor drop (the HUD's counter appears)
##   tab + level            the first Ichor shrine (the Grimoire opens for the first time; the level rail appears)
##   dash                   late in the Forest (its gap); run_trail with it
##   double_jump            the Sapheart
##   (the rest)             the card to Cairnspire: unlock_rest() ("weeks of training"), so the Desire fight stays as tuned
## Everywhere else (TRIALS, THE HALL, the F2 boss select, CONTINUE past the card, the old suites, F2 STORY > R30 START WITH NOTHING OFF)
## active() is false and every key is owned: has() is true.
## The API (lanes F and A code against it): Kit.has(key), Kit.unlock(key, at), Kit.unlock_rest(), Kit.reset_story(), Kit.active(),
## Kit.earned (a Signal: earned(key); key &"*" after unlock_rest()).

const F2_ROW: StringName = &"r30_start_nothing"
## Every gated key. A key not in this list is always owned (walk, jump, the empty-handed attacks).
const KEYS: Array[StringName] = [
	&"weapon", &"mana", &"glow", &"parry", &"ichor", &"tab", &"level", &"dash", &"double_jump",
	&"float", &"run_trail", &"grapple", &"skills", &"wings", &"dash_warp", &"dash2",
]  # Run 35 M: dash2 = the second dash charge (earned late in the Forest; R35Move.charges_max)
## What each beat gives when a caller unlocks its lead key (the HUD and the hero read the keys; one call per beat).
const BUNDLES: Dictionary[StringName, Array] = {
	&"weapon": [&"weapon", &"mana", &"glow"],
	&"tab": [&"tab", &"level"],
	&"dash": [&"dash", &"run_trail"],
}
## Progression's step keys -> the Kit key that gates them (the weapons come with the awakening's weapon).
const ALIAS: Dictionary[StringName, StringName] = {
	&"ferrum": &"weapon", &"arcanum": &"weapon", &"sagitta": &"weapon", &"sword": &"weapon", &"magic": &"weapon", &"bow": &"weapon",
	&"warp": &"dash_warp",
}

## The bus that carries Kit.changed (a static class can't declare a signal of its own).
class Bus extends RefCounted:
	signal changed(key: StringName)


static var _bus: Bus = Bus.new()
static var earned: Signal = _bus.changed  ## earned(key: StringName): a key was earned (&"*" = unlock_rest). Not "changed": Kit.changed is the
## script resource's own Resource.changed signal (it shadows a static of that name)
static var _run: bool = false  ## a BEGIN story run started with nothing (reset_story)
static var _all: bool = false  ## unlock_rest() was called (the card): every key owned
static var _owned: Dictionary = {}  ## key -> true
static var log: Array[String] = []  ## tests, the walk: "reset", "unlock:<key>", "rest"
static var force_active: int = -1  ## tests: 1 / 0 overrides active() (-1 = ask the run)
static var last_at: Vector2 = Vector2.INF  ## where the last unlock happened (the teaching moment's spot)


static func register_f2() -> void:
	if not F2Tunables.has(NO_DTAP_ROW):
		F2Tunables.add_toggle("FEEL", NO_DTAP_ROW, "R32 NO DOUBLE-TAP DASH", "ON (Run 32 P, GG 18 Nov: \"movement still feels really clunky\"; Run 33: every mode, not only BEGIN): a quick left-left or right-right never dashes; the dash is Left Shift / L / the pad's button only. Measured: a person's quick re-tap (hold 50-130 ms, gap 80-250 ms) dashed 33 % of the time. OFF: the double-tap dashes everywhere (Run 31)", true)
	if F2Tunables.has(F2_ROW):
		return
	F2Tunables.add_toggle("STORY", F2_ROW, "R30 START WITH NOTHING", "ON (Run 30, GG decision 1): BEGIN's story starts with walk, one jump, the bare-handed punch-punch-kick and an air kick. Everything else is earned where it is taught: the weapon, mana and the eye's light at the awakening, parry at the Forest's first enemy, the Ichor counter at the first drop, Tab and the level at the first shrine, the dash late in the Forest, the double jump at the Sapheart, the rest on the card to Cairnspire. OFF: Run 29 (the full kit from the start; bare hands only before the awakening)", true)


const NO_DTAP_ROW: StringName = &"r32p_no_dtap_dash"


## Run 32 P: true when a double-tap must not dash (F2 FEEL > R32 NO DOUBLE-TAP DASH ON). Run 33 P (the brief: Left Shift only): every mode,
## not only BEGIN's gated story run; OFF = the double-tap dashes everywhere (as before).
static func no_dtap_dash() -> bool:
	return F2Tunables.get_b(NO_DTAP_ROW, true)


static func on() -> bool:
	return F2Tunables.get_b(F2_ROW, true)


## True only inside a BEGIN story run on the R28 route with R30 START WITH NOTHING ON (before the card's unlock_rest the keys are gated).
static func active() -> bool:
	if force_active >= 0:
		return force_active == 1
	return _run and not _all and Chain.active and on()


# R63H begin
static var force_story: int = -1  ## tools: 1 / 0 overrides story() (-1 = ask the run); the boss readings' arrival past the card sets 1


## Run 63 H (the kit bug, a plain fix: docs/kickoff/V3_RUN_63.md "bow fires 3 and you cant double jump"): a BEGIN story run, before AND
## after the card. After the card's unlock_rest (JUMP TO's _full_kit, a SKIP past the card, CONTINUE past the card) every key is owned and
## the tuned mana bar is back (active() is false), but the story's own upgrades hold: the nodes bought in THIS run (never the lab's
## skill_nodes.cfg / r38_nodes.cfg: a lab TRIPLE SHOT came back), weapon tier 1, the air jump the Sapheart gave (a clean profile lost it).
## SkillNodes, R38Nodes, WeaponTiers, the Tab pages and Hero._story_sigh read this; active() keeps meaning "the keys are still gated".
## Repro: python tools/r63h/kit_repro.py (a fresh profile and a copy of his folder).
static func story() -> bool:
	if force_story >= 0:
		return force_story == 1
	if force_active >= 0:
		return force_active == 1
	return _run and Chain.active and on()
# R63H end


## The gate key for `key` (a Progression step name or a Kit key).
static func key_of(key: StringName) -> StringName:
	return ALIAS.get(key, key) as StringName


## True when the hero may use `key` now (always outside active()).
static func has(key: StringName) -> bool:
	if not active():
		return true
	var k: StringName = key_of(key)
	if not KEYS.has(k):
		return true
	return _owned.has(k)


## Earns `key` (and its bundle). True the first time (emits earned); false when owned already or outside active().
static func unlock(key: StringName, at: Vector2 = Vector2.INF) -> bool:
	if not active():
		return false
	var k: StringName = key_of(key)
	if _owned.has(k) or not KEYS.has(k):
		return false
	last_at = at
	var keys: Array = BUNDLES.get(k, [k]) as Array
	for b: Variant in keys:
		var bk: StringName = StringName(String(b))
		if _owned.has(bk):
			continue
		_owned[bk] = true
		log.append("unlock:" + String(bk))
		_bus.changed.emit(bk)
	KitMoment.show_for(k)  # the teaching half: its key cap over him until he uses it once
	UnlockBeat.start(k)  # Run 34 U: a stop of <= 1.5 s while the cap stands (F2 R34 SHORT HINTS)
	# R63G begin
	R63Grades.upgrade_found(String(k))  # Run 63 G (G1): a route gift in the area's list pays once (never unlock_quiet: CONTINUE's restore); a no-op with the row OFF
	# R63G end
	return true


# R58T begin

## Run 58 T (the tutorial, docs/goal58/TUTORIAL_DESIGN.md finding 12): the yard's lesson room GIVES the dash (lesson 9) and the parry (lesson
## 10) SILENTLY: the key and its bundle are owned, logged and announced on `earned`, but no KitMoment cap and no UnlockBeat stop (the room's
## drawn plate is the only cap). Called only by R58Lessons inside the tutorial scene (R58Scope.tutorial()); OFF = never called.
static func unlock_quiet(key: StringName, at: Vector2 = Vector2.INF) -> bool:
	if not active():
		return false
	var k: StringName = key_of(key)
	if _owned.has(k) or not KEYS.has(k):
		return false
	last_at = at
	var keys: Array = BUNDLES.get(k, [k]) as Array
	for b: Variant in keys:
		var bk: StringName = StringName(String(b))
		if _owned.has(bk):
			continue
		_owned[bk] = true
		log.append("unlock:" + String(bk))
		_bus.changed.emit(bk)
	log.append("quiet:" + String(k))
	return true


# R58T end
## The card to Cairnspire: the rest of the kit the finale is tuned for ("weeks of training"). active() is false from here on.
static func unlock_rest() -> void:
	if not _run or _all:
		return
	_all = true
	log.append("rest")
	_bus.changed.emit(&"*")


## A fresh BEGIN story run with nothing (Chain.start calls it on the R28 route; it does nothing with the row OFF).
static func reset_story() -> void:
	_owned.clear()
	SkillNodes.story_owned.clear()  # Run 35 C item 4: a fresh BEGIN owns no skill node, whatever the lab file holds
	_all = false
	_run = on()
	last_at = Vector2.INF
	log.append("reset")


## The chain is left (the title, TRIALS, THE HALL): back to the full kit.
static func leave() -> void:
	_run = false
	_all = false
	_owned.clear()


## The checkpoint's keys (merged into the chain's): only while a run is gated.
static func to_checkpoint() -> Dictionary:
	if not _run:
		return {}
	var ks: Array[String] = []
	for k: Variant in _owned.keys():
		ks.append(String(k))
	var nodes: Array[String] = []
	for n: Variant in SkillNodes.story_owned.keys():
		nodes.append(String(n))
	return {"kit": ks, "kit_all": _all, "kit_nodes": nodes}  # Run 35 C item 4: the nodes this run bought


## CONTINUE: a checkpoint saved before the card restores its keys; an older one (no "kit") is the full kit.
static func from_checkpoint(cp: Dictionary) -> void:
	leave()
	# R63H begin
	if cp.has("kit") and bool(cp.get("kit_all", true)):  # Run 63 H (the kit bug): past the card the run stays a story run: every key, this run's nodes (story())
		_run = on()
		_all = true
		SkillNodes.story_owned.clear()
		for n: Variant in (cp.get("kit_nodes", []) as Array):
			SkillNodes.story_owned[StringName(String(n))] = true
		return
	# R63H end
	if not cp.has("kit") or bool(cp.get("kit_all", true)):
		return
	_run = on()
	for k: Variant in (cp.get("kit", []) as Array):
		_owned[StringName(String(k))] = true
	SkillNodes.story_owned.clear()
	for n: Variant in (cp.get("kit_nodes", []) as Array):
		SkillNodes.story_owned[StringName(String(n))] = true  # Run 35 C item 4


## Tests: everything back to the boot state.
static func reset_for_test() -> void:
	leave()
	log.clear()
	force_active = -1
	# R63H begin
	force_story = -1
	# R63H end
	last_at = Vector2.INF
