class_name CheatsPage
extends RefCounted
## Run 07 B0 (GG, 9 Nov): the Esc > CHEATS page. The model only: the rows, what each one reads and writes, the text of its value. PauseMenu draws it
## in its own style (pixel font at its native size, the same rows and the same mouse and key handling as Settings).
##
## EVERY switch reads and writes an F2 row through F2Tunables.value / set_value, so the F2 menu (tab TEST, section CHEATS) and this page are the
## same state. The rows that already existed (test mode, ICHOR, ARCS ON, HERO BODY NEW, UNLOCK ALL, the alternate / dash / accessory numbers) are
## only reached; the three that did not exist are made here (register_f2): GOD MODE, INFINITE MANA, NO COOLDOWNS (FINISHERS retired, Run 09).
##
## It replaces Esc > Settings > TEST MODE. TEST MODE is the first row; the hotkeys (F7 right click, F8 dash, F10 / Shift F10 accessory, F5 dummy)
## still work while it is on. Two more rows (TEST TIER, SPAWN DUMMY) show only while it is on, as they did under Settings.

const TAB: String = "TEST"
const GOD: StringName = &"r7_cheat_god"
const INF_MANA: StringName = &"r7_cheat_mana"
const NO_CD: StringName = &"r7_cheat_nocd"
## Run 17 C (GG, 12 Nov: "if you are testing add a setting for a 10x damage multiplier"): the damage the HERO deals to enemies and bosses is
## multiplied by this (1, 3, 10), never the damage he takes. Transient like GOD MODE: it never sticks in GG's saves. Applied in Hurtbox.receive.
const DAMAGE_X: StringName = &"r17c_cheat_damage_x"
const DAMAGE_STEPS: Array[int] = [1, 3, 10]
## Run 25 (GG, 15 Nov): every Trials room's door open on entry, no waves, no Ichor (TrialsRoom._open_doors). Transient like GOD MODE.
const OPEN_DOORS: StringName = &"r25_cheat_open_doors"
const FINISHERS: StringName = &"r7_finishers"
const ICHOR_STEP: int = 5
## A value text longer than this does not fit between the > arrow and the row's right edge (the pixel font is 8 px a letter).
const MAX_VALUE_CHARS: int = 15

