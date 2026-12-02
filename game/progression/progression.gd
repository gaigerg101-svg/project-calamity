class_name Progression
extends RefCounted
## Run 11 lane D (contract section 5, docs/design/PROGRESSION.md): what the player owns in Chapter 1, as data (data/progression.json).
##   unlocked(key) -> bool   key: &"ferrum" / &"arcanum" / &"sagitta" (aliases &"sword" / &"magic" / &"bow"), &"grapple", &"double_jump",
##                           &"wings", &"dash_warp" (alias &"warp"), &"jump", &"dash", &"parry". A key the data does not gate is always open.
##   free_mode() -> bool     Esc > CHEATS > FREE MODE (F2 TEST > FREE MODE), default ON: everything open, as before Run 11.
##   grant(key)              the game gives the player a step (a shrine, a mini-boss, a purchase); kept in the F2 row `r11d_prog_<key>`.
##   start_showcase(tree)    the SHOWCASE start: 200 Ichor, all three weapons and every movement piece, prices real (test mode off).
##   own_all_skills()        the Grimoire's UNLOCK ALL button (test mode): every skill node owned, the equipped specials kept.
## With FREE MODE OFF the player starts with the sword, jump, dash and parry; test mode and the showcase open everything.
## The game reads it at the one place each thing is CHOSEN (one guard line each): HeroCombat.select_weapon, Hero.air_jump_max,
## Hero.wings_fly, Grapple (the throw), DashModes (the warp).

const PATH: String = "res://data/progression.json"
const TAB: String = "TEST"
const FREE_ID: StringName = &"r11d_free_mode"
const SHOWCASE_ID: StringName = &"r11d_showcase"  ## set by the SHOWCASE start: every step open (cleared by FREE MODE OFF + a grant reset)

static var _data: Dictionary = {}
static var _loaded: bool = false
static var _start: Dictionary = {}  ## key -> true
static var _gated: Dictionary = {}  ## key -> its step row
static var _aliases: Dictionary = {}
static var showcase_starts: int = 0  ## tests


static func _ensure() -> void:
	if _loaded:
		return
	_loaded = true
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH)) if FileAccess.file_exists(PATH) else null
	_data = v as Dictionary if v is Dictionary else {}
	_start.clear()
	_gated.clear()
	_aliases.clear()
	for k: Variant in (_data.get("start", []) as Array):
		_start[StringName(String(k))] = true
	for s: Variant in (_data.get("steps", []) as Array):
		var row: Dictionary = s as Dictionary
		_gated[StringName(String(row.get("key", "")))] = row
	var al: Dictionary = _data.get("aliases", {}) as Dictionary
	for a: Variant in al.keys():
		_aliases[StringName(String(a))] = StringName(String(al[a]))


static func data() -> Dictionary:
	_ensure()
	return _data


## The step keys in Chapter 1 order (the rows of data/progression.json "steps").
static func steps() -> Array[StringName]:
	_ensure()
	var out: Array[StringName] = []
	for s: Variant in (_data.get("steps", []) as Array):
		out.append(StringName(String((s as Dictionary).get("key", ""))))
	return out


static func key_of(key: StringName) -> StringName:
	_ensure()
	return _aliases.get(key, key) as StringName


static func row_id(key: StringName) -> StringName:
	return StringName("r11d_prog_%s" % key_of(key))


## The F2 rows (tab TEST): FREE MODE, then one switch per step (what the game has granted). Esc > CHEATS shows FREE MODE.
static func register_f2() -> void:
	_ensure()
	F2Tunables.add_toggle(TAB, FREE_ID, "FREE MODE", "ON (Run 11 default): every weapon and movement piece is open, as before. OFF: Chapter 1 progression (data/progression.json): the sword only at first, the rest unlock one by one (the switches below, the SHOWCASE start, or test mode)", true,
		_on_free_mode)
	F2Tunables.add_toggle(TAB, SHOWCASE_ID, "SHOWCASE OPEN", "set by Esc > CHEATS > SHOWCASE START: every weapon and movement piece open while FREE MODE is off", false)
	for k: StringName in steps():
		F2Tunables.add_toggle(TAB, row_id(k), "HAS " + String((_gated[k] as Dictionary).get("name", String(k).to_upper())),
			"with FREE MODE off: the game has given this (%s, minute %s)" % [String((_gated[k] as Dictionary).get("how", "")), String((_gated[k] as Dictionary).get("minute", ""))], false)


## FREE MODE switched OFF with a weapon in hand that is not owned yet: back to the sword.
static func _on_free_mode(v: Variant) -> void:
	if not bool(v) and not unlocked(Loadout.weapon):
		Loadout.set_value("weapon", &"ferrum")


static func free_mode() -> bool:
	return F2Tunables.get_b(FREE_ID, true)


