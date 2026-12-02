class_name SkillNodes
extends RefCounted
## Run 10 contract 2 (docs/design/R10_CONTRACTS.md): the skill nodes of the Grimoire's SWORD / MAGIC / BOW / MOVE pages (data/skill_nodes.json).
##   kind special: a right-click move you own and equip (`special` = the Loadout rmb alternate id; "" = the weapon's base special, owned from
##                 the start). Equipping writes Loadout's rmb_alt (the one store the combat code already reads) and emits Events.special_changed.
##   kind mod:     always on once owned; the combat code asks has_mod(&"spin_pull").
## state(id): &"owned", &"equipped", &"can_buy" (its prerequisites are owned and the purse can pay), &"locked". buy(id) is one click: it pays
## (Inventory's Ichor; test mode is free), owns, saves, emits Events.skill_changed, and equips a special at once. Static: no autoload.
## Saved in user://skill_nodes.cfg in live play only (headless runs and tape playback never touch it; tests point save_path at a temp file).

const PATH: String = "res://data/skill_nodes.json"
const SAVE_PATH: String = "user://skill_nodes.cfg"
const SECTION: String = "skill_nodes"
const PAGE_WEAPON: Dictionary = {&"sword": &"ferrum", &"magic": &"arcanum", &"bow": &"sagitta", &"move": &""}

static var _nodes: Array[Dictionary] = []
static var _by_id: Dictionary = {}
static var _owned: Dictionary = {}  ## id -> true (bought); roots with cost 0 are owned without being stored
static var _loaded: bool = false
static var persist: bool = false
static var save_path: String = SAVE_PATH
static var forced_mods: Dictionary = {}  ## tests: mod -> true (on without buying)
## Run 35 C (item 4, GG 19 Nov: "every weapon starts un-upgraded, the bow fires one arrow, not three"): inside a BEGIN story run (Kit.active()) a node is owned only when it
## was BOUGHT IN THIS RUN. The saved file (user://skill_nodes.cfg) holds what he bought in the lab and the test mode (TRIPLE SHOT was the bow's three arrows); a fresh
## BEGIN read it. Kit.reset_story clears this, the checkpoint keeps it, and outside BEGIN (the Hall, the Trials, after the card) the saved nodes count as before.
static var story_owned: Dictionary = {}


static func ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	_nodes.clear()
	_by_id.clear()
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH)) if FileAccess.file_exists(PATH) else null
	if parsed is Dictionary:
		for v: Variant in ((parsed as Dictionary).get("nodes", []) as Array):
			var n: Dictionary = (v as Dictionary).duplicate(true)
			n["id"] = StringName(String(n.get("id", "")))
			n["page"] = StringName(String(n.get("page", "")))
			n["kind"] = StringName(String(n.get("kind", "mod")))
			_nodes.append(n)
			_by_id[n["id"]] = n
	persist = DisplayServer.get_name() != "headless" and not Bridge.playing
	if persist:
		_load_saved()
		_grandfather()
	if Bridge.playing:
		apply_tape(Bridge.tape)


## Run 13 E: a tape may set skills for its own run, in memory only (a tape never saves): "mods": [mod names] are on, "own": [node ids] are owned,
## "rmb": {weapon: alternate id} is the right click in use. So a tape can play an upgrade in real input, not only a test.
static func apply_tape(t: Dictionary) -> void:
	for m: Variant in (t.get("mods", []) as Array):
		forced_mods[StringName(String(m))] = true
	for id: Variant in (t.get("own", []) as Array):
		_owned[StringName(String(id))] = true
	var rmb: Dictionary = t.get("rmb", {}) as Dictionary
	for w: Variant in rmb.keys():
		Loadout._rmb[String(w)] = String(rmb[w])


## Tests: forget everything (owned nodes, forced mods) and read the data again; nothing is read from or written to disk.
static func reset_for_test() -> void:
	_loaded = false
	ensure_loaded()
	persist = false
	_owned.clear()
	story_owned.clear()
	_skill_eq.clear()
	forced_mods.clear()