## The rows, in the order they are drawn. id = the page's own id; f2 = the F2 row it reads and writes; kind: toggle (ON / OFF, or the `on` / `off` words),
## stepper (a number, arrows step by `step`), cycle (an index into a list, arrows go round), action (a button). `only_test`: shown while TEST MODE is on.
const ROWS: Array[Dictionary] = [
	{"id": &"test_mode", "f2": &"loadout_test_mode", "kind": &"toggle", "label": "TEST MODE", "default": false,
		"desc": "F7 F8 F10 cycle moves, F5 dummy, upgrades free"},
	{"id": &"god", "f2": GOD, "kind": &"toggle", "label": "GOD MODE", "default": false, "desc": "no damage from hits"},
	{"id": &"infinite_mana", "f2": INF_MANA, "kind": &"toggle", "label": "INFINITE MANA", "default": false, "desc": "mana never runs out"},
	{"id": &"no_cooldowns", "f2": NO_CD, "kind": &"toggle", "label": "NO COOLDOWNS", "default": false, "desc": "dash and grapple ready at once"},
	# Run 11 D (GG: "unlock all skills must not be a key"): UNLOCK ALL NODES left this page; the Grimoire has an UNLOCK ALL button (test mode)
	{"id": &"free_mode", "f2": Progression.FREE_ID, "kind": &"toggle", "label": "FREE MODE", "default": true,
		"desc": "on: every weapon and move open. off: chapter 1 unlocks"},
	# Run 15 D: SHOWCASE = the chain in one press (opening fall, landing room, finale, ending); the Run 11 save row is SHOWCASE SAVE
	{"id": &"showcase_chain", "f2": &"", "kind": &"action", "label": "SHOWCASE", "desc": "title, controls, the Hall's door, the three phases, the ground"},
	{"id": &"showcase_skip", "f2": &"", "kind": &"action", "label": "SHOWCASE SKIP", "desc": "jump to the next step of the showcase"},
	{"id": &"showcase", "f2": Progression.SHOWCASE_ID, "kind": &"action", "label": "SHOWCASE SAVE",
		"desc": "200 ichor, sword, magic, bow, every move; room restarts"},
	{"id": &"ichor", "f2": &"loadout_ichor", "kind": &"stepper", "label": "ICHOR", "default": 12, "lo": 0, "hi": 999, "step": ICHOR_STEP,
		"desc": "the purse the skill screen spends"},
	{"id": &"hero_body", "f2": &"hero_body_new", "kind": &"toggle", "label": "HERO BODY", "default": true, "on": "NEW", "off": "OLD",
		"desc": "NEW: the PixelLab body. OLD: the pixelfx rig"},
	{"id": &"rmb_alt", "f2": &"loadout_rmb", "kind": &"cycle", "label": "ALTERNATE", "name_of": &"rmb_alt",
		"desc": "the right-click move of the weapon in hand (F7)"},
	{"id": &"dash_mode", "f2": &"loadout_dash", "kind": &"cycle", "label": "DASH MODE", "name_of": &"dash_mode",
		"desc": "Dash, Blink, Hook, Ram (F8)"},
	{"id": &"accessory1", "f2": &"loadout_acc1", "kind": &"cycle", "label": "ACCESSORY 1", "name_of": &"accessory0",
		"desc": "the first worn accessory (F10)"},
	{"id": &"accessory2", "f2": &"loadout_acc2", "kind": &"cycle", "label": "ACCESSORY 2", "name_of": &"accessory1",
		"desc": "the second worn accessory (Shift F10)"},
	{"id": &"test_tier", "f2": &"loadout_test_tier", "kind": &"stepper", "label": "TEST TIER", "default": 1, "lo": 1, "hi": 8, "step": 1,
		"only_test": true, "desc": "the tier (1-8) of the weapon in hand"},
	{"id": &"test_dummy", "f2": &"loadout_test_dummy", "kind": &"action", "label": "SPAWN DUMMY", "only_test": true,
		"desc": "a training dummy in front of the hero"},
	# Run 13 A: start Desire's finale from a checkpoint (beats skipped), the opening fall, or go back to the lab
	{"id": &"finale_1", "f2": &"", "kind": &"action", "label": "FINALE: CHAMBER", "desc": "start the finale at the chamber"},
	{"id": &"finale_2", "f2": &"", "kind": &"action", "label": "FINALE: LEDGE", "desc": "start the finale at the top of the ramp"},
	{"id": &"finale_3", "f2": &"", "kind": &"action", "label": "FINALE: FALL", "desc": "start the finale in the fall"},
	{"id": &"finale_opening", "f2": &"", "kind": &"action", "label": "OPENING", "desc": "the sky opening on its own: the fall that teaches the moves"},
	{"id": &"finale_lab", "f2": &"", "kind": &"action", "label": "BACK TO LAB", "desc": "leave for the movement lab"},
	# Run 17 C (GG): last, so the rows above keep their places (tests click them by position)
	{"id": &"damage_x", "f2": DAMAGE_X, "kind": &"stepper", "label": "DAMAGE x", "default": 1, "lo": 1, "hi": 10, "step": 1, "steps": DAMAGE_STEPS,
		"desc": "your hits deal 1x, 3x or 10x (to speed testing up)"},
	# Run 19 C: last, so the rows above keep their places. The whole fight from the entrance to the ending, no title, no cheats needed
	{"id": &"finale_run", "f2": &"", "kind": &"action", "label": "FINALE RUN", "desc": "BEGIN without the title: the whole fight"},
	# Run 19 A (brief section 3): every attack of a phase in order, in god mode, its name on screen
	{"id": &"finale_gallery_1", "f2": &"", "kind": &"action", "label": "ATTACK GALLERY 1", "desc": "the Hall's attacks in order, god mode"},
	{"id": &"finale_gallery_2", "f2": &"", "kind": &"action", "label": "ATTACK GALLERY 2", "desc": "the Cloister's attacks in order, god mode"},
	{"id": &"finale_gallery_3", "f2": &"", "kind": &"action", "label": "ATTACK GALLERY 3", "desc": "the Fall's attacks in order, god mode"},
	# Run 25 (GG, 15 Nov): last, so the rows above keep their places. A room's door opens with no fight; never in the finale
	{"id": &"open_doors", "f2": OPEN_DOORS, "kind": &"toggle", "label": "OPEN DOORS", "default": false,
		"desc": "every room's door open, no enemies, no ichor"},
	# Run 34 T: last, so the rows above keep their places. Test-mode tools with no F2 row (game/test/): story line speed, a clean screen for OBS
	{"id": &"talk", "f2": &"", "kind": &"action", "label": "TALK", "only_test": true, "desc": "normal, fast, instant, auto"},
	{"id": &"record", "f2": &"", "kind": &"action", "label": "RECORD", "only_test": true, "desc": "clean screen for OBS"},
]
## Words for the longer names, so a value always fits its row.
const SHORT: Dictionary[String, String] = {"VEIL OF THE HOLLOW": "VEIL HOLLOW"}


