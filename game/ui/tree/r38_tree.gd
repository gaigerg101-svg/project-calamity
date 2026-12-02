class_name R38Tree
extends RefCounted
## Run 38 lane U, item 1 (GG 20 Nov: "way better looking UI for skill tree ... a unique icon for each upgrade ... the other upgrades for movement and other"): the model of the
## new skill tree (face R38TreeFace; mock docs/goal38/ui/tree_mock*.png; rules docs/goal38/UI_RULES.md U38-1..8). FIVE PAGES, one key (Q / E) turns them:
##   SWORD / STAFF / BOW (ferrum, arcanum, sagitta): Run 35's 7 nodes each (trunk of 3, then a fork of 2 + 2), the data, prices and states are R35Tree's, the icons are Run 36's 21;
##   MOVE : the 7 powers he FINDS in the world (jump ... wings; owned or locked, never bought: R36Tree's move row) in a chain, and five BOUGHT nodes hanging off them (R38Nodes);
##   OTHER: five bought nodes (defence and help; R38Nodes).
## A node key is "<page>.<id>" (ferrum.t3, move.dash, move.reach, other.heart). This file has no drawing, so a test can press every node without a window.
## Run 45 W: the F2 row (R38 SKILL TREE) and Run 35's / Run 36's faces are gone (docs/goal45/ITER_W.md, row 7): this is the only tree.

const PAGES: Array[StringName] = [&"ferrum", &"arcanum", &"sagitta", &"move", &"other", &"gear"]
const LABEL: Dictionary[StringName, String] = {&"ferrum": "SWORD", &"arcanum": "STAFF", &"sagitta": "BOW", &"move": "MOVE", &"other": "OTHER", &"gear": "GEAR"}
const KIND: Dictionary[StringName, StringName] = {&"ferrum": &"sword", &"arcanum": &"staff", &"sagitta": &"bow", &"move": &"move", &"other": &"other", &"gear": &"gear"}
const TAB_ICON: Dictionary[StringName, String] = {&"ferrum": "ferrum_t1", &"arcanum": "arcanum_t1", &"sagitta": "sagitta_t1", &"move": "gear_gale", &"other": "heart", &"gear": "gear_coat"}
## The found powers in the order of the chain, and the R36Tree slot each lives in.
const FOUND: Array[StringName] = [&"jump", &"double_jump", &"grapple", &"dash", &"dash2", &"float", &"wings"]
const SHORT: Dictionary[StringName, String] = {&"jump": "JUMP", &"double_jump": "2 JUMP", &"grapple": "HOOK", &"dash": "DASH", &"dash2": "DASH 2", &"float": "FLOAT", &"wings": "WINGS"}
const FOUND_SLOT: Array[StringName] = [&"t1", &"t2", &"t3", &"a4", &"a8", &"b4", &"b8"]
## Run 39 U item 3: the Run 36 found gear (coat, boots, greaves, wings, lantern) on its own GEAR page: FOUND like a power (owned when it is in his bag, everything in test mode, never bought, no price), each its
## own Run 36 icon and clip (R36Tree's `gear` row: the same seven slots). No new gear.
const GEAR: Array[StringName] = [&"coat", &"gale", &"ember", &"anchor", &"veil", &"wings", &"lantern"]

static var headless_on: bool = false  ## tests: the tree even without a display

## Run 45 W (GG 22 Nov: "remove the old skill tree and switch to that new one ... including the test mode"): THE tree. There is no F2 switch and no older face: every entry path (BEGIN, THE HALL,
## TRIALS, F2 test mode, FREE MODE, JUMP TO) opens this book. `on()` is true; `active()` = a display (or a test that opted in with headless_on).
static func on() -> bool:
	return true


static func active() -> bool:
	return DisplayServer.get_name() != "headless" or headless_on




# ------------------------------------------------------------------ keys
static func key_of(page: StringName, id: StringName) -> StringName:
	return StringName("%s.%s" % [page, id])


static func page_of(key: StringName) -> StringName:
	return StringName(String(key).get_slice(".", 0))


static func id_of(key: StringName) -> StringName:
	return StringName(String(key).get_slice(".", 1))


static func is_weapon(page: StringName) -> bool:
	return R35Tree.WEAPONS.has(page)


## The keys of a page, in the order the page draws them.
static func keys(page: StringName) -> Array[StringName]:
	var out: Array[StringName] = []
	if is_weapon(page):
		for id: StringName in R35Tree.IDS:
			out.append(key_of(page, id))
	elif page == &"gear":
		for gid: StringName in gear_ids():
			out.append(key_of(page, gid))
	elif page == &"move":
		for id: StringName in found_ids():
			out.append(key_of(page, id))
		for n: Dictionary in R38Nodes.nodes(page):
			out.append(key_of(page, n["id"]))
	else:
		for n: Dictionary in R38Nodes.nodes(page):
			out.append(key_of(page, n["id"]))
	return out


