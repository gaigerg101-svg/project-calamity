class_name R35Tree
extends RefCounted
## Run 35 lane U, item 1 (GG 19 Nov: "very simplifying the skill tree ... a traditional skill tree with the branching ... like very easy"): the model of the new
## Tab. ONE tree for the weapon in hand, 7 nodes at most: a trunk of 3, then a fork into two branches of 2 (docs/goal35/ui/TREE_MAPPING.md, rule U3).
##
##   [t1 base] --- [t2] --- [t3] ---+--- [a4] --- [a8]      a = the weapon's first path (sword Blood, magic Storm, bow Frost)
##                                  +--- [b4] --- [b8]      b = its second path (Ember, Starfall, Spirit)
##
## Nothing in the data changes: WeaponTiers.tier_of stays 1-8 and UpgradePaths stays the path pick; each node says which tier it SETS (t1 = 1, t2 = 2, t3 = 3, a4 / b4 = 4 and
## the path, a8 / b8 = 8, folding the old tiers 5-7 into the last step) and costs the sum of the old tier costs it folds (data/tree_pages.json), so the Ichor economy of the
## whole ladder is the same. States: owned (lit, filled), buyable (outlined; `short` = outlined but dearer than the purse), locked (dark), closed (the path not taken: dark).
## Run 45 W: Run 35's tree (its face, its F2 row and its switch) is retired; this file is the MODEL of the one tree (R38TreeFace draws it; no drawing here, so a test can press every node without a window).

const IDS: Array[StringName] = [&"t1", &"t2", &"t3", &"a4", &"a8", &"b4", &"b8"]
const TIER_OF: Dictionary[StringName, int] = {&"t1": 1, &"t2": 2, &"t3": 3, &"a4": 4, &"a8": 8, &"b4": 4, &"b8": 8}
const PATH_OF: Dictionary[StringName, StringName] = {&"a4": &"a", &"a8": &"a", &"b4": &"b", &"b8": &"b"}
const PREV: Dictionary[StringName, StringName] = {&"t2": &"t1", &"t3": &"t2", &"a4": &"t3", &"b4": &"t3", &"a8": &"a4", &"b8": &"b4"}
const WEAPONS: Array[StringName] = [&"ferrum", &"arcanum", &"sagitta"]  ## the three in play (the daggers stay hidden, their data stays)
const STAFF: String = "res://assets/ui/icons/r35/staff.png"
const ICON_PATH: Dictionary = {  ## weapon -> {a, b} : the path's picture (12 px skill icons; the flame is drawn for this)
	&"ferrum": {"a": "res://assets/skill_icons/r10c/sword_bleed.png", "b": "res://assets/ui/icons/r35/ember.png"},
	&"arcanum": {"a": "res://assets/skill_icons/r10c/magic_bolt_chain.png", "b": "res://assets/skill_icons/r10c/magic_starfall.png"},
	&"sagitta": {"a": "res://assets/skill_icons/r10c/bow_ice.png", "b": "res://assets/skill_icons/r10c/bow_spirit.png"},
}

## Powers earned since the Tab was last open (UnlockFly lands them: tab power id -> true): the bottom row marks them once, then the list is empty.
static var fresh: Dictionary = {}


static func max_words() -> int:
	return CombatConfig.get_i("r35u", "tree_max_words", 12)


static func max_nodes() -> int:
	return CombatConfig.get_i("r35u", "tree_max_nodes", 7)


# ------------------------------------------------------------------ weapons
## The weapons the tree can show now (the ones he can take in hand): shown, and not gated by the story (Progression).
static func weapons() -> Array[StringName]:
	var out: Array[StringName] = []
	var shown: Array[StringName] = HeroCombat.shown_types()
	for w: StringName in WEAPONS:
		if shown.has(w) and (Loadout.test_mode or Progression.unlocked(w)):
			out.append(w)
	if out.is_empty():
		out.append(Loadout.weapon if WEAPONS.has(Loadout.weapon) else &"ferrum")
	return out


static func page_of(w: StringName) -> StringName:
	return w if WEAPONS.has(w) else &"ferrum"


# ------------------------------------------------------------------ the nodes
## The 7 nodes of weapon `w`: [{id, tier, path, prev, name, icon, cost, ...}] in draw order (trunk, then branch a, then branch b).
static func nodes(w: StringName) -> Array[Dictionary]:
	w = page_of(w)
	var out: Array[Dictionary] = []
	for id: StringName in IDS:
		out.append(node(w, id))
	return out


static func node(w: StringName, id: StringName) -> Dictionary:
	w = page_of(w)
	var t: int = int(TIER_OF[id])
	var p: StringName = PATH_OF.get(id, &"") as StringName
	return {"id": id, "weapon": w, "tier": t, "path": p, "prev": PREV.get(id, &"") as StringName, "name": node_name(w, id), "icon": icon_of(w, id),
		"icon_px": 16 if p == &"" else 12, "end": id == &"a8" or id == &"b8"}


## What the hover calls it: a tier's own name on the trunk (<= 2 words), the path's name on a fork (Blood), "ICHOR <path>" on its end. An item name, not a sentence.
static func node_name(w: StringName, id: StringName) -> String:
	var p: StringName = PATH_OF.get(id, &"") as StringName
	if p == &"":
		return WeaponTiers.tier_name(w, int(TIER_OF[id])).to_upper()
	var pn: String = TreePages.path_name(w, p).to_upper()
	return pn if int(TIER_OF[id]) < 8 else "ICHOR %s" % pn


