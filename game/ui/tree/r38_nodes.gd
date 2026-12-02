class_name R38Nodes
extends RefCounted
## Run 38 lane U, item 2 (GG 20 Nov: "skill tree needs the other upgrades for movement and other"): the ten bought nodes of the new tree's MOVE and OTHER pages
## (data/skills_r38.json; numbers data/config.json "r38u"; F2 SKILLS > R38 NODES). Every node only ADDS on top of GG's locked numbers: nothing changes until it is bought.
##   MOVE : LEDGE (coyote grace +4 ticks), HIGH LEAP (jump +4% speed = ~8% height), REACH (hook range x1.3), PULL (hook pull x1.35), DRIFT (glide mana x0.67, fall x0.8)
##   OTHER: HEART (+1 max health), WARD (dash i-frames +3 ticks), PARRY (perfect window +2 ticks), WELL (mana back +4 /s), MAGNET (Ichor hangs 12 ticks, not 24)
## The hero reads them through one-line hooks (R35Move.coyote_extra, Hero jump / dash / glide, Grapple.range_px / num, HeroCombat.guard_window, IchorDrop, Inventory._stat);
## the logic and every number are here. Ownership: bought with Ichor (test mode is free), saved in user://r38_nodes.cfg in live play only (headless and tapes never touch it;
## tests point `save_path` at user://tests/), and inside BEGIN's story (Kit.active()) a node counts only when it was bought in this run: its id is kept in
## SkillNodes.story_owned, which Kit.reset_story clears and the checkpoint carries. Static: no autoload.

const PATH: String = "res://data/skills_r38.json"
const SAVE_PATH: String = "user://r38_nodes.cfg"
const SECTION: String = "r38_nodes"
const ROW: StringName = &"r38u_nodes"
const ICON_DIR: String = "res://assets/ui/r38/icons/"
const CLIP_DIR: String = "res://assets/ui/r38/clips/"
const CLIPS_JSON: String = "res://data/tree_clips_r38.json"

static var save_path: String = SAVE_PATH
static var persist: bool = false
static var forced: Dictionary = {}  ## tests: node id -> true (counts as owned without being bought)
static var _data: Dictionary = {}
static var _by_id: Dictionary = {}
static var _list: Array[Dictionary] = []
static var _owned: Dictionary = {}
static var _loaded: bool = false


static func register_f2() -> void:
	if F2Tunables.has(ROW):
		return
	F2Tunables.add_toggle("SKILLS", ROW, "R38 NODES",
		"ON (Run 38, GG 20 Nov: \"the other upgrades for movement and other\"): the ten bought nodes of the tree's MOVE and OTHER pages work once bought: LEDGE (a longer grace after a ledge), HIGH LEAP, REACH and PULL (the hook), DRIFT (cheaper, slower glide), HEART (+1 health), WARD (longer dash i-frames), PARRY (a wider window), WELL (mana back faster), MAGNET (Ichor reaches you sooner). Numbers: data/config.json r38u. OFF: Run 37 exactly (the nodes still show and can be bought; they do nothing)", true)


static func on() -> bool:
	return F2Tunables.get_b(ROW, true)


static func num(key: String, fallback: float) -> float:
	return CombatConfig.get_f("r38u", key, fallback)


# ------------------------------------------------------------------ data
static func ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	_list.clear()
	_by_id.clear()
	var p: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH)) if FileAccess.file_exists(PATH) else null
	_data = p as Dictionary if p is Dictionary else {}
	for v: Variant in (_data.get("nodes", []) as Array):
		var n: Dictionary = (v as Dictionary).duplicate(true)
		n["id"] = StringName(String(n.get("id", "")))
		n["page"] = StringName(String(n.get("page", "")))
		_list.append(n)
		_by_id[n["id"]] = n
	persist = DisplayServer.get_name() != "headless" and not Bridge.playing
	if persist:
		_load_saved()


static func data() -> Dictionary:
	ensure_loaded()
	return _data


## Tests: forget everything and read the data again; nothing is read from or written to disk.
static func reset_for_test() -> void:
	_loaded = false
	ensure_loaded()
	persist = false
	_owned.clear()
	forced.clear()


static func all() -> Array[Dictionary]:
	ensure_loaded()
	return _list


static func nodes(page: StringName) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for n: Dictionary in all():
		if n["page"] == page:
			out.append(n)
	return out


static func node(id: StringName) -> Dictionary:
	ensure_loaded()
	return _by_id.get(id, {}) as Dictionary


static func icon_path(id: StringName) -> String:
	return ICON_DIR + String(node(id).get("icon", id)) + ".png"


## The recorded lab clip of a node (data/tree_clips_r38.json {frames, fps, w, h}; assets/ui/r38/clips/<icon>.png), or {} when none (HEART has none: nothing in the lab shows a health pip).
static var _clips: Dictionary = {}


static func clip_info(id: StringName) -> Dictionary:
	if _clips.is_empty() and FileAccess.file_exists(CLIPS_JSON):
		var p: Variant = JSON.parse_string(FileAccess.get_file_as_string(CLIPS_JSON))
		_clips = p as Dictionary if p is Dictionary else {}
	return _clips.get(String(node(id).get("icon", id)), {}) as Dictionary


static func clip_path(id: StringName) -> String:
	return CLIP_DIR + String(node(id).get("icon", id)) + ".png"