static func all_keys() -> Array[StringName]:
	var out: Array[StringName] = []
	for p: StringName in PAGES:
		out.append_array(keys(p))
	return out


## Run 48 W (F2 AIR > R48 NO WINGS, ON): the GEAR page without the Seraph Wings and the MOVE page without the WINGS power. OFF: GEAR / FOUND as they were.
static func gear_ids() -> Array[StringName]:
	var out: Array[StringName] = GEAR.duplicate()
	if R48NoWings.on():
		out.erase(R48NoWings.POWER)
	return out


static func found_ids() -> Array[StringName]:
	var out: Array[StringName] = FOUND.duplicate()
	if R48NoWings.on():
		out.erase(R48NoWings.POWER)
	return out


static func is_found(key: StringName) -> bool:
	return (page_of(key) == &"move" and FOUND.has(id_of(key))) or (page_of(key) == &"gear" and GEAR.has(id_of(key)))


static func is_bought_node(key: StringName) -> bool:
	return not R38Nodes.node(id_of(key)).is_empty() and R38Nodes.node(id_of(key))["page"] == page_of(key)


## The R36Tree key of a weapon node or a found power.
static func r36_key(key: StringName) -> StringName:
	var page: StringName = page_of(key)
	if page == &"gear":
		return R36Tree.key_of(&"gear", FOUND_SLOT[GEAR.find(id_of(key))])
	if is_found(key):
		return R36Tree.key_of(&"move", FOUND_SLOT[FOUND.find(id_of(key))])
	return R36Tree.key_of(page, id_of(key))


# ------------------------------------------------------------------ one node
## {key, page, id, name, line, icon (a file stem), icon_path, kind (weapon | found | bought), prev (a key or &""), end, cost, stat, before, after, bars, use, use_txt}.
static func node(key: StringName) -> Dictionary:
	var page: StringName = page_of(key)
	var id: StringName = id_of(key)
	var out: Dictionary = {"key": key, "page": page, "id": id, "end": false, "prev": &"", "cost": 0}
	if is_bought_node(key):
		var n: Dictionary = R38Nodes.node(id)
		out["kind"] = &"bought"
		out["name"] = String(n["name"])
		out["line"] = String(n["line"])
		out["icon"] = String(n.get("icon", id))
		out["icon_path"] = R38Nodes.icon_path(id)
		out["cost"] = int(n["cost"])
		out["stat"] = String(n.get("stat", ""))
		out["before"] = String(n.get("before", ""))
		out["after"] = String(n.get("after", ""))
		out["bars"] = n.get("bars", [0.5, 0.7])
		out["use"] = n.get("use", [])
		out["use_txt"] = String(n.get("use_txt", ""))
		for r: Variant in (n.get("requires", []) as Array):
			if not String(r).begins_with("kit:"):
				out["prev"] = key_of(page, StringName(String(r)))
		if out["prev"] == &"" and String(n.get("hang", "")) != "":
			out["prev"] = key_of(&"move", StringName(String(n["hang"])))  # drawn as a drop from the power it upgrades
		return out
	var rk: StringName = r36_key(key)
	var m: Dictionary = R36Tree.node(rk)
	out["name"] = String(m["name"])
	out["line"] = String(m["line"])
	out["icon"] = String(m["icon"])
	out["icon_path"] = R36Tree.icon_path(rk)
	out["end"] = bool(m["end"])
	if is_found(key):
		out["kind"] = &"found"
		var at: int = FOUND.find(id) if page == &"move" else -1  # gear is found one by one: no chain (and "wings" is also a power's id)
		out["prev"] = key_of(page, FOUND[at - 1]) if at > 0 else &""
		out["stat"] = "FOUND"
		out["before"] = "IN THE WORLD"
		out["after"] = ""
		out["bars"] = [0.0, 0.0]
		out["use"] = (R38Nodes.data().get("found_use", {}) as Dictionary).get(String(id), [])
		out["use_txt"] = ""
	else:
		out["kind"] = &"weapon"
		var pv: StringName = m["prev"] as StringName
		out["prev"] = key_of(page, id_of(pv)) if pv != &"" else &""
		var to: int = int(R35Tree.TIER_OF[id])
		out["stat"] = "POWER"
		out["before"] = "TIER %d" % maxi(1, to - 1 if (id != &"a8" and id != &"b8") else 4)
		out["after"] = "TIER %d" % to
		out["bars"] = [float(maxi(1, to - 1 if (id != &"a8" and id != &"b8") else 4)) / 8.0, float(to) / 8.0]
		out["use"] = (R38Nodes.data().get("weapon_use", {}) as Dictionary).get(String(page), [])
		out["use_txt"] = "attack"
		out["cost"] = real_cost(page, id)
	return out


## The price of a weapon node whatever the test mode says (R35Tree.cost is 0 there, which read as "0" on GG's screen).
static func real_cost(page: StringName, id: StringName) -> int:
	var from: int = R35Tree.tier(page)
	var to: int = int(R35Tree.TIER_OF[id])
	var sum: int = 0
	for t: int in range(from + 1, to + 1):
		sum += TreePages.cost_of_tier(t)
	return sum


