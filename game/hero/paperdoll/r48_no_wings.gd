class_name R48NoWings
extends RefCounted
## Run 48 lane W (GG live, 24 Nov: "remove wings in this game"): F2 AIR > R48 NO WINGS, default ON. The HERO's Seraph Wings leave the game; Desire's wings
## are its own approved design and are untouched. ON: the gear row `seraph_wings` reads as hidden (Inventory.item adds "hidden": true, the data/gear.json row
## is kept), so no shop, Tab page, loot, start or old accessory slot offers it, nothing can equip it, a saved game that wore it loads with the slot empty
## (Loadout._sanitize + Inventory._import_loadout), it gives no flight, no glide of its own, no double jump of its own and no wing art (Inventory.looks,
## Loadout.has_accessory, AccessorySet.has_accessory all answer no); the Tab book's MOVE page drops the WINGS power and its GEAR page drops the item.
## OFF: Run 47's game exactly (the wings as they were). Registered at setup (Loadout.register_f2, Run 21 lesson 3); the suites pin it OFF in
## F2Tunables.clear_for_test (they test the wings), tests/r48_w_* pin it ON.

const ROW: StringName = &"r48w_no_wings"
const ITEM: StringName = &"seraph_wings"
const POWER: StringName = &"wings"  ## the found power's id on the Tab book's MOVE page and the gear key on its GEAR page


static func register_f2() -> void:
	if F2Tunables.has(ROW):
		return
	F2Tunables.add_toggle("AIR", ROW, "R48 NO WINGS",
		"ON (Run 48, GG 24 Nov: \"remove wings in this game\"): the hero has no wings: the Seraph Wings are never offered, worn, bought or found (the data row is kept, hidden), a save that wore them loads with the slot empty, no wing flight, no wing glide or wing double jump, no wing drawing on him; the Tab book shows no WINGS. Desire's wings are untouched. OFF: Run 47's wings exactly", true,
		Callable(R48NoWings, &"_on_set"))


## ON unless the row says OFF (a saved value counts before the row is registered: a save loads with the wings off from the first frame).
static func on() -> bool:
	return F2Tunables.get_b(ROW, true)


## True for the hero's wings item while the row is ON.
static func gone(id: StringName) -> bool:
	return id == ITEM and on()


## The row switched ON in play: the wings come off whatever wore them (Inventory's slots, the old Loadout slots). OFF puts nothing back.
static func _on_set(v: Variant) -> void:
	if bool(v):
		strip()


## Looks the two autoloads up by path (the row registers inside Loadout's setup, maybe before Inventory is in the tree).
static func strip() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return
	var inv: Node = tree.root.get_node_or_null(^"Inventory")
	if inv != null and inv.is_node_ready():
		inv.call(&"unwear", ITEM)
	var lo: Node = tree.root.get_node_or_null(^"Loadout")
	if lo != null:
		var accs: Array = lo.call(&"accessories") as Array
		for i: int in accs.size():
			if StringName(str(accs[i])) == ITEM:
				lo.call(&"set_value", "accessory:%d" % i, &"")
