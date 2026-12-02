class_name SkillTree
extends RefCounted
## Night 02 A2: the skills the hero can have, from data/skills.json. Static: one tree for the whole game.
##   * A branch is a row of nodes that unlock IN ORDER (a node needs the one before it in its branch).
##   * F2 (tab SKILLS, through F2Tunables, saved in user://f2_tunables.cfg): UNLOCK ALL (default ON tonight so GG can test
##     everything) and one toggle per node. Switching a node ON also switches the nodes before it ON, switching one OFF
##     also switches the nodes after it OFF, so the toggles never show a state the order does not allow.
##   * Locked means off in play: a movement node ties to a relic (RelicSet.has() asks relic_allowed()), a special node is the
##     weapon's right-click move (HeroCombat asks is_unlocked()), an upgrade node changes a mana number (mod()).
## Nothing here reads a hero, so tests can use it without one.

const PATH: String = "res://data/skills.json"
const TAB: String = "SKILLS"
const ALL_ID: StringName = &"skill_unlock_all"

static var _data: Dictionary = {}
static var _nodes: Dictionary = {}  ## node id -> node dictionary (with "branch", "weapon", "index", "prev")
static var _order: Array[StringName] = []
static var _by_relic: Dictionary = {}  ## relic id -> node id
static var _cascading: bool = false


static func ensure_loaded() -> void:
	if not _nodes.is_empty():
		return
	var f: FileAccess = FileAccess.open(PATH, FileAccess.READ)
	if f == null:
		push_error("SkillTree: cannot read %s" % PATH)
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if not (parsed is Dictionary):
		push_error("SkillTree: %s is not a JSON object" % PATH)
		return
	_data = parsed as Dictionary
	for b: Variant in (_data.get("branches", []) as Array):
		var br: Dictionary = b
		var prev: StringName = &""
		var i: int = 0
		for n: Variant in (br.get("nodes", []) as Array):
			var node: Dictionary = (n as Dictionary).duplicate()
			var id: StringName = StringName(String(node["id"]))
			node["branch"] = StringName(String(br["id"]))
			node["weapon"] = StringName(String(br.get("weapon", "")))
			node["hidden"] = bool(br.get("hidden", false))
			node["index"] = i
			node["prev"] = prev
			_nodes[id] = node
			_order.append(id)
			if node.has("relic"):
				_by_relic[StringName(String(node["relic"]))] = id
			prev = id
			i += 1


## Tests: forget the loaded file (the next call reads it again).
static func reset() -> void:
	_data = {}
	_nodes = {}
	_order = []
	_by_relic = {}


static func branches() -> Array[Dictionary]:
	ensure_loaded()
	var out: Array[Dictionary] = []
	for b: Variant in (_data.get("branches", []) as Array):
		out.append(b as Dictionary)
	return out


## Every node id in file order (movement first, then each weapon).
static func ids() -> Array[StringName]:
	ensure_loaded()
	return _order.duplicate()


static func node(id: StringName) -> Dictionary:
	ensure_loaded()
	return _nodes.get(id, {})


static func has_node(id: StringName) -> bool:
	ensure_loaded()
	return _nodes.has(id)


## Nodes of a branch, in unlock order.
static func branch_nodes(branch_id: StringName) -> Array[StringName]:
	ensure_loaded()
	var out: Array[StringName] = []
	for id: StringName in _order:
		if (_nodes[id] as Dictionary)["branch"] == branch_id:
			out.append(id)
	return out


## False for the nodes of a hidden weapon while HeroCombat.showcase_only is on.
static func shown(id: StringName) -> bool:
	var n: Dictionary = node(id)
	return not n.is_empty() and not (bool(n["hidden"]) and HeroCombat.showcase_only)


static func toggle_id(id: StringName) -> StringName:
	return StringName("skill_" + String(id))


static func unlock_all() -> bool:
	return F2Tunables.get_b(ALL_ID, true)


## Unlocked = UNLOCK ALL is on, or the node's own toggle is on and so is the node before it.
static func is_unlocked(id: StringName) -> bool:
	ensure_loaded()
	if unlock_all():
		return _nodes.has(id)
	var n: Dictionary = _nodes.get(id, {})
	if n.is_empty() or not F2Tunables.get_b(toggle_id(id), false):
		return false
	var prev: StringName = n["prev"]
	return prev == &"" or is_unlocked(prev)


