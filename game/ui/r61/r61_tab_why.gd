class_name R61TabWhy
extends RefCounted
## Run 61 F (N16 / N15 / N17, UI > R61 MENU, asked through R61Scope.menu()): the ONE line the Tab book shows under its page for the node under
## the cursor when that node cannot be taken: why, and where / when it opens (UI words only, no story text). "" when there is nothing to say
## (owned, buyable). The words for where a found power is given are data (`data/tree_pages.json` "r61_where"), so they follow the route.
## GG 1 Dec: "upgrading in tab doenst work" (a locked tier said nothing) and "if you havent unlocked the other wepaons they should be greyed out
## in the tab and it should explain concise how and when you unlock them".

const STORY_TIERS: String = "WEAPON TIERS ARE NOT IN CHAPTER 1"
const OTHER_CLASS: String = "ANOTHER CLASS: PICKED IN THE YARD ON A NEW GAME"
const PATH_TAKEN: String = "THE OTHER PATH IS TAKEN"
const NOT_FOUND: String = "NOT FOUND YET"


## Where the story gives a found power (the MOVE page's top row): the data's words, "" when none.
static func where(power: StringName) -> String:
	var w: Dictionary = TreePages.data().get("r61_where", {}) as Dictionary
	var alt: String = String(power) + "_r61"
	if R61TabWhy.grapple_moved() and w.has(alt):  # N17: lane B gives the hook at the Forest boss's death behind its row
		return String(w[alt])
	return String(w.get(String(power), ""))


## Lane B's N17 (the grapple given at the Forest boss's death). B's row; false until its scope function exists.
static func grapple_moved() -> bool:
	return R61Scope.route()


## In BEGIN's story, a weapon he has not got: the other classes (drawn grey: N15).
static func weapon_not_his(page: StringName) -> bool:
	return Kit.active() and R35Tree.WEAPONS.has(page) and page != Loadout.weapon and not Progression.unlocked(page)  # the one in his hand is his


## The line for tree key `key` ("" = nothing to say).
static func why(key: StringName) -> String:
	if key == &"":
		return ""
	var page: StringName = R38Tree.page_of(key)
	if weapon_not_his(page):
		return OTHER_CLASS
	var st: StringName = R38Tree.state(key)
	if st == &"owned" or st == &"buyable":
		return ""
	if st == &"closed":
		return PATH_TAKEN
	if st == &"short":
		return "NEED %d ICHOR, YOU HAVE %d" % [R38Tree.cost(key), Inventory.ichor()]
	var id: StringName = R38Tree.id_of(key)
	if R38Tree.is_weapon(page):
		if R60Scope.upgrades() and Kit.story():  # R63H: past the card too
			return STORY_TIERS
		var pv: StringName = R38Tree.node(key)["prev"] as StringName
		return "BUY %s FIRST" % String(R38Tree.node(pv)["name"]) if pv != &"" else ""
	if page == &"gear":
		return NOT_FOUND
	if R38Tree.is_found(key):
		var w: String = where(id)
		return "%s: %s" % [String(R38Tree.SHORT.get(id, String(id).to_upper())), w] if w != "" else NOT_FOUND
	if R38Tree.is_bought_node(key):  # a bought node: the first thing it waits for
		for r: Variant in (R38Nodes.node(id).get("requires", []) as Array):
			var rs: String = String(r)
			if R38Nodes.requirement_met(rs):
				continue
			if rs.begins_with("kit:"):
				var pw: StringName = StringName(rs.substr(4))
				var nm: String = String(R38Tree.SHORT.get(pw, rs.substr(4).to_upper()))
				var w2: String = where(pw)
				return "NEEDS THE %s (%s)" % [nm, w2] if w2 != "" else "NEEDS THE %s" % nm
			return "BUY %s FIRST" % String(R38Nodes.node(StringName(rs)).get("name", rs)).to_upper()
	return ""


## Run 61 F (N22 with lane B's R61 NO CHOICE): the PATH panel (P in Tab) shows only with UI > R59 PATH ON and no Kill / Spare on the route
## (R61Scope.no_choice() OFF). With the choice gone there is no path to show.
static func path_shown() -> bool:
	return R59Scope.path() and not R61Scope.no_choice()