## The F2 rows that did not exist before this page (tab TEST, section CHEATS). The three cheats start OFF at every launch (transient: a cheat left
## on can never stick); FINISHERS starts OFF too (GG, 9 Nov: stop the final melee attack) and is kept between launches like any F2 number.
static func register_f2() -> void:
	for id: StringName in [GOD, INF_MANA, NO_CD, DAMAGE_X, OPEN_DOORS]:
		F2Tunables.mark_transient(id)
	F2Tunables.add_toggle(TAB, OPEN_DOORS, "OPEN DOORS", "every Trials room's door open on entry: no enemies, no Ichor; the shrines still give their weapon (also Esc > CHEATS); off at every launch", false)
	F2Tunables.add_number(TAB, DAMAGE_X, "DAMAGE x", "the damage your hits deal, x1 / x3 / x10 (also Esc > CHEATS); never the damage you take; starts at x1 every launch", 1.0, 10.0, 1.0, 1.0)
	F2Tunables.add_toggle(TAB, GOD, "GOD MODE", "no damage from hits (also Esc > CHEATS)", false)
	F2Tunables.add_toggle(TAB, INF_MANA, "INFINITE MANA", "mana never runs out (also Esc > CHEATS)", false)
	F2Tunables.add_toggle(TAB, NO_CD, "NO COOLDOWNS", "dash and grapple ready at once (also Esc > CHEATS)", false)
	Progression.register_f2()  # Run 11 D: FREE MODE, SHOWCASE OPEN and the HAS <step> switches (tab TEST)


## Run 09 R9 retire (GG, 9 Nov: the thorns finisher stays off for good): no menu or F2 row turns the finishers on any more, and a
## value left in a saved settings file is ignored. Only the suites that test the finisher code itself (lane A: r5_b1, r5_b3,
## r5_main_pl_weapons) can still switch it on, by setting the FINISHERS value while F2 saving is off (F2Tunables.clear_for_test).
## Lane A: hero_combat.gd's two `if not CheatsPage.finishers_on()` branches are now always taken in play; the finisher code behind them can go.
## The multiplier on the damage the hero deals (DAMAGE x, 1 by default).
static func damage_x() -> int:
	return maxi(1, roundi(F2Tunables.get_f(DAMAGE_X, 1.0)))


## OPEN DOORS (Run 25): a Trials room is clear on entry and the moment it is flipped on.
static func open_doors_on() -> bool:
	return F2Tunables.get_b(OPEN_DOORS, false)


static func finishers_on() -> bool:
	return not F2Tunables.persist and F2Tunables.get_b(FINISHERS, false)


# ------------------------------------------------------------------ rows
static func spec(id: StringName) -> Dictionary:
	for r: Dictionary in ROWS:
		if r["id"] == id:
			return r
	return {}


## The rows to draw now, in PauseMenu's row form {id, kind (toggle | choice | action), label, desc}, plus the < BACK row the other pages end with.
static func rows() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var test_on: bool = bool(F2Tunables.get_b(&"loadout_test_mode", false))
	for r: Dictionary in ROWS:
		if bool(r.get("only_test", false)) and not test_on:
			continue
		var kind: StringName = &"toggle"
		match r["kind"]:
			&"stepper", &"cycle":
				kind = &"choice"
			&"action":
				kind = &"action"
		out.append({"id": r["id"], "kind": kind, "label": r["label"], "desc": r["desc"], "page_kind": r["kind"]})
	return out


## The F2 row id a page row reads and writes.
static func f2_id(id: StringName) -> StringName:
	return spec(id).get("f2", &"")


# ------------------------------------------------------------------ reading
## The row's value: a bool for a toggle, an int for a stepper or a cycle (the cycle's index).
static func value(id: StringName) -> Variant:
	var r: Dictionary = spec(id)
	if r.is_empty():
		return null
	var fid: StringName = r["f2"]
	match r["kind"]:
		&"toggle":
			if id == &"hero_body":
				return Hero.body_new()  # registers the row on first use (it is made lazily)
			return F2Tunables.get_b(fid, bool(r["default"]))
		&"stepper":
			return roundi(F2Tunables.get_f(fid, float(r["default"])))
		&"cycle":
			return clampi(roundi(F2Tunables.get_f(fid, 0.0)), 0, maxi(0, count_of(id) - 1))
	return null