static func cost(id: StringName) -> int:
	# R60F begin
	if R60Scope.upgrades() and Kit.story():  # Run 60 F (U6): inside the story the nodes are priced against the purse he carries (R63H: past the card too)
		var c: int = int((TreePages.data().get("r60_node_cost", {}) as Dictionary).get(String(id), 0))
		if c > 0:
			return c
	# R60F end
	return int(node(id).get("cost", 0))


# ------------------------------------------------------------------ ownership
static func is_owned(id: StringName) -> bool:
	if node(id).is_empty():
		return false
	if forced.has(id):
		return bool(forced[id])
	if Kit.story():  # R63H (the kit bug): past the card too: never the lab's file (a lab HEART)
		return SkillNodes.story_owned.has(id)  # a BEGIN run owns what it bought in this run
	return _owned.has(id)


## A prerequisite is a node id, or "kit:<key>" (a found power: owned when the Kit has it, or in test mode).
static func requirement_met(req: String) -> bool:
	if req.begins_with("kit:"):
		return Loadout.test_mode or Kit.has(StringName(req.substr(4)))
	return is_owned(StringName(req))


static func requirements_met(id: StringName) -> bool:
	for r: Variant in (node(id).get("requires", []) as Array):
		if not requirement_met(String(r)):
			return false
	return true


## owned | buyable | short (open but dearer than the purse) | locked
static func state(id: StringName) -> StringName:
	if is_owned(id):
		return &"owned"
	if not requirements_met(id):
		return &"locked"
	return &"buyable" if (Loadout.test_mode or Inventory.can_afford(cost(id))) else &"short"


## "" when it can be taken, else the first missing prerequisite's name (or the Ichor it costs).
static func why_locked(id: StringName) -> String:
	if is_owned(id):
		return ""
	for r: Variant in (node(id).get("requires", []) as Array):
		var rs: String = String(r)
		if requirement_met(rs):
			continue
		if rs.begins_with("kit:"):
			return "FIND " + rs.substr(4).replace("_", " ").to_upper()
		return "NEEDS " + String(node(StringName(rs)).get("name", rs))
	if not Loadout.test_mode and not Inventory.can_afford(cost(id)):
		return "NEEDS %d ICHOR" % cost(id)
	return ""


## One click: pays (test mode is free), owns, saves. Returns &"bought", &"short", &"locked" or &"none" (already owned / unknown).
static func buy(id: StringName) -> StringName:
	if node(id).is_empty() or is_owned(id):
		return &"none"
	if not requirements_met(id):
		return &"locked"
	var c: int = cost(id)
	if not Loadout.test_mode and c > 0:
		if not Inventory.can_afford(c):
			return &"short"
		Inventory.add_ichor(-c)
	_owned[id] = true
	SkillNodes.story_owned[id] = true  # BEGIN's run counts what it bought (the checkpoint and reset_story already carry this dictionary)
	_save()
	Events.skill_changed.emit(id, &"owned")
	return &"bought"


# ------------------------------------------------------------------ what the hero reads (all zero / 1.0 with F2 SKILLS > R38 NODES OFF or the node not owned)
static func _has(id: StringName) -> bool:
	return on() and is_owned(id)


static func coyote_bonus() -> int:
	return roundi(num("coyote_ticks", 4.0)) if _has(&"ledge") else 0


static func jump_mult() -> float:
	return num("jump_mult", 1.04) if _has(&"leap") else 1.0


static func reach_mult() -> float:
	return num("reach_mult", 1.3) if _has(&"reach") else 1.0


static func pull_mult() -> float:
	return num("pull_mult", 1.35) if _has(&"pull") else 1.0


static func glide_mana_mult() -> float:
	return num("drift_mana_mult", 0.67) if _has(&"drift") else 1.0


static func glide_fall_mult() -> float:
	return num("drift_fall_mult", 0.8) if _has(&"drift") else 1.0


static func dash_iframe_bonus() -> int:
	return roundi(num("ward_ticks", 3.0)) if _has(&"ward") else 0


static func parry_bonus() -> int:
	return roundi(num("parry_ticks", 2.0)) if _has(&"parry") else 0


## Ticks an Ichor shard hangs before it flies to him (24 by default).
static func magnet_hang(base: int) -> int:
	return mini(base, roundi(num("magnet_hang", 12.0))) if _has(&"magnet") else base


## Inventory._stat's hook: what the owned nodes add to a stat (max_hp, mana_regen); 0.0 for any other name.
static func stat_add(stat_name: StringName) -> float:
	match stat_name:
		&"max_hp":
			return num("heart_hp", 1.0) if _has(&"heart") else 0.0
		&"mana_regen":
			return num("well_regen", 4.0) if _has(&"well") else 0.0
	return 0.0


# ------------------------------------------------------------------ saving
static func _save() -> void:
	if not persist or save_path == "":
		return
	var cf: ConfigFile = ConfigFile.new()
	var ids: Array[String] = []
	for k: Variant in _owned.keys():
		ids.append(String(k))
	cf.set_value(SECTION, "owned", ids)
	cf.save(save_path)


static func _load_saved() -> void:
	if save_path == "" or not FileAccess.file_exists(save_path):
		return
	var cf: ConfigFile = ConfigFile.new()
	if cf.load(save_path) != OK:
		return
	for v: Variant in (cf.get_value(SECTION, "owned", []) as Array):
		_owned[StringName(String(v))] = true