static func all() -> Array[Dictionary]:
	ensure_loaded()
	return _nodes


static func nodes(page: StringName) -> Array[Dictionary]:
	ensure_loaded()
	var out: Array[Dictionary] = []
	for n: Dictionary in _nodes:
		if n["page"] == page:
			out.append(n)
	return out


static func node(id: StringName) -> Dictionary:
	ensure_loaded()
	return _by_id.get(id, {}) as Dictionary


static func weapon_of(id: StringName) -> StringName:
	return PAGE_WEAPON.get(node(id).get("page", &""), &"") as StringName


static func is_owned(id: StringName) -> bool:
	var n: Dictionary = node(id)
	if n.is_empty():
		return false
	if int(n.get("cost", 0)) <= 0 and (n.get("requires", []) as Array).is_empty():
		return true  # the weapon's own special: owned from the start
	# R63H begin
	if Kit.story():  # Run 63 H (the kit bug): past the card too: never the lab's file
		return story_owned.has(id)  # Run 35 C item 4: gated at the point of use
	# R63H end
	return _owned.has(id)


static func is_equipped(id: StringName) -> bool:
	var n: Dictionary = node(id)
	if n.get("kind", &"") == &"skill":
		return is_owned(id) and equipped_skill(weapon_of(id)) == id
	if n.get("kind", &"") != &"special" or not is_owned(id):
		return false
	return Loadout.rmb_of(weapon_of(id)) == StringName(String(n.get("special", "")))


static func requirements_met(id: StringName) -> bool:
	for r: Variant in (node(id).get("requires", []) as Array):
		if not is_owned(StringName(String(r))):
			return false
	return true


static func state(id: StringName) -> StringName:
	if is_equipped(id):
		return &"equipped"
	if is_owned(id):
		return &"owned"
	if requirements_met(id) and Inventory.can_afford(int(node(id).get("cost", 0))):
		return &"can_buy"
	return &"locked"


## Why a node cannot be bought ("" when it can): the first missing prerequisite's name, or the Ichor it costs.
static func why_locked(id: StringName) -> String:
	if is_owned(id):
		return ""
	for r: Variant in (node(id).get("requires", []) as Array):
		if not is_owned(StringName(String(r))):
			return "NEEDS " + String(node(StringName(String(r))).get("name", String(r)))
	var cost: int = int(node(id).get("cost", 0))
	if not Inventory.can_afford(cost):
		return "NEEDS %d ICHOR" % cost
	return ""


## One click: pays, owns, saves; a special is equipped at once. False when it cannot be bought (or is already owned).
static func buy(id: StringName) -> bool:
	if node(id).is_empty() or is_owned(id) or state(id) != &"can_buy":
		return false
	var cost: int = int(node(id).get("cost", 0))
	if not Loadout.test_mode and cost > 0:
		if not Inventory.can_afford(cost):
			return false
		Inventory.add_ichor(-cost)
	_owned[id] = true
	story_owned[id] = true  # Run 35 C item 4: what BEGIN's run bought counts in BEGIN
	_save()
	Events.skill_changed.emit(id, &"owned")
	if node(id).get("kind", &"") == &"special" or node(id).get("kind", &"") == &"skill":
		equip(id)
	return true


## Puts an owned special in the right-click slot of its weapon (one click). False for a mod or a node not owned.
static func equip(id: StringName) -> bool:
	var n: Dictionary = node(id)
	if n.get("kind", &"") == &"skill" and is_owned(id):  # Run 12 C6: the skill key's row (one per weapon)
		_skill_eq[weapon_of(id)] = id
		_save()
		Events.skill_changed.emit(id, &"equipped")
		return true
	if n.get("kind", &"") != &"special" or not is_owned(id):
		return false
	var w: StringName = weapon_of(id)
	var sp: String = String(n.get("special", ""))
	Loadout.set_value("rmb_alt:%s" % w, sp)
	Events.skill_changed.emit(id, &"equipped")
	Events.special_changed.emit(w, StringName(sp))
	return true