static func default_of(id: StringName) -> Variant:
	var r: Dictionary = spec(id)
	if r.is_empty():
		return null
	match r["kind"]:
		&"toggle":
			return bool(r["default"])
		&"stepper":
			return int(r["default"])
		&"cycle":
			return 0
	return null


static func is_default(id: StringName) -> bool:
	var d: Variant = default_of(id)
	return d == null or value(id) == d


## How many entries a cycle row goes round: the alternates of the weapon in hand, the dash modes, none + the accessories.
static func count_of(id: StringName) -> int:
	match id:
		&"rmb_alt":
			return maxi(1, Loadout.options("rmb_alts:" + String(Loadout.weapon)).size())
		&"dash_mode":
			return maxi(1, Loadout.options("dash_modes").size())
		&"accessory1", &"accessory2":
			return Loadout.options("accessories").size() + 1
	return 1


## What the row shows at its right edge (at most MAX_VALUE_CHARS letters).
static func value_text(id: StringName) -> String:
	var r: Dictionary = spec(id)
	if r.is_empty():
		return ""
	var t: String = ""
	if id == &"talk":  # Run 34 T: the two rows with no F2 row show their state (game/test/talk_speed.gd, record_mode.gd)
		return TalkSpeed.label()
	if id == &"record":
		return RecordMode.label()
	match r["kind"]:
		&"toggle":
			var on: bool = bool(value(id))
			t = String(r.get("on", "ON")) if on else String(r.get("off", "OFF"))
		&"stepper":
			t = str(int(value(id)))
		&"cycle":
			t = String(SHORT.get(Loadout.equipped_name(r["name_of"]), Loadout.equipped_name(r["name_of"])))
		&"action":
			t = ""
	return t.substr(0, MAX_VALUE_CHARS)


# ------------------------------------------------------------------ writing
## Sets a toggle (bool), a stepper (number) or a cycle (index) through its F2 row. Returns the value now in force.
static func set_value(id: StringName, v: Variant) -> Variant:
	var r: Dictionary = spec(id)
	if r.is_empty():
		return null
	var fid: StringName = r["f2"]
	match r["kind"]:
		&"toggle":
			if id == &"hero_body":
				Hero.body_new()  # make sure the row exists, with its swap-the-body setter
			F2Tunables.set_value(fid, bool(v))
		&"stepper":
			F2Tunables.set_value(fid, float(clampi(roundi(float(v)), int(r["lo"]), int(r["hi"]))))
		&"cycle":
			F2Tunables.set_value(fid, float(posmod(roundi(float(v)), count_of(id))))
	return value(id)


## Arrow, click or Enter: a toggle flips, a stepper moves by its step, a cycle goes to the next (dir -1: the one before), an action runs.
static func step(id: StringName, dir: int) -> Variant:
	var r: Dictionary = spec(id)
	if r.is_empty():
		return null
	match r["kind"]:
		&"toggle":
			return set_value(id, not bool(value(id)))
		&"stepper":
			if r.has("steps"):  # a stepper over fixed values (DAMAGE x: 1, 3, 10), going round
				var vals: Array = r["steps"] as Array
				var at: int = maxi(0, vals.find(int(value(id))))
				return set_value(id, int(vals[posmod(at + dir, vals.size())]))
			return set_value(id, int(value(id)) + int(r["step"]) * dir)
		&"cycle":
			return set_value(id, int(value(id)) + dir)
		&"action":
			if id == &"talk":
				TalkSpeed.cycle(dir)
				return null
			if id == &"record":
				RecordMode.cycle(dir)
				return null
			if id == &"showcase":  # Run 11 D: the SHOWCASE start (Progression); the menu closes first (PauseMenu._run)
				Progression.start_showcase(Engine.get_main_loop() as SceneTree)
				return null
			if String(id).begins_with("finale_"):
				FinaleRoom.cheat(Engine.get_main_loop() as SceneTree, id)
				return null
			F2Tunables.set_value(f2_id(id), true)  # the dummy row springs back off by itself (Loadout._f2_dummy)
	return null


## R: the row back to its default.
static func reset(id: StringName) -> void:
	var d: Variant = default_of(id)
	if d != null:
		set_value(id, d)