## The price shown: a bought node's own, a weapon node's real sum (0 once owned).
static func cost(key: StringName) -> int:
	if is_found(key):
		return 0
	var st: StringName = state(key)
	if st == &"owned" or st == &"closed":
		return 0
	if is_bought_node(key):
		return R38Nodes.cost(id_of(key))
	return real_cost(page_of(key), id_of(key))


## owned | buyable | short | locked | closed (the other path of a fork, taken).
static func state(key: StringName) -> StringName:
	if is_bought_node(key):
		return R38Nodes.state(id_of(key))
	return R36Tree.state(r36_key(key))


## Takes a node. Returns &"bought" | &"set" (test mode) | &"short" | &"locked" | &"none".
# R60F begin
const R60_TIER_WAIT: String = "THE STORY'S END"  ## Run 60 F (U6): NEEDS ... on a weapon tier in the story
# R60F end
static func activate(key: StringName) -> StringName:
	if page_of(key) == &"gear" and GEAR.has(id_of(key)):
		return toggle_gear(key)  # Run 48 W (GG 24 Nov: "allow things to be equipped or unequipped in tab")
	if is_found(key):
		return &"none"
	if is_bought_node(key):
		return R38Nodes.buy(id_of(key))
	return R35Tree.activate(page_of(key), id_of(key))


## The first node worth looking at on `page`: the one he can take now, else the last he owns.
static func first_wanted(page: StringName) -> StringName:
	var last_owned: StringName = keys(page)[0]
	for k: StringName in keys(page):
		var st: StringName = state(k)
		if st == &"buyable" or st == &"short":
			return k
		if st == &"owned":
			last_owned = k
	return last_owned


## The text the panel's NEEDS row shows for a node: what has to come first ("" when nothing).
static func needs_text(key: StringName) -> String:
	# R60F begin
	if R60Scope.upgrades() and Kit.story() and not is_bought_node(key) and not is_found(key) and is_weapon(page_of(key)) and state(key) == &"locked":
		# R61F begin
		if R61Scope.menu():
			return "NOT IN CHAPTER 1"  # Run 61 F (N16): the same words as the line under the page (THE STORY'S END read as a promise)
		# R61F end
		return R60_TIER_WAIT  # Run 60 F (U6): a weapon tier is closed in the story (drawn locked; these UI words say why)
	# R60F end
	if is_bought_node(key):
		var w: String = R38Nodes.why_locked(id_of(key))
		if w.begins_with("NEEDS ") and not w.ends_with("ICHOR"):
			return w.substr(6)
		if w.begins_with("FIND "):
			return w
		var rq: Array = R38Nodes.node(id_of(key)).get("requires", []) as Array
		return String(R38Nodes.node(StringName(String(rq[0]))).get("name", "")) if (not rq.is_empty() and not String(rq[0]).begins_with("kit:")) else ""
	var pv: StringName = node(key)["prev"] as StringName
	return String(node(pv)["name"]) if pv != &"" else ""


## What a node opens (the names of the nodes that list it as their previous one).
static func opens_text(key: StringName) -> String:
	var names: Array[String] = []
	for p: StringName in PAGES:
		for k: StringName in keys(p):
			if k != key and node(k)["prev"] == key and (not is_found(k)):
				names.append(String(node(k)["name"]))
	return " OR ".join(names)


# ------------------------------------------------------------------ Run 48 W: wear / take off on the GEAR page
## The data/gear.json id of a GEAR page key (&"" for any other key).
static func gear_item(key: StringName) -> StringName:
	if page_of(key) != &"gear" or not GEAR.has(id_of(key)):
		return &""
	return R36Tree.node(r36_key(key)).get("gear", &"") as StringName


## He has this GEAR page item on (Inventory: in any slot).
static func worn(key: StringName) -> bool:
	var gid: StringName = gear_item(key)
	return gid != &"" and Inventory.wears(gid)


## Confirm on a GEAR page item (Enter / Space, a click, the pad's A): a found item he is not wearing goes on (into its own slot: the coat on the body,
## boots replace the boots he wears, a charm into the first free charm slot), one he wears comes off and leaves its slot empty. Returns
## &"equipped" | &"unequipped" | &"locked" (not found yet) | &"none". Test mode wears anything (it is given first, as the page shows it owned).
static func toggle_gear(key: StringName) -> StringName:
	var gid: StringName = gear_item(key)
	if gid == &"" or Inventory.item(gid).is_empty() or R48NoWings.gone(gid):
		return &"none"
	if state(key) != &"owned":
		return &"locked"
	if Inventory.wears(gid):
		Inventory.unwear(gid)
		return &"unequipped"
	if not Inventory.owns(gid) and Loadout.test_mode:
		Inventory.give(gid)
	return &"equipped" if Inventory.equip(gid) else &"none"