static func unlock(id: StringName) -> void:
	if has_node(id):
		F2Tunables.set_value(toggle_id(id), true)


## A relic found in the world (the shrine's ceremony) unlocks the skill it belongs to, and the ones before it in its row.
static func unlock_relic(relic: StringName) -> void:
	ensure_loaded()
	if _by_relic.has(relic):
		unlock(_by_relic[relic])


static func lock(id: StringName) -> void:
	if has_node(id):
		F2Tunables.set_value(toggle_id(id), false)


## The first node of the branch that is still locked (the next one to unlock), &"" when the branch is complete.
static func next_locked(branch_id: StringName) -> StringName:
	for id: StringName in branch_nodes(branch_id):
		if not is_unlocked(id):
			return id
	return &""


## RelicSet.has() asks this: a relic with a node is allowed only while the node is unlocked; any other relic always is.
static func relic_allowed(relic: StringName) -> bool:
	ensure_loaded()
	var id: StringName = _by_relic.get(relic, &"")
	return id == &"" or is_unlocked(id)


## The unlocked right-click special of a weapon: {id, attack, launch, name}, empty when the weapon has none or it is locked.
static func special_for(weapon: StringName) -> Dictionary:
	var s: Dictionary = special_def(weapon)
	if s.is_empty() or not is_unlocked(s["id"]):
		return {}
	return s


## The weapon's special whether or not it is unlocked (the HUD and the key card name it).
static func special_def(weapon: StringName) -> Dictionary:
	ensure_loaded()
	for id: StringName in _order:
		var n: Dictionary = _nodes[id]
		if n["weapon"] == weapon and n.get("kind", "") == "special":
			return {"id": id, "attack": StringName(String(n["attack"])), "launch": StringName(String(n.get("launch", "direct"))),
				"name": String(n["name"])}
	return {}


## The sum of one mod key (hit_refund_add, mana_max_add, repeat_cost_add, special_cost_add) over the upgrade nodes of a weapon that are
## unlocked AND switched on by their own F2 row. UNLOCK ALL alone does not turn upgrades on, so the night's base numbers (mana 100,
## 2 back per hit) are what GG feels by default; he switches an upgrade row ON to try it.
static func mod(weapon: StringName, key: StringName) -> float:
	ensure_loaded()
	var sum: float = 0.0
	for id: StringName in _order:
		var n: Dictionary = _nodes[id]
		if n["weapon"] != weapon or not n.has("mods"):
			continue
		var m: Dictionary = n["mods"]
		if m.has(String(key)) and F2Tunables.get_b(toggle_id(id), false) and is_unlocked(id):
			sum += float(m[String(key)])
	return sum


# ------------------------------------------------------------------ the F2 SKILLS tab
## Idempotent: re-adding a row keeps its value. Hero._ready calls it, so any room that has a hero has the tab.
static func register_f2() -> void:
	ensure_loaded()
	F2Tunables.add_toggle(TAB, ALL_ID, "UNLOCK ALL", "every skill on, whatever the rows below say (the cheat; ON for the night tests)", true)
	F2Tunables.add_number(TAB, &"glide_fall_px_s", "GLIDE FALL SPEED", "how fast you fall while gliding (px/s)", 20.0, 200.0, 10.0, 60.0)
	for id: StringName in _order:
		if not shown(id):
			continue
		var n: Dictionary = _nodes[id]
		var label: String = "%s: %s" % [String(n["branch"]).to_upper().substr(0, 3), String(n["name"])]
		F2Tunables.add_toggle(TAB, toggle_id(id), label, "%s. Needs the one before it in its row." % String(n["desc"]), false,
				func(v: Variant) -> void: _cascade(id, bool(v)))


## A node switched on switches the ones before it on; switched off, the ones after it off (order of the row).
static func _cascade(id: StringName, on: bool) -> void:
	if _cascading:
		return
	_cascading = true
	var n: Dictionary = node(id)
	var chain: Array[StringName] = branch_nodes(n["branch"])
	var at: int = chain.find(id)
	for i: int in chain.size():
		if (on and i < at) or (not on and i > at):
			if F2Tunables.has(toggle_id(chain[i])):
				F2Tunables.set_value(toggle_id(chain[i]), on)
	_cascading = false