## True when the player may use `key` now.
static func unlocked(key: StringName) -> bool:
	if not Kit.has(key_of(key)):
		return false  # Run 30 S: BEGIN's story gates the kit (Kit.active() is false everywhere else)
	if Chain.gates():
		return _chain_unlocked(key)  # Run 24 B: BEGIN's chain has its own progression; FREE MODE is ignored while it runs (and untouched)
	if free_mode():
		return true
	_ensure()
	var k: StringName = key_of(key)
	if _start.has(k) or not _gated.has(k):
		return true
	if Loadout.test_mode or F2Tunables.get_b(SHOWCASE_ID, false):
		return true
	return F2Tunables.get_b(row_id(k), false)


## Run 24 B: what the chain's hero may use: its start set (data/chain.json) and what its shrines gave; a key no step gates is open.
static func _chain_unlocked(key: StringName) -> bool:
	_ensure()
	var k: StringName = key_of(key)
	# R63K begin: lane K (C3, SKILLS > R63 THREE WEAPONS): the three weapons are his once the pick is behind him (old saves, JUMP TO, SKIP too); OFF = false
	if R63Weapons.owns(k):
		return true
	# R63K end
	if not _gated.has(k) and not Chain.start_set().has(String(k)) and not ClassPick.gated_in_chain(k):  # Run 27 S: the class pick can leave the sword un-owned
		return true
	return Chain.owns(k)


## The game gives the player a step (kept in its F2 row, saved with the F2 file in live play).
static func grant(key: StringName) -> void:
	_ensure()
	var k: StringName = key_of(key)
	if not _gated.has(k) and not (Chain.gates() and ClassPick.gated_in_chain(k)):  # Run 27 S: a shrine may give the sword after a magic or bow pick
		return
	if Chain.gates():
		if not Chain.grant(k):
			return  # the chain owns it already: no second moment
	else:
		F2Tunables.set_value(row_id(k), true)
	Events.step_granted.emit(k)  # Run 24: lane A's weapon moment plays on it
	if not Events.grant_card_claimed.has(k):  # a weapon moment draws its own one-line card
		Events.hud_toast.emit(String((_gated.get(k, {}) as Dictionary).get("name", String(k).to_upper())) + " UNLOCKED", &"gain")


## Every step taken back (F2 TEST > the HAS rows OFF, SHOWCASE OPEN OFF): a fresh Chapter 1 with FREE MODE off.
static func reset_steps() -> void:
	for k: StringName in steps():
		F2Tunables.set_value(row_id(k), false)
	F2Tunables.set_value(SHOWCASE_ID, false)


# ------------------------------------------------------------------ the SHOWCASE start
static func showcase_ichor() -> int:
	return int((data().get("showcase", {}) as Dictionary).get("ichor", 200))


## The SHOWCASE start (Esc > CHEATS): 200 Ichor, all three weapons and every movement piece, real prices (test mode off), the sword in
## hand, then the room starts again. `restart` false (tests): no scene reload.
static func start_showcase(tree: SceneTree, restart: bool = true) -> void:
	register_f2()
	showcase_starts += 1
	F2Tunables.set_value(SHOWCASE_ID, true)
	for k: StringName in steps():
		F2Tunables.set_value(row_id(k), true)
	if Loadout.test_mode:
		Loadout.set_value("test_mode", false)
		F2Tunables.set_value(&"loadout_test_mode", false)
	Inventory.add_ichor(showcase_ichor() - Inventory.ichor())
	Loadout.set_value("weapon", &"ferrum")
	Events.hud_toast.emit("SHOWCASE: %d ICHOR, SWORD, MAGIC AND BOW" % showcase_ichor(), &"gain")
	if restart and tree != null:
		tree.paused = false
		tree.reload_current_scene()


# ------------------------------------------------------------------ the Grimoire's UNLOCK ALL button
## Test mode only (the button is shown only then; buying is free in test mode). Every skill node owned; each weapon keeps the special it
## had equipped. Returns how many nodes were newly owned.
static func own_all_skills() -> int:
	if not Loadout.test_mode:
		return 0
	var keep: Dictionary = {}
	for w: StringName in [&"ferrum", &"arcanum", &"sagitta"]:
		keep[w] = Loadout.rmb_of(w)
	var n: int = 0
	for _pass: int in 6:  # prerequisites first: a node that needs another is bought on a later pass
		var got: int = 0
		for node: Dictionary in SkillNodes.all():
			var id: StringName = node["id"]
			if not SkillNodes.is_owned(id) and SkillNodes.requirements_met(id) and SkillNodes.buy(id):
				got += 1
		n += got
		if got == 0:
			break
	for w: StringName in keep.keys():
		var sid: StringName = SkillNodes.special_node(w, keep[w] as StringName)
		if sid != &"" and not SkillNodes.is_equipped(sid):
			SkillNodes.equip(sid)
	return n


## True when every skill node is owned (the button then says so and does nothing).
static func all_skills_owned() -> bool:
	for node: Dictionary in SkillNodes.all():
		if not SkillNodes.is_owned(node["id"]):
			return false
	return true