static func icon_of(w: StringName, id: StringName) -> String:
	var p: StringName = PATH_OF.get(id, &"") as StringName
	if p == &"":
		return STAFF if w == &"arcanum" else ""  ## "" = UiStyle.item_icon(w)
	return String((ICON_PATH.get(w, {}) as Dictionary).get(String(p), ""))


## The picture of an earned power in the tree's bottom row: the tab icon, except the parry's gold "+" (gold means parry's TELL; in a row of white icons it read as a tell): a steel and cream copy.
static func power_icon(id: String, tab_icon: String) -> String:
	return "res://assets/ui/icons/r35/parry.png" if id == "parry" else tab_icon


## The tier the weapon has now and the path in force ("" = none yet).
static func tier(w: StringName) -> int:
	return TreePages.tier(w)


static func path(w: StringName) -> StringName:
	return TreePages.chosen_path(w) if tier(w) >= TreePages.FORK_TIER else &""


## Ichor it costs to take node `id` now: the sum of the old tier costs from the tier he has to the tier the node sets (data/tree_pages.json), 0 for an owned node and in test mode.
static func cost(w: StringName, id: StringName) -> int:
	if Loadout.test_mode:
		return 0
	var from: int = tier(w)
	var to: int = int(TIER_OF[id])
	var sum: int = 0
	for t: int in range(from + 1, to + 1):
		sum += TreePages.cost_of_tier(t)
	return sum


## owned | buyable | short (buyable but dearer than the purse) | locked | closed (the other path is taken).
static func state(w: StringName, id: StringName) -> StringName:
	var cur: int = tier(w)
	var t: int = int(TIER_OF[id])
	var p: StringName = PATH_OF.get(id, &"") as StringName
	var chosen: StringName = TreePages.chosen_path(w)
	# R61F begin
	if id != &"t1" and R60Scope.upgrades() and Kit.story():  # R63H: past the card too. Run 61 F (N16, a defect fix): the story's tier is always 1 (WeaponTiers.tier_of), so a tier is locked in TEST MODE too (GG's saved test mode drew every tier CAN BUY and a buy did nothing)
		return &"locked"
	# R61F end
	if Loadout.test_mode:
		return &"owned" if (cur >= t and (p == &"" or t < TreePages.FORK_TIER or chosen == p)) else &"buyable"
	if id == &"t1":
		return &"owned"
	# R60F begin
	if R60Scope.upgrades() and Kit.story():  # R63H: past the card too. Run 60 F (U6): in the story a weapon is always tier 1 (WeaponTiers.tier_of): a tier is closed, never paid for
		return &"locked"
	# R60F end
	if p != &"" and cur >= TreePages.FORK_TIER and chosen != p:
		return &"closed"  # the road not taken
	if cur >= t:
		return &"owned"
	var open: bool = false
	match id:
		&"t2", &"t3", &"a4", &"b4":
			open = cur == t - 1  # the node right after the one he has
		&"a8", &"b8":
			open = cur >= TreePages.FORK_TIER and cur < 8  # the end of the path he took (old tiers 5-7 fold into it)
	if not open:
		return &"locked"
	return &"buyable" if Loadout.can_afford(cost(w, id)) else &"short"


## Takes node `id` for weapon `w`. Returns bought | set (test mode) | short | locked | none (already his).
static func activate(w: StringName, id: StringName) -> StringName:
	if not TIER_OF.has(id):
		return &"none"
	var st: StringName = state(w, id)
	var t: int = int(TIER_OF[id])
	var p: StringName = PATH_OF.get(id, &"") as StringName
	# R61F begin
	if st == &"locked" and R60Scope.upgrades() and Kit.story():  # R63H: past the card too. Run 61 F (N16): a tier the story never reads is not set in test mode either
		return &"locked"
	# R61F end
	if Loadout.test_mode:
		TreePages.set_tier(w, t)
		if p != &"":
			TreePages.pick_path(w, p)
		return &"set"
	match st:
		&"owned":
			return &"none"
		&"buyable":
			if not Loadout.spend(cost(w, id)):
				return &"short"
			TreePages.set_tier(w, t)
			if p != &"" and t == TreePages.FORK_TIER:
				TreePages.pick_path(w, p)
			return &"bought"
		&"short":
			return &"short"
	return &"locked"


## The node before `id` that the hover compares with ("before" picture): the tier he has now, shown as the previous node's tier.
static func before_tier(w: StringName, id: StringName) -> int:
	if state(w, id) == &"owned":
		return clampi(int(TIER_OF[id]) - 1, 1, 8)  # what it added
	return clampi(tier(w), 1, 8)  # what he has now


# ------------------------------------------------------------------ the 8 tiers on the 7 nodes (the written mapping, a test reads it)
## tier -> the node that sets it (tiers 5-7 fold into the end node of the path).
static func node_for_tier(t: int, p: StringName = &"a") -> StringName:
	match t:
		1:
			return &"t1"
		2:
			return &"t2"
		3:
			return &"t3"
		4:
			return &"a4" if p == &"a" else &"b4"
	return &"a8" if p == &"a" else &"b8"