## One click on a node: buy it when it can be bought, equip it when it is an owned special. Returns what happened.
static func click(id: StringName) -> StringName:
	match state(id):
		&"can_buy":
			return &"bought" if buy(id) else &"none"
		&"owned":
			return &"equipped" if equip(id) else &"none"
		&"equipped":
			return &"none"
	return &"locked"


static func has_mod(mod: StringName) -> bool:
	if forced_mods.has(mod):
		return bool(forced_mods[mod])
	ensure_loaded()
	for n: Dictionary in _nodes:
		if n["kind"] == &"mod" and StringName(String(n.get("mod", ""))) == mod and is_owned(n["id"]):
			return true
	return false


## The owned specials of a weapon, in page order: [&"" (the base special), &"spin_slash", ...].
static func owned_specials(w: StringName) -> Array[StringName]:
	ensure_loaded()
	var out: Array[StringName] = []
	for n: Dictionary in _nodes:
		if n["kind"] == &"special" and PAGE_WEAPON.get(n["page"], &"") == w and is_owned(n["id"]):
			out.append(StringName(String(n.get("special", ""))))
	if out.is_empty():
		out.append(&"")
	return out


## Run 12 contract 3: the skill rows (kind "skill") of a weapon he owns, in page order.
static func owned_skills(w: StringName) -> Array[StringName]:
	ensure_loaded()
	var out: Array[StringName] = []
	for n: Dictionary in _nodes:
		if n["kind"] == &"skill" and PAGE_WEAPON.get(n["page"], &"") == w and is_owned(n["id"]):
			out.append(n["id"])
	return out


## The skill row of `w` in the G slot: the one equipped, else its first owned one (the free base skill), else &"".
static func equipped_skill(w: StringName) -> StringName:
	ensure_loaded()
	var id: StringName = _skill_eq.get(w, &"") as StringName
	if id != &"" and is_owned(id):
		return id
	var own: Array[StringName] = owned_skills(w)
	return own[0] if not own.is_empty() else &""


static var _skill_eq: Dictionary = {}  ## weapon -> skill node id (saved with the owned nodes)


## The node of a weapon's special id ("" = base).
static func special_node(w: StringName, special: StringName) -> StringName:
	ensure_loaded()
	for n: Dictionary in _nodes:
		if n["kind"] == &"special" and PAGE_WEAPON.get(n["page"], &"") == w and StringName(String(n.get("special", ""))) == special:
			return n["id"]
	return &""


# ------------------------------------------------------------------ saving
static func _save() -> void:
	if not persist or save_path == "":
		return
	var cf: ConfigFile = ConfigFile.new()
	var ids: Array[String] = []
	for k: Variant in _owned.keys():
		ids.append(String(k))
	cf.set_value(SECTION, "owned", ids)
	var eq: Dictionary = {}
	for k: Variant in _skill_eq.keys():
		eq[String(k)] = String(_skill_eq[k])
	cf.set_value(SECTION, "skills", eq)
	cf.save(save_path)


static func _load_saved() -> void:
	if save_path == "" or not FileAccess.file_exists(save_path):
		return
	var cf: ConfigFile = ConfigFile.new()
	if cf.load(save_path) != OK:
		return
	for v: Variant in (cf.get_value(SECTION, "owned", []) as Array):
		_owned[StringName(String(v))] = true
	var eq: Variant = cf.get_value(SECTION, "skills", {})
	if eq is Dictionary:
		for k: Variant in (eq as Dictionary).keys():
			_skill_eq[StringName(String(k))] = StringName(String((eq as Dictionary)[k]))


## A save from before Run 10 has a right-click alternate equipped that nobody bought: it stays owned (nothing GG had is taken away).
static func _grandfather() -> void:
	var changed: bool = false
	for w: StringName in [&"ferrum", &"arcanum", &"sagitta"]:
		var cur: StringName = Loadout.rmb_of(w)
		if cur == &"":
			continue
		var id: StringName = special_node(w, cur)
		if id != &"" and not _owned.has(id):
			_owned[id] = true
			changed = true
	if changed:
		_save()
